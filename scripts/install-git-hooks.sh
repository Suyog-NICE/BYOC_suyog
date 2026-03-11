#!/usr/bin/env bash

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

# Install hooks from hooks/ directory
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
    echo "   ⚠️  No hooks found in $HOOKS_SOURCE_DIR"
    echo "   💡 Create hook files in hooks/ directory to enable git hooks"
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

# Install hooks into all repositories in repos/ directory
REPOS_DIR="$DX_CLAUDE_DIR/repos"
if [[ -d "$REPOS_DIR" ]] && [[ "$GLOBAL" != true ]]; then
    echo ""
    echo "🔍 Checking repositories in repos/ directory..."
    REPOS_UPDATED=0
    REPOS_SKIPPED=0

    for repo_dir in "$REPOS_DIR"/*/; do
        [[ -d "$repo_dir/.git" ]] || continue
        repo_name="$(basename "$repo_dir")"
        repo_hooks_dir="$repo_dir/.git/hooks"
        mkdir -p "$repo_hooks_dir"

        repo_needs_update=false
        for hook_file in "$HOOKS_SOURCE_DIR"/*; do
            [[ -f "$hook_file" ]] || continue
            hook_name="$(basename "$hook_file")"
            target_path="$repo_hooks_dir/$hook_name"

            if [[ -f "$target_path" ]] && cmp -s "$hook_file" "$target_path"; then
                continue
            fi
            repo_needs_update=true
            break
        done

        if [[ "$repo_needs_update" == true ]]; then
            echo "   📎 Installing hooks into repos/$repo_name"
            for hook_file in "$HOOKS_SOURCE_DIR"/*; do
                [[ -f "$hook_file" ]] || continue
                hook_name="$(basename "$hook_file")"
                target_path="$repo_hooks_dir/$hook_name"
                cp "$hook_file" "$target_path"
                chmod +x "$target_path"
            done
            ((REPOS_UPDATED++))
        else
            ((REPOS_SKIPPED++))
        fi
    done

    echo ""
    echo "📋 Repository hooks summary:"
    echo "   Updated: $REPOS_UPDATED repositories"
    echo "   Already up to date: $REPOS_SKIPPED repositories"
fi
