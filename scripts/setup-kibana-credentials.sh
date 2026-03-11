#!/usr/bin/env bash

# Kibana MCP Credential Setup Script
# Updates Kibana password across all environments in .mcp.kibana.json

set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Print formatted messages
print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}!${NC} $1"
}

print_info() {
    echo -e "${BLUE}i${NC} $1"
}

# Check if jq is installed
if ! command -v jq >/dev/null 2>&1; then
    print_error "jq is not installed. Install it with: brew install jq (macOS) or sudo apt install jq (Ubuntu)"
    exit 1
fi

# Get the script directory and project root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
KIBANA_CONFIG="$PROJECT_ROOT/.mcp.kibana.json"
KIBANA_DIST="$PROJECT_ROOT/.mcp.kibana.json.dist"

# Parse command line arguments
KIBANA_PASSWORD=""
KIBANA_USERNAME="developers"
SKIP_BACKUP=false

while [[ $# -gt 0 ]]; do
    case $1 in
        -p|--password)
            KIBANA_PASSWORD="$2"
            shift 2
            ;;
        -u|--username)
            KIBANA_USERNAME="$2"
            shift 2
            ;;
        --skip-backup)
            SKIP_BACKUP=true
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [OPTIONS]"
            echo ""
            echo "Setup or update Kibana MCP credentials in .mcp.kibana.json"
            echo ""
            echo "Options:"
            echo "  -p, --password PASSWORD    Kibana password (will prompt if not provided)"
            echo "  -u, --username USERNAME    Kibana username (default: developers)"
            echo "  --skip-backup             Skip creating backup of existing file"
            echo "  -h, --help                Show this help message"
            echo ""
            echo "Examples:"
            echo "  $0 -p 'mySecretPassword'"
            echo "  $0 --password 'mySecretPassword' --username 'developers'"
            echo "  $0  # Will prompt for password"
            exit 0
            ;;
        *)
            print_error "Unknown option: $1"
            echo "Use -h or --help for usage information"
            exit 1
            ;;
    esac
done

# Prompt for password if not provided
if [ -z "$KIBANA_PASSWORD" ]; then
    echo -e "${BLUE}Enter Kibana password:${NC}"
    read -s KIBANA_PASSWORD
    echo ""
fi

# Validate password is not empty
if [ -z "$KIBANA_PASSWORD" ]; then
    print_error "Password cannot be empty"
    exit 1
fi

# Check if .mcp.kibana.json exists, if not create from dist
if [ ! -f "$KIBANA_CONFIG" ]; then
    if [ ! -f "$KIBANA_DIST" ]; then
        print_error ".mcp.kibana.json.dist not found at: $KIBANA_DIST"
        exit 1
    fi
    print_info "Creating .mcp.kibana.json from .mcp.kibana.json.dist"
    cp "$KIBANA_DIST" "$KIBANA_CONFIG"
    print_success "Created .mcp.kibana.json"
else
    # Create backup unless skipped
    if [ "$SKIP_BACKUP" = false ]; then
        BACKUP_FILE="$KIBANA_CONFIG.backup.$(date +%Y%m%d_%H%M%S)"
        cp "$KIBANA_CONFIG" "$BACKUP_FILE"
        print_success "Created backup: $BACKUP_FILE"
    fi
fi

# Update credentials using jq
print_info "Updating Kibana credentials for all environments..."

# Get all server keys
SERVER_KEYS=$(jq -r '.mcpServers | keys[]' "$KIBANA_CONFIG")

# Count of updated servers
UPDATED_COUNT=0

# Update each server's credentials
for server_key in $SERVER_KEYS; do
    # Update password
    jq --arg password "$KIBANA_PASSWORD" \
       --arg server "$server_key" \
       '.mcpServers[$server].env.KIBANA_PASSWORD = $password' \
       "$KIBANA_CONFIG" > "$KIBANA_CONFIG.tmp"
    mv "$KIBANA_CONFIG.tmp" "$KIBANA_CONFIG"

    # Update username
    jq --arg username "$KIBANA_USERNAME" \
       --arg server "$server_key" \
       '.mcpServers[$server].env.KIBANA_USERNAME = $username' \
       "$KIBANA_CONFIG" > "$KIBANA_CONFIG.tmp"
    mv "$KIBANA_CONFIG.tmp" "$KIBANA_CONFIG"

    ((UPDATED_COUNT++))
done

print_success "Updated credentials for $UPDATED_COUNT Kibana environments"

# Verify the changes
print_info "Verifying configuration..."

# Check that no placeholder passwords remain
PLACEHOLDER_COUNT=$(jq -r '.mcpServers[].env.KIBANA_PASSWORD' "$KIBANA_CONFIG" | grep -c "YOUR_KIBANA_PASSWORD_HERE" || true)

if [ "$PLACEHOLDER_COUNT" -gt 0 ]; then
    print_warning "Found $PLACEHOLDER_COUNT placeholder passwords still remaining"
else
    print_success "No placeholder passwords found"
fi

# Validate JSON structure
if jq empty "$KIBANA_CONFIG" 2>/dev/null; then
    print_success "Configuration file is valid JSON"
else
    print_error "Configuration file has invalid JSON syntax"
    exit 1
fi

echo ""
print_success "Kibana MCP credentials successfully configured!"
print_info "You can now use: claude --mcp-config .mcp.json .mcp.kibana.json"
echo ""
print_warning "Security reminder: .mcp.kibana.json is already in .gitignore - never commit credentials"
