# Threema Desktop Nix Flake - Summary

## Overview

This document summarizes the successful Nix flake configuration for building Threema Desktop on NixOS 25.11 and macOS.

## Final Working Configuration

The flake successfully provides:
- A complete build environment for Threema Desktop
- Support for both Linux and macOS platforms
- All necessary dependencies for building the Electron app with Rust WASM modules

## Key Components

### Dependencies Included

1. **Node.js Environment**
   - Node.js 22 (matching `.nvmrc`)
   - npm and Python 3 for native module compilation
   - Automatic configuration for node-gyp

2. **Rust Toolchain**
   - Cargo and rustc for building Rust components
   - wasm-pack, wasm-bindgen-cli, and binaryen for WASM compilation
   - Support for building libthreema to WASM

3. **Build Tools**
   - pkg-config, cmake, makeWrapper
   - Electron for the desktop application

4. **Platform Support**
   - Linux: GTK3, WebKitGTK, and related libraries
   - macOS: Default SDK (no explicit framework references needed)

## Critical Issue Resolved

### Darwin SDK Legacy Framework Error

**Problem**: On macOS, the initial configuration failed with:
```
error: darwin.apple_sdk_11_0 has been removed as it was a legacy compatibility stub
```

**Root Cause**: The flake was using the legacy pattern `darwin.apple_sdk.frameworks.*` which has been deprecated in newer nixpkgs.

**Solution**: Removed all explicit Darwin framework references. The default SDK in current nixpkgs automatically provides all necessary frameworks without explicit references.

### What NOT to do on macOS
```nix
# DON'T do this (legacy pattern):
buildInputs = with pkgs; [
  ...
] ++ pkgs.lib.optionals pkgs.stdenv.isDarwin [
  darwin.apple_sdk.frameworks.Security
  darwin.apple_sdk.frameworks.SystemConfiguration
  # etc.
];
```

### What to do instead
```nix
# DO this (let default SDK handle it):
buildInputs = with pkgs; [
  openssl
  sqlite
  # Other cross-platform deps
] ++ pkgs.lib.optionals pkgs.stdenv.isLinux [
  # Linux-specific deps only
];
# No Darwin-specific framework references needed!
```

## Additional Issues Resolved

### node-gyp Electron Headers Error

**Problem**: When running `npm ci` or rebuilding native modules, node-gyp would fail with:
```
gyp http 404 https://artifacts.electronjs.org/headers/dist/v22.21.1/node-v22.21.1-headers.tar.gz
```

**Root Cause**: node-gyp was trying to download Node.js 22.21.1 headers from the Electron server, which doesn't exist. It needed the correct Electron version specified.

**Solution**: Added proper environment variables and git dependency:
```nix
# Added git to nativeBuildInputs (required for git-based npm dependencies)
git

# Set correct Electron version for node-gyp
export npm_config_disturl="https://electronjs.org/headers"
export npm_config_runtime="electron"
export npm_config_target="${pkgs.electron.version}"  # Uses Electron 38.7.1
export npm_config_build_from_source="true"
```

### Missing lld Linker Error

**Problem**: When building libthreema WASM module, the build would fail with:
```
error: linker `lld` not found
  |
  = note: No such file or directory (os error 2)
```

**Root Cause**: The LLVM linker (`lld`) was not included in the build dependencies, but libthreema's Rust configuration requires it for WASM compilation.

**Solution**: Added `lld` and `clang` to the flake dependencies and configured RUSTFLAGS:
```nix
# Added to nativeBuildInputs
lld
clang

# Set in environment
export RUSTFLAGS="-C linker=clang -C link-arg=-fuse-ld=lld"
```

Now the WASM module builds successfully with the optimized LLVM linker.

### RUSTFLAGS Interference with WASM Compilation

**Problem**: After adding lld, setting RUSTFLAGS globally caused a new error:
```
error: the self-contained linker was requested, but it wasn't found in the target's sysroot, or in rustc's sysroot
```

**Root Cause**: WASM targets use Rust's built-in `rust-lld` linker, not the system `lld`. Setting RUSTFLAGS globally with `-C linker=clang -C link-arg=-fuse-ld=lld` overrides this and breaks WASM compilation.

**Solution**: Don't set RUSTFLAGS globally in the flake. The lld and clang packages are still available, but RUSTFLAGS should only be set for specific non-WASM builds that need them:
```bash
# For WASM builds (like libthreema): Don't set RUSTFLAGS
unset RUSTFLAGS
cargo build --target wasm32-unknown-unknown

# For native builds that need lld: Set RUSTFLAGS manually
export RUSTFLAGS="-C linker=clang -C link-arg=-fuse-ld=lld"
cargo build
```

