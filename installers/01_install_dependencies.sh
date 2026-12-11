#!/bin/bash
# Script: 01_install_dependencies.sh
# Purpose: Initialize environment with system tools, Node.js, and editor tooling

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }

CONFIG_OWNER_USER="${SUDO_USER:-$USER}"
CONFIG_OWNER_GROUP="$(id -gn "$CONFIG_OWNER_USER" 2>/dev/null || echo "$CONFIG_OWNER_USER")"
CONFIG_HOME="$(eval echo "~$CONFIG_OWNER_USER")"

remove_legacy_docker_apt_source() {
    local legacy_source="/etc/apt/sources.list.d/docker.list"
    local -a privilege=()

    if [ ! -e "$legacy_source" ]; then
        return 0
    fi

    print_info "Removing legacy Docker APT repository definition..."
    if (( EUID != 0 )); then privilege=(sudo); fi
    if ! "${privilege[@]}" rm -f "$legacy_source"; then
        print_error "Failed to remove legacy Docker APT repository definition: $legacy_source"
        return 1
    fi
}

ensure_sudo_installed() {
    if command -v sudo &> /dev/null; then
        print_info "sudo already installed"
        return
    fi

    if [ "$AUTO_YES" = true ]; then
        INSTALL_SUDO="y"
        print_info "AUTO_YES enabled; installing sudo without prompt"
    else
        read -p "sudo is required. Install sudo now? (y/n): " INSTALL_SUDO
    fi

    if [[ "$INSTALL_SUDO" =~ ^[Yy]$ ]]; then
        print_info "Installing sudo..."
        if $PKG_INSTALL_CMD sudo; then
            print_info "✓ sudo installed"
        else
            print_error "Failed to install sudo"
            exit 1
        fi
    else
        print_error "Cannot continue without sudo"
        exit 1
    fi
}

# Parse arguments
AUTO_YES=false
PREFLIGHT=false
SELECT_ALL=false
SELECT_SYSTEM_PACKAGES=false
SELECT_BASIC_TOOLS=false
SELECT_BUILD_DEPS=false
SELECT_DOCKER=false
SELECT_TMUX=false
COPY_TMUX_CONF=false
SELECT_NODE=false
UPDATE_NVM=false
SELECT_PNPM=false
SELECT_BUN=false
SELECT_GO=false
SELECT_RUST=false
SELECT_ZIG=false
SELECT_NEOVIM=false
SELECTION_MADE=false

NVM_INSTALL_URL="https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.5/install.sh"
NVM_LATEST_RELEASE_URL="https://api.github.com/repos/nvm-sh/nvm/releases/latest"
PNPM_INSTALL_URL="https://get.pnpm.io/install.sh"
PNPM_INSTALL_HOME="${PNPM_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/pnpm}"
BUN_INSTALL_URL="https://bun.com/install"
RUSTUP_INSTALL_URL="https://sh.rustup.rs"
GH_APT_URL="https://cli.github.com/packages"
GIT_LFS_APT_URL="https://packagecloud.io/github/git-lfs/ubuntu"
GIT_LFS_KEY_URL="https://packagecloud.io/github/git-lfs/gpgkey"
GO_RELEASE_INDEX_URL="https://go.dev/dl/?mode=json"
GO_DOWNLOAD_BASE_URL="https://go.dev/dl"
NODE_RELEASE_INDEX_URL="https://nodejs.org/dist/index.tab"
ZIG_INDEX_URL="https://ziglang.org/download/index.json"
DOCKER_UBUNTU_REPOSITORY_URL="https://download.docker.com/linux/ubuntu"
DOCKER_UBUNTU_GPG_URL="$DOCKER_UBUNTU_REPOSITORY_URL/gpg"
DOCKER_RHEL_REPOSITORY_URL="https://download.docker.com/linux/rhel/docker-ce.repo"
NEOVIM_RELEASE_DOWNLOAD_URL="https://github.com/neovim/neovim/releases/latest/download"

DOCKER_PACKAGES=(docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin)

print_usage() {
    echo "Usage: $0 [-y|--auto] [--preflight] [--all] [section flags...]"
    echo "  -y, --auto       Automatically accept prompts for enabled sections"
    echo "  --preflight      Check prerequisites without installing or changing files"
    echo "  --all            Enable every optional section"
    echo "  --system-packages  Upgrade system packages"
    echo "  --basic-tools      Install basic Linux utilities (Ubuntu: update upstream gh and git-lfs, then hold them)"
    echo "  --build-deps       Install missing build dependencies"
    echo "  --docker         Enable Docker Engine installation"
    echo "  --node           Enable Node.js 26 installation/update"
    echo "  --nvm-update     Install/update nvm to latest stable (opt-in, even with --all)"
    echo "  --pnpm           Enable pnpm installation/update"
    echo "  --bun            Enable Bun installation/update"
    echo "  --go             Enable Go installation/update and shell paths"
    echo "  --rust           Enable Rustup installation/update"
    echo "  --zig            Enable Zig installation/update and xz-utils dependency"
    echo "  --neovim         Enable Neovim installation/update and aliases"
    echo "  --tmux           Enable tmux installation (with -y, preserve ~/.tmux.conf)"
    echo "  --tmux-config    Select tmux and copy the provided config to ~/.tmux.conf"
    echo "  -h, --help       Show this help message"
    echo ""
    echo "Without section flags, prompt for every optional section."
    echo "Every install run refreshes the package index before running selected sections."
    echo "With -y/--auto and no section flags, only the startup steps run."
    echo "--nvm-update works alone; add --node to also install/update Node.js."
}


for arg in "$@"; do
    case "$arg" in
        -y|--auto) AUTO_YES=true ;;
        --preflight) PREFLIGHT=true ;;
        --all) SELECT_ALL=true; SELECTION_MADE=true ;;
        --system-packages) SELECT_SYSTEM_PACKAGES=true; SELECTION_MADE=true ;;
        --basic-tools) SELECT_BASIC_TOOLS=true; SELECTION_MADE=true ;;
        --build-deps) SELECT_BUILD_DEPS=true; SELECTION_MADE=true ;;
        --docker) SELECT_DOCKER=true; SELECTION_MADE=true ;;
        --node) SELECT_NODE=true; SELECTION_MADE=true ;;
        --nvm-update) UPDATE_NVM=true; SELECTION_MADE=true ;;
        --pnpm) SELECT_PNPM=true; SELECTION_MADE=true ;;
        --bun) SELECT_BUN=true; SELECTION_MADE=true ;;
        --go) SELECT_GO=true; SELECTION_MADE=true ;;
        --rust) SELECT_RUST=true; SELECTION_MADE=true ;;
        --zig) SELECT_ZIG=true; SELECTION_MADE=true ;;
        --neovim) SELECT_NEOVIM=true; SELECTION_MADE=true ;;
        --tmux) SELECT_TMUX=true; SELECTION_MADE=true ;;
        --tmux-config) SELECT_TMUX=true; COPY_TMUX_CONF=true; SELECTION_MADE=true ;;
        -h|--help)
            print_usage
            exit 0
            ;;
        *)
            print_error "Unknown option: $arg"
            print_usage
            exit 1
            ;;
    esac
done

# Standalone runs offer every optional section; explicit flags narrow the prompts.
if [ "$AUTO_YES" = false ] && [ "$SELECTION_MADE" = false ]; then
    SELECT_ALL=true
fi

section_selected() {
    local selected="$1"
    [ "$SELECT_ALL" = true ] || [ "$selected" = true ]
}

confirm_package_action() {
    local answer
    [ "$AUTO_YES" = true ] && return 0
    read -r -p "$1 (y/n): " answer && [[ "$answer" =~ ^[Yy]$ ]]
}

tmux_config_enabled() {
    [ "$COPY_TMUX_CONF" = true ] || [ "$AUTO_YES" = false ]
}

if [ "$PREFLIGHT" = true ] || [ "${SETUP_RECHECK_PREFLIGHT:-0}" = 1 ]; then
    PREFLIGHT_HELPER="$(dirname -- "${BASH_SOURCE[0]}")/preflight.sh"
    if [ ! -r "$PREFLIGHT_HELPER" ]; then
        print_error "Preflight helper is missing or unreadable: $PREFLIGHT_HELPER"
        exit 1
    fi
    source "$PREFLIGHT_HELPER"
fi


# OS/package manager detection
OS_TYPE=""
PKG_INSTALL_CMD=""
PKG_UPDATE_CMD=""
PKG_UPGRADE_CMD=""
PKG_CLEAN_CMD=""
OS_ID=""
OS_NAME=""
OS_VERSION_ID=""

detect_os_package_manager() {
    if [ ! -f /etc/os-release ]; then
        return 1
    fi


    source /etc/os-release
    OS_ID="$ID"
    OS_NAME="$NAME"
    OS_VERSION_ID="$VERSION_ID"
    local version_major
    version_major=$(echo "$VERSION_ID" | cut -d. -f1)

    local sudo_prefix="sudo "
    if [ "$(id -u)" -eq 0 ]; then
        sudo_prefix=""
    fi

    if [ "$ID" = "ubuntu" ]; then
        if [ "$version_major" -lt 22 ]; then
            return 1
        fi
        OS_TYPE="ubuntu"
        PKG_INSTALL_CMD="${sudo_prefix}apt install -y"
        PKG_UPDATE_CMD="${sudo_prefix}apt update"
        PKG_UPGRADE_CMD="${sudo_prefix}apt upgrade -y"
        PKG_CLEAN_CMD="${sudo_prefix}apt clean"
        return 0
    fi

    if [[ "$ID" =~ ^(rhel|rocky|almalinux)$ ]]; then
        if [ "$version_major" -lt 9 ]; then
            return 1
        fi
        OS_TYPE="rhel"
        if command -v dnf &> /dev/null; then
            PKG_INSTALL_CMD="${sudo_prefix}dnf install -y"
            PKG_UPDATE_CMD="${sudo_prefix}dnf makecache"
            PKG_UPGRADE_CMD="${sudo_prefix}dnf upgrade -y"
            PKG_CLEAN_CMD="${sudo_prefix}dnf clean all"
        else
            PKG_INSTALL_CMD="${sudo_prefix}yum install -y"
            PKG_UPDATE_CMD="${sudo_prefix}yum makecache"
            PKG_UPGRADE_CMD="${sudo_prefix}yum upgrade -y"
            PKG_CLEAN_CMD="${sudo_prefix}yum clean all"
        fi
        return 0
    fi

    return 1
}

