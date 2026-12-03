#!/usr/bin/env bash
set -euo pipefail

MIMO_BINARY="$(type -P mimo || true)"
if [ -z "$MIMO_BINARY" ]; then
    MIMO_BINARY="$HOME/.mimocode/bin/mimo"
fi

if [ -x "$MIMO_BINARY" ]; then
    printf 'Updating MiMo Code at %s\n' "$MIMO_BINARY"
    "$MIMO_BINARY" upgrade
else
    printf 'Installing MiMo Code...\n'
    curl -fsSL https://mimo.xiaomi.com/install | bash
fi

if [ ! -x "$MIMO_BINARY" ] || ! "$MIMO_BINARY" --version; then
    printf 'Error: MiMo Code is not usable at %s.\n' "$MIMO_BINARY" >&2
    exit 1
fi
printf 'MiMo Code ready at %s\n' "$MIMO_BINARY"
case ":$PATH:" in
    *":$(dirname -- "$MIMO_BINARY"):"*) ;;
    *) printf 'Add %s to PATH to run mimo.\n' "$(dirname -- "$MIMO_BINARY")" ;;
esac
