#!/bin/bash

# Install Git Hooks Script
# Installs shared git hooks from hooks/ directory to .git/hooks/

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DX_CLAUDE_DIR="$(dirname "$SCRIPT_DIR")"
HOOKS_SOURCE_DIR="$DX_CLAUDE_DIR/hooks"
HOOKS_TARGET_DIR="$DX_CLAUDE_DIR/.git/hooks"

echo "🪝 Installing git hooks..."
echo "   Source: $HOOKS_SOURCE_DIR"
echo "   Target: $HOOKS_TARGET_DIR"

# Create .git/hooks directory if it doesn't exist
mkdir -p "$HOOKS_TARGET_DIR"

# Install each hook from hooks/ directory
for hook_file in "$HOOKS_SOURCE_DIR"/*; do
    if [[ -f "$hook_file" ]]; then
        hook_name="$(basename "$hook_file")"
        target_path="$HOOKS_TARGET_DIR/$hook_name"

        echo "   📎 Installing $hook_name"
        cp "$hook_file" "$target_path"
        chmod +x "$target_path"

        echo "      ✅ $hook_name installed and executable"
    fi
done

echo ""
echo "🎉 Git hooks installation complete!"
echo ""
echo "Installed hooks:"
ls -la "$HOOKS_TARGET_DIR"
