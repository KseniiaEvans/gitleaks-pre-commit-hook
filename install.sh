#!/usr/bin/env bash

# === Section 1: Constants ===
GITLEAKS_HOOK_CONFIG_KEY="gitleaks.pre-commit.enabled"
GITLEAKS_HOOK_CONFIG_VALUE="true"
GITLEAKS_VERSION="8.16.3"
INSTALL_DIR="${HOME}/.local/bin"
GITLEAKS_BIN="${INSTALL_DIR}/gitleaks"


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

# === Section 3: Check if Gitleaks is installed ===
check_gitleaks_installed() {
    if command -v gitleaks >/dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}

check_gitleaks_version() {
    if check_gitleaks_installed; then
        local installed_version=$(gitleaks version 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
        log "Installed gitleaks version: ${installed_version}"
        
        # Опціонально: порівняти версії
        if [[ "$installed_version" != "$GITLEAKS_VERSION" ]]; then
            warn "Different version detected. Script expects: ${GITLEAKS_VERSION}"
        fi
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

# === Section 4: Install Gitleaks ===

detect_os() {
    local os=$(uname -s | tr '[:upper:]' '[:lower:]')
    case "$os" in
        darwin) echo "darwin" ;;
        linux) echo "linux" ;;
        mingw*|msys*|cygwin*) echo "windows" ;;
    esac
}

detect_arch() {
    local arch=$(uname -m)
    case "$arch" in
        x86_64) echo "x64" ;;
        aarch64|arm64) echo "arm64" ;;
        *) echo "$arch" ;;
    esac
}

install_gitleaks() {
    log "Gitleaks not found. Installing version ${GITLEAKS_VERSION}..."

    local os=$(detect_os)
    local arch=$(detect_arch)
    
    # Create installation directory
    mkdir -p "${INSTALL_DIR}"

    local download_url=""
    local file_extension=""

    if [ "$os" = "windows" ]; then
        file_extension="zip"
    else
        file_extension="tar.gz"
    fi

    download_url="https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_${os}_${arch}.${file_extension}"

    log "Downloading from: ${download_url}"

    local temp_dir=$(mktemp -d)
    local download_file="${temp_dir}/gitleaks.${file_extension}"

    # Download gitleaks
    if command -v curl &> /dev/null; then
        curl -sSL -o "${download_file}" "${download_url}"
    elif command -v wget &> /dev/null; then
        wget -q -O "${download_file}" "${download_url}"
    else
        error "Neither curl nor wget found. Please install one of them."
        exit 1
    fi

    # Extract based on file type
    if [ "$file_extension" = "tar.gz" ]; then
        tar -xzf "${download_file}" -C "${temp_dir}"
    else
        unzip -q "${download_file}" -d "${temp_dir}"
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

    log "Gitleaks ${GITLEAKS_VERSION} installed successfully to ${GITLEAKS_BIN}"

    # Add to PATH suggestion
    if [[ ":$PATH:" != *":${INSTALL_DIR}:"* ]]; then
        warn "Note: ${INSTALL_DIR} is not in your PATH"
        log "Add this to your ~/.bashrc or ~/.zshrc:"
        log "export PATH=\"\${PATH}:${INSTALL_DIR}\""
    fi
}


install_pre_commit_hook() {
    local hook_dir=".git/hooks"
    local hook_file="${hook_dir}/pre-commit"

    if [ ! -d "$hook_dir" ]; then
        error "Git hooks directory not found. Are you in a git repository?"
        exit 1
    fi

    if [ -f "$hook_file" ]; then
        warn "Pre-commit hook already exists. It will be overwritten."

        read -p "Do you want to continue? (y/n) " choice
        if [[ "$choice" != "y" && "$choice" != "Y" ]]; then
            log "Aborting hook installation."
            exit 0
        fi
    fi

    log "Installing hook from remote repository..."
    local remote_url="https://raw.githubusercontent.com/KseniiaEvans/gitleaks-pre-commit-hook/main/pre-commit"
    
    if command -v curl &> /dev/null; then
        curl -sSL -o "$hook_file" "$remote_url"
    elif command -v wget &> /dev/null; then
        wget -q -O "$hook_file" "$remote_url"
    else
        error "Neither curl nor wget found. Cannot download hook."
        exit 1
    fi
    
    if [ ! -f "$hook_file" ]; then
        error "Failed to download pre-commit hook"
        exit 1
    fi

    chmod +x "$hook_file"

    log "Pre-commit hook copied to ${hook_file}"
    log "Gitleaks pre-commit hook installed!"

}

# === Section 5: Get Gitleaks command ===

get_gitleaks_cmd() {
    if command -v gitleaks &> /dev/null; then
        echo "gitleaks"
    elif [ -f "${GITLEAKS_BIN}" ] && [ -x "${GITLEAKS_BIN}" ]; then
        echo "${GITLEAKS_BIN}"
    else
        error "Gitleaks not found after installation"
        exit 1
    fi
}

# === Section 6: Main function ===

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
                show_help
                exit 1
                ;;
        esac
    done
}

main() {
    parse_args "$@"

    # 1. Check if in git repo
    if [ ! -d ".git" ]; then
        error "Not in a git repository. Run this from repository root."
        exit 1
    fi
    
    # 2. Install gitleaks
    if ! check_gitleaks_installed; then
        log "Gitleaks is not installed."
        install_gitleaks
    else
        log "✓ Gitleaks is already installed: $(gitleaks version)"
    fi
    
    # 3. Install pre-commit hook from remote
    install_pre_commit_hook
    
    # 4. Enable hook if not enabled
    if ! is_enabled; then
        log "Gitleaks pre-commit hook is disabled."
        while true; do
            read -p "Enable it now? (y/n) " yn
            case $yn in 
                [yY]* ) 
                    enable_hook
                    break
                    ;;
                [nN]* ) 
                    log "Hook installed but disabled."
                    log "To enable: git config ${GITLEAKS_HOOK_CONFIG_KEY} true"
                    break
                    ;;
                * ) 
                    echo "Please answer yes or no."
                    ;;
            esac
        done
    else
        log "✓ Gitleaks pre-commit hook is already enabled."
    fi
    
    # 5. Final instructions
    echo ""
    log "═══════════════════════════════════════"
    log "Installation complete!"
    log "═══════════════════════════════════════"
    echo ""
    log "Commands:"
    log "  Enable:  git config ${GITLEAKS_HOOK_CONFIG_KEY} true"
    log "  Disable: git config ${GITLEAKS_HOOK_CONFIG_KEY} false"
    log "  Skip once: SKIP_GITLEAKS=1 git commit -m '...'"
    echo ""
}

main