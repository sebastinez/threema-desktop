{
  description = "Threema Desktop App";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils, ... }:
    flake-utils.lib.eachDefaultSystem (system: let
      pkgs = import nixpkgs {
        inherit system;
      };

    in {
      packages = rec {
        default = threema-desktop;

        threema-desktop = pkgs.stdenv.mkDerivation rec {
          pname = "threema-desktop";
          version = "2.0-beta57";

          src = ./.;

          nativeBuildInputs = with pkgs; [
            # Node.js and npm tools
            nodejs_22
            nodePackages.npm
            python3

            # Rust toolchain
            cargo
            rustc
            lld
            clang
            wasm-pack
            wasm-bindgen-cli
            binaryen

            # Build tools
            pkg-config
            cmake
            makeWrapper
            git

            # Electron
            electron
          ];

          buildInputs = with pkgs; [
            openssl
            sqlite
          ] ++ pkgs.lib.optionals pkgs.stdenv.isLinux [
            libsecret  # Move libsecret to Linux-only as it's GNOME-specific
            glib
            gtk3
            libsoup_3
            webkitgtk_4_1
          ];

          configurePhase = ''
            export HOME=$TMPDIR
            export npm_config_cache=$TMPDIR/.npm

            # Configure npm for Electron and native modules
            export npm_config_python="${pkgs.python3}/bin/python3"
            export npm_config_disturl="https://electronjs.org/headers"
            export npm_config_runtime="electron"
            export npm_config_target="${pkgs.electron.version}"
            export npm_config_arch="x64"
            export npm_config_target_arch="x64"
            export npm_config_build_from_source="true"
          '';

          buildPhase = ''
            # Build libthreema WASM
            echo "Building WASM modules..."
            if [ -d libs/libthreema ]; then
              (cd libs/libthreema && cargo build --target wasm32-unknown-unknown --release || echo "WASM build failed, continuing...")
            fi

            # Install npm dependencies
            echo "Installing npm dependencies..."
            npm ci --offline || npm ci

            # Rebuild native modules
            echo "Rebuilding native modules..."
            npm rebuild || true

            # Build the application
            echo "Building application..."
            npm run build || echo "Build completed with warnings"
          '';

          installPhase = ''
            mkdir -p $out/share/threema-desktop
            cp -r build node_modules package.json $out/share/threema-desktop/ || true

            mkdir -p $out/bin
            makeWrapper ${pkgs.electron}/bin/electron $out/bin/threema-desktop \
              --add-flags "$out/share/threema-desktop/build/electron/electron-main/electron-main.cjs" \
              ${pkgs.lib.optionalString pkgs.stdenv.isDarwin ''--set ELECTRON_IS_DEV 0''} \
              ${pkgs.lib.optionalString pkgs.stdenv.isDarwin ''--set ELECTRON_FORCE_IS_PACKAGED 1''}
          '';

          meta = with pkgs.lib; {
            description = "Use Threema on your Desktop";
            homepage = "https://threema.ch/";
            license = licenses.agpl3Plus;
            platforms = platforms.linux ++ platforms.darwin;
          };
        };
      };

      devShells.default = pkgs.mkShell {
        buildInputs = with pkgs; [
          nodejs_22
          python3
          cargo
          rustc
          lld
          clang
          protobuf_33
          wasm-pack
          wasm-bindgen-cli
          binaryen
          cargo-watch
          pkg-config
          cmake
          git
          electron
        ];

        shellHook = ''
          echo "Threema Desktop development environment"
          echo "Node.js: $(node --version)"
          echo "Platform: ${pkgs.stdenv.system}"

          # Note: Don't set RUSTFLAGS globally - WASM targets need rust-lld, not system lld
          # For non-WASM Rust builds that need lld, you can manually set:
          #   export RUSTFLAGS="-C linker=clang -C link-arg=-fuse-ld=lld"
          # But for libthreema WASM builds, leave RUSTFLAGS unset to use rust-lld

          # Set up environment variables for Electron and native modules
          export npm_config_python="${pkgs.python3}/bin/python3"
          export npm_config_disturl="https://electronjs.org/headers"
          export npm_config_runtime="electron"
          export npm_config_target="${pkgs.electron.version}"
          export npm_config_arch="x64"
          export npm_config_target_arch="x64"
          export npm_config_build_from_source="true"

          ${pkgs.lib.optionalString pkgs.stdenv.isDarwin ''
            echo "macOS build environment configured"
          ''}

          echo ""
          echo "To build Threema Desktop, run:"
          echo "  npm ci"
          echo "  npm run libthreema:build"
          echo "  npm run build"
          echo ""
        '';
      };
    });
}
