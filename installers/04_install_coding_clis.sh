#!/bin/bash
# Script: 04_install_coding_clis.sh
# Purpose: Install or update selected coding CLIs

set -o pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_OWNER_USER="${SUDO_USER:-$USER}"
CONFIG_HOME="$(eval echo "~$CONFIG_OWNER_USER")"

# Keep every upstream source and package specification in one place.  The
# preflight path uses these same values as the installation path.
declare -A CLI_INSTALL_URL=(
    [arcee]="https://raw.githubusercontent.com/arcee-ai/nac/main/scripts/install.sh"
    [claude]="https://claude.ai/install.sh"
    [agy]="https://antigravity.google/cli/install.sh"
    [grok]="https://x.ai/cli/install.sh"
    [kimi]="https://code.kimi.com/kimi-code/install.sh"
    [muse]="https://dev.meta.ai/install.sh"
    [mimo]="https://mimo.xiaomi.com/install"
    [mcode]="https://filecdn.minimax.chat/public/install.sh"
    [omp]="https://omp.sh/install"
    [codex]="https://chatgpt.com/codex/install.sh"
    [opencode]="https://opencode.ai/install"
    [prime]="https://app.primeintellect.ai/prime-agent/install.sh"
    [qwen]="https://qwen-code-assets.oss-cn-hangzhou.aliyuncs.com/installation/install-qwen-standalone.sh"
)
DEEPSEEK_PACKAGE="@deepseek-ai/dsh"
DEEPSEEK_PACKAGE_METADATA_URL="https://registry.npmjs.org/@deepseek-ai%2fdsh/latest"
PI_PACKAGE="@earendil-works/pi-coding-agent"
PI_PACKAGE_METADATA_URL="https://registry.npmjs.org/@earendil-works%2fpi-coding-agent/latest"
QWEN_PACKAGE="@qwen-code/qwen-code"

prompt_yes_no() {
    local result_var="$1"
    local prompt="$2"
    local answer

    if [ "$AUTO_YES" = true ]; then
        printf -v "$result_var" "y"
    else
        read -r -p "$prompt" answer
        printf -v "$result_var" "%s" "$answer"
    fi
}

load_nvm_node() {
    if command -v node &> /dev/null && command -v npm &> /dev/null; then
        return
    fi

    export NVM_DIR="${NVM_DIR:-$CONFIG_HOME/.nvm}"
    if [ -s "$NVM_DIR/nvm.sh" ]; then
        . "$NVM_DIR/nvm.sh"
        if ! command -v node &> /dev/null || ! command -v npm &> /dev/null; then
            nvm use 26 >/dev/null 2>&1 || nvm use node >/dev/null 2>&1 || true
        fi
    fi
}

command_usable() {
    local command_name="$1"
    local version_arg="${2:---version}"

    command -v "$command_name" >/dev/null 2>&1 || return 1
    "$command_name" "$version_arg" >/dev/null 2>&1
}

# Parse arguments
AUTO_YES=false
PREFLIGHT=false
SELECT_ALL=false
SELECT_ARCEE=false
SELECT_CLAUDE=false
SELECT_DEEPSEEK=false
SELECT_AGY=false
SELECT_GROK=false
SELECT_KIMI=false
SELECT_MUSE=false
SELECT_MIMO=false
SELECT_MCODE=false
SELECT_OMP=false
SELECT_CODEX=false
SELECT_OPENCODE=false
SELECT_PI=false
SELECT_PRIME=false
SELECT_QWEN=false
SELECTION_MADE=false