configure_dependency_package_lists() {
    if [ "$OS_TYPE" = "ubuntu" ]; then
        BASIC_LINUX_ESSENTIALS=(
            curl wget zip unzip less vim nano git git-lfs gh htop nvtop ripgrep shellcheck bubblewrap ffmpeg
        )
        CORE_BUILD_DEPENDENCIES=(
            build-essential gcc g++ make cmake pkg-config protobuf-compiler libclang-dev
            numactl libnuma-dev libhwloc-dev
            libssl-dev libffi-dev liblzma-dev libbz2-dev libreadline-dev libsqlite3-dev
            libncurses-dev zlib1g-dev
        )
    else
        BASIC_LINUX_ESSENTIALS=(
            curl wget zip unzip less vim-enhanced nano git git-lfs gh htop nvtop ripgrep ShellCheck bubblewrap ffmpeg
        )
        CORE_BUILD_DEPENDENCIES=(
            gcc gcc-c++ make cmake pkgconf-pkg-config protobuf-compiler clang-devel
            numactl numactl-devel hwloc-devel
            openssl-devel libffi-devel zlib-devel xz-devel bzip2-devel readline-devel
            ncurses-devel sqlite-devel
        )
    fi
}

ubuntu_codename() {
    local codename=""
    if [ -f /etc/os-release ]; then
        source /etc/os-release
        codename="${UBUNTU_CODENAME:-$VERSION_CODENAME}"
    fi
    printf '%s\n' "$codename"
}

docker_repository_arch() {
    if command -v dpkg &> /dev/null; then
        dpkg --print-architecture
    else
        uname -m
    fi
}

resolve_nvm_release_metadata() {
    local release_json="$1"
    local tag_pattern='"tag_name"[[:space:]]*:[[:space:]]*"(v[0-9]+\.[0-9]+\.[0-9]+)"'
    local draft_pattern='"draft"[[:space:]]*:[[:space:]]*false[[:space:]]*[,}]'
    local prerelease_pattern='"prerelease"[[:space:]]*:[[:space:]]*false[[:space:]]*[,}]'
    local release_tag=""

    NVM_LATEST_VERSION=""
    NVM_UPDATE_INSTALL_URL=""
    if [[ ! "$release_json" =~ $tag_pattern ]]; then
        return 1
    fi
    release_tag="${BASH_REMATCH[1]}"
    if [[ ! "$release_json" =~ $draft_pattern ]] || [[ ! "$release_json" =~ $prerelease_pattern ]]; then
        return 1
    fi

    # Use only a validated stable tag from the official release endpoint.
    NVM_LATEST_VERSION="${release_tag#v}"
    NVM_UPDATE_INSTALL_URL="https://raw.githubusercontent.com/nvm-sh/nvm/$release_tag/install.sh"
}

resolve_go_release_metadata() {
    local release_json="$1"
    local arch="$2"

    GO_VERSION="$(printf '%s\n' "$release_json" | sed -n 's/^[[:space:]]*"version": "\(go[^"]*\)",/\1/p' | head -n1)"
    if [ -z "$GO_VERSION" ]; then
        return 1
    fi

    GO_TARBALL="${GO_VERSION}.linux-${arch}.tar.gz"
    GO_SHA256="$(printf '%s\n' "$release_json" | awk -v filename="$GO_TARBALL" '
        index($0, "\"filename\": \"" filename "\"") { found=1; next }
        found && /"sha256":/ {
            sub(/^.*"sha256": "/, "")
            sub(/".*$/, "")
            print
            exit
        }
    ')"
    [ -n "$GO_SHA256" ]
}

resolve_zig_release_metadata() {
    local release_json="$1"
    local arch="$2"
    local platform="${arch}-linux"

    ZIG_VERSION="$(
        printf '%s\n' "$release_json" \
            | sed -nE '/^  "[0-9]+(\.[0-9]+)+": \{$/ { s/^  "([^"]+)".*/\1/; p; }' \
            | sort -V \
            | sed -n '$p'
    )"
    if [ -z "$ZIG_VERSION" ]; then
        return 1
    fi

    ZIG_ASSET_METADATA="$(
        printf '%s\n' "$release_json" | awk \
            -v version="$ZIG_VERSION" \
            -v platform="$platform" '
            $0 == "  \"" version "\": {" {
                in_version = 1
                next
            }
            in_version && $0 == "    \"" platform "\": {" {
                in_platform = 1
                next
            }
            in_platform && /"tarball":/ {
                tarball = $0
                sub(/^.*"tarball": "/, "", tarball)
                sub(/".*$/, "", tarball)
                next
            }
            in_platform && /"shasum":/ {
                shasum = $0
                sub(/^.*"shasum": "/, "", shasum)
                sub(/".*$/, "", shasum)
                print tarball, shasum
                exit
            }
        '
    )"
    read -r ZIG_DOWNLOAD_URL ZIG_SHA256 <<< "$ZIG_ASSET_METADATA"
    [ -n "$ZIG_DOWNLOAD_URL" ] && [ -n "$ZIG_SHA256" ]
}

node_archive_arch() {
    case "$(uname -m)" in
        x86_64|amd64) printf '%s\n' "x64" ;;
        aarch64|arm64) printf '%s\n' "arm64" ;;
        *) return 1 ;;
    esac
}

preflight_fetcher_available() {
    if preflight_can_fetch; then
        return 0
    fi
    if section_selected "$SELECT_BASIC_TOOLS"; then
        preflight_defer "$1 deferred until the basic tools step installs curl and wget"
    else
        preflight_error "$1 requires curl or wget; install one or select --basic-tools"
    fi
    return 1
}

preflight_check_url() {
    preflight_fetcher_available "$1" || return 0
    preflight_url "$1" "$2" || :
}

PREFLIGHT_FETCH_TEXT=""
preflight_fetch_metadata() {
    local label="$1"
    local url="$2"

    PREFLIGHT_FETCH_TEXT=""
    preflight_fetcher_available "$label" || return 1
    if ! PREFLIGHT_FETCH_TEXT="$(preflight_fetch "$url")"; then
        preflight_error "$label could not be retrieved; check network access and retry"
        return 1
    fi
    if [ -z "$PREFLIGHT_FETCH_TEXT" ]; then
        preflight_error "$label returned empty metadata"
        return 1
    fi
    return 0
}

preflight_check_package_candidate() {
    local pkg="$1"
    local package_manager=""
    local query_output=""

    if [ "$OS_TYPE" = "ubuntu" ]; then
        if [ "$(dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null)" = installed ]; then
            preflight_info "$pkg is already installed"
            return 0
        fi
        if ! command -v apt-cache &> /dev/null; then
            preflight_error "Cannot inspect candidate for $pkg: apt-cache is unavailable"
            return 1
        fi
        query_output="$(apt-cache policy "$pkg" 2>/dev/null || true)"
        if printf '%s\n' "$query_output" | awk '$1 == "Candidate:" && $2 != "(none)" { found=1 } END { exit !found }'; then
            preflight_info "$pkg candidate is available in current APT metadata"
        else
            preflight_defer "$pkg candidate was not confirmed; refresh APT metadata before installation"
        fi
        return 0
    fi

    if command -v dnf &> /dev/null; then
        package_manager="dnf"
    elif command -v yum &> /dev/null; then
        package_manager="yum"
    else
        preflight_error "Cannot inspect candidate for $pkg: dnf/yum is unavailable"
        return 1
    fi
    if rpm -q "$pkg" &> /dev/null; then
        preflight_info "$pkg is already installed"
        return 0
    fi
    query_output="$("$package_manager" --cacheonly list --available "$pkg" 2>&1 || true)"
    if printf '%s\n' "$query_output" | awk -v package="$pkg" '
        $1 == package || index($1, package ".") == 1 { found=1 }
        END { exit !found }
    '; then
        preflight_info "$pkg candidate is available in current package metadata"
    else
        preflight_defer "$pkg candidate was not confirmed; refresh package metadata before installation"
    fi
}

preflight_check_package_candidates() {
    local pkg
    for pkg in "$@"; do
        preflight_check_package_candidate "$pkg" || :
    done
}

preflight_check_disk() {
    local path="$1"
    local minimum_gb="$2"
    local available_kb
    local minimum_kb=$((minimum_gb * 1024 * 1024))

    available_kb="$(df -Pk "$path" 2>/dev/null | awk 'NR == 2 { print $4 }')"
    if [[ ! "$available_kb" =~ ^[0-9]+$ ]]; then
        preflight_error "Cannot determine free disk space for $path"
    elif [ "$available_kb" -lt "$minimum_kb" ]; then
        preflight_error "$path has $((available_kb / 1024 / 1024))GB free; at least ${minimum_gb}GB is required"
    else
        preflight_info "$path has at least ${minimum_gb}GB free"
    fi
}

preflight_check_user_paths() {
    if section_selected "$SELECT_NODE" || section_selected "$SELECT_GO" || section_selected "$SELECT_NEOVIM"; then
        preflight_writable "$CONFIG_HOME/.bashrc" || :
    fi
    preflight_writable /tmp || :

    if section_selected "$SELECT_NODE" || [ "$UPDATE_NVM" = true ]; then
        preflight_writable "${NVM_DIR:-$HOME/.nvm}" || :
    fi
    if section_selected "$SELECT_BUN"; then
        preflight_writable "$HOME/.bun" || :
    fi
    if section_selected "$SELECT_RUST"; then
        preflight_writable "$HOME/.cargo" || :
        preflight_writable "$HOME/.rustup" || :
    fi

    if [ "$(id -u)" -eq 0 ]; then
        preflight_writable /var || :
        if section_selected "$SELECT_GO"; then
            preflight_writable /usr/local || :
        fi
        if section_selected "$SELECT_NEOVIM" || section_selected "$SELECT_ZIG"; then
            preflight_writable /usr/local/bin || :
            preflight_writable /opt || :
        fi
        if section_selected "$SELECT_DOCKER"; then
            if [ "$OS_TYPE" = "ubuntu" ]; then
                preflight_writable /etc/apt/keyrings || :
                preflight_writable /etc/apt/sources.list.d || :
            else
                preflight_writable /etc/yum.repos.d || :
            fi
        fi
    else
        preflight_info "System install paths will be checked through sudo during installation"
    fi
}

preflight_check_docker() {
    local codename=""
    local arch=""
    local repo_url=""

    preflight_info "Checking Docker Engine prerequisites"
    if ! command -v systemctl &> /dev/null; then
        preflight_error "Docker installation requires systemctl"
    elif [ ! -d /run/systemd/system ] && [ "$(cat /proc/1/comm 2>/dev/null || true)" != "systemd" ]; then
        preflight_error "Docker installation starts a systemd service, but PID 1 is not systemd"
    else
        preflight_info "systemd service management is available for Docker"
    fi

    arch="$(docker_repository_arch 2>/dev/null || true)"
    if [ -z "$arch" ]; then
        preflight_error "Could not determine the Docker repository architecture"
    fi

    if [ "$OS_TYPE" = "ubuntu" ]; then
        codename="$(ubuntu_codename)"
        if [ -z "$codename" ]; then
            preflight_error "Could not determine the Ubuntu codename required by Docker's repository"
        else
            case "$arch" in
                amd64|arm64|armhf) ;;
                *) preflight_error "Docker's Ubuntu repository does not support architecture $arch" ;;
            esac
            repo_url="$DOCKER_UBUNTU_REPOSITORY_URL/dists/$codename/Release"
            preflight_check_url "Docker Ubuntu $codename repository metadata" "$repo_url"
            preflight_check_url "Docker Ubuntu signing key" "$DOCKER_UBUNTU_GPG_URL"
            if [ -n "$arch" ]; then
                preflight_check_url "Docker Ubuntu $codename $arch package metadata" \
                    "$DOCKER_UBUNTU_REPOSITORY_URL/dists/$codename/stable/binary-$arch/Packages.gz"
            fi
        fi
    elif [ "$OS_TYPE" = "rhel" ]; then
        case "$arch" in
            x86_64|aarch64|ppc64le|s390x) ;;
            *) preflight_error "Docker's RHEL repository does not support architecture $arch" ;;
        esac
        preflight_check_url "Docker RHEL repository definition" "$DOCKER_RHEL_REPOSITORY_URL"
    else
        preflight_error "Docker has no supported repository for this operating system"
    fi
    preflight_info "Docker packages will use the upstream repository configured by the selected Docker step"
}

