#!/usr/bin/env bash

# dx-claude Environment Setup Verification Script
# Performs mechanical checks of tool installations, configuration files, and repository setup

# Note: We don't use 'set -e' because we want to continue checking all components even if some fail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
PASSED=0
FAILED=0
WARNINGS=0

# Print formatted messages
print_header() {
    echo -e "\n${BLUE}=== $1 ===${NC}"
}

print_success() {
    echo -e "  ${GREEN}✓${NC} $1"
    ((PASSED++))
}

print_failure() {
    echo -e "  ${RED}✗${NC} $1"
    ((FAILED++))
}

print_warning() {
    echo -e "  ${YELLOW}!${NC} $1"
    ((WARNINGS++))
}

print_info() {
    echo -e "  ${BLUE}i${NC} $1"
}

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check if file exists
file_exists() {
    [ -f "$1" ]
}

# Check if directory exists
dir_exists() {
    [ -d "$1" ]
}

echo -e "${BLUE}dx-claude Environment Setup Verification${NC}"
echo "========================================"

# Ensure tools installed by nvm / pip / uv are discoverable even if the
# user hasn't opened a new terminal since running install-prerequisites.sh
if [ -d "$HOME/.local/bin" ]; then
    export PATH="$HOME/.local/bin:$PATH"
fi
for nvm_dir in "${NVM_DIR:-}" "$HOME/.nvm" "$HOME/.config/nvm"; do
    if [ -n "$nvm_dir" ] && [ -s "$nvm_dir/nvm.sh" ]; then
        export NVM_DIR="$nvm_dir"
        . "$nvm_dir/nvm.sh"
        break
    fi
done

# 1. Tool Installation Checks
print_header "Required Tools"

if command_exists claude; then
    CLAUDE_VERSION=$(claude --version 2>&1 | head -n1 || echo "unknown")
    print_success "claude-code CLI installed ($CLAUDE_VERSION)"
else
    if [ -x "$HOME/.local/bin/claude" ]; then
        print_warning "claude-code CLI installed at ~/.local/bin/claude but not in PATH - add ~/.local/bin to your PATH"
    else
        print_failure "claude-code CLI not found - install with: curl -fsSL https://claude.ai/install.sh | bash"
    fi
fi

if command_exists aws-vault; then
    AWS_VAULT_VERSION=$(aws-vault --version 2>&1 || echo "unknown")
    print_success "aws-vault installed ($AWS_VAULT_VERSION)"
else
    print_failure "aws-vault not found - install from: https://github.com/ByteNess/aws-vault"
fi

if command_exists jq; then
    JQ_VERSION=$(jq --version 2>&1 || echo "unknown")
    print_success "jq installed ($JQ_VERSION)"
else
    print_failure "jq not found - install with: sudo apt install jq (Ubuntu) or brew install jq (macOS)"
fi

if command_exists tmux; then
    TMUX_VERSION=$(tmux -V 2>&1 || echo "unknown")
    print_success "tmux installed ($TMUX_VERSION)"
else
    print_failure "tmux not found - install with: sudo apt install tmux (Ubuntu) or brew install tmux (macOS)"
fi

if command_exists uv; then
    UV_VERSION=$(uv --version 2>&1 || echo "unknown")
    print_success "astral-uv installed ($UV_VERSION)"
else
    print_failure "astral-uv not found - install with: sudo snap install astral-uv --classic (Ubuntu) or from https://docs.astral.sh/uv/"
fi

if command_exists mcp-proxy; then
    print_success "mcp-proxy installed"
else
    print_failure "mcp-proxy not found - install with: uv tool install mcp-proxy"
fi

if command_exists gh; then
    if GH_VERSION_OUTPUT=$(gh --version 2>&1); then
        GH_VERSION=$(printf '%s\n' "$GH_VERSION_OUTPUT" | head -n1)
    else
        GH_VERSION="unknown"
    fi
    print_success "gh CLI installed ($GH_VERSION)"
else
    print_failure "gh CLI not found - install with: sudo apt install gh (Ubuntu), brew install gh (macOS), or download from https://cli.github.com/"
fi

