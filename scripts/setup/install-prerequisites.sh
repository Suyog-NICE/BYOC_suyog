#!/usr/bin/env bash

# dx-claude Prerequisites Installer
# Installs all required tools for the dx-claude development environment.
# Targets: Ubuntu (Linux) and macOS only.

set -euo pipefail

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Counters
INSTALLED=0
SKIPPED=0
FAILED=0

# Auth method: true = Anthropic Enterprise, false = AWS Bedrock
USE_ANTHROPIC_ENTERPRISE=false

# PATH fix actions to display at the end
PENDING_ACTIONS=()

# Detect shell rc file for PATH instructions
detect_shell_rc() {
    local user_shell
    user_shell="$(basename "${SHELL:-/bin/bash}")"
    case "$user_shell" in
        zsh)  echo "$HOME/.zshrc" ;;
        *)    echo "$HOME/.bashrc" ;;
    esac
}
SHELL_RC="$(detect_shell_rc)"

print_header() {
    echo -e "\n${BLUE}=== $1 ===${NC}"
}

print_success() {
    echo -e "  ${GREEN}✓${NC} $1"
}

print_skip() {
    echo -e "  ${BLUE}→${NC} $1 (already installed)"
    SKIPPED=$((SKIPPED + 1))
}

print_installed() {
    echo -e "  ${GREEN}✓${NC} $1 installed successfully"
    INSTALLED=$((INSTALLED + 1))
}

print_failure() {
    echo -e "  ${RED}✗${NC} $1"
    FAILED=$((FAILED + 1))
}

print_warning() {
    echo -e "  ${YELLOW}!${NC} $1"
}

print_info() {
    echo -e "  ${BLUE}i${NC} $1"
}

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Portable in-place sed (BSD sed on macOS requires -i '')
sed_inplace() {
    if [ "$OS" = "macos" ]; then
        sed -i '' "$@"
    else
        sed -i "$@"
    fi
}

# Detect OS
detect_os() {
    case "$(uname -s)" in
        Linux*)  OS="linux" ;;
        Darwin*) OS="macos" ;;
        *)       echo -e "${RED}Unsupported OS: $(uname -s). This script targets Ubuntu and macOS only.${NC}"; exit 1 ;;
    esac

    if [ "$OS" = "linux" ]; then
        if ! command_exists apt-get; then
            echo -e "${RED}This script requires apt-get (Ubuntu/Debian). Your Linux distribution is not supported.${NC}"
            exit 1
        fi
    fi

    ARCH="$(uname -m)"
    case "$ARCH" in
        x86_64)  ARCH_NORMALIZED="amd64" ;;
        aarch64|arm64) ARCH_NORMALIZED="arm64" ;;
        *)       echo -e "${RED}Unsupported architecture: $ARCH${NC}"; exit 1 ;;
    esac
}

# Detect if running Wayland on Linux
is_wayland() {
    [ "$OS" = "linux" ] && [ -n "${WAYLAND_DISPLAY:-}" ]
}

# Detect if running under WSL
is_wsl() {
    [ -f "/mnt/c/Windows/System32/drivers/etc/hosts" ]
}

# ---- Individual installers ----

install_claude_code() {
    print_header "Claude Code CLI"

    # Check PATH and common install location
    if command_exists claude; then
        print_skip "claude ($(claude --version 2>&1 | head -n1))"
        return
    fi

    local claude_bin="$HOME/.local/bin/claude"
    local claude_path_fix="echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> $SHELL_RC && source $SHELL_RC"
    if [ -x "$claude_bin" ]; then
        print_skip "claude ($("$claude_bin" --version 2>&1 | head -n1)) — note: ~/.local/bin is not in PATH"
        PENDING_ACTIONS+=("$claude_path_fix")
        return
    fi

    echo "  Installing Claude Code CLI..."
    curl -fsSL https://claude.ai/install.sh | bash

    if command_exists claude || [ -x "$claude_bin" ]; then
        print_installed "claude"
        if ! command_exists claude; then
            PENDING_ACTIONS+=("$claude_path_fix")
        fi
    else
        print_failure "Failed to install Claude Code CLI"
    fi
}

install_aws_cli() {
    print_header "AWS CLI"
    if command_exists aws; then
        print_skip "aws-cli ($(aws --version 2>&1 | head -n1))"
        return
    fi

    echo "  Installing AWS CLI..."
    if [ "$OS" = "macos" ]; then
        if command_exists brew; then
            brew install awscli
        else
            print_failure "Homebrew not found. Install Homebrew first: https://brew.sh"
            return
        fi
    else
        local tmpdir
        tmpdir=$(mktemp -d)
        curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m).zip" -o "$tmpdir/awscliv2.zip"
        unzip -q "$tmpdir/awscliv2.zip" -d "$tmpdir"
        sudo "$tmpdir/aws/install"
        rm -rf "$tmpdir"
    fi

    if command_exists aws; then
        print_installed "aws-cli ($(aws --version 2>&1 | head -n1))"
    else
        print_failure "Failed to install AWS CLI"
    fi
}

