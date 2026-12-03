#!/usr/bin/env bash
set -euo pipefail

AGY_BINARY="$(type -P agy || true)"
if [ -z "$AGY_BINARY" ]; then
    AGY_BINARY="$HOME/.local/bin/agy"
fi

# The upstream Bash installer skips existing binaries; use the native updater.
if [ -x "$AGY_BINARY" ]; then
    printf 'Updating Antigravity CLI at %s\n' "$AGY_BINARY"
    "$AGY_BINARY" update
else
    printf 'Installing Antigravity CLI...\n'
    curl -fsSL https://antigravity.google/cli/install.sh | bash
fi

if [ ! -x "$AGY_BINARY" ] || ! "$AGY_BINARY" --version; then
    printf 'Error: Antigravity CLI is not usable at %s.\n' "$AGY_BINARY" >&2
    exit 1
fi
printf 'Antigravity CLI ready at %s\n' "$AGY_BINARY"
case ":$PATH:" in
    *":$(dirname -- "$AGY_BINARY"):"*) ;;
    *) printf 'Add %s to PATH to run agy.\n' "$(dirname -- "$AGY_BINARY")" ;;
esac