preflight_check_nvm_update() {
    preflight_info "Checking latest stable nvm release"
    preflight_command curl "$planned_curl" || :
    if ! preflight_fetch_metadata "nvm release metadata" "$NVM_LATEST_RELEASE_URL"; then
        return 0
    fi
    if ! resolve_nvm_release_metadata "$PREFLIGHT_FETCH_TEXT"; then
        preflight_error "nvm release metadata does not identify a stable version"
        return 0
    fi
    preflight_info "Latest stable nvm release is $NVM_LATEST_VERSION"
    preflight_check_url "nvm $NVM_LATEST_VERSION installer" "$NVM_UPDATE_INSTALL_URL"
}

preflight_check_node() {
    local node_arch=""
    local node_index=""
    local node_version=""

    preflight_info "Checking Node.js 26 and nvm prerequisites"
    if [ ! -s "${NVM_DIR:-$HOME/.nvm}/nvm.sh" ] && ! command -v nvm >/dev/null 2>&1; then
        preflight_command curl "$planned_curl" || :
    fi
    preflight_check_url "nvm installer" "$NVM_INSTALL_URL"
    if ! preflight_fetch_metadata "Node.js release index" "$NODE_RELEASE_INDEX_URL"; then
        return 0
    fi
    node_index="$PREFLIGHT_FETCH_TEXT"
    node_version="$(printf '%s\n' "$node_index" | awk -F '\t' '$1 ~ /^v26\./ { print $1; exit }')"
    if [ -z "$node_version" ]; then
        preflight_error "Node.js 26 is not present in the upstream release index"
        return 0
    fi
    if ! node_arch="$(node_archive_arch)"; then
        preflight_error "Node.js 26 has no supported archive for architecture $(uname -m)"
        return 0
    fi
    preflight_check_url "Node.js $node_version $node_arch archive" \
        "https://nodejs.org/dist/$node_version/node-$node_version-linux-$node_arch.tar.xz"
}

preflight_check_pnpm() {
    preflight_info "Checking pnpm prerequisites"
    preflight_command curl "$planned_curl" || :
    preflight_check_url "pnpm installer" "$PNPM_INSTALL_URL"
    preflight_writable "$PNPM_INSTALL_HOME" || :
    preflight_writable "$PNPM_INSTALL_HOME/bin" || :
}

preflight_check_bun() {
    preflight_info "Checking Bun prerequisites"
    if ! command -v bun >/dev/null 2>&1 && [ ! -x "$HOME/.bun/bin/bun" ]; then
        preflight_command curl "$planned_curl" || :
    fi
    preflight_check_url "Bun installer" "$BUN_INSTALL_URL"
    preflight_writable "$HOME/.bun" || :
}

preflight_check_go() {
    local go_arch=""
    local go_json=""

    preflight_info "Checking Go release prerequisites"
    preflight_command curl "$planned_curl" || :
    case "$(uname -m)" in
        x86_64|amd64) go_arch="amd64" ;;
        aarch64|arm64) go_arch="arm64" ;;
        *) preflight_error "Go has no supported archive for architecture $(uname -m)"; return 0 ;;
    esac
    if ! preflight_fetch_metadata "Go release metadata" "$GO_RELEASE_INDEX_URL"; then
        return 0
    fi
    go_json="$PREFLIGHT_FETCH_TEXT"
    if ! resolve_go_release_metadata "$go_json" "$go_arch"; then
        preflight_error "Go release metadata has no ${go_arch} archive and checksum"
        return 0
    fi
    preflight_info "Latest Go release is $GO_VERSION"
    preflight_check_url "Go $GO_VERSION archive" "$GO_DOWNLOAD_BASE_URL/$GO_TARBALL"
    preflight_writable "$CONFIG_HOME/go" || :
}

preflight_check_rust() {
    preflight_info "Checking Rustup prerequisites"
    if ! command -v rustup >/dev/null 2>&1 && [ ! -x "$HOME/.cargo/bin/rustup" ]; then
        preflight_command curl "$planned_curl" || :
    fi
    preflight_check_url "Rustup installer" "$RUSTUP_INSTALL_URL"
    preflight_writable "$HOME/.cargo" || :
    preflight_writable "$HOME/.rustup" || :
}

preflight_check_zig() {
    local zig_arch=""
    local zig_json=""

    preflight_info "Checking Zig release prerequisites"
    case "$(uname -m)" in
        x86_64|amd64) zig_arch="x86_64" ;;
        aarch64|arm64) zig_arch="aarch64" ;;
        *) preflight_error "Zig has no supported archive for architecture $(uname -m)"; return 0 ;;
    esac
    preflight_command curl "$planned_curl" || :
    preflight_command xz 1 || :
    if [ "$OS_TYPE" = "ubuntu" ]; then
        preflight_check_package_candidates xz-utils
    else
        preflight_check_package_candidates xz
    fi
    if ! preflight_fetch_metadata "Zig release metadata" "$ZIG_INDEX_URL"; then
        return 0
    fi
    zig_json="$PREFLIGHT_FETCH_TEXT"
    if ! resolve_zig_release_metadata "$zig_json" "$zig_arch"; then
        preflight_error "Zig release metadata has no ${zig_arch}-linux archive and checksum"
        return 0
    fi
    preflight_info "Latest Zig release is $ZIG_VERSION"
    preflight_check_url "Zig $ZIG_VERSION archive" "$ZIG_DOWNLOAD_URL"
}

preflight_check_neovim() {
    local nvim_arch=""
    local asset=""
    local found=0

    preflight_info "Checking Neovim release prerequisites"
    if preflight_fetcher_available "Neovim archive checks"; then
        case "$(uname -m)" in
            x86_64|amd64) nvim_arch="x86_64" ;;
            aarch64|arm64) nvim_arch="arm64" ;;
            *) preflight_error "Neovim has no supported archive for architecture $(uname -m)" ;;
        esac
        if [ -n "$nvim_arch" ]; then
            if [ "$nvim_arch" = "x86_64" ]; then
                NEOVIM_ASSETS=("nvim-linux-x86_64.tar.gz" "nvim-linux64.tar.gz")
            else
                NEOVIM_ASSETS=("nvim-linux-arm64.tar.gz")
            fi
            for asset in "${NEOVIM_ASSETS[@]}"; do
                if preflight_probe_url "$NEOVIM_RELEASE_DOWNLOAD_URL/$asset"; then
                    preflight_info "Neovim archive $asset is reachable"
                    found=1
                    break
                fi
            done
            if [ "$found" -eq 0 ]; then
                preflight_error "No downloadable Neovim release archive matched architecture $nvim_arch"
            fi
        fi
    fi
}

preflight_check_tmux() {
    local tmux_config_source
    preflight_info "Checking tmux prerequisites"
    preflight_check_package_candidates tmux
    tmux_config_enabled || return 0
    tmux_config_source="$(dirname -- "${BASH_SOURCE[0]}")/../configs/.tmux.conf"
    if [ ! -r "$tmux_config_source" ]; then
        preflight_error "tmux configuration is missing: $tmux_config_source"
    fi
    preflight_writable "$HOME/.tmux.conf" || :
}

