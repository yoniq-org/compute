#!/usr/bin/env bash
set -euo pipefail

PRIME_BINARY="$(type -P prime-agent || true)"
if [ -z "$PRIME_BINARY" ]; then
    PRIME_BINARY="${PRIME_AGENT_RUST_PREFIX:-$HOME/.local}/bin/prime-agent"
fi

# Detach from the terminal so upstream setup cannot take over a batch run.
if [ -x "$PRIME_BINARY" ]; then
    printf 'Updating Prime Intellect Agent at %s\n' "$PRIME_BINARY"
    PRIME_AGENT_INSTALLER_PLAIN=1 PRIME_AGENT_BOOTSTRAP_KERNEL_ON_INSTALL=1 setsid --wait "$PRIME_BINARY" update </dev/null
else
    printf 'Installing Prime Intellect Agent...\n'
    curl -fsSL https://app.primeintellect.ai/prime-agent/install.sh | PRIME_AGENT_INSTALLER_PLAIN=1 PRIME_AGENT_BOOTSTRAP_KERNEL_ON_INSTALL=1 setsid --wait sh
fi

if [ ! -x "$PRIME_BINARY" ] || ! "$PRIME_BINARY" --version; then
    printf 'Error: Prime Intellect Agent is not usable at %s.\n' "$PRIME_BINARY" >&2
    exit 1
fi
printf 'Prime Intellect Agent ready at %s\n' "$PRIME_BINARY"
case ":$PATH:" in
    *":$(dirname -- "$PRIME_BINARY"):"*) ;;
    *) printf 'Add %s to PATH to run prime-agent.\n' "$(dirname -- "$PRIME_BINARY")" ;;
esac
