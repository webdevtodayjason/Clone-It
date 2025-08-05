#!/bin/bash

# Installation script for Clone-It

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
SCRIPT_PATH="$SCRIPT_DIR/clone-it.sh"
BIN_DIR="$HOME/bin"
SYMLINK_PATH="$BIN_DIR/clone-it"

echo "Installing Clone-It..."

# Create bin directory if it doesn't exist
if [ ! -d "$BIN_DIR" ]; then
    mkdir -p "$BIN_DIR"
    echo "✓ Created $BIN_DIR directory"
fi

# Create symlink
if [ -L "$SYMLINK_PATH" ]; then
    rm "$SYMLINK_PATH"
    echo "✓ Removed existing symlink"
fi

ln -s "$SCRIPT_PATH" "$SYMLINK_PATH"
echo "✓ Created symlink: $SYMLINK_PATH -> $SCRIPT_PATH"

# Check if $HOME/bin is in PATH
if [[ ":$PATH:" != *":$HOME/bin:"* ]]; then
    echo ""
    echo "⚠️  Note: $HOME/bin is not in your PATH"
    echo "Add this line to your ~/.zshrc (or ~/.bashrc):"
    echo "export PATH=\"\$HOME/bin:\$PATH\""
    echo ""
    echo "Then restart your terminal or run: source ~/.zshrc"
else
    echo "✓ $HOME/bin is already in your PATH"
fi

echo ""
echo "🎉 Installation complete!"
echo "You can now run the script with: clone-it"
echo "Or run directly with: ./clone-it.sh"
