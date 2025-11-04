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