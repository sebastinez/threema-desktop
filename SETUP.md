# Threema Desktop - Nix Setup Guide

This guide explains how to build and develop Threema Desktop using the Nix flake configuration.

## Prerequisites

### System Requirements

- **OS**: NixOS 25.11+ or any Linux/macOS with Nix installed
- **RAM**: 8GB minimum (16GB recommended for development)
- **Disk**: 10GB free space for build artifacts
- **Nix**: Version 2.4+ with flakes enabled

#### macOS Additional Requirements

- **Xcode Command Line Tools**: Install with `xcode-select --install`
- **Architecture**: Intel (x64) or Apple Silicon (arm64) with Rosetta 2
- **macOS Version**: 10.15 (Catalina) or later recommended

### Enable Nix Flakes

Add to `~/.config/nix/nix.conf` or `/etc/nix/nix.conf`:

```
experimental-features = nix-command flakes
```

## Quick Start

### 1. Clone the Repository

```bash
git clone <repository-url> threema-desktop
cd threema-desktop
```

### 2. Add Flake Files to Git

The flake must be tracked by Git:

```bash
git add flake.nix flake.lock
```

### 3. Build the Application

```bash
# Build Threema Desktop
nix build

# Or with verbose output
nix build -L

# The executable will be at: ./result/bin/threema-desktop
```

### 4. Run the Application

```bash
./result/bin/threema-desktop
```

## Development Setup

### Enter Development Shell

```bash
# Enter shell with all development dependencies
nix develop

# Or run a command directly
nix develop -c npm run dev:consumer-sandbox
```

### Development Workflow

1. **Enter the development shell:**

   ```bash
   nix develop
   ```

2. **Install npm dependencies (first time only):**

   ```bash
   npm ci
   ```

3. **Build libthreema WASM module:**

   ```bash
   npm run libthreema:build
   ```

4. **Rebuild native modules for Electron:**

   ```bash
   npm run rebuild
   ```

5. **Run in development mode:**

   ```bash
   # Consumer sandbox
   npm run dev:consumer-sandbox

   # Consumer live
   npm run dev:consumer-live

   # Work sandbox
   npm run dev:work-sandbox

   # Work live
   npm run dev:work-live
   ```

## What's Included

The Nix flake provides:

- **Node.js 22**: As specified in `.nvmrc`
- **Rust 1.89**: With WASM target support
- **Python 3**: Required for node-gyp
- **WASM Tools**: wasm-pack, wasm-bindgen-cli, binaryen
- **Electron**: Latest version with all dependencies
- **Native Libraries**: OpenSSL, SQLite, libsecret, etc.
- **Build Tools**: cmake, pkg-config, and more
- **macOS Support**: Uses the default SDK which automatically provides all necessary frameworks

## Building Individual Components

### Build Only WASM Module

```bash
nix develop -c bash -c "
  cd libs/libthreema
  cargo build --target wasm32-unknown-unknown --release
"
```

### Build Rust Helper Components

```bash
nix develop -c bash -c "
  cd src/rust/helper
  cargo build --release
"
```

## Troubleshooting

### Common Issues and Solutions

#### 1. Flake Not Found

```
error: getting status of '/path/to/flake.nix': No such file or directory
```

**Solution**: Ensure you're in the correct directory and flake.nix exists.

#### 2. Git Tracking Error

```
error: Path 'flake.nix' in the repository is not tracked by Git
```

**Solution**: Add the flake to Git:

```bash
git add flake.nix
```

#### 3. Out of Memory During Build

**Solution**: Increase Node.js memory limit:

```bash
export NODE_OPTIONS="--max-old-space-size=8192"
nix build
```

#### 4. Native Module Compilation Fails

**Solution**: In the dev shell, rebuild modules:

```bash
nix develop -c npm rebuild
```

#### 5. WASM Build Fails

**Solution**: Manually build WASM:

```bash
nix develop -c bash -c "cd libs/libthreema && ./tools/build-wasm.sh --target=web --no-container"
```

#### 6. macOS: Darwin Framework Errors

```
error: darwin.apple_sdk_11_0 has been removed as it was a legacy compatibility stub
```

**Solution**: This error occurs when using the legacy Darwin SDK pattern. The fix is to remove all
references to `darwin.apple_sdk.frameworks` from the flake, as the default SDK in nixpkgs now
handles all framework dependencies automatically. The flake has been updated to follow this pattern.

#### 7. macOS: Native Module Architecture Mismatch

```
Error: The module was compiled against a different Node.js version
```

**Solution**: Rebuild native modules for Electron:

```bash
nix develop -c npm rebuild --target=$(nix develop -c electron --version) --arch=x64
```

#### 8. macOS: Python Not Found for node-gyp

**Solution**: The flake automatically sets up Python 3. If issues persist:

```bash
nix develop -c bash -c "export npm_config_python=$(which python3) && npm rebuild"
```

#### 9. node-gyp Electron Headers Error

```
gyp http 404 https://artifacts.electronjs.org/headers/dist/v22.21.1/node-v22.21.1-headers.tar.gz
gyp ERR! stack Error: 404 response downloading https://electronjs.org/headers/v22.21.1/node-v22.21.1-headers.tar.gz
```

**Cause**: node-gyp is trying to download Node.js headers from the Electron server, which doesn't exist. This happens when the Electron version is not properly specified.

**Solution**: The flake now sets the correct Electron version environment variables:

```bash
# These are automatically set in the flake:
export npm_config_disturl="https://electronjs.org/headers"
export npm_config_runtime="electron"
export npm_config_target="38.7.1"  # Electron version from nixpkgs
export npm_config_build_from_source="true"

# If you still have issues, rebuild with:
nix develop -c npm rebuild
```

**Note**: The flake also includes `git` as a dependency, which is required for npm packages that are specified as git URLs (like `argon2` and `better-sqlcipher`).

### Platform-Specific Notes

#### Linux

- Requires X11 or Wayland session for GUI
- GTK3 and WebKitGTK are automatically provided by the flake

#### macOS

- Requires Xcode Command Line Tools
- May need code signing for distribution builds
- Uses the default Darwin SDK (no explicit framework references needed)
- Python 3 required for node-gyp compilation
- Electron native modules must be rebuilt for the correct architecture

#### NixOS

- All dependencies are handled automatically
- Works out of the box with the flake

## Testing the Build

Run the test script to validate your setup:

```bash
./test-flake.sh
```

This will check:

- Nix and flake availability
- Flake evaluation
- Development shell
- Build configuration

## Production Builds

For production builds with different flavors:

```bash
# Consumer Live
nix develop -c npm run dist:consumer-live

# Work Live
nix develop -c npm run dist:work-live

# Work On-Premise
nix develop -c npm run dist:work-onprem
```

## Updating Dependencies

### Update Nix Dependencies

```bash
nix flake update
```

### Update Node Dependencies

```bash
nix develop -c npm update
```

### Update Rust Dependencies

```bash
nix develop -c cargo update
```

## Clean Build

To perform a clean build:

```bash
# Remove previous build artifacts
rm -rf result build node_modules

# Clean Nix store (optional, removes all unused packages)
nix-collect-garbage -d

# Rebuild
nix build --rebuild
```

## Additional Resources

- [Nix Flakes Documentation](https://nixos.wiki/wiki/Flakes)
- [Electron Documentation](https://www.electronjs.org/docs)
- [Rust WASM Guide](https://rustwasm.github.io/book/)

## Support

For Nix-specific issues:

1. Check the flake configuration in `flake.nix`
2. Ensure all dependencies are properly specified
3. Try clearing the Nix store cache

For Threema Desktop issues, refer to the main project documentation.