print_usage() {
    echo "Usage: $0 [-y|--auto] [--preflight] (--all | CLI flags...)"
    echo "  -y, --auto  Automatically install or update selected CLIs"
    echo "  --preflight Check selected CLIs without installing or changing config"
    echo "  --all       Select every coding CLI"
    echo "  --arcee     Select Arcee nac"
    echo "  --claude    Select Claude Code"
    echo "  --deepseek  Select DeepSeek Harness"
    echo "  --agy       Select Antigravity CLI"
    echo "  --grok      Select Grok Build"
    echo "  --kimi      Select Kimi Code"
    echo "  --muse      Select Meta Muse Code"
    echo "  --mimo      Select MiMo Code"
    echo "  --mcode     Select MiniMax Code"
    echo "  --omp       Select OMP"
    echo "  --codex     Select OpenAI Codex"
    echo "  --opencode  Select OpenCode"
    echo "  --pi        Select Pi"
    echo "  --prime     Select Prime Intellect Agent"
    echo "  --qwen      Select Qwen Code"
    echo "  -h, --help  Show this help message"
}

for arg in "$@"; do
    case "$arg" in
        -y|--auto) AUTO_YES=true ;;
        --preflight) PREFLIGHT=true ;;
        --all) SELECT_ALL=true; SELECTION_MADE=true ;;
        --arcee) SELECT_ARCEE=true; SELECTION_MADE=true ;;
        --claude) SELECT_CLAUDE=true; SELECTION_MADE=true ;;
        --deepseek) SELECT_DEEPSEEK=true; SELECTION_MADE=true ;;
        --agy) SELECT_AGY=true; SELECTION_MADE=true ;;
        --grok) SELECT_GROK=true; SELECTION_MADE=true ;;
        --kimi) SELECT_KIMI=true; SELECTION_MADE=true ;;
        --muse) SELECT_MUSE=true; SELECTION_MADE=true ;;
        --mimo) SELECT_MIMO=true; SELECTION_MADE=true ;;
        --mcode) SELECT_MCODE=true; SELECTION_MADE=true ;;
        --omp) SELECT_OMP=true; SELECTION_MADE=true ;;
        --codex) SELECT_CODEX=true; SELECTION_MADE=true ;;
        --opencode) SELECT_OPENCODE=true; SELECTION_MADE=true ;;
        --pi) SELECT_PI=true; SELECTION_MADE=true ;;
        --prime) SELECT_PRIME=true; SELECTION_MADE=true ;;
        --qwen) SELECT_QWEN=true; SELECTION_MADE=true ;;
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

if [ "$SELECTION_MADE" = false ]; then
    print_error "Select at least one coding CLI flag or use --all."
    print_usage
    exit 1
fi

section_selected() {
    local selected="$1"
    [ "$SELECT_ALL" = true ] || [ "$selected" = true ]
}

CLI_KEYS=(arcee claude deepseek agy grok kimi muse mimo mcode omp codex opencode pi prime qwen)
CLI_LABELS=(
    "Arcee nac"
    "Claude Code"
    "DeepSeek Harness"
    "Antigravity CLI"
    "Grok Build"
    "Kimi Code"
    "Meta Muse Code"
    "MiMo Code"
    "MiniMax Code"
    "OMP"
    "OpenAI Codex"
    "OpenCode"
    "Pi"
    "Prime Intellect Agent"
    "Qwen Code"
)
declare -A CLI_STATUS CLI_REASON
for cli_key in "${CLI_KEYS[@]}"; do
    CLI_STATUS["$cli_key"]="PENDING"
    CLI_REASON["$cli_key"]=""
done

set_cli_status() {
    local cli_key="$1"
    local status="$2"
    local reason="${3:-}"
    CLI_STATUS["$cli_key"]="$status"
    CLI_REASON["$cli_key"]="$reason"
}

cli_selected_by_key() {
    case "$1" in
        arcee) section_selected "$SELECT_ARCEE" ;;
        claude) section_selected "$SELECT_CLAUDE" ;;
        deepseek) section_selected "$SELECT_DEEPSEEK" ;;
        agy) section_selected "$SELECT_AGY" ;;
        grok) section_selected "$SELECT_GROK" ;;
        kimi) section_selected "$SELECT_KIMI" ;;
        muse) section_selected "$SELECT_MUSE" ;;
        mimo) section_selected "$SELECT_MIMO" ;;
        mcode) section_selected "$SELECT_MCODE" ;;
        omp) section_selected "$SELECT_OMP" ;;
        codex) section_selected "$SELECT_CODEX" ;;
        opencode) section_selected "$SELECT_OPENCODE" ;;
        pi) section_selected "$SELECT_PI" ;;
        prime) section_selected "$SELECT_PRIME" ;;
        qwen) section_selected "$SELECT_QWEN" ;;
        *) return 1 ;;
    esac
}