install_aws_vault() {
    print_header "aws-vault (from ByteNess maintained fork)"
    if command_exists aws-vault; then
        print_skip "aws-vault ($(aws-vault --version 2>&1))"
        return
    fi

    echo "  Installing aws-vault..."
    if [ "$OS" = "macos" ]; then
        if command_exists brew; then
            brew install aws-vault
            if command_exists aws-vault; then
                print_installed "aws-vault"
            else
                print_failure "Failed to install aws-vault via Homebrew"
            fi
            return
        else
            print_warning "Homebrew not found, falling back to binary download"
        fi
    fi

    # Binary download approach (Linux, or macOS without Homebrew)
    local latest_version
    latest_version=$(curl -fsSL "https://api.github.com/repos/ByteNess/aws-vault/releases/latest" | grep '"tag_name"' | sed -E 's/.*"([^"]+)".*/\1/')

    if [ -z "$latest_version" ]; then
        print_failure "Could not determine latest aws-vault version"
        return
    fi

    local binary_name="aws-vault-${OS}-${ARCH_NORMALIZED}"
    local download_url="https://github.com/ByteNess/aws-vault/releases/download/${latest_version}/${binary_name}"

    echo "  Downloading ${binary_name} ${latest_version}..."
    local tmpfile
    tmpfile=$(mktemp)
    if curl -fsSL "$download_url" -o "$tmpfile"; then
        chmod +x "$tmpfile"
        sudo mv "$tmpfile" /usr/local/bin/aws-vault
        if command_exists aws-vault; then
            print_installed "aws-vault ($(aws-vault --version 2>&1))"
        else
            print_failure "Failed to install aws-vault"
        fi
    else
        rm -f "$tmpfile"
        print_failure "Failed to download aws-vault from $download_url"
    fi
}

install_pass() {
    print_header "pass (password store)"

    if command_exists pass; then
        print_skip "pass ($(pass version 2>&1 | head -n1))"
    else
        echo "  Installing pass and gnupg..."
        if [ "$OS" = "macos" ]; then
            brew install pass gnupg
        else
            sudo apt-get install -y -qq pass gnupg >/dev/null
        fi

        if command_exists pass; then
            print_installed "pass"
        else
            print_failure "Failed to install pass"
            return
        fi
    fi

    # Check if pass is already initialized
    if [ -d "$HOME/.password-store" ] && [ -f "$HOME/.password-store/.gpg-id" ]; then
        print_skip "pass store (already initialized)"
        return
    fi

    # Non-interactive — skip setup
    if [ ! -t 0 ]; then
        print_warning "pass not initialized (non-interactive, skipping)"
        return
    fi

    # Check if a GPG key exists
    local gpg_key_id
    gpg_key_id="$(gpg --list-keys --keyid-format long 2>/dev/null | grep -A1 '^pub' | grep -oE '[A-F0-9]{16,}' | head -1 || true)"

    if [ -z "$gpg_key_id" ]; then
        echo ""
        echo -e "  ${YELLOW}pass needs a GPG key to encrypt passwords.${NC}"
        echo -e "  We recommend ${GREEN}not setting a passphrase${NC} — otherwise you'll be prompted for it frequently."
        echo ""
        read -rp "  Generate a GPG key now? [Y/n] " generate_key
        if [ "${generate_key,,}" = "n" ]; then
            print_warning "pass not initialized — generate a GPG key later and run: pass init <gpg-key-id>"
            return
        fi

        # Get name and email for the key (reuse git config if available)
        local key_name key_email
        key_name="$(git config --global user.name 2>/dev/null || true)"
        key_email="$(git config --global user.email 2>/dev/null || true)"

        if [ -z "$key_name" ]; then
            read -rp "  Enter your name for the GPG key: " key_name
        fi
        if [ -z "$key_email" ]; then
            read -rp "  Enter your email for the GPG key: " key_email
        fi

        if [ -z "$key_name" ] || [ -z "$key_email" ]; then
            print_warning "Name and email required for GPG key generation"
            return
        fi

        echo "  Generating GPG key (no passphrase)..."
        gpg --batch --gen-key <<GPGEOF
%no-protection
Key-Type: RSA
Key-Length: 4096
Name-Real: $key_name
Name-Email: $key_email
Expire-Date: 0
%commit
GPGEOF

        gpg_key_id="$(gpg --list-keys --keyid-format long 2>/dev/null | grep -A1 '^pub' | grep -oE '[A-F0-9]{16,}' | head -1 || true)"
        if [ -z "$gpg_key_id" ]; then
            print_failure "GPG key generation failed"
            return
        fi
        print_success "GPG key generated ($gpg_key_id)"
    else
        print_skip "GPG key ($gpg_key_id)"
    fi

    # Initialize pass with the GPG key
    pass init "$gpg_key_id" >/dev/null
    print_success "pass store initialized with GPG key $gpg_key_id"
}

configure_aws_vault_backend() {
    print_header "aws-vault backend configuration"

    if ! grep -q 'AWS_VAULT_BACKEND' "$SHELL_RC" 2>/dev/null; then
        echo 'export AWS_VAULT_BACKEND=pass' >> "$SHELL_RC"
        export AWS_VAULT_BACKEND=pass
        print_success "Added AWS_VAULT_BACKEND=pass to $SHELL_RC"
    else
        print_skip "AWS_VAULT_BACKEND (already in $SHELL_RC)"
    fi
}

