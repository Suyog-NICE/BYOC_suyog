#!/bin/bash

# Install Git Hooks Script
# Installs shared git hooks from hooks/ directory to .git/hooks/ or global hooks

set -e

# Default options
GLOBAL=false

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --global)
            GLOBAL=true
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  --global      Install hooks globally for all git repositories"
            echo "  -h, --help    Show this help message"
            echo ""
            echo "This script installs shared git hooks:"
            echo "- Default: Installs hooks to current repository's .git/hooks/"
            echo "- --global: Installs hooks globally to ~/.git-hooks/ and configures git"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            echo "Use -h or --help for usage information"
            exit 1
            ;;
    esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DX_CLAUDE_DIR="$(dirname "$SCRIPT_DIR")"
HOOKS_SOURCE_DIR="$DX_CLAUDE_DIR/hooks"

if [[ "$GLOBAL" == true ]]; then
    # Global hooks installation
    HOOKS_TARGET_DIR="$HOME/.git-hooks"
    echo "🌍 Installing global git hooks..."
    echo "   Source: $HOOKS_SOURCE_DIR"
    echo "   Target: $HOOKS_TARGET_DIR (global)"

    # Create global hooks directory
    mkdir -p "$HOOKS_TARGET_DIR"

    # Set global hooks path
    git config --global core.hooksPath "$HOOKS_TARGET_DIR"
    echo "   ⚙️  Configured global hooks path: $HOOKS_TARGET_DIR"
else
    # Local hooks installation
    HOOKS_TARGET_DIR="$DX_CLAUDE_DIR/.git/hooks"
    echo "🪝 Installing local git hooks..."
    echo "   Source: $HOOKS_SOURCE_DIR"
    echo "   Target: $HOOKS_TARGET_DIR (local)"

    # Create local .git/hooks directory if it doesn't exist
    mkdir -p "$HOOKS_TARGET_DIR"
fi

# Function to create safety hooks when no hooks/ directory exists
create_safety_hooks() {
    local target_dir="$1"
    local lib_dir="$DX_CLAUDE_DIR/scripts/lib"

    echo "   🛡️  Creating safety hooks (no hooks/ directory found)"

    # Install pre-commit hook
    if [[ -f "$lib_dir/pre-commit-hook.sh" ]]; then
        cp "$lib_dir/pre-commit-hook.sh" "$target_dir/pre-commit"
        chmod +x "$target_dir/pre-commit"
        echo "   ✅ pre-commit (security check)"
    else
        echo "   ⚠️  pre-commit hook template not found at $lib_dir/pre-commit-hook.sh"
    fi

    # Install pre-push hook
    if [[ -f "$lib_dir/pre-push-hook.sh" ]]; then
        cp "$lib_dir/pre-push-hook.sh" "$target_dir/pre-push"
        chmod +x "$target_dir/pre-push"
        echo "   ✅ pre-push (branch protection)"
    else
        echo "   ⚠️  pre-push hook template not found at $lib_dir/pre-push-hook.sh"
    fi
}

# Install hooks from hooks/ directory or create safety hooks
if [[ -d "$HOOKS_SOURCE_DIR" && -n "$(ls -A "$HOOKS_SOURCE_DIR" 2>/dev/null)" ]]; then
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
else
    # No hooks directory or empty - create safety hooks
    create_safety_hooks "$HOOKS_TARGET_DIR"
fi

echo ""
if [[ "$GLOBAL" == true ]]; then
    echo "🎉 Global git hooks installation complete!"
    echo "🌍 These hooks now apply to ALL git repositories in this environment"
    echo ""
    echo "📋 Global Git Safety Hooks Summary:"
    echo "✅ Configured global hooks path: $HOOKS_TARGET_DIR"
    echo "✅ Installed global pre-commit hook to prevent committing sensitive files"
    echo "✅ Installed global pre-push hook to prevent pushes to protected branches"
else
    echo "🎉 Local git hooks installation complete!"
fi
echo ""
echo "Installed hooks:"
ls -la "$HOOKS_TARGET_DIR"
