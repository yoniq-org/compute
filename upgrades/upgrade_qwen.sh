#!/usr/bin/env bash
set -euo pipefail

QWEN_BINARY="$(type -P qwen || true)"
if [ -z "$QWEN_BINARY" ]; then
    QWEN_BINARY="${QWEN_INSTALL_BIN_DIR:-${QWEN_INSTALL_ROOT:-$HOME/.local}/bin}/qwen"
fi

if [ -x "$QWEN_BINARY" ]; then
    printf 'Updating Qwen Code at %s\n' "$QWEN_BINARY"
    QWEN_REAL_BINARY="$(readlink -f -- "$QWEN_BINARY")"
    case "$QWEN_REAL_BINARY" in
        */node_modules/@qwen-code/qwen-code/*)
            # qwen update only prints instructions for npm installs. Use npm
            # only when its active global prefix owns this exact installation.
            QWEN_NPM_ROOT="$(npm root --global)"
            QWEN_NPM_ROOT="$(readlink -f -- "$QWEN_NPM_ROOT")"
            case "$QWEN_REAL_BINARY" in
                "$QWEN_NPM_ROOT/@qwen-code/qwen-code/"*)
                    npm install --global @qwen-code/qwen-code@latest
                    ;;
                *)
                    printf 'Error: use the package manager that owns %s to update Qwen Code.\n' "$QWEN_BINARY" >&2
                    exit 1
                    ;;
            esac
            ;;
        *) "$QWEN_BINARY" update ;;
    esac
else
    printf 'Installing Qwen Code...\n'
    curl -fsSL https://qwen-code-assets.oss-cn-hangzhou.aliyuncs.com/installation/install-qwen-standalone.sh | bash
    QWEN_BINARY="$(type -P qwen || printf '%s' "$QWEN_BINARY")"
fi

if [ ! -x "$QWEN_BINARY" ] || ! "$QWEN_BINARY" --version; then
    printf 'Error: Qwen Code is not usable at %s.\n' "$QWEN_BINARY" >&2
    exit 1
fi
printf 'Qwen Code ready at %s\n' "$QWEN_BINARY"
case ":$PATH:" in
    *":$(dirname -- "$QWEN_BINARY"):"*) ;;
    *) printf 'Add %s to PATH to run qwen.\n' "$(dirname -- "$QWEN_BINARY")" ;;
esac
