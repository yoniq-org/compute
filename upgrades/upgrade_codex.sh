#!/usr/bin/env bash
set -euo pipefail

CODEX_BINARY="$(type -P codex || true)"
if [ -z "$CODEX_BINARY" ]; then
    CODEX_BINARY="${CODEX_INSTALL_DIR:-$HOME/.local/bin}/codex"
fi

if [ -x "$CODEX_BINARY" ]; then
    printf 'Updating OpenAI Codex at %s\n' "$CODEX_BINARY"
    CODEX_NON_INTERACTIVE=1 "$CODEX_BINARY" update
else
    printf 'Installing OpenAI Codex...\n'
    # Skip the upstream "Start Codex now?" prompt so batch installs continue.
    curl -fsSL https://chatgpt.com/codex/install.sh | CODEX_NON_INTERACTIVE=1 sh
fi

if [ ! -x "$CODEX_BINARY" ] || ! "$CODEX_BINARY" --version; then
    printf 'Error: OpenAI Codex is not usable at %s.\n' "$CODEX_BINARY" >&2
    exit 1
fi
printf 'OpenAI Codex ready at %s\n' "$CODEX_BINARY"
case ":$PATH:" in
    *":$(dirname -- "$CODEX_BINARY"):"*) ;;
    *) printf 'Add %s to PATH to run codex.\n' "$(dirname -- "$CODEX_BINARY")" ;;
esac
