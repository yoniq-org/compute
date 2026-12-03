#!/usr/bin/env bash
set -euo pipefail

GROK_BINARY="$(type -P grok || true)"
if [ -z "$GROK_BINARY" ]; then
    GROK_BINARY="${GROK_BIN_DIR:-$HOME/.grok/bin}/grok"
fi

if [ -x "$GROK_BINARY" ]; then
    printf 'Updating Grok Build at %s\n' "$GROK_BINARY"
    "$GROK_BINARY" update
else
    printf 'Installing Grok Build...\n'
    curl -fsSL https://x.ai/cli/install.sh | bash
fi

if [ ! -x "$GROK_BINARY" ] || ! "$GROK_BINARY" --version; then
    printf 'Error: Grok Build is not usable at %s.\n' "$GROK_BINARY" >&2
    exit 1
fi
printf 'Grok Build ready at %s\n' "$GROK_BINARY"
case ":$PATH:" in
    *":$(dirname -- "$GROK_BINARY"):"*) ;;
    *) printf 'Add %s to PATH to run grok.\n' "$(dirname -- "$GROK_BINARY")" ;;
esac
