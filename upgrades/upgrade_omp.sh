#!/usr/bin/env bash
set -euo pipefail

OMP_BINARY="$(type -P omp || true)"
if [ -z "$OMP_BINARY" ]; then
    OMP_BINARY="${PI_INSTALL_DIR:-$HOME/.local/bin}/omp"
    OMP_BUN_BIN_DIR="${BUN_INSTALL_BIN:-${BUN_INSTALL:-$HOME/.bun}/bin}"
    if [ ! -x "$OMP_BINARY" ] && [ -x "$OMP_BUN_BIN_DIR/omp" ]; then
        OMP_BINARY="$OMP_BUN_BIN_DIR/omp"
    fi
fi

# Bun installs keep the runtime beside omp, even when that directory is off PATH.
OMP_RUNTIME_PATH="$(dirname -- "$OMP_BINARY"):$PATH"
if [ -x "$OMP_BINARY" ]; then
    printf 'Updating OMP at %s\n' "$OMP_BINARY"
    PATH="$OMP_RUNTIME_PATH" "$OMP_BINARY" update
else
    printf 'Installing OMP...\n'
    curl -fsSL https://omp.sh/install | sh
fi

if [ ! -x "$OMP_BINARY" ] || ! PATH="$OMP_RUNTIME_PATH" "$OMP_BINARY" --version; then
    printf 'Error: OMP is not usable at %s.\n' "$OMP_BINARY" >&2
    exit 1
fi
printf 'OMP ready at %s\n' "$OMP_BINARY"
case ":$PATH:" in
    *":$(dirname -- "$OMP_BINARY"):"*) ;;
    *) printf 'Add %s to PATH to run omp.\n' "$(dirname -- "$OMP_BINARY")" ;;
esac
