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

    echo "   🛡️  Creating safety hooks (no hooks/ directory found)"

    # Create global pre-commit hook
    cat > "$target_dir/pre-commit" << 'EOF'
#!/bin/bash
# Global pre-commit hook to prevent committing sensitive files
# List of sensitive files that should never be committed
sensitive_files=(
  "mcp-config.json"
  ".mcp.json"
  "*.env"
  "*.pem"
  "*.key"
  "*.p12"
  "*.pfx"
  "**/credentials.json"
  "**/secrets.json"
  "**/config.json"
)

echo "🔍 Checking for sensitive files in commit..."

# Check staged files against sensitive patterns
for pattern in "${sensitive_files[@]}"; do
  if git diff --cached --name-only | grep -E "^${pattern//\*/.*}$" >/dev/null 2>&1; then
    echo ""
    echo "🚫 SECURITY ERROR: Attempting to commit sensitive file matching pattern '$pattern'"
    echo "📋 Staged files matching this pattern:"
    git diff --cached --name-only | grep -E "^${pattern//\*/.*}$" | sed 's/^/   - /'
    echo ""
    echo "💡 These files contain sensitive information (tokens, keys, credentials)"
    echo "🔒 Please remove them from the commit or add to .gitignore"
    echo ""
    echo "To unstage: git reset HEAD <filename>"
    echo "To remove completely: git rm --cached <filename>"
    exit 1
  fi
done

echo "✅ No sensitive files detected in commit"
EOF

    # Create global pre-push hook
    cat > "$target_dir/pre-push" << 'EOF'
#!/bin/bash
# Global pre-push hook to prevent dangerous operations
protected_branches="master main"
current_branch=$(git symbolic-ref HEAD | sed -e 's,.*/\(.*\),\1,')

# Check for protected branch push
for branch in $protected_branches; do
  if [[ "$current_branch" == "$branch" ]]; then
    echo "🚫 ERROR: Direct push to protected branch '$branch' is forbidden!"
    echo "🔀 Please create a feature branch and use a pull request."
    exit 1
  fi
done
EOF

    # Make hooks executable
    chmod +x "$target_dir/pre-commit"
    chmod +x "$target_dir/pre-push"

    echo "   ✅ pre-commit (security check)"
    echo "   ✅ pre-push (branch protection)"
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