run_preflight() {
    local os_detected=0
    local planned_curl=0

    preflight_init "01_install_dependencies"
    if detect_os_package_manager; then
        os_detected=1
        preflight_info "Detected $OS_NAME $OS_VERSION_ID"
    else
        if [ ! -f /etc/os-release ]; then
            preflight_error "Cannot determine the operating system: /etc/os-release is missing"
        else
            preflight_error "Unsupported operating system or version: ${OS_ID:-unknown} ${OS_VERSION_ID:-unknown}"
        fi
    fi

    preflight_privileges || :
    if section_selected "$SELECT_BUILD_DEPS" || section_selected "$SELECT_SYSTEM_PACKAGES"; then
        preflight_check_disk /var 5
    fi
    if section_selected "$SELECT_GO" || section_selected "$SELECT_ZIG" || section_selected "$SELECT_NEOVIM"; then
        preflight_command tar 0 || :
        preflight_command mktemp 0 || :
        preflight_check_disk /tmp 1
    fi
    if section_selected "$SELECT_GO" || section_selected "$SELECT_ZIG"; then
        preflight_command sha256sum 0 || :
    fi
    if section_selected "$SELECT_ZIG" || section_selected "$SELECT_NEOVIM"; then
        preflight_command flock 0 || :
    fi
    preflight_check_user_paths

    if [ "$os_detected" -eq 1 ]; then
        configure_dependency_package_lists
        if [ "$OS_TYPE" = "ubuntu" ]; then
            preflight_command apt 0 || :
            if section_selected "$SELECT_BUILD_DEPS"; then
                preflight_command dpkg-query 0 || :
            fi
            if section_selected "$SELECT_DOCKER"; then
                preflight_command dpkg 0 || :
            fi
        else
            if command -v dnf &> /dev/null; then
                preflight_command dnf 0 || :
            else
                preflight_command yum 0 || :
            fi
            preflight_command rpm 0 || :
        fi
        if section_selected "$SELECT_BASIC_TOOLS"; then
            planned_curl=1
            preflight_check_package_candidates "${BASIC_LINUX_ESSENTIALS[@]}"
            if [ "$OS_TYPE" = ubuntu ]; then
                preflight_command flock 0 || :
                if [ -s /etc/ssl/certs/ca-certificates.crt ]; then
                    preflight_check_url "GitHub CLI signing key" "$GH_APT_URL/githubcli-archive-keyring.gpg"
                    preflight_check_url "GitHub CLI APT repository" "$GH_APT_URL/dists/stable/InRelease"
                    preflight_check_url "Git LFS signing key" "$GIT_LFS_KEY_URL"
                    preflight_check_url "Git LFS APT repository" "$GIT_LFS_APT_URL/dists/$(ubuntu_codename)/InRelease"
                else
                    preflight_defer "Checking upstream gh and git-lfs sources after Basic Tools installs CA certificates"
                fi
            fi
        fi
        if [ "$OS_TYPE" = "ubuntu" ] && section_selected "$SELECT_DOCKER"; then
            planned_curl=1
        fi
        if section_selected "$SELECT_BUILD_DEPS"; then
            preflight_check_package_candidates "${CORE_BUILD_DEPENDENCIES[@]}"
        fi
    fi

    if section_selected "$SELECT_DOCKER"; then preflight_check_docker || :; fi
    if [ "$UPDATE_NVM" = true ]; then preflight_check_nvm_update || :; fi
    if section_selected "$SELECT_NODE"; then preflight_check_node || :; fi
    if section_selected "$SELECT_PNPM"; then preflight_check_pnpm || :; fi
    if section_selected "$SELECT_BUN"; then preflight_check_bun || :; fi
    if section_selected "$SELECT_GO"; then preflight_check_go || :; fi
    if section_selected "$SELECT_RUST"; then preflight_check_rust || :; fi
    if section_selected "$SELECT_ZIG"; then preflight_check_zig || :; fi
    if section_selected "$SELECT_NEOVIM"; then preflight_check_neovim || :; fi
    if section_selected "$SELECT_TMUX"; then preflight_check_tmux || :; fi

    preflight_finish
}
if [ "$PREFLIGHT" = true ]; then
    run_preflight
    exit $?
fi


print_info "Initialization Script for Development Environment"
echo ""

print_info "Checking OS version..."
if ! detect_os_package_manager; then
    if [ ! -f /etc/os-release ]; then
        print_error "Cannot determine OS version. /etc/os-release not found."
    elif [ "$OS_ID" = "ubuntu" ]; then
        print_error "This script requires Ubuntu 22.04 or newer. Detected: $OS_ID $OS_VERSION_ID"
    elif [[ "$OS_ID" =~ ^(rhel|rocky|almalinux)$ ]]; then
        print_error "This script requires RHEL/Rocky/AlmaLinux 9 or newer. Detected: $OS_ID $OS_VERSION_ID"
    else
        print_error "Unsupported OS. This script supports Ubuntu 22.04+ and RHEL/Rocky/AlmaLinux 9+. Detected: $OS_ID $OS_VERSION_ID"
    fi
    exit 1
fi

configure_dependency_package_lists

if [ "$OS_TYPE" = "ubuntu" ]; then
    print_info "✓ Ubuntu $OS_VERSION_ID detected"
else
    print_info "✓ $OS_NAME $OS_VERSION_ID detected"
fi

if (( EUID != 0 )) && ! command -v sudo >/dev/null 2>&1; then
    print_error "sudo is required but not installed. Run this script as root or install sudo manually."
    exit 1
fi

# Repair conflicting legacy Docker sources before the first apt command.
if [ "$OS_TYPE" = ubuntu ] && [ -e /etc/apt/sources.list.d/docker.sources ]; then
    remove_legacy_docker_apt_source || exit 1
fi

print_info "Refreshing the package index..."
if ! $PKG_UPDATE_CMD; then
    print_error "Failed to refresh the package index"
    exit 1
fi
ensure_sudo_installed

if section_selected "$SELECT_SYSTEM_PACKAGES" && confirm_package_action "Upgrade system packages? This may take a while."; then
    print_info "Upgrading system packages..."
    if ! $PKG_UPGRADE_CMD; then
        print_error "Failed to upgrade system packages"
        exit 1
    fi
    print_info "✓ System packages upgraded"
fi

