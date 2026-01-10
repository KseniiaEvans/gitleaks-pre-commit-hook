# 🔒 Gitleaks Pre-commit Hook

Automatically prevent committing secrets (API keys, tokens, passwords) to your Git repository using [gitleaks](https://github.com/gitleaks/gitleaks).

## ✨ Features

- 🚀 **Automatic installation** of gitleaks (Linux, macOS, Windows)
- 🔍 **Pre-commit scanning** - blocks commits containing secrets
- ⚙️ **Configurable** - enable/disable via git config
- 🌍 **One-line install** - supports `curl | bash` installation
- 🎯 **Smart fallback** - auto-installs gitleaks if missing
- 📦 **No dependencies** - pure bash script

## 📦 Installation

### Method 1: Clone and Install (Recommended)

```bash
# Clone this repository
git clone https://github.com/KseniiaEvans/gitleaks-pre-commit-hook.git

# Navigate to your project
cd /path/to/your/project

# Run installer
../gitleaks-pre-commit-hook/install.sh
```

### Method 2: One-line Install (curl | bash)

```bash
# From your git repository root:
curl -sSL https://raw.githubusercontent.com/KseniiaEvans/gitleaks-pre-commit-hook/main/install.sh | bash
```

### Installation Options

```bash
./install.sh              # Interactive installation
./install.sh --enable     # Auto-enable hook
./install.sh --disable    # Install but keep disabled
./install.sh --force      # Skip all prompts
./install.sh --help       # Show help
```

## 🎯 Usage

### Enable/Disable Hook

```bash
# Enable the hook
git config gitleaks.pre-commit.enabled true

# Disable the hook
git config gitleaks.pre-commit.enabled false

# Check status
git config --get gitleaks.pre-commit.enabled
```

### Skip Hook for Single Commit

```bash
# Skip gitleaks check for one commit (NOT RECOMMENDED)
SKIP_GITLEAKS=1 git commit -m "emergency fix"
```

### Test the Hook

Create a file with a fake secret and try to commit:

```bash
echo 'GITHUB_TOKEN=ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' > test-secret.txt
git add test-secret.txt
git commit -m "test"
# ❌ Should block the commit!
```

## 🛠️ How It Works

1. **Pre-commit Hook**: Automatically runs before each commit
2. **Gitleaks Scanner**: Scans staged files for secrets using regex patterns
3. **Block Commits**: If secrets found, commit is blocked with detailed report
4. **Allow Commits**: If no secrets found, commit proceeds normally

### What Gets Detected

- API keys and tokens (GitHub, AWS, Slack, etc.)
- Database passwords and connection strings
- Private keys and certificates
- OAuth tokens and secrets
- Cloud provider credentials
- And 100+ other secret patterns

## 📋 Requirements

- Git repository
- Bash shell
- One of: `curl` or `wget` (for downloading)
- Supported OS: Linux, macOS, Windows (Git Bash)

## 🔧 Configuration

### Custom Gitleaks Config

Create `.gitleaks.toml` in your repository root:

```toml
title = "gitleaks config"

[extend]
useDefault = true

[[rules]]
id = "custom-api-key"
description = "Custom API Key"
regex = '''custom-api-[a-zA-Z0-9]{32}'''
```

### PATH Configuration

If gitleaks is not in your PATH after installation:

```bash
# Add to ~/.bashrc or ~/.zshrc:
export PATH="${PATH}:${HOME}/.local/bin"

# Then reload:
source ~/.bashrc  # or source ~/.zshrc
```

## 🐛 Troubleshooting

### Hook Not Running

```bash
# Check if hook is enabled
git config --get gitleaks.pre-commit.enabled

# Verify hook exists
ls -la .git/hooks/pre-commit

# Check if executable
chmod +x .git/hooks/pre-commit
```

### Gitleaks Not Found

```bash
# Check installation
which gitleaks
gitleaks version

# Reinstall
rm ~/.local/bin/gitleaks
./install.sh
```

### False Positives

If gitleaks flags something that's not a secret:

**Option 1**: Use `.gitleaksignore`

```bash
# Create .gitleaksignore in repo root
echo "path/to/false-positive.txt:1" >> .gitleaksignore
```

**Option 2**: Inline ignore

```javascript
const API_KEY = "fake-key-12345"; // gitleaks:allow
```

**Option 3**: Skip specific commit

```bash
SKIP_GITLEAKS=1 git commit -m "docs: add example API key"
```

## 🗑️ Uninstallation

```bash
# Remove gitleaks binary
rm ~/.local/bin/gitleaks

# Remove pre-commit hook
rm .git/hooks/pre-commit

# Remove git config
git config --unset gitleaks.pre-commit.enabled
```

## 📄 License

MIT License - see [LICENSE](LICENSE) file for details

## 🔗 Links

- [Gitleaks Documentation](https://github.com/gitleaks/gitleaks)
- [Git Hooks Documentation](https://git-scm.com/book/en/v2/Customizing-Git-Git-Hooks)
- [Report Issues](https://github.com/KseniiaEvans/gitleaks-pre-commit-hook/issues)
