#!/bin/bash
#
# OpenClaw Feishu Agent Config Tool Installation Script
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${HOME}/.local/bin"

echo "========================================"
echo "  OpenClaw Feishu Agent Config Tool"
echo "  Installation"
echo "========================================"
echo ""

# Create install directory
mkdir -p "$INSTALL_DIR"

# Copy scripts
cp "$SCRIPT_DIR/oc-feishu-config.sh" "$INSTALL_DIR/oc-feishu-config"
cp "$SCRIPT_DIR/oc-feishu-batch.sh" "$INSTALL_DIR/oc-feishu-batch"

# Set permissions
chmod +x "$INSTALL_DIR/oc-feishu-config"
chmod +x "$INSTALL_DIR/oc-feishu-batch"

echo "Scripts installed to: $INSTALL_DIR"
echo ""

# Check PATH
if [[ ":$PATH:" != *":$INSTALL_DIR:"* ]]; then
    echo "Note: $INSTALL_DIR is not in PATH"
    echo ""
    echo "Add this line to ~/.bashrc or ~/.zshrc:"
    echo "  export PATH=\"\$HOME/.local/bin:\$PATH\""
    echo ""
    echo "Then run: source ~/.bashrc (or source ~/.zshrc)"
else
    echo "Installation complete! Available commands:"
    echo ""
    echo "  oc-feishu-config          # Interactive configuration"
    echo "  oc-feishu-config <agent> <app-id> <secret>  # Command line"
    echo "  oc-feishu-batch <config.json>                 # Batch config"
    echo ""
fi

echo "========================================"