configure_aws_vault_prompt() {
    print_header "aws-vault prompt configuration (WSL)"

    if ! is_wsl; then
        return
    fi

    if ! grep -q 'AWS_VAULT_PROMPT' "$SHELL_RC" 2>/dev/null; then
        echo 'export AWS_VAULT_PROMPT=zenity' >> "$SHELL_RC"
        export AWS_VAULT_PROMPT=zenity
        print_success "Added AWS_VAULT_PROMPT=zenity to $SHELL_RC"
    else
        print_skip "AWS_VAULT_PROMPT (already in $SHELL_RC)"
    fi
}

ask_auth_method() {
    print_header "Claude Code authentication method"

    # Non-interactive: default to Bedrock (backward compatibility for scripted installs)
    if [ ! -t 0 ]; then
        print_info "Non-interactive mode — defaulting to AWS Bedrock"
        USE_ANTHROPIC_ENTERPRISE=false
        return
    fi

    echo ""
    echo -e "  ${YELLOW}Have you received the 'Welcome to Anthropic Claude Enterprise Access' email?${NC}"
    echo -e "  ${BLUE}y)${NC} Yes — use Anthropic Enterprise (skip AWS CLI, aws-vault, pass setup)"
    echo -e "  ${BLUE}n)${NC} No  — use AWS Bedrock (install aws-vault, pass, etc.)"
    echo ""
    read -rp "  Your choice [y/N]: " enterprise_choice

    if [[ "${enterprise_choice,,}" == "y" ]]; then
        USE_ANTHROPIC_ENTERPRISE=true
        print_success "Anthropic Enterprise selected — skipping AWS Bedrock tooling"
    else
        USE_ANTHROPIC_ENTERPRISE=false
        print_info "AWS Bedrock selected — will install aws-vault and related tools"
    fi
}

configure_serena() {
    print_header "Serena configuration"

    local serena_config="$HOME/.serena/serena_config.yml"

    if [ ! -f "$serena_config" ]; then
        print_skip "Serena config not found ($serena_config) — skipping"
        return
    fi

    if grep -q 'web_dashboard_open_on_launch: false' "$serena_config" 2>/dev/null; then
        print_skip "Serena web_dashboard_open_on_launch (already false)"
    else
        sed_inplace 's/web_dashboard_open_on_launch: true/web_dashboard_open_on_launch: false/' "$serena_config"
        print_success "Set web_dashboard_open_on_launch=false in $serena_config"
    fi
}

install_docker() {
    print_header "Docker"
    if command_exists docker; then
        print_skip "docker ($(docker --version 2>&1))"
    else
        echo "  Installing Docker..."
        if [ "$OS" = "macos" ]; then
            if command_exists brew; then
                brew install --cask docker
                if command_exists docker; then
                    print_installed "docker"
                else
                    print_warning "Docker Desktop installed but CLI not yet available. Open Docker Desktop to finish setup."
                fi
            else
                print_failure "Homebrew not found. Install Docker Desktop from https://docs.docker.com/desktop/install/mac-install/"
            fi
        else
            # Ubuntu Docker installation per https://docs.docker.com/engine/install/ubuntu/
            echo "  Setting up Docker apt repository..."

            # Install prerequisites for apt repo
            sudo apt-get install -y -qq ca-certificates curl gnupg >/dev/null

            # Add Docker's official GPG key
            sudo install -m 0755 -d /etc/apt/keyrings
            if [ ! -f /etc/apt/keyrings/docker.asc ]; then
                curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo tee /etc/apt/keyrings/docker.asc >/dev/null
                sudo chmod a+r /etc/apt/keyrings/docker.asc
            fi

            # Set up the repository
            echo \
              "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
              $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" | \
              sudo tee /etc/apt/sources.list.d/docker.list >/dev/null

            sudo apt-get update -qq
            sudo apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin >/dev/null

            if command_exists docker; then
                print_installed "docker ($(docker --version 2>&1))"
            else
                print_failure "Failed to install Docker"
            fi
        fi
    fi

    # Post-install: add user to docker group (Linux only)
    if [ "$OS" = "linux" ] && command_exists docker; then
        if ! groups "$USER" | grep -q '\bdocker\b'; then
            echo "  Adding $USER to docker group..."
            if ! getent group docker >/dev/null 2>&1; then
                sudo groupadd docker
            fi
            sudo usermod -aG docker "$USER"
            print_info "Added $USER to docker group. You may need to log out and back in for this to take effect."
            print_info "To apply immediately in current shell: newgrp docker"
        else
            print_success "$USER already in docker group"
        fi

        # Test docker hello-world
        # Try direct first; if it fails (group not active in this shell), retry
        # with `sg docker` which runs the command with the docker group active
        local docker_err=""
        if docker run --rm hello-world >/dev/null 2>&1; then
            print_success "docker hello-world test passed"
        elif docker_err=$(sg docker -c "docker run --rm hello-world" 2>&1); then
            print_success "docker hello-world test passed (via sg)"
            print_info "To avoid needing sg, log out and back in to activate docker group"
        else
            print_warning "docker hello-world failed"
            if echo "$docker_err" | grep -qi "overlay\|mount\|filesystem"; then
                print_info "Docker overlay filesystem error — likely running from a live DVD/USB or tmpfs."
                print_info "Docker needs a real disk-backed filesystem (ext4/xfs) to function properly."
            else
                print_info "Try: sg docker -c \"docker run --rm hello-world\" to see the full error"
                print_info "If permissions issue, log out and back in, or run: newgrp docker"
            fi
        fi
    fi
}