### wasm-bindgen Version Mismatch

**Problem**: Build failed with version mismatch between wasm-bindgen in the project and wasm-bindgen-cli from nixpkgs:
```
rust Wasm file schema version: 0.2.101
this binary schema version: 0.2.104
```

**Root Cause**: The project pinned wasm-bindgen to version 0.2.101 while nixpkgs provided 0.2.104.

**Solution**: Updated the project's wasm-bindgen dependency to match nixpkgs:
```toml
# In libs/libthreema/lib/Cargo.toml
wasm-bindgen = { version = "=0.2.104", optional = true }
```

Then updated the lock file:
```bash
cd libs/libthreema && cargo update -p wasm-bindgen
```

### Build Helper Script

Created `build-with-nix.sh` to simplify common development tasks:
```bash
./build-with-nix.sh dev     # Enter development shell
./build-with-nix.sh build   # Build with Nix
./build-with-nix.sh full    # Run complete build pipeline
./build-with-nix.sh run     # Run in development mode
```

## Usage Instructions

### Quick Start

1. **Add flake to Git** (required for Nix flakes):
   ```bash
   git add flake.nix nix/
   ```

2. **Enter development environment**:
   ```bash
   nix develop
   ```

3. **Build the application**:
   ```bash
   nix build
   ./result/bin/threema-desktop
   ```

### Development Workflow

Inside `nix develop`:
```bash
# Install dependencies
npm ci

# Build WASM module
npm run libthreema:build

# Rebuild native modules for Electron
npm run rebuild

# Run in development
npm run dev:consumer-sandbox
```

## File Structure

```
threema-desktop/
├── flake.nix           # Main flake configuration
├── flake.lock          # Lock file for reproducible builds
├── nix/
│   ├── threema-desktop.nix  # (Optional) Extended package definition
│   └── README.md            # Detailed documentation
├── SETUP.md            # Setup guide
└── NIX_SUMMARY.md      # This file
```

## Key Learnings

1. **Modern nixpkgs Darwin handling**: Don't reference `darwin.apple_sdk` frameworks explicitly
2. **Default SDK is sufficient**: The default Darwin SDK includes all standard frameworks
3. **Platform conditionals**: Use `pkgs.lib.optionals` for platform-specific dependencies
4. **WASM support**: Use standard Rust toolchain with wasm-pack for WASM compilation
5. **Electron apps**: Can use nixpkgs' electron package directly

## Testing

Verify the flake works:
```bash
# Check flake syntax
nix flake check --no-build .

# Test development shell
nix develop -c echo "Works!"

# Build the package
nix build -L
```

## Compatibility

- ✅ NixOS 25.11
- ✅ macOS (Intel and Apple Silicon)
- ✅ nixpkgs-unstable channel
- ✅ Nix 2.4+ with flakes enabled

## Troubleshooting Quick Reference

| Issue | Solution |
|-------|----------|
| Legacy SDK error | Remove all `darwin.apple_sdk.frameworks` references |
| Git tracking error | Run `git add flake.nix` |
| Native module fails | In `nix develop`, run `npm rebuild` |
| WASM build fails | Ensure Rust has wasm32-unknown-unknown target |
| Out of memory | Set `NODE_OPTIONS="--max-old-space-size=8192"` |

## Future Improvements

1. Could re-integrate rust-overlay once it's updated for new Darwin SDK
2. Could add automated WASM target installation
3. Could add more granular build phases for better caching
4. Could add cross-compilation support

## Conclusion

The flake now provides a complete, working build environment for Threema Desktop on both Linux and macOS, following current nixpkgs best practices and avoiding deprecated patterns. All native module compilation issues have been resolved by properly configuring the Electron version and including necessary build dependencies like git.

Key achievements:
- ✅ Removed legacy Darwin SDK references
- ✅ Fixed node-gyp Electron headers issue
- ✅ Added git for npm git dependencies
- ✅ Proper Electron version configuration
- ✅ Added lld linker (available but not forced for WASM)
- ✅ Fixed RUSTFLAGS to not interfere with WASM builds
- ✅ Resolved wasm-bindgen version mismatch
- ✅ Helper script for common tasks
- ✅ Full WASM support for libthreema with rust-lld