# Keep this transaction scoped to Basic Tools. A regular APT upgrade respects the holds.
install_basic_tools() (
    if [ "$OS_TYPE" != ubuntu ]; then
        $PKG_INSTALL_CMD "${BASIC_LINUX_ESSENTIALS[@]}"
        return $?
    fi

    local work arch suite previous_holds package version configured_sources
    local gh_key=githubcli-archive-keyring.gpg lfs_key=github_git-lfs-archive-keyring.asc
    local -a packages=() holds_to_restore=() repo_options=()
    local -A publishers=([gh]="$GH_APT_URL" [git-lfs]="$GIT_LFS_APT_URL")
    if ! command -v curl >/dev/null || [ ! -s /etc/ssl/certs/ca-certificates.crt ]; then
        $PKG_INSTALL_CMD ca-certificates curl || return 1
    fi

    exec 9</etc/apt/sources.list.d || return 1
    flock -x 9 || return 1
    work="$(mktemp -d /tmp/basic-tools.XXXXXXXX)" || return 1
    trap '
        rm -rf -- "$work"
        if (( ${#holds_to_restore[@]} )); then
            sudo apt-mark hold "${holds_to_restore[@]}" || exit 1
        fi
    ' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    trap 'exit 129' HUP

    arch="$(dpkg --print-architecture)" || return 1
    suite="$(ubuntu_codename)" && [ -n "$suite" ] || return 1
    print_info "Fetching signed APT metadata for GitHub CLI and Git LFS ($suite/$arch)..."
    curl -fsSL "$GH_APT_URL/$gh_key" -o "$work/$gh_key" || return 1
    curl -fsSL "$GIT_LFS_KEY_URL" -o "$work/$lfs_key" || return 1
    printf 'deb [arch=%s signed-by=/etc/apt/keyrings/%s] %s stable main\n' "$arch" "$gh_key" "$GH_APT_URL" > "$work/github-cli.list" || return 1
    printf 'deb [arch=%s signed-by=/etc/apt/keyrings/%s] %s %s main\n' "$arch" "$lfs_key" "$GIT_LFS_APT_URL" "$suite" > "$work/github_git-lfs.list" || return 1

    # Verify both feeds before enabling either. Refresh only their indexes and keep Ubuntu's lists.
    sed "s|signed-by=/etc/apt/keyrings/|signed-by=$work/|g" "$work/github-cli.list" "$work/github_git-lfs.list" > "$work/vendors.list" || return 1
    chmod 0755 "$work" && chmod 0644 "$work"/* || return 1
    repo_options=(-o "Dir::Etc::sourcelist=$work/vendors.list" -o 'Dir::Etc::sourceparts=-')
    sudo apt-get "${repo_options[@]}" -o APT::Get::List-Cleanup=false -o APT::Update::Error-Mode=any update || return 1

    for package in "${BASIC_LINUX_ESSENTIALS[@]}"; do
        if [[ -n ${publishers[$package]:-} ]]; then
            version=$(LC_ALL=C apt-cache "${repo_options[@]}" madison "$package" |
                awk -v repo="${publishers[$package]}" '$5 == repo {print $3; exit}')
            if [ -z "$version" ]; then
                print_error "No upstream $package package for $suite/$arch"
                return 1
            fi
            package="$package=$version"
        fi
        packages+=("$package")
    done

    # Reuse an existing source even if its filename or Signed-By setting differs.
    configured_sources=$(apt-get indextargets --format "\$(BASE_URI)" \
        'Created-By: Packages' "Architecture: $arch" 'Component: main') || return 1
    sudo install -d -m 0755 /etc/apt/keyrings || return 1
    sudo install -C -m 0644 -t /etc/apt/keyrings "$work/$gh_key" "$work/$lfs_key" || return 1
    if ! grep -Fxq "$GH_APT_URL/dists/stable/" <<< "$configured_sources"; then
        sudo install -C -m 0644 -t /etc/apt/sources.list.d "$work/github-cli.list" || return 1
    fi
    if ! grep -Fxq "$GIT_LFS_APT_URL/dists/$suite/" <<< "$configured_sources"; then
        sudo install -C -m 0644 -t /etc/apt/sources.list.d "$work/github_git-lfs.list" || return 1
    fi

    previous_holds="$(apt-mark showhold gh git-lfs)" || return 1
    if [ -n "$previous_holds" ]; then
        mapfile -t holds_to_restore <<< "$previous_holds"
        sudo apt-mark unhold "${holds_to_restore[@]}" || return 1
    fi
    $PKG_INSTALL_CMD "${packages[@]}" || return 1
    holds_to_restore=(gh git-lfs)
)

if section_selected "$SELECT_BASIC_TOOLS" && confirm_package_action "Install basic Linux essentials (${BASIC_LINUX_ESSENTIALS[*]})?"; then
    print_info "Installing basic Linux essentials..."
    if ! install_basic_tools; then
        print_error "Failed to install basic Linux essentials"
        exit 1
    fi
    print_info "✓ Basic Linux essentials installed"
fi

install_build_dependencies() {
    local pkg available_space gcc_version
    local -a missing=()

    print_info "Checking core/build dependencies..."
    for pkg in "${CORE_BUILD_DEPENDENCIES[@]}"; do
        if [ "$OS_TYPE" = ubuntu ]; then
            if [ "$(dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null)" = installed ]; then
                continue
            fi
        elif rpm -q "$pkg" >/dev/null 2>&1; then
            continue
        fi
        missing+=("$pkg")
    done

    if (( ${#missing[@]} == 0 )); then
        print_info "All core/build dependencies already installed."
        return 0
    fi
    print_warning "Missing core/build dependencies: ${missing[*]}"
    if ! confirm_package_action "Install missing core/build dependencies?"; then
        print_info "Skipped installing core/build dependencies"
        return 0
    fi

    available_space=$(df -BG /var | awk 'NR==2 {sub(/G$/, "", $4); print $4}')
    if [ "$available_space" -lt 5 ]; then
        print_error "At least 5GB free on /var is required; ${available_space}GB available"
        print_info "Free up space with: $PKG_CLEAN_CMD"
        return 1
    fi
    if [ "$available_space" -lt 10 ] && confirm_package_action "Only ${available_space}GB free on /var. Clean the package cache?"; then
        $PKG_CLEAN_CMD
    fi

    print_info "Installing missing core/build dependencies..."
    if ! $PKG_INSTALL_CMD "${missing[@]}"; then
        print_error "Failed to install some core/build dependencies"
        return 1
    fi
    print_info "✓ Core/build dependencies installed"

    if [ "$OS_TYPE" = ubuntu ] && command -v gcc >/dev/null; then
        gcc_version=$(gcc -dumpversion | cut -d. -f1)
        if ! command -v "g++-$gcc_version" >/dev/null && confirm_package_action "Install g++-$gcc_version to match gcc-$gcc_version?"; then
            $PKG_INSTALL_CMD "g++-$gcc_version" || return 1
            if confirm_package_action "Set g++-$gcc_version as default g++ compiler?"; then
                sudo update-alternatives --install /usr/bin/g++ g++ "/usr/bin/g++-$gcc_version" 100 || return 1
            fi
        fi
    fi
}

if section_selected "$SELECT_BUILD_DEPS"; then
    install_build_dependencies || exit 1
fi

if [ "${SETUP_RECHECK_PREFLIGHT:-0}" = 1 ]; then
    print_info "Rechecking deferred prerequisites after core/basic packages..."
    # Core tools and package indexes now exist; no unresolved source/package
    # check may be carried past this boundary into optional installations.
    if ! run_preflight || (( ${#PREFLIGHT_DEFERRED[@]} )); then
        print_error "Deferred prerequisite checks did not resolve; refusing to start optional installers"
        exit 1
    fi
fi


# Install Docker Engine; Ubuntu follows https://docs.docker.com/engine/install/ubuntu/
if section_selected "$SELECT_DOCKER"; then
    if [ "$AUTO_YES" = true ]; then
        INSTALL_DOCKER="y"
    else
        read -r -p "Install Docker Engine? (y/n): " INSTALL_DOCKER
    fi

    if [[ "$INSTALL_DOCKER" =~ ^[Yy]$ ]]; then
        if [ "$OS_TYPE" = "ubuntu" ]; then
            if ! remove_legacy_docker_apt_source; then
                exit 1
            fi

            print_info "Removing conflicting Ubuntu container packages..."
            if ! sudo apt remove -y $(dpkg --get-selections docker.io docker-compose docker-compose-v2 docker-doc docker-buildx podman-docker containerd runc | cut -f1); then
                print_error "Failed to remove conflicting Ubuntu container packages"
                exit 1
            fi

            print_info "Installing Docker repository prerequisites..."
            if ! sudo apt install -y ca-certificates curl; then
                print_error "Failed to install Docker repository prerequisites"
                exit 1
            fi

            if ! sudo install -m 0755 -d /etc/apt/keyrings; then
                print_error "Failed to create /etc/apt/keyrings"
                exit 1
            fi

            print_info "Installing Docker repository signing key..."
            if ! sudo curl -fsSL "$DOCKER_UBUNTU_GPG_URL" -o /etc/apt/keyrings/docker.asc; then
                print_error "Failed to download Docker repository signing key"
                exit 1
            fi
            if ! sudo chmod a+r /etc/apt/keyrings/docker.asc; then
                print_error "Failed to set Docker signing key permissions"
                exit 1
            fi

            print_info "Configuring the Docker APT repository..."
            if ! sudo tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: $DOCKER_UBUNTU_REPOSITORY_URL
Suites: $(ubuntu_codename)
Components: stable
Architectures: $(docker_repository_arch)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
            then
                print_error "Failed to configure the Docker APT repository"
                exit 1
            fi

            if ! sudo apt update; then
                print_error "Failed to update package metadata for the Docker repository"
                exit 1
            fi

            print_info "Installing Docker Engine..."
            if ! sudo apt install -y "${DOCKER_PACKAGES[@]}"; then
                print_error "Failed to install Docker Engine"
                exit 1
            fi

            print_info "Starting Docker service..."
            if ! sudo systemctl start docker; then
                print_error "Failed to start the Docker service"
                exit 1
            fi

            print_info "Enabling Docker service at boot..."
            if ! sudo systemctl enable docker; then
                print_error "Failed to enable the Docker service"
                exit 1
            fi
        else
            if ! command -v dnf &> /dev/null; then
                print_error "dnf is required to install Docker Engine on RHEL-compatible systems"
                exit 1
            fi

            print_info "Removing conflicting RHEL container packages..."
            if ! sudo dnf remove -y \
                docker \
                docker-client \
                docker-client-latest \
                docker-common \
                docker-latest \
                docker-latest-logrotate \
                docker-logrotate \
                docker-engine \
                podman \
                runc; then
                print_error "Failed to remove conflicting RHEL container packages"
                exit 1
            fi

            if ! sudo dnf -y install dnf-plugins-core; then
                print_error "Failed to install dnf-plugins-core"
                exit 1
            fi

            if ! sudo dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo; then
                print_error "Failed to configure the Docker RHEL repository"
                exit 1
            fi

            print_info "Installing Docker Engine..."
            if ! sudo dnf install -y "${DOCKER_PACKAGES[@]}"; then
                print_error "Failed to install Docker Engine"
                exit 1
            fi

            if ! sudo systemctl enable --now docker; then
                print_error "Failed to enable and start the Docker service"
                exit 1
            fi
        fi

        print_info "✓ Docker Engine installed"
    else
        print_info "Skipped Docker Engine installation"
    fi
fi

echo ""

# Install Node.js 26 through nvm, installing nvm first when needed

load_nvm() {
    export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
    if [ -s "$NVM_DIR/nvm.sh" ]; then
        . "$NVM_DIR/nvm.sh"
    fi
    command -v nvm &> /dev/null
}

update_nvm() {
    local current_version=""
    local release_json=""
    local install_answer="n"

    if ! command -v curl &> /dev/null; then
        print_error "curl not found - install basic Linux essentials before updating nvm"
        return 1
    fi
    if load_nvm; then
        current_version="$(nvm --version 2>/dev/null)"
        if [[ ! "$current_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
            print_error "Could not determine the installed nvm version; refusing to replace it"
            return 1
        fi
    fi

    print_info "Checking latest stable nvm release..."
    if ! release_json="$(curl -q -fsSL --connect-timeout 10 --max-time 60 "$NVM_LATEST_RELEASE_URL")"; then
        print_error "Could not retrieve the latest nvm release; check network access/GitHub rate limits and retry"
        return 1
    fi
    if ! resolve_nvm_release_metadata "$release_json"; then
        print_error "nvm release metadata does not identify a stable version"
        return 1
    fi

    if [ -n "$current_version" ]; then
        print_info "Installed nvm: $current_version; latest stable: $NVM_LATEST_VERSION"
        if [ "$(printf '%s\n' "$current_version" "$NVM_LATEST_VERSION" | sort -V | tail -n1)" = "$current_version" ]; then
            print_info "nvm is already current or newer; skipping update"
            return 0
        fi
    fi

    if [ "$AUTO_YES" = true ]; then
        install_answer="y"
    else
        read -r -p "Install/update nvm to $NVM_LATEST_VERSION? (y/n): " install_answer
    fi
    if [[ ! "$install_answer" =~ ^[Yy]$ ]]; then
        print_info "Skipped nvm installation/update"
        return 0
    fi

    print_info "Installing/updating nvm to $NVM_LATEST_VERSION..."
    # Pin the discovered release and leave Node installation to --node.
    if ! (set -o pipefail; curl -q -fsSL --connect-timeout 10 --max-time 60 "$NVM_UPDATE_INSTALL_URL" | NVM_INSTALL_VERSION="v$NVM_LATEST_VERSION" NODE_VERSION="" bash); then
        print_error "Failed to install or update nvm"
        return 1
    fi
    if ! load_nvm || [ "$(nvm --version 2>/dev/null)" != "$NVM_LATEST_VERSION" ]; then
        print_error "nvm installation verification failed: expected $NVM_LATEST_VERSION"
        return 1
    fi
    print_info "✓ nvm ready: $NVM_LATEST_VERSION"
}

if [ "$UPDATE_NVM" = true ]; then
    update_nvm || exit 1
fi

if section_selected "$SELECT_NODE"; then
    NVM_AVAILABLE=false
    if load_nvm; then
        NVM_AVAILABLE=true
    fi

    if [ "$AUTO_YES" = true ]; then
        INSTALL_NODE="y"
    elif [ "$NVM_AVAILABLE" = true ]; then
        read -r -p "Install/update Node.js 26 with nvm? (y/n): " INSTALL_NODE
    else
        read -r -p "Install nvm and Node.js 26? (y/n): " INSTALL_NODE
    fi

    if [[ "$INSTALL_NODE" =~ ^[Yy]$ ]]; then
        if [ "$NVM_AVAILABLE" = false ]; then
            if ! command -v curl &> /dev/null; then
                print_error "curl not found - install basic Linux essentials before installing Node.js"
                exit 1
            fi

            print_info "Installing nvm..."
            if ! (set -o pipefail; curl -fsSL -o- "$NVM_INSTALL_URL" | bash); then
                print_error "Failed to install nvm"
                exit 1
            fi

            if ! load_nvm; then
                print_error "nvm installation completed, but nvm could not be loaded"
                exit 1
            fi

            NVM_VERSION="$(nvm --version 2>/dev/null)"
            print_info "✓ nvm ready: $NVM_VERSION"
        fi

        CURRENT_NVM_NODE="$(nvm current 2>/dev/null || true)"
        print_info "Installing/updating Node.js 26..."
        if ! nvm install 26; then
            print_error "Failed to install or update Node.js 26"
            exit 1
        fi

        UPDATED_NVM_NODE="$(nvm current 2>/dev/null || true)"
        if [ -n "$CURRENT_NVM_NODE" ] && [ "$CURRENT_NVM_NODE" != "none" ] && [ "$CURRENT_NVM_NODE" != "system" ] && [ "$CURRENT_NVM_NODE" != "$UPDATED_NVM_NODE" ]; then
            print_info "Reinstalling global npm packages from $CURRENT_NVM_NODE..."
            if ! nvm reinstall-packages "$CURRENT_NVM_NODE"; then
                print_warning "Could not reinstall global npm packages from $CURRENT_NVM_NODE"
            fi
        fi

        if ! nvm alias default 26; then
            print_error "Failed to set Node.js 26 as the nvm default"
            exit 1
        fi

        BASHRC_PATH="$CONFIG_HOME/.bashrc"
        if [ ! -f "$BASHRC_PATH" ]; then
            if ! touch "$BASHRC_PATH" 2>/dev/null; then
                if ! sudo touch "$BASHRC_PATH" || ! sudo chown "$CONFIG_OWNER_USER:$CONFIG_OWNER_GROUP" "$BASHRC_PATH"; then
                    print_error "Failed to create $BASHRC_PATH"
                    exit 1
                fi
            fi
        fi

        if ! sed -i '/# nvm default Node version (added by 01_install_dependencies.sh)/,/^# End nvm default Node version/d' "$BASHRC_PATH" 2>/dev/null; then
            if ! sudo sed -i '/# nvm default Node version (added by 01_install_dependencies.sh)/,/^# End nvm default Node version/d' "$BASHRC_PATH" ||
                ! sudo chown "$CONFIG_OWNER_USER:$CONFIG_OWNER_GROUP" "$BASHRC_PATH"; then
                print_error "Failed to update $BASHRC_PATH"
                exit 1
            fi
        fi

        if [ -w "$BASHRC_PATH" ]; then
            if ! cat >> "$BASHRC_PATH" <<'EOF'
# nvm default Node version (added by 01_install_dependencies.sh)
nvm use default >/dev/null 2>&1
hash -r 2>/dev/null || true
# End nvm default Node version
EOF
            then
                print_error "Failed to append nvm default block to $BASHRC_PATH"
                exit 1
            fi
        else
            if ! sudo tee -a "$BASHRC_PATH" > /dev/null <<'EOF'
# nvm default Node version (added by 01_install_dependencies.sh)
nvm use default >/dev/null 2>&1
hash -r 2>/dev/null || true
# End nvm default Node version
EOF
            then
                print_error "Failed to append nvm default block to $BASHRC_PATH"
                exit 1
            fi
            if ! sudo chown "$CONFIG_OWNER_USER:$CONFIG_OWNER_GROUP" "$BASHRC_PATH"; then
                print_error "Failed to set ownership on $BASHRC_PATH"
                exit 1
            fi
        fi
        print_info "✓ nvm default Node version block updated in $BASHRC_PATH"

        nvm use default
        hash -r 2>/dev/null || true

        NODE_VERSION="$(node -v 2>/dev/null)"
        if [[ "$NODE_VERSION" != v26.* ]]; then
            print_error "Node.js installation verification failed: expected v26, got ${NODE_VERSION:-no version}"
            exit 1
        fi

        print_info "✓ Node.js ready: $NODE_VERSION"
    else
        print_info "Skipped Node.js installation/update"
    fi
fi

echo ""
# Install pnpm
if section_selected "$SELECT_PNPM"; then
    PNPM_ALREADY_AVAILABLE=false
    if command -v pnpm &> /dev/null; then
        PNPM_ALREADY_AVAILABLE=true
    fi

    if [ "$AUTO_YES" = true ]; then
        INSTALL_PNPM="y"
    elif [ "$PNPM_ALREADY_AVAILABLE" = true ]; then
        read -r -p "Update pnpm to the latest stable version? (y/n): " INSTALL_PNPM
    else
        read -r -p "Install pnpm? (y/n): " INSTALL_PNPM
    fi

    if [[ "$INSTALL_PNPM" =~ ^[Yy]$ ]]; then
        if ! command -v curl &> /dev/null; then
            print_error "curl not found - install basic Linux essentials before installing pnpm"
            exit 1
        fi

        print_info "Installing/updating pnpm..."
        export PNPM_HOME="$PNPM_INSTALL_HOME"
        if (set -o pipefail; curl -fsSL "$PNPM_INSTALL_URL" | sh -); then
            PNPM_BIN_DIR="$PNPM_HOME/bin"
            if [ ! -e "$PNPM_BIN_DIR/pnpm" ] && [ ! -L "$PNPM_BIN_DIR/pnpm" ] &&
               [ -x "$PNPM_HOME/pnpm" ]; then
                PNPM_BIN_DIR="$PNPM_HOME"
            fi
            export PATH="$PNPM_BIN_DIR:$PATH"
            hash -r 2>/dev/null || true

            if PNPM_VERSION="$("$PNPM_BIN_DIR/pnpm" --version)" && [ -n "$PNPM_VERSION" ]; then
                print_info "✓ pnpm ready: $PNPM_VERSION"
            else
                print_error "pnpm at $PNPM_BIN_DIR/pnpm failed its version check"
                [ -z "$PNPM_VERSION" ] || printf '%s\n' "$PNPM_VERSION" >&2
                exit 1
            fi
        else
            print_error "Failed to install or update pnpm"
            exit 1
        fi
    else
        print_info "Skipped pnpm installation/update"
    fi
fi

echo ""

# Install Bun
if [ -d "$HOME/.bun/bin" ]; then
    export BUN_INSTALL="$HOME/.bun"
    export PATH="$BUN_INSTALL/bin:$PATH"
fi

if ! section_selected "$SELECT_BUN"; then
    :
elif command -v bun &> /dev/null; then
    if [ "$AUTO_YES" = true ]; then
        UPDATE_BUN="y"
    else
        read -p "Update Bun to the latest stable version? (y/n): " UPDATE_BUN
    fi

    if [[ "$UPDATE_BUN" =~ ^[Yy]$ ]]; then
        print_info "Updating Bun..."
        if bun upgrade; then
            BUN_VERSION="$(bun --version 2>/dev/null || true)"
            if [ -n "$BUN_VERSION" ]; then
                print_info "✓ Bun ready: $BUN_VERSION"
            else
                print_error "Bun upgrade completed, but Bun is not runnable in this shell"
                exit 1
            fi
        else
            print_error "Failed to update Bun"
            exit 1
        fi
    else
        print_info "Skipped Bun update"
    fi
else
    if [ "$AUTO_YES" = true ]; then
        INSTALL_BUN="y"
    else
        read -p "Install Bun JavaScript runtime? (y/n): " INSTALL_BUN
    fi

    if [[ "$INSTALL_BUN" =~ ^[Yy]$ ]]; then
        if ! command -v curl &> /dev/null; then
            print_error "curl not found - install basic Linux essentials before installing Bun"
            exit 1
        fi

        print_info "Installing Bun..."
        if (set -o pipefail; curl -fsSL "$BUN_INSTALL_URL" | bash); then
            export BUN_INSTALL="$HOME/.bun"
            export PATH="$BUN_INSTALL/bin:$PATH"
            print_info "✓ Bun installed"

            BUN_VERSION="$(bun --version 2>/dev/null || true)"
            if [ -n "$BUN_VERSION" ]; then
                print_info "Bun version: $BUN_VERSION"
            else
                print_error "Bun installer completed, but Bun is not runnable in this shell"
                exit 1
            fi
        else
            print_error "Failed to install Bun"
            exit 1
        fi
    else
        print_info "Skipped Bun installation"
    fi
fi

echo ""

# Install Go
if ! command -v go &> /dev/null && [ -x /usr/local/go/bin/go ]; then
    export PATH="/usr/local/go/bin:$PATH"
fi

GO_ALREADY_AVAILABLE=false
if command -v go &> /dev/null; then
    GO_ALREADY_AVAILABLE=true
fi

if ! section_selected "$SELECT_GO"; then
    INSTALL_GO="n"
elif [ "$AUTO_YES" = true ]; then
    INSTALL_GO="y"
elif [ "$GO_ALREADY_AVAILABLE" = true ]; then
    read -r -p "Update Go to the latest stable version? (y/n): " INSTALL_GO
else
    read -r -p "Install Go latest stable version? (y/n): " INSTALL_GO
fi

GO_PATHS_READY=false
if [[ "$INSTALL_GO" =~ ^[Yy]$ ]]; then
    if ! command -v curl &> /dev/null; then
        print_error "curl not found - install basic Linux essentials before installing Go"
        exit 1
    fi

    if ! command -v tar &> /dev/null; then
        print_error "tar not found - install basic Linux essentials before installing Go"
        exit 1
    fi

    if ! command -v sha256sum &> /dev/null; then
        print_error "sha256sum not found - install coreutils before installing Go"
        exit 1
    fi

    GO_UNAME_ARCH="$(uname -m)"
    case "$GO_UNAME_ARCH" in
        x86_64|amd64) GO_ARCH="amd64" ;;
        aarch64|arm64) GO_ARCH="arm64" ;;
        *) print_error "Unsupported Go architecture: $GO_UNAME_ARCH"; exit 1 ;;
    esac

    print_info "Resolving latest stable Go release..."
    if ! GO_RELEASE_JSON="$(curl -fsSL "$GO_RELEASE_INDEX_URL")"; then
        print_error "Failed to retrieve the Go release index"
        exit 1
    fi
    if ! resolve_go_release_metadata "$GO_RELEASE_JSON" "$GO_ARCH"; then
        print_error "Failed to resolve latest Go version or checksum for $GO_ARCH"
        exit 1
    fi

    CURRENT_GO_VERSION="$(go version 2>/dev/null | awk '{print $3}')"
    if [ "$CURRENT_GO_VERSION" = "$GO_VERSION" ]; then
        print_info "Go is already at latest stable version: $GO_VERSION"
        GO_PATHS_READY=true
    else
        TMP_DIR="$(mktemp -d /tmp/go-install.XXXXXX)"
        print_info "Downloading $GO_TARBALL..."
        if curl -fL "$GO_DOWNLOAD_BASE_URL/$GO_TARBALL" -o "$TMP_DIR/$GO_TARBALL"; then
            print_info "Verifying $GO_TARBALL..."
            if (cd "$TMP_DIR" && printf '%s  %s\n' "$GO_SHA256" "$GO_TARBALL" | sha256sum -c -); then
                print_info "Installing Go to /usr/local/go..."
                sudo rm -rf /usr/local/go
                if sudo tar -C /usr/local -xzf "$TMP_DIR/$GO_TARBALL"; then
                    export PATH="/usr/local/go/bin:$PATH"
                    export GOPATH="${GOPATH:-$CONFIG_HOME/go}"
                    export PATH="$PATH:$GOPATH/bin"
                    print_info "✓ Go installed"
                    GO_VERSION_OUTPUT="$(go version 2>/dev/null)"
                    if [ -z "$GO_VERSION_OUTPUT" ]; then
                        print_error "Go archive extracted, but Go is not runnable"
                        rm -rf "$TMP_DIR"
                        exit 1
                    fi
                    print_info "$GO_VERSION_OUTPUT"
                    GO_PATHS_READY=true
                else
                    print_error "Failed to extract Go archive"
                    rm -rf "$TMP_DIR"
                    exit 1
                fi
            else
                print_error "Go archive checksum verification failed"
                rm -rf "$TMP_DIR"
                exit 1
            fi
        else
            print_error "Failed to download Go"
            rm -rf "$TMP_DIR"
            exit 1
        fi

        rm -rf "$TMP_DIR"
    fi
else
    print_info "Skipped Go installation/update"
fi

if [ "$GO_PATHS_READY" = true ]; then
    BASHRC_PATH="$CONFIG_HOME/.bashrc"
    if [ ! -f "$BASHRC_PATH" ]; then
        if ! touch "$BASHRC_PATH" 2>/dev/null; then
            if ! sudo touch "$BASHRC_PATH" || ! sudo chown "$CONFIG_OWNER_USER:$CONFIG_OWNER_GROUP" "$BASHRC_PATH"; then
                print_error "Failed to create $BASHRC_PATH"
                exit 1
            fi
        fi
    fi

    if ! sed -i '/# Go paths (added by 01_install_dependencies.sh)/,/^# End Go paths/d' "$BASHRC_PATH" 2>/dev/null; then
        if ! sudo sed -i '/# Go paths (added by 01_install_dependencies.sh)/,/^# End Go paths/d' "$BASHRC_PATH" ||
            ! sudo chown "$CONFIG_OWNER_USER:$CONFIG_OWNER_GROUP" "$BASHRC_PATH"; then
            print_error "Failed to update $BASHRC_PATH"
            exit 1
        fi
    fi

    if [ -w "$BASHRC_PATH" ]; then
        if ! cat >> "$BASHRC_PATH" <<'EOF'
# Go paths (added by 01_install_dependencies.sh)
case ":$PATH:" in
    *":/usr/local/go/bin:"*) ;;
    *) export PATH="/usr/local/go/bin:$PATH" ;;
esac
export GOPATH="${GOPATH:-$HOME/go}"
case ":$PATH:" in
    *":$GOPATH/bin:"*) ;;
    *) export PATH="$PATH:$GOPATH/bin" ;;
esac
# End Go paths
EOF
        then
            print_error "Failed to append Go paths to $BASHRC_PATH"
            exit 1
        fi
    else
        if ! sudo tee -a "$BASHRC_PATH" > /dev/null <<'EOF'
# Go paths (added by 01_install_dependencies.sh)
case ":$PATH:" in
    *":/usr/local/go/bin:"*) ;;
    *) export PATH="/usr/local/go/bin:$PATH" ;;
esac
export GOPATH="${GOPATH:-$HOME/go}"
case ":$PATH:" in
    *":$GOPATH/bin:"*) ;;
    *) export PATH="$PATH:$GOPATH/bin" ;;
esac
# End Go paths
EOF
        then
            print_error "Failed to append Go paths to $BASHRC_PATH"
            exit 1
        fi
        if ! sudo chown "$CONFIG_OWNER_USER:$CONFIG_OWNER_GROUP" "$BASHRC_PATH"; then
            print_error "Failed to set ownership on $BASHRC_PATH"
            exit 1
        fi
    fi

    print_info "✓ Go paths updated in $BASHRC_PATH"
fi

echo ""

# Install Rustup
if ! command -v rustup &> /dev/null && [ -f "$HOME/.cargo/env" ]; then
    . "$HOME/.cargo/env"
fi

if ! section_selected "$SELECT_RUST"; then
    :
elif command -v rustup &> /dev/null; then
    if [ "$AUTO_YES" = true ]; then
        UPDATE_RUSTUP="y"
    else
        read -p "Update Rust toolchains with rustup? (y/n): " UPDATE_RUSTUP
    fi

    if [[ "$UPDATE_RUSTUP" =~ ^[Yy]$ ]]; then
        print_info "Updating Rust toolchains..."
        if rustup update; then
            RUSTC_VERSION="$(rustc --version 2>/dev/null || true)"
            CARGO_VERSION="$(cargo --version 2>/dev/null || true)"
            RUSTUP_VERSION="$(rustup --version 2>/dev/null | head -1)"

            if [ -z "$RUSTC_VERSION" ] || [ -z "$CARGO_VERSION" ] || [ -z "$RUSTUP_VERSION" ]; then
                print_error "Rustup update completed, but Rust tools are not runnable in this shell"
                exit 1
            fi
            print_info "$RUSTC_VERSION"
            print_info "$CARGO_VERSION"
            print_info "$RUSTUP_VERSION"
        else
            print_error "Failed to update Rust toolchains"
            exit 1
        fi
    else
        print_info "Skipped Rustup update"
    fi
else
    if [ "$AUTO_YES" = true ]; then
        INSTALL_RUSTUP="y"
    else
        read -p "Install Rustup (Rust toolchain manager)? (y/n): " INSTALL_RUSTUP
    fi

    if [[ "$INSTALL_RUSTUP" =~ ^[Yy]$ ]]; then
        if ! command -v curl &> /dev/null; then
            print_error "curl not found - install basic Linux essentials before installing Rustup"
            exit 1
        fi

        print_info "Installing Rustup..."
        if [ "$AUTO_YES" = true ]; then
            RUSTUP_INSTALL_CMD=(sh -s -- -y)
        else
            RUSTUP_INSTALL_CMD=(sh)
        fi

        if (set -o pipefail; curl --proto '=https' --tlsv1.2 -sSf "$RUSTUP_INSTALL_URL" | "${RUSTUP_INSTALL_CMD[@]}"); then
            if [ -f "$HOME/.cargo/env" ]; then
                . "$HOME/.cargo/env"
            fi

            print_info "✓ Rustup installed"

            RUSTC_VERSION="$(rustc --version 2>/dev/null || true)"
            CARGO_VERSION="$(cargo --version 2>/dev/null || true)"
            RUSTUP_VERSION="$(rustup --version 2>/dev/null | head -1)"

            if [ -z "$RUSTC_VERSION" ] || [ -z "$CARGO_VERSION" ] || [ -z "$RUSTUP_VERSION" ]; then
                print_error "Rustup installer completed, but Rust tools are not runnable in this shell"
                exit 1
            fi
            print_info "$RUSTC_VERSION"
            print_info "$CARGO_VERSION"
            print_info "$RUSTUP_VERSION"
        else
            print_error "Failed to install Rustup"
            exit 1
        fi
    else
        print_info "Skipped Rustup installation"
    fi
fi


# Install a complete root-owned release before exposing its executable on PATH.
install_tool_archive() {
    local archive="$1" destination="$2" executable="$3" checksum="${4:-}"

    sudo bash -s -- "$archive" "$destination" "$executable" "$checksum" <<'INSTALL_ARCHIVE'
set -eu
archive=$1
destination=$2
executable=$3
checksum=$4
parent=${destination%/*}

umask 022
mkdir -p -- "$parent" /usr/local/bin
exec 9<"$parent"
flock -x 9
stage=$(mktemp -d -- "$parent/.install.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cd -- "$stage"

cp -- "$archive" release.tar
if [[ -n $checksum ]] && ! printf '%s  release.tar\n' "$checksum" | sha256sum --check --status; then
    printf 'Checksum verification failed for %s\n' "$archive" >&2
    exit 1
fi
mkdir tree
tar --extract --file=release.tar --directory=tree --strip-components=1 --no-same-owner --no-same-permissions
if [[ ! -f tree/$executable || ! -x tree/$executable ]]; then
    printf 'Missing executable %s in %s\n' "$executable" "$archive" >&2
    exit 1
fi

# Use a unique backup on the same filesystem until the command link is in place.
suffix=${stage##*/}
previous=$destination$suffix
mv -T --backup=simple --suffix="$suffix" -- tree "$destination"
if ! ln -sfnT -- "$destination/$executable" "/usr/local/bin/${executable##*/}"; then
    mv -T -- "$destination" unlinked
    if [[ -e $previous || -L $previous ]]; then
        mv -T -- "$previous" "$destination"
    fi
    exit 1
fi
rm -rf -- "$previous"
INSTALL_ARCHIVE
}

# Install the latest stable Zig release
ZIG_ALREADY_AVAILABLE=false
ZIG_CURRENT_VERSION=""
if command -v zig &> /dev/null; then
    ZIG_ALREADY_AVAILABLE=true
    ZIG_CURRENT_VERSION="$(zig version 2>/dev/null || true)"
fi

if ! section_selected "$SELECT_ZIG"; then
    INSTALL_ZIG="n"
elif [ "$AUTO_YES" = true ]; then
    INSTALL_ZIG="y"
elif [ "$ZIG_ALREADY_AVAILABLE" = true ]; then
    read -r -p "Update Zig to the latest stable release (currently ${ZIG_CURRENT_VERSION:-unknown})? (y/n): " INSTALL_ZIG
else
    read -r -p "Install the latest stable Zig release? (y/n): " INSTALL_ZIG
fi

if [[ "$INSTALL_ZIG" =~ ^[Yy]$ ]]; then
    if ! command -v curl &> /dev/null; then
        print_error "curl not found - install basic Linux essentials before installing Zig"
        exit 1
    fi

    print_info "Resolving latest stable Zig release..."
    if ! ZIG_RELEASE_JSON="$(curl --proto '=https' --tlsv1.2 -fsSL "$ZIG_INDEX_URL")"; then
        print_error "Failed to retrieve the Zig release index"
        exit 1
    fi

    ZIG_UNAME_ARCH="$(uname -m)"
    case "$ZIG_UNAME_ARCH" in
        x86_64|amd64) ZIG_ARCH="x86_64" ;;
        aarch64|arm64) ZIG_ARCH="aarch64" ;;
        *)
            print_error "Unsupported Zig architecture: $ZIG_UNAME_ARCH"
            exit 1
            ;;
    esac
    if ! resolve_zig_release_metadata "$ZIG_RELEASE_JSON" "$ZIG_ARCH"; then
        print_error "Failed to resolve the ${ZIG_ARCH}-linux Zig archive metadata"
        exit 1
    fi
    print_info "Latest stable Zig release: $ZIG_VERSION"

    if [ "$ZIG_CURRENT_VERSION" = "$ZIG_VERSION" ]; then
        print_info "Zig is already at the latest stable version: $ZIG_VERSION"
    else
        if ! command -v tar &> /dev/null; then
            print_error "tar not found - install basic Linux essentials before installing Zig"
            exit 1
        fi

        if ! command -v sha256sum &> /dev/null; then
            print_error "sha256sum not found - install coreutils before installing Zig"
            exit 1
        fi

        if ! command -v xz &> /dev/null; then
            if [ "$OS_TYPE" = "ubuntu" ]; then
                ZIG_XZ_PACKAGE="xz-utils"
            else
                ZIG_XZ_PACKAGE="xz"
            fi
            print_info "Installing $ZIG_XZ_PACKAGE for Zig archive extraction..."
            if ! $PKG_INSTALL_CMD "$ZIG_XZ_PACKAGE"; then
                print_error "Failed to install $ZIG_XZ_PACKAGE"
                exit 1
            fi
        fi

        ZIG_TARBALL="${ZIG_DOWNLOAD_URL##*/}"
        ZIG_INSTALL_DIR="/opt/zig/$ZIG_VERSION"
        TMP_DIR="$(mktemp -d /tmp/zig-install.XXXXXX)" || exit 1

        print_info "Downloading $ZIG_TARBALL to $TMP_DIR..."
        if ! curl --proto '=https' --tlsv1.2 -fL "$ZIG_DOWNLOAD_URL" -o "$TMP_DIR/$ZIG_TARBALL"; then
            print_error "Failed to download Zig $ZIG_VERSION"
            rm -rf "$TMP_DIR"
            exit 1
        fi

        print_info "Installing Zig to $ZIG_INSTALL_DIR..."
        if ! install_tool_archive "$TMP_DIR/$ZIG_TARBALL" "$ZIG_INSTALL_DIR" zig "$ZIG_SHA256"; then
            print_error "Failed to install Zig to $ZIG_INSTALL_DIR"
            rm -rf "$TMP_DIR"
            exit 1
        fi

        rm -rf "$TMP_DIR"
        export PATH="/usr/local/bin:$PATH"
        hash -r 2>/dev/null || true
        ZIG_INSTALLED_VERSION="$(zig version 2>/dev/null || true)"
        if [ "$ZIG_INSTALLED_VERSION" != "$ZIG_VERSION" ]; then
            print_error "Zig installation verification failed: expected $ZIG_VERSION, got ${ZIG_INSTALLED_VERSION:-no version}"
            exit 1
        fi
        print_info "✓ Zig ready: $ZIG_INSTALLED_VERSION"
    fi