install_jq() {
    print_header "jq"
    if command_exists jq; then
        print_skip "jq ($(jq --version 2>&1))"
        return
    fi

    echo "  Installing jq..."
    if [ "$OS" = "macos" ]; then
        brew install jq
    else
        sudo apt-get install -y -qq jq >/dev/null
    fi

    if command_exists jq; then
        print_installed "jq ($(jq --version 2>&1))"
    else
        print_failure "Failed to install jq"
    fi
}

install_tmux() {
    print_header "tmux"
    if command_exists tmux; then
        print_skip "tmux ($(tmux -V 2>&1))"
        return
    fi

    echo "  Installing tmux..."
    if [ "$OS" = "macos" ]; then
        brew install tmux
    else
        sudo apt-get install -y -qq tmux >/dev/null
    fi

    if command_exists tmux; then
        print_installed "tmux ($(tmux -V 2>&1))"
    else
        print_failure "Failed to install tmux"
    fi
}

install_zenity() {
    if [ "$OS" != "linux" ]; then
        return
    fi

    print_header "zenity (Linux only - graphical MFA prompts)"
    if command_exists zenity; then
        print_skip "zenity"
        return
    fi

    echo "  Installing zenity..."
    sudo apt-get install -y -qq zenity >/dev/null

    if command_exists zenity; then
        print_installed "zenity"
    else
        print_failure "Failed to install zenity"
    fi
}

install_acl() {
    if [ "$OS" != "linux" ]; then
        return
    fi

    print_header "acl (Linux only - ACL sandbox support)"
    if command_exists setfacl; then
        print_skip "acl (setfacl already available)"
        return
    fi

    echo "  Installing acl..."
    sudo apt-get install -y -qq acl >/dev/null

    if command_exists setfacl; then
        print_installed "acl"
    else
        print_failure "Failed to install acl"
    fi
}

install_wl_clipboard() {
    if [ "$OS" != "linux" ]; then
        return
    fi

    print_header "wl-clipboard (Linux/Wayland only)"
    if command_exists wl-copy; then
        print_skip "wl-clipboard"
        return
    fi

    if is_wayland; then
        echo "  Wayland session detected. Installing wl-clipboard..."
        sudo apt-get install -y -qq wl-clipboard >/dev/null

        if command_exists wl-copy; then
            print_installed "wl-clipboard"
        else
            print_failure "Failed to install wl-clipboard"
        fi
    else
        print_info "Not a Wayland session, skipping wl-clipboard (install xclip/xsel for X11 if needed)"
    fi
}

# Try to source nvm from known locations
source_nvm() {
    # Already loaded
    if command_exists nvm; then
        return 0
    fi

    # Check common nvm locations:
    #   $NVM_DIR        (user-configured)
    #   ~/.nvm          (default on most systems)
    #   ~/.config/nvm   (XDG-compliant, newer nvm versions / some Linux distros)
    local nvm_dirs=("${NVM_DIR:-}" "$HOME/.nvm" "$HOME/.config/nvm")
    for dir in "${nvm_dirs[@]}"; do
        if [ -n "$dir" ] && [ -s "$dir/nvm.sh" ]; then
            export NVM_DIR="$dir"
            . "$dir/nvm.sh"
            return 0
        fi
    done
    return 1
}

install_node() {
    print_header "Node.js v24+"

    source_nvm || true

    # Check if a suitable Node.js is already installed (via any method)
    if command_exists node; then
        local node_major
        node_major=$(node --version 2>&1 | sed 's/v\([0-9]*\).*/\1/')
        if [ "$node_major" -ge 24 ] 2>/dev/null; then
            print_skip "node ($(node --version 2>&1))"
            return
        else
            print_warning "Node.js $(node --version) found but v24+ is required, upgrading via nvm..."
        fi
    fi

    # Install nvm if not present
    if ! command_exists nvm; then
        echo "  Installing nvm..."
        curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.4/install.sh | bash
        source_nvm || true
    fi

    if ! command_exists nvm; then
        print_failure "Failed to install nvm — install Node.js 24+ manually"
        return
    fi

    echo "  Installing Node.js 24 via nvm..."
    nvm install 24

    if command_exists node; then
        print_installed "node ($(node --version 2>&1))"
    else
        print_failure "Failed to install Node.js"
    fi
}

