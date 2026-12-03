#!/usr/bin/env bash
set -euo pipefail

CLAUDE_BINARY="$(type -P claude || true)"
if [ -z "$CLAUDE_BINARY" ]; then
    CLAUDE_BINARY="$HOME/.local/bin/claude"
fi

if [ -x "$CLAUDE_BINARY" ]; then
    printf 'Updating Claude Code at %s\n' "$CLAUDE_BINARY"
    "$CLAUDE_BINARY" update
else
    printf 'Installing Claude Code...\n'
    curl -fsSL https://claude.ai/install.sh | bash
fi

if [ ! -x "$CLAUDE_BINARY" ] || ! "$CLAUDE_BINARY" --version; then
    printf 'Error: Claude Code is not usable at %s.\n' "$CLAUDE_BINARY" >&2
    exit 1
fi
printf 'Claude Code ready at %s\n' "$CLAUDE_BINARY"
case ":$PATH:" in
    *":$(dirname -- "$CLAUDE_BINARY"):"*) ;;
    *) printf 'Add %s to PATH to run claude.\n' "$(dirname -- "$CLAUDE_BINARY")" ;;
esac
