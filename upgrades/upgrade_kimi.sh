#!/usr/bin/env bash
set -euo pipefail

KIMI_BINARY="$(type -P kimi || true)"
if [ -z "$KIMI_BINARY" ]; then
    KIMI_BINARY="${KIMI_INSTALL_DIR:-$HOME/.kimi-code}/bin/kimi"
fi

if [ -x "$KIMI_BINARY" ]; then
    printf 'Updating Kimi Code at %s\n' "$KIMI_BINARY"
    "$KIMI_BINARY" upgrade --yes
else
    printf 'Installing Kimi Code...\n'
    curl -fsSL https://code.kimi.com/kimi-code/install.sh | bash
fi

if [ ! -x "$KIMI_BINARY" ] || ! "$KIMI_BINARY" --version; then
    printf 'Error: Kimi Code is not usable at %s.\n' "$KIMI_BINARY" >&2
    exit 1
fi
printf 'Kimi Code ready at %s\n' "$KIMI_BINARY"
case ":$PATH:" in
    *":$(dirname -- "$KIMI_BINARY"):"*) ;;
    *) printf 'Add %s to PATH to run kimi.\n' "$(dirname -- "$KIMI_BINARY")" ;;
esac
