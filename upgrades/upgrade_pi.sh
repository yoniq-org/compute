#!/usr/bin/env bash
set -euo pipefail

PI_BINARY="$(type -P pi || true)"
if [ -z "$PI_BINARY" ] && [ -x "$HOME/.local/bin/pi" ]; then
    PI_BINARY="$HOME/.local/bin/pi"
fi
if [ -z "$PI_BINARY" ] && command -v npm >/dev/null 2>&1; then
    PI_BINARY="$(npm prefix --global)/bin/pi"
fi

if [ -n "$PI_BINARY" ] && [ -x "$PI_BINARY" ]; then
    printf 'Updating Pi at %s\n' "$PI_BINARY"
    # Explicitly update the CLI, rather than its extension packages.
    "$PI_BINARY" update --self
else
    printf 'Installing Pi...\n'
    npm install --global --ignore-scripts --no-fund --no-audit --progress=false @earendil-works/pi-coding-agent@latest
    PI_BINARY="$(type -P pi || true)"
    if [ -z "$PI_BINARY" ]; then
        PI_BINARY="$(npm prefix --global)/bin/pi"
    fi
fi

if [ ! -x "$PI_BINARY" ] || ! "$PI_BINARY" --version; then
    printf 'Error: Pi is not usable at %s.\n' "$PI_BINARY" >&2
    exit 1
fi
printf 'Pi ready at %s\n' "$PI_BINARY"
case ":$PATH:" in
    *":$(dirname -- "$PI_BINARY"):"*) ;;
    *) printf 'Add %s to PATH to run pi.\n' "$(dirname -- "$PI_BINARY")" ;;
esac