# Known installation locations are also checked when setup runs in a fresh shell.
declare -A CLI_BINARY_PATH=(
    [arcee]="${INSTALL_DIR:-$HOME/.local/bin}/nac-web"
    [claude]="$HOME/.local/bin/claude"
    [deepseek]="$HOME/.local/bin/dsh"
    [agy]="$HOME/.local/bin/agy"
    [grok]="${GROK_BIN_DIR:-$HOME/.grok/bin}/grok"
    [kimi]="${KIMI_INSTALL_DIR:-$HOME/.kimi-code}/bin/kimi"
    [muse]="${MUSE_INSTALL_DIR:-$HOME/.local/bin}/muse"
    [mimo]="$HOME/.mimocode/bin/mimo"
    [mcode]="${MCODE_INSTALL_DIR:-$HOME/.minimax-code}/bin/mcode"
    [omp]="${PI_INSTALL_DIR:-$HOME/.local/bin}/omp"
    [codex]="${CODEX_INSTALL_DIR:-$HOME/.local/bin}/codex"
    [opencode]="$HOME/.opencode/bin/opencode"
    [pi]="$HOME/.local/bin/pi"
    [prime]="${PRIME_AGENT_RUST_PREFIX:-$HOME/.local}/bin/prime-agent"
    [qwen]="${QWEN_INSTALL_BIN_DIR:-${QWEN_INSTALL_ROOT:-$HOME/.local}/bin}/qwen"
)
OMP_BUN_BIN_DIR="${BUN_INSTALL_BIN:-${BUN_INSTALL:-$HOME/.bun}/bin}"

find_cli_binary() {
    local key="$1" path name prefix found
    path="${CLI_BINARY_PATH[$key]}"
    name="${path##*/}"
    if found=$(type -P "$name") && [[ -f "$found" && -x "$found" ]]; then
        printf '%s\n' "$found"
        return 0
    fi
    if [[ ! -f "$path" || ! -x "$path" ]]; then
        case "$key" in
            omp) path="$OMP_BUN_BIN_DIR/omp" ;;
            pi|deepseek)
                prefix=$(npm prefix --global 2>/dev/null) || return 1
                [[ -n "$prefix" ]] || return 1
                path="$prefix/bin/$name"
                ;;
        esac
    fi
    [[ -f "$path" && -x "$path" ]] || return 1
    printf '%s\n' "$path"
}

