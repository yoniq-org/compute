#!/usr/bin/env bash
set -euo pipefail

OPENCODE_BINARY="$(type -P opencode || true)"
if [ -z "$OPENCODE_BINARY" ]; then
    OPENCODE_BINARY="$HOME/.opencode/bin/opencode"
fi

if [ -x "$OPENCODE_BINARY" ]; then
    printf 'Updating OpenCode at %s\n' "$OPENCODE_BINARY"
    "$OPENCODE_BINARY" upgrade
else
    printf 'Installing OpenCode...\n'
    curl -fsSL https://opencode.ai/install | bash
fi

if [ ! -x "$OPENCODE_BINARY" ] || ! "$OPENCODE_BINARY" --version; then
    printf 'Error: OpenCode is not usable at %s.\n' "$OPENCODE_BINARY" >&2
    exit 1
fi
printf 'OpenCode ready at %s\n' "$OPENCODE_BINARY"
case ":$PATH:" in
    *":$(dirname -- "$OPENCODE_BINARY"):"*) ;;
    *) printf 'Add %s to PATH to run opencode.\n' "$(dirname -- "$OPENCODE_BINARY")" ;;
esac
