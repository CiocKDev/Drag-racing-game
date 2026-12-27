#!/usr/bin/env bash
# Tutti i controlli del progetto. È lo stesso script usato da GitHub Actions.
# Su Windows: doppio click su check.cmd. Serve prima "rokit install" (lo fa dev.cmd).
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.rokit/bin:$PATH"
mkdir -p build

LUAU_LSP_VERSION="1.71.0" # uguale a rokit.toml
TYPES="build/globalTypes-$LUAU_LSP_VERSION.d.luau"

echo "== Formattazione (per correggere: stylua src tests)"
stylua --check src tests

echo "== Lint"
selene src

echo "== Tipi"
if [ ! -s "$TYPES" ]; then
	curl -fsSL "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$LUAU_LSP_VERSION/scripts/globalTypes.d.luau" -o "$TYPES"
fi
rojo sourcemap default.project.json --output sourcemap.json
luau-lsp analyze --platform=roblox --definitions="$TYPES" --sourcemap=sourcemap.json \
	--base-luaurc=.luaurc --ignore="**/Vendor/**" src

echo "== Test"
lune run tests/run

echo "== Build"
rojo build default.project.json --output build/check.rbxl

echo "TUTTO OK"