if command_exists node; then
    NODE_VERSION=$(node --version 2>&1 || echo "unknown")
    NODE_MAJOR=$(echo "$NODE_VERSION" | sed 's/v\([0-9]*\).*/\1/')
    if [ "$NODE_MAJOR" -ge 24 ] 2>/dev/null; then
        print_success "node installed ($NODE_VERSION)"
    else
        print_warning "node installed ($NODE_VERSION) but v24+ is recommended - update with: nvm install 24"
    fi
else
    print_failure "node not found - install via nvm: curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.4/install.sh | bash && nvm install 24"
fi

if command_exists docker; then
    DOCKER_VERSION=$(docker --version 2>&1 || echo "unknown")
    print_success "docker installed ($DOCKER_VERSION)"
else
    print_failure "docker not found - install from: https://docs.docker.com/engine/install/"
fi

if command_exists aws; then
    AWS_CLI_VERSION=$(aws --version 2>&1 | head -n1 || echo "unknown")
    print_success "aws-cli installed ($AWS_CLI_VERSION)"
else
    print_failure "aws-cli not found - install from: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html"
fi

if command_exists curl; then
    print_success "curl installed (helpful for GitHub token verification)"
else
    print_info "curl not found (optional, but helpful for verifying GitHub token)"
fi

# 2. Configuration Files
print_header "Configuration Files"

