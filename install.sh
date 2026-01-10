#!/usr/bin/env bash

# ============================================================================
# Gitleaks Pre-commit Hook Installer
# ============================================================================
# Automatically installs gitleaks and sets up pre-commit hook to prevent
# committing secrets to your git repository.
#
# Usage: ./install.sh [OPTIONS]
# ============================================================================

set -e  # Exit on error

# === Section 1: Constants ===
SCRIPT_VERSION="1.0.0"
GITLEAKS_HOOK_CONFIG_KEY="gitleaks.pre-commit.enabled"
GITLEAKS_HOOK_CONFIG_VALUE="true"
GITLEAKS_DEFAULT_VERSION="8.16.3"
INSTALL_DIR="${HOME}/.local/bin"
GITLEAKS_BIN="${INSTALL_DIR}/gitleaks"
REPO_BASE_URL="https://raw.githubusercontent.com/KseniiaEvans/gitleaks-pre-commit-hook/main"

# Flags
AUTO_ENABLE=false
AUTO_DISABLE=false

# === Section 2: Utility functions ===
log() {
    echo -e "\033[1;34m[INFO]\033[0m $1"
}

error() {
    echo -e "\033[1;31m[ERROR]\033[0m $1" >&2
}

warn() {
    echo -e "\033[1;33m[WARNING]\033[0m $1"
}

success() {
    echo -e "\033[1;32m[SUCCESS]\033[0m $1"
}

# === Section 3: Help ===
show_help() {
    cat << 'EOF'
Gitleaks Pre-commit Hook Installer v1.0.0

USAGE:
    ./install.sh [OPTIONS]

OPTIONS:
    -e, --enable     Enable hook immediately after installation
    -d, --disable    Install hook but keep it disabled
    -f, --force      Force installation (skip prompts)
    -h, --help       Show this help message

EXAMPLES:
    ./install.sh              # Interactive installation
    ./install.sh --enable     # Install and enable immediately
    ./install.sh --force      # Skip all prompts

MORE INFO:
    https://github.com/KseniiaEvans/gitleaks-pre-commit-hook

EOF
}

# === Section 4: Argument parsing ===
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -e|--enable)
                AUTO_ENABLE=true
                shift
                ;;
            -d|--disable)
                AUTO_DISABLE=true
                shift
                ;;
            -h|--help)
                show_help
                exit 0
                ;;
            *)
                error "Unknown option: $1"
                echo ""
                show_help
                exit 1
                ;;
        esac
    done
}

# === Section 5: Check functions ===
check_gitleaks_installed() {
    if command -v gitleaks >/dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}

is_enabled() {
    local enabled=$(git config --bool --get "$GITLEAKS_HOOK_CONFIG_KEY" 2>/dev/null)
    if [[ "$enabled" == "true" ]]; then
        return 0
    else
        return 1
    fi
}

enable_hook() {
    git config --local "$GITLEAKS_HOOK_CONFIG_KEY" "$GITLEAKS_HOOK_CONFIG_VALUE"
    log "Gitleaks pre-commit hook enabled via git config."
}

disable_hook() {
    git config --local "$GITLEAKS_HOOK_CONFIG_KEY" "false"
    log "Gitleaks pre-commit hook disabled via git config."
}

# === Section 6: Version detection ===
get_latest_gitleaks_version() {
    local api_url="https://api.github.com/repos/gitleaks/gitleaks/releases/latest"
    local version=""
    
    if command -v curl &> /dev/null; then
        version=$(curl -sSL -m 5 "$api_url" 2>/dev/null | \
                  grep '"tag_name":' | \
                  head -1 | \
                  sed -E 's/.*"v([^"]+)".*/\1/')
    elif command -v wget &> /dev/null; then
        version=$(wget -qO- -T 5 "$api_url" 2>/dev/null | \
                  grep '"tag_name":' | \
                  head -1 | \
                  sed -E 's/.*"v([^"]+)".*/\1/')
    fi
    
    # Return version or fallback
    if [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "$version"
    else
        echo "$GITLEAKS_DEFAULT_VERSION"
    fi
}

# === Section 7: OS/Architecture detection ===
detect_os() {
    local os=$(uname -s | tr '[:upper:]' '[:lower:]')
    case "$os" in
        darwin) echo "darwin" ;;
        linux) echo "linux" ;;
        mingw*|msys*|cygwin*) echo "windows" ;;
        *) 
            error "Unsupported OS: $os"
            exit 1
            ;;
    esac
}

