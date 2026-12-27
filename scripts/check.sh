#!/usr/bin/env bash
# Tutti i controlli del progetto, in parallelo. È lo stesso script usato da GitHub Actions.
# Su Windows: doppio click su check.cmd. Serve prima "rokit install" (lo fa dev.cmd).
set -uo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.rokit/bin:$PATH"
mkdir -p build/logs

LUAU_LSP_VERSION="1.71.0" # uguale a rokit.toml
TYPES="build/globalTypes-$LUAU_LSP_VERSION.d.luau"

check_format() { stylua --check src tests; } # per correggere: stylua src tests
check_lint() {
	# selene scarica le API di Roblox: se fallisce la rete riprova, se trova errori nel codice no.
	local output status attempt
	for attempt in 1 2 3; do
		output="$(selene src 2>&1)" && status=0 || status=$?
		[[ "$output" == *"Could not collect standard library"* ]] || break
		sleep 5
	done
	echo "$output"
	return "$status"
}
check_types() {
	if [ ! -s "$TYPES" ]; then
		curl -fsSL --retry 3 "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$LUAU_LSP_VERSION/scripts/globalTypes.d.luau" -o "$TYPES" || return 1
	fi
	rojo sourcemap default.project.json --include-non-scripts --output sourcemap.json || return 1
	luau-lsp analyze --platform=roblox --definitions="$TYPES" --sourcemap=sourcemap.json \
		--base-luaurc=.luaurc --ignore="**/Vendor/**" src
}
check_tests() { lune run tests/run; }
check_build() { rojo build default.project.json --output build/check.rbxl; }

CHECKS=(format lint types tests build)
PIDS=()
for name in "${CHECKS[@]}"; do
	"check_$name" >"build/logs/$name.log" 2>&1 &
	PIDS+=($!)
done

result=0
for i in "${!CHECKS[@]}"; do
	name="${CHECKS[$i]}"
	log="build/logs/$name.log"
	if wait "${PIDS[$i]}"; then
		echo "OK       $name"
	else
		result=1
		echo "FALLITO  $name"
		cat "$log"
		# Su GitHub l'errore si legge nella pagina dei controlli anche senza login.
		if [ -n "${GITHUB_ACTIONS:-}" ]; then
			message="$(head -c 3000 "$log" | sed 's/\x1b\[[0-9;]*m//g; s/%/%25/g' | awk '{printf "%s%%0A", $0}')"
			echo "::error title=$name::$message"
		fi
	fi
done

[ "$result" -eq 0 ] && echo "TUTTO OK"
exit "$result"