install_sandbox_prerequisites() {
    if [ "$OS" != "linux" ]; then
        return
    fi

    print_header "Sandbox prerequisites (Linux only - bubblewrap + socat)"
    local all_present=true

    if ! command_exists bwrap; then
        all_present=false
    fi
    if ! command_exists socat; then
        all_present=false
    fi

    if [ "$all_present" = true ]; then
        print_skip "bubblewrap + socat"
    else
        echo "  Installing sandbox prerequisites..."
        sudo apt-get install -y -qq bubblewrap socat >/dev/null

        if command_exists bwrap && command_exists socat; then
            print_installed "bubblewrap + socat"
        else
            print_failure "Failed to install sandbox prerequisites (bubblewrap + socat)"
        fi
    fi

    # seccomp filter (sandbox-runtime) — requires npm
    print_header "Sandbox seccomp filter (@anthropic-ai/sandbox-runtime)"
    if command_exists npm; then
        if npm list -g @anthropic-ai/sandbox-runtime >/dev/null 2>&1; then
            print_skip "@anthropic-ai/sandbox-runtime"
        else
            echo "  Installing @anthropic-ai/sandbox-runtime..."
            npm install -g @anthropic-ai/sandbox-runtime
            if npm list -g @anthropic-ai/sandbox-runtime >/dev/null 2>&1; then
                print_installed "@anthropic-ai/sandbox-runtime"
            else
                print_failure "Failed to install @anthropic-ai/sandbox-runtime"
            fi
        fi
    else
        print_failure "Cannot install @anthropic-ai/sandbox-runtime: npm not available (install Node.js first)"
    fi
}

install_uv() {
    print_header "astral-uv"
    if command_exists uv; then
        print_skip "uv ($(uv --version 2>&1))"
        return
    fi

    echo "  Installing astral-uv..."
    if [ "$OS" = "macos" ]; then
        brew install uv
    else
        if command_exists snap; then
            sudo snap install astral-uv --classic
        else
            # Fallback: official installer
            curl -LsSf https://astral.sh/uv/install.sh | sh
        fi
    fi

    # Refresh PATH in case uv was installed to ~/.local/bin or ~/.cargo/bin
    export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

    if command_exists uv; then
        print_installed "uv ($(uv --version 2>&1))"
    else
        print_failure "Failed to install astral-uv"
    fi
}

install_mcp_proxy() {
    print_header "mcp-proxy"
    if command_exists mcp-proxy; then
        print_skip "mcp-proxy"
        return
    fi

    if ! command_exists uv; then
        print_failure "Cannot install mcp-proxy: uv (astral-uv) is required but not installed"
        return
    fi

    echo "  Installing mcp-proxy via uv..."
    local uv_output
    uv_output=$(uv tool install mcp-proxy 2>&1) || true

    if command_exists mcp-proxy; then
        print_installed "mcp-proxy"
    elif echo "$uv_output" | grep -qi "already installed"; then
        local uv_bin_dir
        uv_bin_dir="$(uv tool dir --bin 2>/dev/null)"
        print_skip "mcp-proxy (installed via uv, not in PATH)"
        if [ -n "$uv_bin_dir" ]; then
            # Replace $HOME prefix with $HOME variable for portability
            local uv_bin_portable="${uv_bin_dir/#$HOME/\$HOME}"
            PENDING_ACTIONS+=("echo 'export PATH=\"$uv_bin_portable:\$PATH\"' >> $SHELL_RC && source $SHELL_RC")
        fi
    else
        print_failure "Failed to install mcp-proxy"
    fi
}

setup_gh_official_apt_repo() {
    # Ensure the official GitHub CLI apt repo is configured (not the outdated Ubuntu repo)
    # Returns 0 if repo was just added, 1 if already present
    if [ -f /etc/apt/sources.list.d/github-cli-stable.list ]; then
        return 1
    fi
    (type -p wget >/dev/null || sudo apt-get install -y -qq wget >/dev/null) \
        && sudo mkdir -p -m 755 /etc/apt/keyrings \
        && out=$(mktemp) && wget -nv -O"$out" https://cli.github.com/packages/githubcli-archive-keyring.gpg \
        && cat "$out" | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg > /dev/null \
        && sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
        && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | sudo tee /etc/apt/sources.list.d/github-cli-stable.list > /dev/null \
        && rm -f "$out"
}

install_gh() {
    print_header "GitHub CLI (gh)"

    if [ "$OS" = "macos" ]; then
        if command_exists gh; then
            print_skip "gh ($(gh --version 2>&1 | head -n1))"
            return
        fi
        echo "  Installing GitHub CLI..."
        brew install gh
    else
        # On Linux, always ensure the official apt repo is configured.
        # The Ubuntu system repo ships very old versions (e.g. 2.46.0)
        # which break on GitHub's deprecated Projects Classic GraphQL API.
        if setup_gh_official_apt_repo; then
            # Refresh apt index so apt-cache sees the new repo's versions
            sudo apt-get update -qq
        fi

        if command_exists gh; then
            # Check if upgrade is available from the official repo
            local current_version
            current_version=$(gh --version 2>&1 | head -n1 | grep -oE '[0-9.]+' | head -1)
            local candidate_version
            candidate_version=$(apt-cache policy gh 2>/dev/null | grep 'Candidate:' | awk '{print $2}')

            if [ -n "$candidate_version" ] && [ "$candidate_version" != "$current_version" ]; then
                echo "  Upgrading gh from $current_version to $candidate_version (official GitHub repo)..."
                sudo apt-get install -y -qq gh >/dev/null
                print_installed "gh ($(gh --version 2>&1 | head -n1)) — upgraded from official repo"
            else
                print_skip "gh ($(gh --version 2>&1 | head -n1))"
            fi
            return
        fi

        echo "  Installing GitHub CLI from official repo..."
        sudo apt-get install -y -qq gh >/dev/null
    fi

    if command_exists gh; then
        print_installed "gh ($(gh --version 2>&1 | head -n1))"
    else
        print_failure "Failed to install GitHub CLI"
    fi
}

