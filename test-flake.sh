#!/usr/bin/env bash
set -euo pipefail

echo "Testing Threema Desktop Nix Flake"
echo "================================="
echo

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if nix is available
if ! command -v nix &> /dev/null; then
    echo -e "${RED}Error: Nix is not installed${NC}"
    exit 1
fi

# Check nix version
echo "Nix version:"
nix --version
echo

# Check if flakes are enabled
if ! nix flake --help &> /dev/null; then
    echo -e "${YELLOW}Warning: Nix flakes might not be enabled${NC}"
    echo "You may need to add 'experimental-features = nix-command flakes' to your nix.conf"
    echo
fi

# Test flake evaluation
echo "Testing flake evaluation..."
if nix flake check --no-build 2>&1; then
    echo -e "${GREEN}✓ Flake evaluation successful${NC}"
else
    echo -e "${RED}✗ Flake evaluation failed${NC}"
    exit 1
fi
echo

# Show flake info
echo "Flake info:"
nix flake info
echo

# Show available outputs
echo "Available outputs:"
nix flake show
echo

# Test building the development shell
echo "Testing development shell..."
if nix develop --command echo "Dev shell works!" 2>&1; then
    echo -e "${GREEN}✓ Development shell successful${NC}"
else
    echo -e "${YELLOW}⚠ Development shell failed${NC}"
fi
echo

# Test package build (dry-run)
echo "Testing package build (dry-run)..."
if nix build --dry-run .#threema-desktop 2>&1; then
    echo -e "${GREEN}✓ Package can be built${NC}"
else
    echo -e "${RED}✗ Package build configuration has issues${NC}"
    echo "Try running: nix build .#threema-desktop --print-build-logs"
    exit 1
fi
echo

# Print build command
echo -e "${GREEN}Success! The flake appears to be correctly configured.${NC}"
echo
echo "To build the package, run:"
echo "  nix build .#threema-desktop"
echo
echo "To enter the development shell, run:"
echo "  nix develop"
echo
echo "To build with verbose output:"
echo "  nix build .#threema-desktop --print-build-logs"