qwen_update_method() {
    local real_binary npm_root
    real_binary=$(readlink -f -- "$1") || return 1
    if [[ "$real_binary" != */node_modules/@qwen-code/qwen-code/* ]]; then
        echo native
    elif ! npm_root=$(npm root --global 2>/dev/null) || [[ -z "$npm_root" ]]; then
        echo no-npm
    else
        npm_root=$(readlink -f -- "$npm_root") || return 1
        if [[ "$real_binary" == "$npm_root/$QWEN_PACKAGE/"* ]]; then
            echo npm
        else
            echo unowned
        fi
    fi
}

cli_method() {
    local key="$1" binary="$2"
    if [[ "$key" == deepseek || ( "$key" == pi && -z "$binary" ) ]]; then
        echo npm
    elif [[ -z "$binary" || "$key" == muse || "$key" == mcode ]]; then
        echo installer
    elif [[ "$key" == qwen ]]; then
        qwen_update_method "$binary"
    else
        echo native
    fi
}

normalise_planned_flag() {
    case "${1:-0}" in
        1|true|TRUE|yes|YES|y|Y) echo 1 ;;
        *) echo 0 ;;
    esac
}

run_preflight() {
    local planned_core planned_node planned_bun
    local curl_checked=false curl_ready=false npm_checked=false
    local index key label binary method shebang
    planned_core="$(normalise_planned_flag "${SETUP_PLANNED_CORE:-0}")"
    planned_node="$(normalise_planned_flag "${SETUP_PLANNED_NODE:-0}")"
    planned_bun="$(normalise_planned_flag "${SETUP_PLANNED_BUN:-0}")"

    if [ ! -r "$SCRIPT_DIR/preflight.sh" ]; then
        print_error "Shared preflight helper not found: $SCRIPT_DIR/preflight.sh"
        return 1
    fi
    if ! . "$SCRIPT_DIR/preflight.sh"; then
        print_error "Failed to load shared preflight helper: $SCRIPT_DIR/preflight.sh"
        return 1
    fi
    preflight_init "Coding CLIs"
    preflight_info "Checking prerequisites for selected CLI installs and updates"

    # Use the Node selection that setup plans to activate, if it already exists.
    if section_selected "$SELECT_DEEPSEEK" || section_selected "$SELECT_PI" ||
       section_selected "$SELECT_PRIME" || section_selected "$SELECT_QWEN"; then
        if { ! command_usable node || ! command_usable npm || [ "$planned_node" = 1 ]; } &&
           [ -s "${NVM_DIR:-$CONFIG_HOME/.nvm}/nvm.sh" ]; then
            export NVM_DIR="${NVM_DIR:-$CONFIG_HOME/.nvm}"
            . "$NVM_DIR/nvm.sh" >/dev/null 2>&1 || true
            if [ "$planned_node" = 1 ] && command -v nvm >/dev/null 2>&1; then
                nvm use 26 >/dev/null 2>&1 || true
            fi
        fi
    fi

    preflight_check_cli_tool() {
        local tool="$1" planned="$2"
        if command_usable "$tool"; then
            preflight_info "$tool is usable"
            return 0
        fi
        if [ "$planned" = 1 ]; then
            preflight_defer "$tool must be checked after the planned dependency stage"
        else
            preflight_error "Required command is missing or unusable: $tool"
        fi
        return 1
    }

    preflight_check_node_tools() {
        if [ "$npm_checked" = false ]; then
            preflight_check_cli_tool node "$planned_node"
            preflight_check_cli_tool npm "$planned_node"
            npm_checked=true
        fi
    }

    preflight_check_curl_source() {
        local label="$1" url="$2"
        if [ "$curl_checked" = false ]; then
            if preflight_check_cli_tool curl "$planned_core"; then
                curl_ready=true
            fi
            if [ -z "$HOME" ]; then
                preflight_error "Selected curl installers require a HOME directory"
            else
                preflight_writable "$HOME"
                preflight_writable "$HOME/.local/bin"
            fi
            curl_checked=true
        fi
        if [ "$curl_ready" = true ]; then
            preflight_url "$label" "$url"
        fi
    }

    preflight_npm_package() {
        local label="$1" package_name="$2" metadata_url="$3"
        local metadata_tmp compatibility effective_node_version

        if ! preflight_can_fetch; then
            if [ "$planned_core" = 1 ]; then
                preflight_defer "$label npm metadata check deferred until planned fetch tooling is available"
            else
                preflight_error "$label npm metadata cannot be checked because curl/wget is unavailable"
            fi
            return 0
        fi

        metadata_tmp="$(mktemp "${TMPDIR:-/tmp}/coding-cli-npm.XXXXXX" 2>/dev/null)" || {
            preflight_error "$label npm metadata check could not create a temporary file"
            return 0
        }
        if ! preflight_fetch "$metadata_url" >"$metadata_tmp"; then
            rm -f "$metadata_tmp"
            preflight_error "$label npm package metadata could not be fetched: $package_name"
            return 0
        fi
        if [ ! -s "$metadata_tmp" ]; then
            rm -f "$metadata_tmp"
            preflight_error "$label npm package metadata was empty: $package_name"
            return 0
        fi

        if ! command_usable node || ! command_usable npm; then
            rm -f "$metadata_tmp"
            if [ "$planned_node" = 1 ]; then
                preflight_defer "$label Node.js compatibility check deferred until planned Node.js 26 is available"
            else
                preflight_error "$label Node.js compatibility cannot be checked because Node.js is unusable"
            fi
            return 0
        fi

        effective_node_version="$(node --version 2>/dev/null || true)"
        if [ "$planned_node" = 1 ]; then
            effective_node_version="26.x"
        fi
        # Use npm's own semver implementation, not a partial range parser.
        compatibility="$(node - "$metadata_tmp" "$effective_node_version" "$package_name" \
            "$(command -v npm)" "$planned_node" 2>/dev/null <<'NODE'
const fs = require("fs");
try {
    const [metadataPath, target, expected, npmBinary, planned] = process.argv.slice(2);
    const metadata = JSON.parse(fs.readFileSync(metadataPath, "utf8"));
    if (metadata.name !== expected || !metadata.version) {
        process.stdout.write("mismatch");
    } else {
        const engine = metadata.engines && metadata.engines.node;
        if (!engine) {
            process.stdout.write("none");
        } else {
            const npmRequire = require("module").createRequire(fs.realpathSync(npmBinary));
            const semver = npmRequire("semver");
            if (!semver.validRange(engine)) {
                process.stdout.write("unknown");
            } else if (planned === "1") {
                process.stdout.write(semver.intersects(target, engine) ? "planned" : "incompatible");
            } else {
                process.stdout.write(semver.satisfies(target, engine) ? "ok" : "incompatible");
            }
        }
    }
} catch (error) {
    process.stdout.write("unknown");
}
NODE
        )" || compatibility="unknown"
        rm -f "$metadata_tmp"

        case "$compatibility" in
            ok)
                preflight_info "$label npm package metadata is available and compatible with Node.js $effective_node_version"
                ;;
            planned)
                preflight_defer "$label supports the planned Node.js 26 series; its exact version will be checked after Node installation"
                ;;
            none)
                preflight_info "$label npm package metadata is available; no Node.js engine requirement is published"
                ;;
            mismatch)
                preflight_error "$label metadata endpoint returned a different package than $package_name"
                ;;
            incompatible)
                preflight_error "$label requires a Node.js version incompatible with $effective_node_version"
                ;;
            *)
                if [ "$planned_node" = 1 ]; then
                    preflight_defer "$label engine check requires the planned working Node.js/npm installation"
                else
                    preflight_error "$label Node.js engine requirement could not be evaluated from package metadata"
                fi
                ;;
        esac
    }

    for index in "${!CLI_KEYS[@]}"; do
        key="${CLI_KEYS[$index]}"
        cli_selected_by_key "$key" || continue
        label="${CLI_LABELS[$index]}"
        binary="$(find_cli_binary "$key")" || binary=""
        if ! method="$(cli_method "$key" "$binary")"; then
            preflight_error "Cannot determine how to update $label at $binary"
            continue
        fi

        preflight_info "Checking $label"
        if [ "$key" = prime ]; then
            preflight_check_cli_tool setsid "$planned_core"
        fi
        case "$method" in
            native)
                # A Bun-based OMP needs the same runtime PATH as its updater.
                if [ "$key" = omp ]; then
                    IFS= read -r -n 128 shebang <"$binary" || true
                    if [[ "$shebang" = '#!/usr/bin/env bun' ]]; then
                        PATH="$(dirname -- "$binary"):$PATH:$OMP_BUN_BIN_DIR" \
                            preflight_check_cli_tool bun "$planned_bun"
                    fi
                fi
                preflight_info "$label will use the updater at $binary"
                ;;
            npm)
                preflight_check_node_tools
                case "$key" in
                    deepseek) preflight_npm_package "$label" "$DEEPSEEK_PACKAGE" "$DEEPSEEK_PACKAGE_METADATA_URL" ;;
                    pi) preflight_npm_package "$label" "$PI_PACKAGE" "$PI_PACKAGE_METADATA_URL" ;;
                    qwen)
                        if [ "$planned_node" = 1 ]; then
                            preflight_defer "Qwen Code npm ownership will be rechecked after the planned Node.js update"
                        fi
                        ;;
                esac
                ;;
            installer)
                case "$key" in
                    prime) preflight_check_node_tools ;;
                    claude) preflight_writable "$HOME/.bashrc" ;;
                    agy) preflight_writable "$HOME/.cache/antigravity/staging" ;;
                esac
                preflight_check_curl_source "$label installer" "${CLI_INSTALL_URL[$key]}"
                ;;
            no-npm|unowned)
                if [ "$planned_node" = 1 ]; then
                    preflight_defer "Qwen Code npm ownership will be rechecked after the planned Node.js update"
                elif [ "$method" = no-npm ]; then
                    preflight_error "The npm installation that owns $binary must be available to update Qwen Code"
                else
                    preflight_error "Use the package manager that owns $binary to update Qwen Code"
                fi
                ;;
        esac
    done
    return 0
}

print_info "Coding CLI Installer"
echo ""

if [ "$PREFLIGHT" = true ]; then
    run_preflight
    preflight_run_status=$?
    if [ "$preflight_run_status" -ne 0 ]; then
        exit "$preflight_run_status"
    fi
    preflight_finish
    exit $?
fi

# These selections can use dependencies from the active nvm installation.
if section_selected "$SELECT_DEEPSEEK" || section_selected "$SELECT_PI" ||
   section_selected "$SELECT_PRIME" || section_selected "$SELECT_QWEN"; then
    load_nvm_node
fi

check_cli_prerequisites() {
    local key="$1" method="$2" binary="$3" tool
    local -a tools=()
    case "$method" in
        installer) tools+=(curl) ;;
        npm) tools+=(node npm) ;;
        no-npm)
            set_cli_status "$key" BLOCKED "the npm installation that owns $binary must be available"
            return 1
            ;;
        unowned)
            set_cli_status "$key" BLOCKED "use the package manager that owns $binary to update Qwen Code"
            return 1
            ;;
    esac
    if [[ "$key" == prime ]]; then
        tools+=(setsid)
        if [[ "$method" == installer ]]; then
            tools+=(node npm)
        fi
    fi
    for tool in "${tools[@]}"; do
        if ! command_usable "$tool"; then
            set_cli_status "$key" BLOCKED "$tool is missing or unusable"
            return 1
        fi
    done
    return 0
}

run_cli_installer() {
    local key="$1" url="${CLI_INSTALL_URL[$1]}"
    case "$key" in
        arcee|omp) curl -fsSL "$url" | sh ;;
        codex)
            # Keep "Start Codex now?" from taking over the batch run.
            curl -fsSL "$url" | CODEX_NON_INTERACTIVE=1 sh
            ;;
        prime)
            curl -fsSL "$url" | PRIME_AGENT_INSTALLER_PLAIN=1 PRIME_AGENT_BOOTSTRAP_KERNEL_ON_INSTALL=1 setsid --wait sh
            ;;
        *) curl -fsSL "$url" | bash ;;
    esac
}

run_native_update() {
    local key="$1" binary="$2"
    case "$key" in
        arcee|mimo|opencode) "$binary" upgrade ;;
        kimi) "$binary" upgrade --yes ;;
        pi) "$binary" update --self ;;
        omp) PATH="${binary%/*}:$PATH:$OMP_BUN_BIN_DIR" "$binary" update ;;
        codex) CODEX_NON_INTERACTIVE=1 "$binary" update ;;
        prime)
            # Detach and close stdin so the CLI cannot take over the next selection.
            PRIME_AGENT_INSTALLER_PLAIN=1 PRIME_AGENT_BOOTSTRAP_KERNEL_ON_INSTALL=1 setsid --wait "$binary" update </dev/null
            ;;
        claude|agy|grok|qwen) "$binary" update ;;
        *) return 1 ;;
    esac
}

run_npm_install() {
    case "$1" in
        deepseek) npm install --global "${DEEPSEEK_PACKAGE}@latest" ;;
        pi) npm install --global --ignore-scripts --no-fund --no-audit --progress=false "${PI_PACKAGE}@latest" ;;
        qwen) npm install --global "${QWEN_PACKAGE}@latest" ;;
        *) return 1 ;;
    esac
}

configure_claude_path() {
    local path_export='export PATH="$HOME/.local/bin:$PATH"'
    if ! grep -Fqx "$path_export" "$HOME/.bashrc" 2>/dev/null; then
        printf '\n%s\n' "$path_export" >> "$HOME/.bashrc" || return 1
        print_info "Added $HOME/.local/bin to PATH in $HOME/.bashrc"
    fi
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *) export PATH="$HOME/.local/bin:$PATH" ;;
    esac
}

install_or_update_cli() {
    local key="$1" label="$2" binary method action choice
    local status="INSTALLED" result=0 version_path
    binary=$(find_cli_binary "$key")
    if [[ -n "$binary" ]]; then
        action=Update
        status=UPDATED
    else
        action=Install
    fi
    prompt_yes_no choice "  $action $label? (y/n): "
    if [[ ! "$choice" =~ ^[Yy]$ ]]; then
        set_cli_status "$key" SKIPPED "declined"
        return
    fi
    if ! method=$(cli_method "$key" "$binary"); then
        set_cli_status "$key" BLOCKED "could not identify the installation at $binary"
        return
    fi
    check_cli_prerequisites "$key" "$method" "$binary" || return
    print_info "$action $label${binary:+ at $binary}..."
    case "$method" in
        native) run_native_update "$key" "$binary" || result=$? ;;
        npm) run_npm_install "$key" || result=$? ;;
        installer) run_cli_installer "$key" || result=$? ;;
        *) set_cli_status "$key" FAILED "unknown install method: $method"; return ;;
    esac
    if (( result != 0 )); then
        set_cli_status "$key" FAILED "$action command failed (exit $result)"
        return
    fi

    if [[ "$key" == claude && "$method" == installer ]] && ! configure_claude_path; then
        set_cli_status "$key" FAILED "could not configure Claude's PATH in $HOME/.bashrc"
        return
    fi
    case "$key" in
        deepseek) print_info "Run DeepSeek Harness with: dsh web" ;;
        muse|mcode) ;; # The vendor installers handle verification.
        *)
            binary=$(find_cli_binary "$key")
            if [[ -z "$binary" ]]; then
                set_cli_status "$key" FAILED "executable not found after $action"
                return
            fi
            version_path="$PATH"
            if [[ "$key" == omp ]]; then
                version_path="${binary%/*}:$PATH:$OMP_BUN_BIN_DIR"
            fi
            if ! PATH="$version_path" "$binary" --version; then
                set_cli_status "$key" FAILED "$binary failed its version check"
                return
            fi
            case ":$PATH:" in
                *":${binary%/*}:"*) ;;
                *) print_warning "Add ${binary%/*} to PATH to run ${binary##*/}." ;;
            esac
            ;;
    esac
    set_cli_status "$key" "$status"
}

for index in "${!CLI_KEYS[@]}"; do
    cli_key="${CLI_KEYS[$index]}"
    if cli_selected_by_key "$cli_key"; then
        install_or_update_cli "$cli_key" "${CLI_LABELS[$index]}"
    fi
done

echo ""
print_info "Coding CLI install/update summary:"
summary_failures=0
for index in "${!CLI_KEYS[@]}"; do
    cli_key="${CLI_KEYS[$index]}"
    if cli_selected_by_key "$cli_key"; then
        status="${CLI_STATUS[$cli_key]}"
        reason="${CLI_REASON[$cli_key]}"
        if [ -n "$reason" ]; then
            print_info "  ${CLI_LABELS[$index]}: $status ($reason)"
        else
            print_info "  ${CLI_LABELS[$index]}: $status"
        fi
        if [ "$status" = FAILED ] || [ "$status" = BLOCKED ]; then
            summary_failures=$((summary_failures + 1))
        fi
    fi
done

if [ "$summary_failures" -gt 0 ]; then
    print_error "Coding CLI setup finished with $summary_failures failed or blocked selection(s)."
    exit 1
fi

print_info "Coding CLI setup complete"
exit 0
