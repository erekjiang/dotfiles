#!/bin/bash
# Dotfiles install script
set -e

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Ghostty
if command -v ghostty &>/dev/null || [ -d "/Applications/Ghostty.app" ]; then
  mkdir -p ~/.config/ghostty
  ln -sf "$DOTFILES_DIR/ghostty/config" ~/.config/ghostty/config
  echo "✓ Ghostty config linked"
else
  echo "⚠ Ghostty not installed, skipping. Install via: brew install --cask ghostty"
fi
