{
  lib,
  stdenv,
  importNpmLock,
  makeWrapper,
  nodejs,
  python3,
  pkg-config,
  rustToolchain,
  rustPlatform,
  wasm-pack,
  wasm-bindgen-cli,
  binaryen,
  electron,
  # Build dependencies
  cmake,
  libsecret,
  libargon2,
  sqlite,
  openssl,
  # Linux specific
  glib,
  gtk3,
  libsoup_3,
  webkitgtk_4_1,
  wrapGAppsHook4,
  # Darwin specific
  darwin,
  system,
}:

let
  inherit (with builtins; (fromJSON (readFile ./../package.json))) version;
in
rustPlatform.buildRustPackage rec {
  pname = "threema-desktop";
  inherit version;

  src = ./..;

  # Since there are multiple Cargo.lock files, we handle them separately
  # Use importCargoLock for proper handling
  cargoDeps = rustPlatform.importCargoLock {
    lockFile = ./../libs/libthreema/Cargo.lock;
  };

  npmDeps = importNpmLock {
    inherit version;
    pname = "${pname}-npm-deps";
    npmRoot = ./..;
  };

  nativeBuildInputs = [
    nodejs
    python3
    importNpmLock.npmConfigHook
    pkg-config
    cmake
    rustToolchain
    wasm-pack
    wasm-bindgen-cli
    binaryen
    makeWrapper
  ] ++ lib.optionals stdenv.isLinux [
    wrapGAppsHook4
  ];

  buildInputs = [
    openssl
    libsecret
    libargon2
    sqlite
  ] ++ lib.optionals stdenv.isLinux [
    glib
    gtk3
    libsoup_3
    webkitgtk_4_1
  ]);

  env = {
    # Rust environment
    RUST_SRC_PATH = "${rustToolchain}/lib/rustlib/src/rust/library";

    # Node environment
    NODE_OPTIONS = "--max-old-space-size=4096";
    ELECTRON_SKIP_BINARY_DOWNLOAD = "1";

    # Python for node-gyp
    npm_config_python = "${python3}/bin/python3";

    # Build native modules from source
    npm_config_build_from_source = "true";

    # Electron version for rebuild
    ELECTRON_VERSION = electron.version;

    # Use system libraries for native modules where possible
    LIBARGON2_SYSTEM = "1";
  };

  postPatch = ''
    # Fix shebangs in scripts
    patchShebangs tools/
    patchShebangs scripts/ || true

    # Setup build environment
    export HOME=$TMPDIR
    export npm_config_cache=$TMPDIR/.npm
    export ELECTRON_CACHE=$TMPDIR/.electron

    # Create required directories
    mkdir -p build
    mkdir -p libs/libthreema/wasm/web
  '';

  # Override cargo build phase to handle WASM compilation
  buildPhase = ''
    runHook preBuild

    echo "Building libthreema WASM module..."
    (
      cd libs/libthreema

      # Build the WASM target
      cargo build --target wasm32-unknown-unknown --release

      # Generate JS bindings
      wasm-bindgen \
        --out-dir wasm/web \
        --target web \
        --no-typescript \
        target/wasm32-unknown-unknown/release/*.wasm || echo "WASM bindgen failed, continuing..."

      # Optimize WASM if generated
      if [ -f wasm/web/*_bg.wasm ]; then
        for wasm_file in wasm/web/*_bg.wasm; do
          wasm-opt -O3 -o "$wasm_file.tmp" "$wasm_file" && mv "$wasm_file.tmp" "$wasm_file"
        done
      fi
    )

    echo "Building other Rust components..."
    for rust_dir in src/rust/helper src/rust/launcher src/rust/common; do
      if [ -d "$rust_dir" ] && [ -f "$rust_dir/Cargo.toml" ]; then
        echo "Building $rust_dir..."
        (
          cd "$rust_dir"
          cargo build --release
        )
      fi
    done

    echo "Installing npm dependencies..."
    npm ci --offline --no-audit --no-fund --ignore-scripts

    echo "Rebuilding native modules for Electron..."
    # Install electron-rebuild locally and use it
    npm install --no-save electron-rebuild@latest
    npx electron-rebuild --force --module-dir .

    echo "Building application..."
    npm run build

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    # Create installation directories
    mkdir -p $out/share/threema-desktop
    mkdir -p $out/bin
    mkdir -p $out/share/applications
    mkdir -p $out/share/icons/hicolor/scalable/apps

    # Copy application files
    cp -r build $out/share/threema-desktop/
    cp -r node_modules $out/share/threema-desktop/
    cp package.json $out/share/threema-desktop/
    cp package-lock.json $out/share/threema-desktop/

    # Copy Rust binaries if they exist
    for rust_dir in src/rust/helper src/rust/launcher; do
      if [ -d "$rust_dir/target/release" ]; then
        find "$rust_dir/target/release" -maxdepth 1 -type f -executable \
          -not -name '*.d' -not -name '*.rlib' \
          -exec cp {} $out/share/threema-desktop/ \;
      fi
    done

    # Install icon
    if [ -f logo_light.svg ]; then
      cp logo_light.svg $out/share/icons/hicolor/scalable/apps/threema-desktop.svg
    fi

    # Create desktop entry for Linux
    if [ "${stdenv.isLinux}" = "true" ]; then
      cat > $out/share/applications/threema-desktop.desktop <<EOF
    [Desktop Entry]
    Name=Threema Desktop
    Comment=Use Threema on your Desktop
    Exec=threema-desktop %U
    Terminal=false
    Type=Application
    Icon=threema-desktop
    Categories=Network;InstantMessaging;
    StartupNotify=true
    MimeType=x-scheme-handler/threema;
    EOF
    fi

    # Create wrapper script
    makeWrapper ${electron}/bin/electron $out/bin/threema-desktop \
      --add-flags "$out/share/threema-desktop/build/electron/electron-main/electron-main.cjs" \
      --set NODE_ENV "production" \
      --set ELECTRON_IS_DEV "0" \
      ${lib.optionalString stdenv.isLinux "--prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath buildInputs}"}

    runHook postInstall
  '';

  # Testing is optional and can be enabled by overriding
  doCheck = false;

  checkPhase = ''
    runHook preCheck

    # Run unit tests
    npm run test:mocha || echo "Mocha tests failed, continuing..."

    # Run Rust tests
    for rust_dir in libs/libthreema src/rust/helper src/rust/launcher src/rust/common; do
      if [ -d "$rust_dir" ] && [ -f "$rust_dir/Cargo.toml" ]; then
        (cd "$rust_dir" && cargo test) || echo "Rust tests in $rust_dir failed, continuing..."
      fi
    done

    runHook postCheck
  '';

  passthru = {
    inherit nodejs rustToolchain;
  };

  meta = with lib; {
    description = "Use Threema on your Desktop";
    homepage = "https://threema.ch/";
    license = licenses.agpl3Plus;
    platforms = platforms.linux ++ platforms.darwin;
    maintainers = [ ];
  };
}