else
    print_info "Skipped Zig installation"
fi

NVIM_AVAILABLE=false
NVIM_ALREADY_AVAILABLE=false
if command -v nvim &> /dev/null; then
    NVIM_AVAILABLE=true
    NVIM_ALREADY_AVAILABLE=true
fi

# Install latest Neovim (downloaded from GitHub releases)
if ! section_selected "$SELECT_NEOVIM"; then
    INSTALL_NVIM_LATEST="n"
elif [ "$AUTO_YES" = true ]; then
    INSTALL_NVIM_LATEST="y"
elif [ "$NVIM_ALREADY_AVAILABLE" = true ]; then
    read -p "Update latest Neovim (download from GitHub releases)? (y/n): " INSTALL_NVIM_LATEST
else
    read -p "Install latest Neovim (download from GitHub releases)? (y/n): " INSTALL_NVIM_LATEST
fi

if [[ "$INSTALL_NVIM_LATEST" =~ ^[Yy]$ ]]; then
    if ! command -v tar &> /dev/null; then
        print_error "tar not found - install basic Linux essentials before installing Neovim"
        exit 1
    elif ! command -v curl &> /dev/null && ! command -v wget &> /dev/null; then
        print_error "curl or wget not found - install basic Linux essentials before installing Neovim"
        exit 1
    else
        if [ "$NVIM_ALREADY_AVAILABLE" = true ]; then
            print_info "Updating latest Neovim..."
        else
            print_info "Installing latest Neovim..."
        fi
        NVIM_ARCH="$(uname -m)"
        case "$NVIM_ARCH" in
            x86_64|amd64) NVIM_ASSETS=("nvim-linux-x86_64.tar.gz" "nvim-linux64.tar.gz") ;;
            aarch64|arm64) NVIM_ASSETS=("nvim-linux-arm64.tar.gz") ;;
            *) NVIM_ASSETS=() ;;
        esac

        if [ ${#NVIM_ASSETS[@]} -eq 0 ]; then
            print_error "Unsupported architecture for Neovim installer: $NVIM_ARCH"
            exit 1
        fi

        TMP_DIR="$(mktemp -d /tmp/nvim-install.XXXXXX)" || exit 1
        NVIM_TARBALL=""
        for asset in "${NVIM_ASSETS[@]}"; do
            URL="$NEOVIM_RELEASE_DOWNLOAD_URL/$asset"
            if command -v curl &> /dev/null; then
                if curl -fL "$URL" -o "$TMP_DIR/$asset"; then
                    NVIM_TARBALL="$TMP_DIR/$asset"
                    break
                fi
            elif wget -O "$TMP_DIR/$asset" "$URL"; then
                NVIM_TARBALL="$TMP_DIR/$asset"
                break
            fi
        done

        if [ -z "$NVIM_TARBALL" ]; then
            print_error "Failed to download a Neovim release archive from GitHub"
            rm -rf "$TMP_DIR"
            exit 1
        fi
        NVIM_INSTALL_DIR="/opt/${asset%.tar.gz}"
        if ! install_tool_archive "$NVIM_TARBALL" "$NVIM_INSTALL_DIR" bin/nvim; then
            print_error "Failed to install Neovim to $NVIM_INSTALL_DIR"
            rm -rf "$TMP_DIR"
            exit 1
        fi
        print_info "✓ Latest Neovim installed (symlinked to /usr/local/bin/nvim)"
        NVIM_AVAILABLE=true
        rm -rf "$TMP_DIR"
    fi
fi
if [[ "$INSTALL_NVIM_LATEST" =~ ^[Yy]$ ]] && ! nvim --version >/dev/null 2>&1; then
    print_error "Neovim installation completed, but nvim is not runnable"
    exit 1
fi


# Check if Neovim is available (installed previously or just now)
if command -v nvim &> /dev/null; then
    NVIM_AVAILABLE=true
fi

# Optionally alias vi/vim to Neovim in bashrc (only if installed here)
if section_selected "$SELECT_NEOVIM" && [ "$NVIM_AVAILABLE" = true ]; then
    if [ "$AUTO_YES" = true ]; then
        ALIAS_NVIM="y"
    else
        read -p "Alias vi and vim to Neovim in $CONFIG_HOME/.bashrc? (y/n): " ALIAS_NVIM
    fi

    if [[ "$ALIAS_NVIM" =~ ^[Yy]$ ]]; then
        BASHRC_PATH="$CONFIG_HOME/.bashrc"

        if [ ! -f "$BASHRC_PATH" ]; then
            if ! touch "$BASHRC_PATH" 2>/dev/null; then
                if ! sudo touch "$BASHRC_PATH" || ! sudo chown "$CONFIG_OWNER_USER:$CONFIG_OWNER_GROUP" "$BASHRC_PATH"; then
                    print_error "Failed to create $BASHRC_PATH"
                    exit 1
                fi
            fi
        fi

        # Remove previous block and any existing vi/vim alias lines
        if ! sed -i '/# Neovim aliases (added by 01_install_dependencies.sh)/,/^# End Neovim aliases/d' "$BASHRC_PATH" 2>/dev/null; then
            if ! sudo sed -i '/# Neovim aliases (added by 01_install_dependencies.sh)/,/^# End Neovim aliases/d' "$BASHRC_PATH" ||
                ! sudo chown "$CONFIG_OWNER_USER:$CONFIG_OWNER_GROUP" "$BASHRC_PATH"; then
                print_error "Failed to update $BASHRC_PATH"
                exit 1
            fi
        fi
        if ! sed -i '/^alias vi=/d; /^alias vim=/d' "$BASHRC_PATH" 2>/dev/null; then
            if ! sudo sed -i '/^alias vi=/d; /^alias vim=/d' "$BASHRC_PATH" ||
                ! sudo chown "$CONFIG_OWNER_USER:$CONFIG_OWNER_GROUP" "$BASHRC_PATH"; then
                print_error "Failed to update $BASHRC_PATH"
                exit 1
            fi
        fi

        if [ -w "$BASHRC_PATH" ]; then
            if ! cat >> "$BASHRC_PATH" <<'EOF'
# Neovim aliases (added by 01_install_dependencies.sh)
alias vi='nvim'
alias vim='nvim'
# End Neovim aliases
EOF
            then
                print_error "Failed to append Neovim aliases to $BASHRC_PATH"
                exit 1
            fi
        else
            if ! sudo tee -a "$BASHRC_PATH" > /dev/null <<'EOF'
# Neovim aliases (added by 01_install_dependencies.sh)
alias vi='nvim'
alias vim='nvim'
# End Neovim aliases
EOF
            then
                print_error "Failed to append Neovim aliases to $BASHRC_PATH"
                exit 1
            fi
            if ! sudo chown "$CONFIG_OWNER_USER:$CONFIG_OWNER_GROUP" "$BASHRC_PATH"; then
                print_error "Failed to set ownership on $BASHRC_PATH"
                exit 1
            fi
        fi

        print_info "✓ Aliases for vi and vim added to $BASHRC_PATH"
    else
        print_info "Skipped aliasing vi/vim to Neovim"
    fi
fi

# Install tmux and optionally copy its configuration
if section_selected "$SELECT_TMUX"; then
    TMUX_ALREADY_AVAILABLE=false
    if command -v tmux &> /dev/null; then
        TMUX_ALREADY_AVAILABLE=true
    fi

    if [ "$AUTO_YES" = true ] || [ "$COPY_TMUX_CONF" = true ]; then
        SETUP_TMUX="y"
    elif [ "$TMUX_ALREADY_AVAILABLE" = true ]; then
        read -r -p "Copy the provided tmux config? (y/n): " SETUP_TMUX
    else
        read -r -p "Install tmux and copy the provided config? (y/n): " SETUP_TMUX
    fi

    if [[ "$SETUP_TMUX" =~ ^[Yy]$ ]]; then
        if [ "$TMUX_ALREADY_AVAILABLE" = false ]; then
            print_info "Installing tmux..."
            if ! $PKG_INSTALL_CMD tmux; then
                print_error "Failed to install tmux"
                exit 1
            fi
            print_info "✓ tmux installed"
        fi

        TMUX_CONFIG_SOURCE="$(dirname "$0")/../configs/.tmux.conf"
        TMUX_CONFIG_TARGET="$HOME/.tmux.conf"
        if ! tmux_config_enabled; then
            print_info "Skipped copying the tmux config"
        elif [ -f "$TMUX_CONFIG_SOURCE" ]; then
            if cp "$TMUX_CONFIG_SOURCE" "$TMUX_CONFIG_TARGET"; then
                print_info "✓ tmux config copied to $TMUX_CONFIG_TARGET"
            else
                print_error "Failed to copy tmux config"
                exit 1
            fi
        else
            print_error "tmux config not found at $TMUX_CONFIG_SOURCE"
            exit 1
        fi
    else
        print_info "Skipped tmux installation/configuration"
    fi
fi

echo ""
print_info "✓ Initialization complete!"
print_info "If you installed nvm or Neovim, restart your shell or run: source ~/.bashrc"