if file_exists ".mcp.json"; then
    print_success ".mcp.json exists"

    # Extract and validate GitHub token using jq and curl
    if command_exists jq; then
        TOKEN_VALUE=$(jq -r '.mcpServers.github.env.GITHUB_PERSONAL_ACCESS_TOKEN // empty' .mcp.json 2>/dev/null)
        if [ -n "$TOKEN_VALUE" ] && [ "$TOKEN_VALUE" != "null" ] && [ "$TOKEN_VALUE" != "empty" ]; then
            # Check for obvious placeholders
            if [[ "$TOKEN_VALUE" == *"*****"* ]] || [[ "$TOKEN_VALUE" == "YOUR_GITHUB_TOKEN_HERE" ]]; then
                print_warning ".mcp.json contains placeholder token - update with real GitHub token"
            elif [ ${#TOKEN_VALUE} -le 20 ]; then
                print_warning ".mcp.json GitHub token appears to be placeholder (too short) - update with real token"
            else
                # Test token with GitHub API
                if command_exists curl; then
                    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -H "Authorization: token $TOKEN_VALUE" https://api.github.com/user 2>/dev/null)
                    if [ "$HTTP_CODE" = "200" ]; then
                        print_success ".mcp.json contains valid GitHub token (verified with GitHub API)"
                    elif [ "$HTTP_CODE" = "401" ]; then
                        print_failure ".mcp.json GitHub token is invalid or expired (HTTP 401 from GitHub API)"
                    else
                        print_warning ".mcp.json GitHub token could not be verified (HTTP $HTTP_CODE from GitHub API)"
                    fi
                else
                    print_success ".mcp.json contains GitHub token (curl not available for verification)"
                fi
            fi
        else
            print_warning ".mcp.json missing or empty GITHUB_PERSONAL_ACCESS_TOKEN"
        fi
    else
        print_warning ".mcp.json GitHub token validation skipped (jq not available)"
    fi

    # Validate Atlassian tokens
    if command_exists jq; then
        CONFLUENCE_TOKEN=$(jq -r '.mcpServers.atlassian.env.CONFLUENCE_API_TOKEN // empty' .mcp.json 2>/dev/null)
        JIRA_TOKEN=$(jq -r '.mcpServers.atlassian.env.JIRA_API_TOKEN // empty' .mcp.json 2>/dev/null)
        CONFLUENCE_USER=$(jq -r '.mcpServers.atlassian.env.CONFLUENCE_USERNAME // empty' .mcp.json 2>/dev/null)
        JIRA_USER=$(jq -r '.mcpServers.atlassian.env.JIRA_USERNAME // empty' .mcp.json 2>/dev/null)

        # Check Confluence token
        if [ -n "$CONFLUENCE_TOKEN" ] && [ "$CONFLUENCE_TOKEN" != "null" ] && [ "$CONFLUENCE_TOKEN" != "empty" ]; then
            if [[ "$CONFLUENCE_TOKEN" == "*****"* ]] || [[ "$CONFLUENCE_TOKEN" == "******" ]] || [[ "$CONFLUENCE_TOKEN" == "<"*">" ]]; then
                print_warning ".mcp.json contains placeholder CONFLUENCE_API_TOKEN - update with real Atlassian API token"
            elif [ ${#CONFLUENCE_TOKEN} -le 10 ]; then
                print_warning ".mcp.json CONFLUENCE_API_TOKEN appears to be placeholder (too short) - update with real token"
            else
                print_success ".mcp.json contains CONFLUENCE_API_TOKEN"
            fi
        else
            print_warning ".mcp.json missing or empty CONFLUENCE_API_TOKEN"
        fi

        # Check JIRA token
        if [ -n "$JIRA_TOKEN" ] && [ "$JIRA_TOKEN" != "null" ] && [ "$JIRA_TOKEN" != "empty" ]; then
            if [[ "$JIRA_TOKEN" == "*****"* ]] || [[ "$JIRA_TOKEN" == "******" ]] || [[ "$JIRA_TOKEN" == "<"*">" ]]; then
                print_warning ".mcp.json contains placeholder JIRA_API_TOKEN - update with real Atlassian API token"
            elif [ ${#JIRA_TOKEN} -le 10 ]; then
                print_warning ".mcp.json JIRA_API_TOKEN appears to be placeholder (too short) - update with real token"
            else
                print_success ".mcp.json contains JIRA_API_TOKEN (validation requires network access)"
            fi
        else
            print_warning ".mcp.json missing or empty JIRA_API_TOKEN"
        fi

        # Check usernames
        if [ -n "$CONFLUENCE_USER" ] && [ "$CONFLUENCE_USER" != "null" ] && [ "$CONFLUENCE_USER" != "empty" ]; then
            if [[ "$CONFLUENCE_USER" == "<username>"* ]] || [[ "$CONFLUENCE_USER" == "your.email"* ]]; then
                print_warning ".mcp.json contains placeholder CONFLUENCE_USERNAME - update with your @niceincontact.com email"
            else
                print_success ".mcp.json CONFLUENCE_USERNAME configured: $CONFLUENCE_USER"
            fi
        else
            print_warning ".mcp.json missing or empty CONFLUENCE_USERNAME"
        fi

        if [ -n "$JIRA_USER" ] && [ "$JIRA_USER" != "null" ] && [ "$JIRA_USER" != "empty" ]; then
            if [[ "$JIRA_USER" == "<username>"* ]] || [[ "$JIRA_USER" == "your.email"* ]]; then
                print_warning ".mcp.json contains placeholder JIRA_USERNAME - update with your @niceincontact.com email"
            else
                print_success ".mcp.json JIRA_USERNAME configured: $JIRA_USER"
            fi
        else
            print_warning ".mcp.json missing or empty JIRA_USERNAME"
        fi
    fi

    # Check Jenkins credentials (optional)
    if command_exists jq; then
        # Extract Jenkins username from args array
        JENKINS_USER=$(jq -r '.mcpServers.jenkins.args as $args | ($args | to_entries[] | select(.value == "--jenkins-username") | .key) as $idx | $args[$idx + 1]' .mcp.json 2>/dev/null)
        # Extract Jenkins password from args array
        JENKINS_PASS=$(jq -r '.mcpServers.jenkins.args as $args | ($args | to_entries[] | select(.value == "--jenkins-password") | .key) as $idx | $args[$idx + 1]' .mcp.json 2>/dev/null)

        # Validate username
        if [ -n "$JENKINS_USER" ] && [ "$JENKINS_USER" != "null" ] && [ "$JENKINS_USER" != "empty" ]; then
            if [[ "$JENKINS_USER" == "YOUR_JENKINS_USERNAME"* ]] || [[ "$JENKINS_USER" == "your.username"* ]]; then
                print_warning ".mcp.json contains placeholder JENKINS_USERNAME - update with your Jenkins username"
            else
                print_success ".mcp.json JENKINS_USERNAME configured: $JENKINS_USER"
            fi
        else
            print_info ".mcp.json missing Jenkins username - Jenkins MCP disabled (optional feature)"
        fi

        # Validate API token
        if [ -n "$JENKINS_PASS" ] && [ "$JENKINS_PASS" != "null" ] && [ "$JENKINS_PASS" != "empty" ]; then
            if [[ "$JENKINS_PASS" == "YOUR_JENKINS_API_TOKEN"* ]] || [[ "$JENKINS_PASS" == "your-jenkins-api-token"* ]]; then
                print_warning ".mcp.json contains placeholder JENKINS_PASSWORD - update with your Jenkins API token"
            elif [ ${#JENKINS_PASS} -gt 20 ]; then
                print_success ".mcp.json contains Jenkins API token (optional feature enabled)"
            else
                print_warning ".mcp.json Jenkins API token appears too short - verify token"
            fi
        else
            print_info ".mcp.json missing Jenkins API token - Jenkins MCP disabled (optional feature)"
        fi

        # Verify read-only mode is enabled
        JENKINS_READONLY=$(jq -r '.mcpServers.jenkins.args | contains(["--read-only"])' .mcp.json 2>/dev/null)
        if [ "$JENKINS_READONLY" = "true" ]; then
            print_success ".mcp.json Jenkins configured in read-only mode"
        elif [ "$JENKINS_READONLY" = "false" ]; then
            print_failure ".mcp.json Jenkins --read-only flag is MANDATORY and MUST NOT be removed - this is a hard requirement"
        fi
    fi
else
    print_failure ".mcp.json not found - copy from: cp .mcp.json.dist .mcp.json"
fi

if file_exists ".claude/settings.local.json"; then
    print_success ".claude/settings.local.json exists"
else
    print_failure ".claude/settings.local.json not found - copy from: cp .claude/settings.local.json.dist .claude/settings.local.json"
fi

# Check for dist files
if file_exists ".mcp.json.dist"; then
    print_success ".mcp.json.dist template available"
else
    print_warning ".mcp.json.dist template missing"
fi

if file_exists ".claude/settings.local.json.dist"; then
    print_success ".claude/settings.local.json.dist template available"
else
    print_warning ".claude/settings.local.json.dist template missing"
fi

if file_exists ".tmux.conf"; then
    print_success ".tmux.conf exists"
else
    print_failure ".tmux.conf not found - copy from: cp .tmux.conf.dist .tmux.conf"
fi

# Check for optional Kibana MCP configuration
if file_exists ".mcp.kibana.json.dist"; then
    print_success ".mcp.kibana.json.dist template available"

    if file_exists ".mcp.kibana.json"; then
        print_success ".mcp.kibana.json exists (Kibana MCP enabled)"

        # Validate Kibana password is not placeholder
        if command_exists jq; then
            KIBANA_PASSWORD=$(jq -r '.mcpServers["ic-na1-dev-kibana"].env.KIBANA_PASSWORD // empty' .mcp.kibana.json 2>/dev/null)
            if [ -n "$KIBANA_PASSWORD" ] && [ "$KIBANA_PASSWORD" != "null" ] && [ "$KIBANA_PASSWORD" != "empty" ]; then
                if [[ "$KIBANA_PASSWORD" == "YOUR_KIBANA_PASSWORD_HERE"* ]]; then
                    print_warning ".mcp.kibana.json contains placeholder password - update with real Kibana password from developers-manifest/files/accounts.kdbx"
                elif [ ${#KIBANA_PASSWORD} -gt 5 ]; then
                    print_success ".mcp.kibana.json contains Kibana password (Kibana MCP ready)"
                else
                    print_warning ".mcp.kibana.json Kibana password appears too short - verify password from developers-manifest/files/accounts.kdbx"
                fi
            else
                print_warning ".mcp.kibana.json missing or empty KIBANA_PASSWORD"
            fi
        fi
    else
        print_info ".mcp.kibana.json not found - Kibana MCP disabled (optional, copy from .mcp.kibana.json.dist if needed)"
    fi
else
    print_warning ".mcp.kibana.json.dist template missing"
fi

if file_exists ".env"; then
    print_success ".env exists"

    # Check for Teams webhook URLs (all three channels)
    # 1. DX Claude channel (default)
    if grep -q "^DX_CLAUDE_TEAMS_WEBHOOK_URL=" .env 2>/dev/null; then
        WEBHOOK_URL=$(grep "^DX_CLAUDE_TEAMS_WEBHOOK_URL=" .env | cut -d'=' -f2- | tr -d '"' | tr -d "'" | xargs)

        if [ -n "$WEBHOOK_URL" ]; then
            # Check if it starts with the expected URL
            if [[ "$WEBHOOK_URL" == "https://niceonline.webhook.office.com"* ]]; then
                print_success ".env contains valid DX_CLAUDE_TEAMS_WEBHOOK_URL (dx-claude channel)"
            else
                print_warning ".env DX_CLAUDE_TEAMS_WEBHOOK_URL doesn't start with expected domain (https://niceonline.webhook.office.com)"
            fi
        else
            print_warning ".env has empty DX_CLAUDE_TEAMS_WEBHOOK_URL - find webhook URL in developers-manifest/files/accounts.kdbx"
        fi
    else
        print_warning ".env missing DX_CLAUDE_TEAMS_WEBHOOK_URL - find webhook URL in developers-manifest/files/accounts.kdbx"
    fi

    # 2. DevOps channel
    if grep -q "^DX_CLAUDE_TEAMS_DEVOPS_WEBHOOK_URL=" .env 2>/dev/null; then
        DEVOPS_WEBHOOK_URL=$(grep "^DX_CLAUDE_TEAMS_DEVOPS_WEBHOOK_URL=" .env | cut -d'=' -f2- | tr -d '"' | tr -d "'" | xargs)

        if [ -n "$DEVOPS_WEBHOOK_URL" ]; then
            if [[ "$DEVOPS_WEBHOOK_URL" == "https://niceonline.webhook.office.com"* ]]; then
                print_success ".env contains valid DX_CLAUDE_TEAMS_DEVOPS_WEBHOOK_URL (devops channel)"
            else
                print_warning ".env DX_CLAUDE_TEAMS_DEVOPS_WEBHOOK_URL doesn't start with expected domain"
            fi
        else
            print_warning ".env has empty DX_CLAUDE_TEAMS_DEVOPS_WEBHOOK_URL"
        fi
    else
        print_warning ".env missing DX_CLAUDE_TEAMS_DEVOPS_WEBHOOK_URL - add webhook URL for devops channel"
    fi

    # 3. Development channel
    if grep -q "^DX_CLAUDE_TEAMS_DEVELOPMENT_WEBHOOK_URL=" .env 2>/dev/null; then
        DEV_WEBHOOK_URL=$(grep "^DX_CLAUDE_TEAMS_DEVELOPMENT_WEBHOOK_URL=" .env | cut -d'=' -f2- | tr -d '"' | tr -d "'" | xargs)

        if [ -n "$DEV_WEBHOOK_URL" ]; then
            if [[ "$DEV_WEBHOOK_URL" == "https://niceonline.webhook.office.com"* ]]; then
                print_success ".env contains valid DX_CLAUDE_TEAMS_DEVELOPMENT_WEBHOOK_URL (development channel)"
            else
                print_warning ".env DX_CLAUDE_TEAMS_DEVELOPMENT_WEBHOOK_URL doesn't start with expected domain"
            fi
        else
            print_warning ".env has empty DX_CLAUDE_TEAMS_DEVELOPMENT_WEBHOOK_URL"
        fi
    else
        print_warning ".env missing DX_CLAUDE_TEAMS_DEVELOPMENT_WEBHOOK_URL - add webhook URL for development channel"
    fi

    # 4. Scrum channel
    if grep -q "^DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL=" .env 2>/dev/null; then
        SCRUM_WEBHOOK_URL=$(grep "^DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL=" .env | cut -d'=' -f2- | tr -d '"' | tr -d "'" | xargs)

        if [ -n "$SCRUM_WEBHOOK_URL" ]; then
            if [[ "$SCRUM_WEBHOOK_URL" == "https://niceonline.webhook.office.com"* ]]; then
                print_success ".env contains valid DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL (scrum channel)"
            else
                print_warning ".env DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL doesn't start with expected domain"
            fi
        else
            print_warning ".env has empty DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL"
        fi
    else
        print_warning ".env missing DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL - add webhook URL for scrum channel"
    fi
else
    print_failure ".env not found - copy from: cp .env.dist .env"
fi


# 3. System Configuration
print_header "System Configuration"

# Check all required MCP server hosts entries
HOSTS_ENTRIES=(
    "do-de-mcp-server.digeng.dev.internal"
    "to-de-mcp-server.digeng.test.internal"
    "pfor-de-mcp-server.digeng.perf.internal"
    "so-de-mcp-server.digeng.staging.internal"
    "acae-de-mcp-server.digeng.prod.internal"
    "aa-de-mcp-server.digeng.prod.internal"
    "am-de-mcp-server.digeng.prod.internal"
    "af-de-mcp-server.digeng.prod.internal"
    "acos-de-mcp-server.digeng.prod.internal"
    "aj-de-mcp-server.digeng.prod.internal"
    "acsl-de-mcp-server.digeng.prod.internal"
    "ao-de-mcp-server.digeng.prod.internal"
    "acva-de-mcp-server.digeng.prod.internal"
    "al-de-mcp-server.digeng.prod.internal"
    "acct-de-mcp-server.digeng.prod.internal"
)

# Determine which hosts file to check
HOSTS_FILE="/etc/hosts"
IS_WSL=false
if file_exists "/mnt/c/Windows/System32/drivers/etc/hosts"; then
    IS_WSL=true
    HOSTS_FILE="/mnt/c/Windows/System32/drivers/etc/hosts"
fi

HOSTS_MISSING=()
for host in "${HOSTS_ENTRIES[@]}"; do
    if ! grep -qF "$host" "$HOSTS_FILE" 2>/dev/null; then
        HOSTS_MISSING+=("$host")
    fi
done

if [ ${#HOSTS_MISSING[@]} -eq 0 ]; then
    print_success "/etc/hosts contains all ${#HOSTS_ENTRIES[@]} MCP server entries"
elif [ "$IS_WSL" = true ]; then
    print_failure "(WSL) ${#HOSTS_MISSING[@]} hosts entries missing from Windows hosts file"
    print_info "Re-run ./scripts/setup/install-prerequisites.sh to auto-configure"
else
    print_failure "${#HOSTS_MISSING[@]} hosts entries missing - re-run ./scripts/setup/install-prerequisites.sh to add them"
fi

# 4. Directory Structure
print_header "Directory Structure"

if dir_exists "repos"; then
    print_success "repos/ directory exists"

    REPO_COUNT=$(find repos -maxdepth 1 -mindepth 1 -type d | wc -l)
    if [ "$REPO_COUNT" -gt 0 ]; then
        print_success "repos/ contains $REPO_COUNT repositories"
    else
        print_warning "repos/ directory is empty - clone repositories as needed"
    fi
else
    print_failure "repos/ directory not found"
fi

if dir_exists "tasks"; then
    print_success "tasks/ directory exists"
else
    print_failure "tasks/ directory not found"
fi

if dir_exists "skills"; then
    print_success "skills/ directory exists"

    SKILL_COUNT=$(find skills -maxdepth 1 -type d ! -name skills | wc -l)
    print_info "Found $SKILL_COUNT skills available"
else
    print_failure "skills/ directory not found"
fi

if dir_exists ".claude"; then
    print_success ".claude/ directory exists"
else
    print_failure ".claude/ directory not found"
fi

# 5. Repository Checks (Optional)
print_header "Repository Setup (Optional)"

check_repo() {
    local repo_name="$1"
    if dir_exists "repos/$repo_name"; then
        if dir_exists "repos/$repo_name/.git"; then
            print_success "$repo_name cloned and initialized"
        else
            print_warning "$repo_name directory exists but not a git repository"
        fi
    else
        print_info "$repo_name not cloned (optional)"
    fi
}

# Essential repositories
check_repo "platform-backend"
check_repo "platform-domain-types"
check_repo "infra-terraform"

# Additional repositories
check_repo "infra-ansible"
check_repo "infra-ci"
check_repo "docker"
check_repo "channel-integrations"
check_repo "services-monorepo"

# 6. Git Configuration
print_header "Git Configuration"

if command_exists git; then
    print_success "git installed"

    GIT_USER=$(git config --global user.name 2>/dev/null || echo "")
    GIT_EMAIL=$(git config --global user.email 2>/dev/null || echo "")

    if [ -n "$GIT_USER" ]; then
        print_success "git user.name configured: $GIT_USER"
    else
        print_warning "git user.name not configured - set with: git config --global user.name 'Your Name'"
    fi

    if [ -n "$GIT_EMAIL" ]; then
        print_success "git user.email configured: $GIT_EMAIL"
    else
        print_warning "git user.email not configured - set with: git config --global user.email 'your.email@example.com'"
    fi
else
    print_failure "git not installed"
fi

# SSH key check
if [ -f "$HOME/.ssh/id_rsa" ] || [ -f "$HOME/.ssh/id_ed25519" ] || [ -f "$HOME/.ssh/id_ecdsa" ]; then
    print_success "SSH key found in ~/.ssh/"
else
    print_warning "No SSH key found - generate with: ssh-keygen -t ed25519 -C 'your.email@example.com'"
fi

# Git hooks check
print_header "Git Hooks"

# Check dx-claude repo hooks
if file_exists ".git/hooks/pre-push"; then
    if [ -x ".git/hooks/pre-push" ]; then
        if grep -q "Direct push to protected branch" ".git/hooks/pre-push" 2>/dev/null; then
            print_success "dx-claude: branch protection hook installed"
        else
            print_info "dx-claude: custom pre-push hook installed (not dx-claude branch protection hook)"
        fi
    else
        print_warning "dx-claude: pre-push hook exists but not executable - run: chmod +x .git/hooks/pre-push"
    fi
else
    print_failure "Git hooks not installed - run: ./scripts/install-git-hooks.sh"
fi

# Check hooks in all cloned repositories
if dir_exists "repos"; then
    HOOKS_SOURCE_DIR="hooks"
    for repo_dir in repos/*/; do
        [ -d "$repo_dir/.git" ] || continue
        repo_name="$(basename "$repo_dir")"
        repo_hooks_dir="$repo_dir/.git/hooks"

        missing_hooks=()
        for hook_file in "$HOOKS_SOURCE_DIR"/*; do
            [ -f "$hook_file" ] || continue
            hook_name="$(basename "$hook_file")"
            target_path="$repo_hooks_dir/$hook_name"

            if [ ! -f "$target_path" ]; then
                missing_hooks+=("$hook_name")
            elif ! cmp -s "$hook_file" "$target_path"; then
                missing_hooks+=("$hook_name (outdated)")
            fi
        done

        if [ ${#missing_hooks[@]} -eq 0 ]; then
            print_success "repos/$repo_name: hooks up to date"
        else
            print_warning "repos/$repo_name: missing/outdated hooks: ${missing_hooks[*]} - run: ./scripts/install-git-hooks.sh"
        fi
    done
fi

# 7. AWS Configuration
print_header "AWS Configuration"

# Check for [default] section in ~/.aws/credentials
AWS_CREDS_FILE="$HOME/.aws/credentials"
if [ -f "$AWS_CREDS_FILE" ]; then
    if grep -q "^\[default\]" "$AWS_CREDS_FILE" 2>/dev/null; then
        print_failure "~/.aws/credentials contains [default] section - Claude Code will use these credentials instead of awsCredentialExport"
        print_info "  Remove or rename the [default] section to ensure Claude Code uses awsCredentialExport from .claude/settings.json"
        print_info "  This prevents AWS Bedrock permission errors. See README.md 'AWS Configuration Troubleshooting' for details"
    else
        print_success "~/.aws/credentials has no [default] section (correct - Claude Code will use awsCredentialExport)"
    fi
else
    print_info "~/.aws/credentials not found (Claude Code will use awsCredentialExport command)"
fi

if command_exists aws-vault && aws-vault list >/dev/null 2>&1; then
    if aws-vault list | grep -q "nice-identity"; then
        print_success "aws-vault profile 'nice-identity' configured"
    else
        print_info "aws-vault profile 'nice-identity' not found (optional)"
    fi

    if aws-vault list | grep -q "be-eu1"; then
        print_success "aws-vault profile 'be-eu1' configured"
    else
        print_info "aws-vault profile 'be-eu1' not found (optional)"
    fi
fi

# 8. ACL Sandbox (Optional but Recommended)
print_header "ACL Sandbox (Optional)"

SANDBOX_VERIFY_SCRIPT="scripts/verify-acl-sandbox.sh"

if [ -x "$SANDBOX_VERIFY_SCRIPT" ]; then
    if "$SANDBOX_VERIFY_SCRIPT" --silent; then
        print_success "ACL sandbox is active - safe to use --dangerously-skip-permissions"

        # Check if claude-code user exists
        if id claude-code &>/dev/null; then
            print_info "  claude-code user exists and has ACL-based access to configured directories"
            print_info "  Your files remain owned by you while claude-code has restricted access"
        fi
    else
        print_warning "ACL sandbox not configured - consider setting up for enhanced security"
        print_info "  The ACL sandbox allows safe use of --dangerously-skip-permissions by restricting"
        print_info "  filesystem access at the OS level, even if Claude Code bypasses its own permissions"
        print_info "  Setup: cd skills/setup-acl-sandbox && sudo ./setup-sandbox.sh"
        print_info "  Documentation: skills/setup-acl-sandbox/SKILL.md"
    fi
else
    print_info "ACL sandbox verification script not found (optional feature)"
fi

# 9. Claude Native Sandbox (Optional)
print_header "Claude Native Sandbox (Optional)"

NATIVE_SANDBOX_SCRIPT="skills/setup-sandbox/check-sandbox-prerequisites.sh"

if [ -x "$NATIVE_SANDBOX_SCRIPT" ]; then
    if "$NATIVE_SANDBOX_SCRIPT" --silent; then
        print_success "Native sandbox prerequisites met"

        # Additional info about sandbox setting
        if command_exists jq && file_exists ".claude/settings.local.json"; then
            SANDBOX_ENABLED=$(jq -r '.sandbox.enabled // empty' .claude/settings.local.json 2>/dev/null)
            if [ "$SANDBOX_ENABLED" = "true" ]; then
                print_info "  Sandbox is enabled in settings.local.json"
            elif [ "$SANDBOX_ENABLED" = "false" ]; then
                print_warning "Sandbox is disabled in settings.local.json - enable with /sandbox for security"
            fi
        fi
    else
        print_warning "Native sandbox prerequisites not met"
        if [ "$(uname -s)" = "Linux" ]; then
            print_info "  Install prerequisites: sudo apt-get install bubblewrap socat"
            print_info "  If on Ubuntu 23.10+: sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0"
        fi
        print_info "  Full check: bash skills/setup-sandbox/check-sandbox-prerequisites.sh"
        print_info "  Documentation: skills/setup-sandbox/SKILL.md"
    fi
else
    print_info "Native sandbox check script not found (optional feature)"
fi

# Summary
print_header "Verification Summary"

TOTAL=$((PASSED + FAILED + WARNINGS))

echo -e "Results:"
echo -e "  ${GREEN}✓ Passed: $PASSED${NC}"
echo -e "  ${RED}✗ Failed: $FAILED${NC}"
echo -e "  ${YELLOW}! Warnings: $WARNINGS${NC}"
echo -e "  Total checks: $TOTAL"

if [ $FAILED -eq 0 ]; then
    if [ $WARNINGS -eq 0 ]; then
        echo -e "\n${GREEN}🎉 Environment setup verification completed successfully!${NC}"
        echo -e "Your dx-claude environment is ready for development work."
        exit 0
    else
        echo -e "\n${YELLOW}⚠️  Environment setup mostly complete with warnings.${NC}"
        echo -e "Address warnings above for optimal functionality."
        exit 0
    fi
else
    echo -e "\n${RED}❌ Environment setup verification failed.${NC}"
    echo -e "Please address the failed checks above before proceeding."
    exit 1
fi