# Threema Desktop Nix Flake

This directory contains Nix flake configuration for building and developing Threema Desktop on NixOS and other Nix-enabled systems.

## Requirements

- Nix 2.4+ with flakes enabled
- NixOS 25.11 or nixpkgs-unstable channel
- Sufficient disk space (~10GB for build artifacts)
- For building: 8GB+ RAM recommended

### Enabling Flakes

If flakes are not enabled, add the following to your `~/.config/nix/nix.conf` or `/etc/nix/nix.conf`:

```
experimental-features = nix-command flakes
```

## Quick Start

### Building the Application

```bash
# Build the default package
nix build .#threema-desktop

# Build with verbose output
nix build .#threema-desktop --print-build-logs

# The built application will be in ./result/bin/threema-desktop
```

### Development Environment

```bash
# Enter development shell with all dependencies
nix develop

# Or run a command directly in the dev shell
nix develop -c npm run dev:consumer-sandbox
```

## Features

This flake provides:

- **Full Rust toolchain** with WASM target support via oxalica/rust-overlay
- **Node.js 22** (as specified in .nvmrc)
- **Python 3** for node-gyp native module compilation
- **Native dependencies** for argon2, SQLCipher, and other native modules
- **WASM build tools** including wasm-pack, wasm-bindgen-cli, and binaryen
- **Electron** packaging and runtime support

## Package Outputs

- `packages.x86_64-linux.default` - The main Threema Desktop application
- `packages.x86_64-linux.threema-desktop` - Same as above
- `devShells.x86_64-linux.default` - Development environment with all tools

## Development Workflow

1. Enter the development shell:
   ```bash
   nix develop
   ```

2. Build the WASM module:
   ```bash
   npm run libthreema:build
   ```

3. Install dependencies (if not already done):
   ```bash
   npm ci
   ```

4. Run in development mode:
   ```bash
   npm run dev:consumer-sandbox
   # or
   npm run dev:work-live
   ```

## Building Components Individually

### Building libthreema WASM

```bash
nix develop -c bash -c "cd libs/libthreema && cargo build --target wasm32-unknown-unknown --release"
```

### Building Rust Helper Components

```bash
nix develop -c bash -c "cd src/rust/helper && cargo build --release"
```

## Troubleshooting

### Flake Evaluation Issues

If you encounter flake evaluation errors:

1. Ensure flakes are enabled (see above)
2. Update flake inputs: `nix flake update`
3. Check flake: `nix flake check --no-build`

### Build Failures

#### Native Module Compilation Issues

If native modules fail to compile:

```bash
# Clear npm cache
rm -rf ~/.npm

# In development shell, rebuild
nix develop -c npm rebuild
```

#### WASM Build Issues

If WASM compilation fails:

```bash
# Ensure rust targets are installed
nix develop -c rustup target add wasm32-unknown-unknown

# Try manual build
nix develop -c bash -c "cd libs/libthreema && ./tools/build-wasm.sh --target=web --no-container"
```

#### Out of Memory

If builds fail due to memory issues:

```bash
# Increase Node.js memory limit
export NODE_OPTIONS="--max-old-space-size=8192"

# Or build with reduced parallelism
nix build .#threema-desktop --cores 2
```

### Platform-Specific Issues

#### Linux

Ensure you have the following for GUI support:
- X11 or Wayland session
- GTK3 libraries (handled by flake)
- WebKitGTK (handled by flake)

#### macOS

The flake includes Darwin-specific frameworks, but you may need:
- Xcode Command Line Tools
- Proper code signing certificates for distribution

## Testing the Flake

A test script is provided to validate the flake configuration:

```bash
./test-flake.sh
```

## Customization

### Using Different Node.js Version

Edit `flake.nix` and change:
```nix
nodejs = pkgs.nodejs_22;  # Change to desired version
```

### Using Different Rust Version

Edit the Rust toolchain configuration in `flake.nix`:
```nix
rustToolchain = pkgs.rust-bin.stable."1.89.0".default.override {
  # Modify version here
};
```

### Adding Dependencies

1. For Nix packages, add to `buildInputs` or `nativeBuildInputs` in `threema-desktop.nix`
2. For npm packages, use `npm install` and commit the `package-lock.json`
3. For Rust dependencies, edit the appropriate `Cargo.toml`

## Known Limitations

1. **Electron binary download**: The flake prevents Electron from downloading binaries during build, using the Nix-provided version instead
2. **Offline builds**: NPM packages must be in the lock file for offline builds to work
3. **Code signing**: Production builds may require additional code signing steps not covered by this flake

## Contributing

When updating the flake:

1. Test with `nix flake check`
2. Verify builds: `nix build .#threema-desktop`
3. Test dev shell: `nix develop -c echo "works"`
4. Update this README if adding new features

## Support

For issues specific to the Nix flake:
- Check existing issues in the repository
- Ensure you're using a compatible nixpkgs version
- Try clearing Nix store cache: `nix-collect-garbage -d`

For general Threema Desktop issues, refer to the main project documentation.