install_curl() {
    print_header "curl"
    if command_exists curl; then
        print_skip "curl"
        return
    fi

    echo "  Installing curl..."
    if [ "$OS" = "macos" ]; then
        print_info "curl should be pre-installed on macOS"
    else
        sudo apt-get install -y -qq curl >/dev/null
    fi

    if command_exists curl; then
        print_installed "curl"
    else
        print_failure "Failed to install curl"
    fi
}

install_git() {
    print_header "git"
    if command_exists git; then
        print_skip "git ($(git --version 2>&1))"
        return
    fi

    echo "  Installing git..."
    if [ "$OS" = "macos" ]; then
        # git is included with Xcode Command Line Tools
        xcode-select --install 2>/dev/null || true
        print_info "Xcode Command Line Tools installation triggered - follow the prompt to install git"
    else
        sudo apt-get install -y -qq git >/dev/null
    fi

    if command_exists git; then
        print_installed "git ($(git --version 2>&1))"
    else
        print_failure "Failed to install git"
    fi
}

install_unzip() {
    if [ "$OS" != "linux" ]; then
        return
    fi

    # unzip is needed for AWS CLI installation
    if command_exists unzip; then
        return
    fi

    echo "  Installing unzip (needed for AWS CLI)..."
    sudo apt-get install -y -qq unzip >/dev/null
}

