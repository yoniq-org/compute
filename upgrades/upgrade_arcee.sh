#!/usr/bin/env bash
set -euo pipefail

NAC_BINARY="$(type -P nac-web || true)"
if [ -z "$NAC_BINARY" ]; then
    NAC_BINARY="${INSTALL_DIR:-$HOME/.local/bin}/nac-web"
fi

if [ -x "$NAC_BINARY" ]; then
    printf 'Updating Arcee nac at %s\n' "$NAC_BINARY"
    "$NAC_BINARY" upgrade
else
    printf 'Installing Arcee nac...\n'
    curl -fsSL https://raw.githubusercontent.com/arcee-ai/nac/main/scripts/install.sh | sh
fi

if [ ! -x "$NAC_BINARY" ] || ! "$NAC_BINARY" --version; then
    printf 'Error: Arcee nac is not usable at %s.\n' "$NAC_BINARY" >&2
    exit 1
fi
printf 'Arcee nac ready at %s\n' "$NAC_BINARY"
case ":$PATH:" in
    *":$(dirname -- "$NAC_BINARY"):"*) ;;
    *) printf 'Add %s to PATH to run nac-web.\n' "$(dirname -- "$NAC_BINARY")" ;;
esac