detect_arch() {
    local arch=$(uname -m)
    case "$arch" in
        x86_64) echo "x64" ;;
        aarch64|arm64) echo "arm64" ;;
        *) 
            error "Unsupported architecture: $arch"
            exit 1
            ;;
    esac
}

# === Section 8: Gitleaks installation ===
install_gitleaks() {
    local version="$1"
    log "Installing gitleaks version ${version}..."

    local os=$(detect_os)
    local arch=$(detect_arch)
    
    # Create installation directory
    mkdir -p "${INSTALL_DIR}"

    local file_extension=""
    if [ "$os" = "windows" ]; then
        file_extension="zip"
    else
        file_extension="tar.gz"
    fi

    local download_url="https://github.com/gitleaks/gitleaks/releases/download/v${version}/gitleaks_${version}_${os}_${arch}.${file_extension}"

    log "Downloading from: ${download_url}"

    local temp_dir=$(mktemp -d)
    local download_file="${temp_dir}/gitleaks.${file_extension}"

    # Download gitleaks with timeout and error handling
    if command -v curl &> /dev/null; then
        if ! curl -sSL -f --max-time 30 -o "${download_file}" "${download_url}"; then
            error "Failed to download gitleaks from ${download_url}"
            error "Check your internet connection or try again later"
            rm -rf "${temp_dir}"
            exit 1
        fi
    elif command -v wget &> /dev/null; then
        if ! wget -q -T 30 -O "${download_file}" "${download_url}"; then
            error "Failed to download gitleaks"
            rm -rf "${temp_dir}"
            exit 1
        fi
    else
        error "Neither curl nor wget found. Please install one of them."
        rm -rf "${temp_dir}"
        exit 1
    fi

    # Extract based on file type
    if [ "$file_extension" = "tar.gz" ]; then
        if ! tar -xzf "${download_file}" -C "${temp_dir}"; then
            error "Failed to extract archive"
            rm -rf "${temp_dir}"
            exit 1
        fi
    else
        if ! unzip -q "${download_file}" -d "${temp_dir}"; then
            error "Failed to extract archive"
            rm -rf "${temp_dir}"
            exit 1
        fi
    fi

    # Move binary to installation directory
    if [ -f "${temp_dir}/gitleaks" ]; then
        mv "${temp_dir}/gitleaks" "${GITLEAKS_BIN}"
        chmod +x "${GITLEAKS_BIN}"
    elif [ -f "${temp_dir}/gitleaks.exe" ]; then
        mv "${temp_dir}/gitleaks.exe" "${GITLEAKS_BIN}.exe"
        chmod +x "${GITLEAKS_BIN}.exe"
        GITLEAKS_BIN="${GITLEAKS_BIN}.exe"
    else
        error "Failed to find gitleaks binary in downloaded archive"
        rm -rf "${temp_dir}"
        exit 1
    fi

    # Cleanup
    rm -rf "${temp_dir}"

    success "Gitleaks ${version} installed to ${GITLEAKS_BIN}"

    # Add to PATH suggestion
    if [[ ":$PATH:" != *":${INSTALL_DIR}:"* ]]; then
        warn "Note: ${INSTALL_DIR} is not in your PATH"
        log "Add this to your ~/.bashrc or ~/.zshrc:"
        echo "  export PATH=\"\${PATH}:${INSTALL_DIR}\""
    fi
}