configure_hosts() {
    print_header "/etc/hosts entries (MCP server DNS)"

    # All MCP server hostnames that need to resolve to localhost
    local hosts_entries=(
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

    # On WSL, /etc/hosts is managed by Windows — can't auto-configure
    if is_wsl; then
        local win_hosts="/mnt/c/Windows/System32/drivers/etc/hosts"
        local missing=()
        for host in "${hosts_entries[@]}"; do
            if ! grep -qF "$host" "$win_hosts" 2>/dev/null; then
                missing+=("$host")
            fi
        done
        if [ ${#missing[@]} -eq 0 ]; then
            print_skip "all ${#hosts_entries[@]} entries present in Windows hosts file"
        else
            print_warning "${#missing[@]} entries missing (WSL — requires elevated PowerShell)"

            # Generate a .ps1 script on the Windows side for easy execution
            local script_dir
            script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
            local repo_root
            repo_root="$(cd "$script_dir/../.." && pwd)"
            local ps_file="$repo_root/scripts/setup/add-hosts.ps1"

            {
                echo '# dx-claude: Add MCP server hosts entries to Windows hosts file'
                echo '# Run this script as Administrator:'
                echo '#   Right-click -> Run with PowerShell (as Admin)'
                echo '#   Or from elevated PowerShell: powershell -ExecutionPolicy Bypass -File "<path>\add-hosts.ps1"'
                echo ''
                echo '# Check for admin privileges'
                echo 'if (-not ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {'
                echo '    Write-Host "ERROR: This script must be run as Administrator." -ForegroundColor Red'
                echo '    Write-Host "Right-click PowerShell -> Run as Administrator, then re-run this script." -ForegroundColor Yellow'
                echo '    Write-Host "Press any key to close..." -ForegroundColor Gray'
                echo '    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")'
                echo '    exit 1'
                echo '}'
                echo ''
                echo '$hostsPath = "$Env:SystemRoot\System32\drivers\etc\hosts"'
                echo '$content = Get-Content $hostsPath -Raw'
                echo '$newLines = @()'
                echo ''
                for host in "${missing[@]}"; do
                    echo "if (\$content -notmatch '${host}') { \$newLines += '127.0.0.1        ${host}' }"
                done
                echo ''
                echo 'if ($newLines.Count -gt 0) {'
                echo '    $newLines | Out-File -Append -Encoding ASCII -FilePath $hostsPath'
                echo '    Write-Host ""'
                echo '    Write-Host "Added $($newLines.Count) entries to $hostsPath" -ForegroundColor Green'
                echo '} else {'
                echo '    Write-Host ""'
                echo '    Write-Host "All entries already present" -ForegroundColor Yellow'
                echo '}'
                echo 'Write-Host "Press any key to close..." -ForegroundColor Gray'
                echo '$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")'
            } > "$ps_file"

            # Convert WSL path to Windows path for display
            local win_path
            win_path="$(wslpath -w "$ps_file" 2>/dev/null | tr -d '\r' || echo "$ps_file")"

            PENDING_ACTIONS+=("Run as Admin in PowerShell: powershell -ExecutionPolicy Bypass -File \"$win_path\"")
        fi
        return
    fi

    local added=0
    local skipped=0
    for host in "${hosts_entries[@]}"; do
        if grep -qF "$host" /etc/hosts 2>/dev/null; then
            ((skipped++)) || true
        else
            echo "127.0.0.1        $host" | sudo tee -a /etc/hosts >/dev/null
            ((added++)) || true
        fi
    done

    if [ "$added" -gt 0 ]; then
        print_installed "$added hosts entries added to /etc/hosts"
    fi
    if [ "$skipped" -gt 0 ]; then
        echo -e "  ${BLUE}→${NC} $skipped entries already present, skipping"
    fi
}

configure_git_identity() {
    print_header "Git identity"

    local current_name current_email
    current_name="$(git config --global user.name 2>/dev/null || true)"
    current_email="$(git config --global user.email 2>/dev/null || true)"

    if [ -n "$current_name" ] && [ -n "$current_email" ]; then
        print_skip "git identity ($current_name <$current_email>)"
        return
    fi

    # Only prompt if running interactively (stdin is a terminal)
    if [ ! -t 0 ]; then
        print_warning "git user.name/user.email not configured (non-interactive, skipping)"
        return
    fi

    if [ -z "$current_name" ]; then
        read -rp "  Enter your full name for git commits: " current_name
        if [ -n "$current_name" ]; then
            git config --global user.name "$current_name"
            print_success "git user.name set to '$current_name'"
        else
            print_warning "git user.name not configured — set later with: git config --global user.name 'Your Name'"
        fi
    else
        print_skip "git user.name ($current_name)"
    fi

    if [ -z "$current_email" ]; then
        read -rp "  Enter your email for git commits: " current_email
        if [ -n "$current_email" ]; then
            git config --global user.email "$current_email"
            print_success "git user.email set to '$current_email'"
        else
            print_warning "git user.email not configured — set later with: git config --global user.email 'you@example.com'"
        fi
    else
        print_skip "git user.email ($current_email)"
    fi
}

copy_dist_files() {
    print_header "Copying dist configuration files"

    local script_dir
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    local repo_root
    repo_root="$(cd "$script_dir/../.." && pwd)"

    # List of dist files to copy: "source_dist_file:target_file"
    # target_file may use $HOME/ prefix for files outside the repo root
    local dist_files=(
        ".mcp.json.dist:.mcp.json"
        ".mcp.kibana.json.dist:.mcp.kibana.json"
        ".claude/settings.local.json.dist:.claude/settings.local.json"
        ".tmux.conf.dist:.tmux.conf"
        ".env.dist:.env"
        "serena_config.yml.dist:\$HOME/.serena/serena_config.yml"
    )

    for entry in "${dist_files[@]}"; do
        local src="${entry%%:*}"
        local dst="${entry##*:}"
        local src_path="$repo_root/$src"
        # Expand $HOME in destination path (safe: values are hardcoded in dist_files array)
        local dst_path="${dst/\$HOME/$HOME}"
        # For repo-local paths (no $HOME), prepend repo_root
        if [[ "$dst_path" != /* ]]; then
            dst_path="$repo_root/$dst_path"
        fi

        if [ ! -f "$src_path" ]; then
            print_warning "$src not found — skipping"
            continue
        fi

        # Create parent directory if needed (e.g. ~/.serena/)
        local dst_dir
        dst_dir="$(dirname "$dst_path")"
        if [ ! -d "$dst_dir" ]; then
            mkdir -p "$dst_dir"
        fi

        if [ -f "$dst_path" ]; then
            echo -e "  ${BLUE}→${NC} $dst (already exists, skipping)"
        else
            cp "$src_path" "$dst_path"
            # Replace {{DX_CLAUDE_ROOT}} placeholder with actual absolute path
            sed_inplace "s|{{DX_CLAUDE_ROOT}}|$repo_root|g" "$dst_path"
            print_installed "$dst (copied from $src)"

            # For Bedrock users: merge aws-bedrock-override into freshly copied settings.local.json
            if [ "$dst" = ".claude/settings.local.json" ] && [ "$USE_ANTHROPIC_ENTERPRISE" = false ]; then
                local override_src="$repo_root/.claude/settings.aws-bedrock-override.json.dist"
                if [ -f "$override_src" ]; then
                    if command_exists python3; then
                        python3 - "$dst_path" "$override_src" <<'PYEOF'
import json, re, sys

def load_json5(path):
    content = open(path).read()
    content = re.sub(r'//[^\n]*', '', content)
    content = re.sub(r',(\s*[}\]])', r'\1', content)
    return json.loads(content)

dst_path, override_src = sys.argv[1], sys.argv[2]
base = load_json5(dst_path)
override = load_json5(override_src)
merged = {**base, **override}
if 'env' in base and 'env' in override:
    merged['env'] = {**base['env'], **override['env']}
with open(dst_path, 'w') as f:
    json.dump(merged, f, indent=2)
    f.write('\n')
PYEOF
                        print_success "Applied Bedrock settings to $dst"
                    else
                        print_warning "python3 not found — manually copy fields from .claude/settings.aws-bedrock-override.json.dist into $dst"
                    fi
                fi
            fi
        fi
    done
}

configure_serena() {
    print_header "Serena configuration"

    local serena_config="$HOME/.serena/serena_config.yml"
    local setting="web_dashboard_open_on_launch"

    mkdir -p "$HOME/.serena"

    if [ ! -f "$serena_config" ]; then
        # Safety net: copy_dist_files should have created this already,
        # but if the dist file was missing for some reason, create minimal config
        printf "# Serena global configuration\n# Managed by dx-claude install-prerequisites.sh\n\n%s: false\n" "$setting" > "$serena_config"
        print_installed "$serena_config created with $setting: false"
        return
    fi

    if grep -q "^${setting}:" "$serena_config"; then
        if grep -q "^${setting}:.*false" "$serena_config"; then
            print_skip "serena $setting (already false)"
        else
            sed_inplace "s|^${setting}:.*|${setting}: false|" "$serena_config"
            print_success "serena $setting patched to false"
            INSTALLED=$((INSTALLED + 1))
        fi
    else
        echo "" >> "$serena_config"
        echo "${setting}: false" >> "$serena_config"
        print_success "serena $setting appended (false) to $serena_config"
        INSTALLED=$((INSTALLED + 1))
    fi
}

# ---- Main ----

echo -e "${BLUE}dx-claude Prerequisites Installer${NC}"
echo "==================================="

detect_os
echo -e "  OS: ${GREEN}$OS${NC} ($(uname -s) $(uname -m))"
echo -e "  Arch: ${GREEN}$ARCH_NORMALIZED${NC}"

if [ "$OS" = "linux" ]; then
    if is_wayland; then
        echo -e "  Display: ${GREEN}Wayland${NC}"
    else
        echo -e "  Display: ${GREEN}X11 / other${NC}"
    fi
fi

# Update apt package index once upfront on Linux
if [ "$OS" = "linux" ]; then
    print_header "Updating apt package index"
    sudo apt-get update -qq
    print_success "apt package index updated"
fi

# Ask which auth method to use (interactive; defaults to Bedrock in non-interactive mode)
ask_auth_method

# Run all installers in dependency order
install_curl
install_git
configure_git_identity
install_unzip
install_jq
copy_dist_files
configure_serena
configure_hosts

# AWS Bedrock tooling — skipped for Anthropic Enterprise users
if [ "$USE_ANTHROPIC_ENTERPRISE" = false ]; then
    install_aws_cli
    install_aws_vault
    install_pass
    configure_aws_vault_backend
    configure_aws_vault_prompt
fi

install_docker
install_tmux

# zenity is only needed for aws-vault MFA prompts
if [ "$USE_ANTHROPIC_ENTERPRISE" = false ]; then
    install_zenity
fi

install_acl
install_wl_clipboard
install_gh
install_node
install_sandbox_prerequisites
install_uv
install_mcp_proxy
install_claude_code

# Post-install: ensure ~/.local/bin is persisted in the shell rc file.
# Installers often modify the current process's PATH (so command_exists works now)
# but may not always persist the change to the shell rc file.
# We write it ourselves to be safe — tools like claude, mcp-proxy, and uv all live here.
if [ -d "$HOME/.local/bin" ] && ! grep -q '\.local/bin' "$SHELL_RC" 2>/dev/null; then
    echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$SHELL_RC"
    print_info "Added \$HOME/.local/bin to PATH in $SHELL_RC"
fi

# Summary
print_header "Installation Summary"

TOTAL=$((INSTALLED + SKIPPED + FAILED))
echo -e "Results:"
echo -e "  ${GREEN}✓ Newly installed: $INSTALLED${NC}"
echo -e "  ${BLUE}→ Already installed: $SKIPPED${NC}"
echo -e "  ${RED}✗ Failed: $FAILED${NC}"
echo -e "  Total components: $TOTAL"

# Show pending actions if any were collected (deduplicated)
if [ ${#PENDING_ACTIONS[@]} -gt 0 ]; then
    echo -e "\n${YELLOW}ACTION REQUIRED:${NC}"
    seen_actions=""
    for action in "${PENDING_ACTIONS[@]}"; do
        if ! echo "$seen_actions" | grep -qF "$action"; then
            printf "  ${YELLOW}▸${NC} %s\n" "$action"
            seen_actions="$seen_actions|$action"
        fi
    done
fi

if [ $FAILED -eq 0 ]; then
    echo -e "\n${GREEN}All prerequisites are installed!${NC}"
    echo -e "\n${YELLOW}⚠  Open a new terminal${NC} (or run ${BLUE}source $SHELL_RC${NC}) before continuing — tools like node, claude, and mcp-proxy won't be available in this shell."
    echo -e "\nNext steps:"
    if [ "$USE_ANTHROPIC_ENTERPRISE" = true ]; then
        echo -e "  1. Authenticate: start ${BLUE}claude${NC}, then run ${BLUE}/logout${NC} followed by ${BLUE}/login${NC}"
        echo -e "     (See README 'Migrating from AWS Bedrock to Anthropic Enterprise' section for details)"
    else
        echo -e "  1. Configure AWS credentials:"
        echo -e "     ${BLUE}aws-vault add nice-identity${NC}    (enter AWS access key ID, secret, and MFA ARN)"
        echo -e "     ${BLUE}aws-vault login be-eu1${NC}         (opens browser for SSO login)"
    fi
    echo -e "  2. Follow the remaining manual steps in README.md (tokens, etc.)"
    echo -e "  3. Clone repositories into ${BLUE}repos/${NC} directory"
    echo -e "  4. Run ${BLUE}./scripts/install-git-hooks.sh${NC} to install safety hooks (also propagates to cloned repos)"
    echo -e "  5. Run ${BLUE}./scripts/verify-setup.sh${NC} to verify your full environment setup"
    exit 0
else
    echo -e "\n${YELLOW}Some installations failed. Review the errors above.${NC}"
    echo -e "You can re-run this script after fixing issues."
    exit 1
fi