# === Section 9: Hook installation ===
install_pre_commit_hook() {
    local hook_dir=".git/hooks"
    local hook_file="${hook_dir}/pre-commit"
    local script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    local local_hook="${script_dir}/pre-commit"

    if [ ! -d "$hook_dir" ]; then
        error "Git hooks directory not found. Are you in a git repository?"
        exit 1
    fi

    # Check for existing hook
    if [ -f "$hook_file" ] ; then
        warn "Pre-commit hook already exists."
        read -p "Overwrite it? (y/n) " choice
        if [[ "$choice" != "y" && "$choice" != "Y" ]]; then
            log "Skipping hook installation."
            return 0
        fi
    fi

    # Try local file first, fallback to remote
    if [ -f "$local_hook" ]; then
        log "Installing hook from local file..."
        cp "$local_hook" "$hook_file"
    else
        log "Installing hook from remote repository..."
        local remote_url="${REPO_BASE_URL}/pre-commit"
        
        if command -v curl &> /dev/null; then
            if ! curl -sSL -f -o "$hook_file" "$remote_url"; then
                error "Failed to download pre-commit hook from ${remote_url}"
                exit 1
            fi
        elif command -v wget &> /dev/null; then
            if ! wget -q -O "$hook_file" "$remote_url"; then
                error "Failed to download pre-commit hook"
                exit 1
            fi
        else
            error "Neither curl nor wget found. Cannot download hook."
            exit 1
        fi
    fi

    chmod +x "$hook_file"
    success "Pre-commit hook installed to ${hook_file}"
}

# === Section 10: Main function ===
main() {
    parse_args "$@"

    echo ""
    log "Gitleaks Pre-commit Hook Installer v${SCRIPT_VERSION}"
    echo ""

    # 1. Check if in git repository
    if [ ! -d ".git" ]; then
        error "Not in a git repository. Run this from repository root."
        exit 1
    fi
    
    # 2. Determine version to install
    log "Checking for latest gitleaks version..."
    local GITLEAKS_VERSION=$(get_latest_gitleaks_version)
    
    if [[ "$GITLEAKS_VERSION" == "$GITLEAKS_DEFAULT_VERSION" ]]; then
        warn "Could not fetch latest version, using fallback: ${GITLEAKS_DEFAULT_VERSION}"
    else
        log "Latest version: ${GITLEAKS_VERSION}"
    fi
    
    # 3. Install gitleaks if needed
    if ! check_gitleaks_installed; then
        log "Gitleaks is not installed."
        install_gitleaks "$GITLEAKS_VERSION"
    else
        local installed_version=$(gitleaks version 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
        log "Gitleaks is already installed: ${installed_version}"
    fi
    
    # 4. Install pre-commit hook
    install_pre_commit_hook
    
    # 5. Handle enable/disable based on flags
    if [[ "$AUTO_ENABLE" == true ]]; then
        enable_hook
    elif [[ "$AUTO_DISABLE" == true ]]; then
        disable_hook
    elif ! is_enabled; then
        log "Gitleaks pre-commit hook is currently disabled."
        while true; do
            read -p "Enable it now? (y/n) " yn
            case $yn in 
                [yY]* ) 
                    enable_hook
                    break
                    ;;
                [nN]* ) 
                    log "Hook installed but disabled."
                    log "To enable later: git config ${GITLEAKS_HOOK_CONFIG_KEY} true"
                    break
                    ;;
                * ) 
                    echo "Please answer yes or no."
                    ;;
            esac
        done
    else
        log "Gitleaks pre-commit hook is already enabled."
    fi
    
    # 6. Final instructions
    echo ""
    echo "╔════════════════════════════════════════════════════════╗"
    echo "║         Gitleaks Pre-commit Hook Installed!           ║"
    echo "╚════════════════════════════════════════════════════════╝"
    echo ""
    log "Commands:"
    log "  • Enable:     git config ${GITLEAKS_HOOK_CONFIG_KEY} true"
    log "  • Disable:    git config ${GITLEAKS_HOOK_CONFIG_KEY} false"
    log "  • Skip once:  SKIP_GITLEAKS=1 git commit -m '...'"
    echo ""
    success "Installation complete!"
    echo ""
}

main "$@"