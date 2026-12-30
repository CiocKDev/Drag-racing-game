#!/usr/bin/env bash
# Prepara un punto della ROADMAP con un comando solo: aggiorna main, elimina le copie vecchie, crea ramo e
# copia di lavoro, e mostra solo ciò che serve leggere (resta anche in build/compito.md).
# Uso: bash scripts/punto.sh 1.6     Senza numero mostra il prossimo punto da fare.
# Con --leggi raccoglie il compito senza creare né eliminare niente.
set -uo pipefail
export PATH="$PATH:/c/Program Files/GitHub CLI"

# Stampa le sezioni del GDD con i numeri dati, sottosezioni comprese, senza ripetizioni.
gdd_sections() {
	git show origin/main:docs/GDD.md | awk -v wanted="$*" '
		BEGIN { count = split(wanted, list, " ") }
		/^##+ / {
			printing = 0
			if ($1 == "##") { chapter = $2; sub(/\.$/, "", chapter); section = "" }
			else if ($2 ~ /^[0-9]+\.[0-9]+$/) section = $2
			for (i = 1; i <= count; i++) if (list[i] "" == chapter "" || (section != "" && list[i] "" == section "")) printing = 1
		}
		printing'
}

main() {
	cd "$(dirname "$0")/.." || exit 1
	local point="" readOnly=0 argument
	for argument in "$@"; do
		if [ "$argument" = "--leggi" ]; then readOnly=1; else point="$argument"; fi
	done
	git fetch -q --prune origin || { echo "FERMO: GitHub non raggiungibile."; exit 1; }
	local roadmap root title block phase dependency
	roadmap="$(git show origin/main:docs/ROADMAP.md)"
	if [ -z "$point" ]; then
		echo "Prossimo punto da fare: $(grep -m1 '^### \[ \]' <<<"$roadmap" | sed 's/^### \[ \] //')"
		exit 0
	fi

	title="$(awk -v p="$point" '/^### \[/ { rest = $0; sub(/^### \[.\] /, "", rest); split(rest, w, " "); if (w[1] "" == p "") { print; exit } }' <<<"$roadmap")"
	[ -n "$title" ] || { echo "FERMO: il punto $point non esiste nella ROADMAP."; exit 1; }
	block="$(awk -v t="$title" '$0 == t { p = 1; print; next } /^##/ { p = 0 } p' <<<"$roadmap")"
	phase="$(awk -v f="## Fase ${point%%.*}:" 'index($0, f) == 1 { p = 1; print; next } /^##/ { p = 0 } p' <<<"$roadmap")"
	if [ "$readOnly" -eq 0 ]; then
		[[ "$title" != "### [x]"* ]] || { echo "FERMO: il punto $point è già finito."; exit 1; }
		for dependency in $(grep -oE '\*\*Dopo:\*\*[^·]*' <<<"$block" | grep -oE '[0-9]+\.[0-9]+'); do
			grep -qF "### [x] $dependency " <<<"$roadmap" ||
				{ echo "FERMO: prima va unito in main il punto $dependency."; exit 1; }
		done
	fi

	root="$(git worktree list --porcelain | sed -n '1s/^worktree //p')"
	local folder="$PWD" slug
	if [ "$readOnly" -eq 0 ]; then
		# La copia principale segue main, così anche /punto e gli script restano aggiornati.
		if [ "$(git -C "$root" branch --show-current)" = main ]; then
			git -C "$root" merge -q --ff-only origin/main || echo "AVVISO: la copia principale non si aggiorna da sola."
		fi
		bash scripts/pulizia.sh "$point"
		folder="$(git worktree list --porcelain | sed -n 's/^worktree //p' | grep -F "/$point-" | head -1)"
		if [ -n "$folder" ]; then
			echo "Punto già iniziato: continua da qui."
			git -C "$folder" log --oneline origin/main..HEAD
			git -C "$folder" status --short
		else
			slug="$(sed -E 's/^### \[.\] [0-9.]+ //; s/à/a/g; s/[èéÈ]/e/g; s/ì/i/g; s/ò/o/g; s/ù/u/g' <<<"$title" |
				tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-|-$//g')"
			folder="$root/.claude/worktrees/$point-$slug"
			git -C "$root" worktree add -q --no-track -b "feat/$point-$slug" "$folder" origin/main || exit 1
		fi
	fi

	local sections part first last
	sections="$(grep -oE '\*\*GDD:\*\*[^·]*' <<<"$block" | sed -E 's/\([^)]*\)//g; s/–/-/g' | grep -oE '[0-9]+(\.[0-9]+)?(-[0-9]+\.[0-9]+)?' |
		while IFS= read -r part; do
			if [[ "$part" == *-* ]]; then
				first="${part%-*}"; last="${part#*-}"
				seq -f "${first%.*}.%g" "${first#*.}" "${last#*.}"
			else echo "$part"; fi
		done | tr '\n' ' ')"

	mkdir -p "$folder/build"
	{
		echo "# COMPITO"
		echo "$phase"
		echo "$block"
		printf '\n# SEZIONI DEL GDD CITATE\n\n'
		gdd_sections "$sections"
		# Il metodo per i modelli 3D serve solo ai punti che ne creano.
		if grep -qE 'docs/MODELLI\.md|\.rbxm|Assets/(Cars|ZoneModules|MapLOD)|Workspace/Lobby' <<<"$phase $block"; then
			printf '\n# COME CREARE I MODELLI\n\n'
			git show origin/main:docs/MODELLI.md
		fi
		printf '\n# COSE IMPARATE\n\n'
		git show origin/main:docs/LEARNINGS.md | sed -n '/^## /,$p'
		printf '\n# CODICE ESISTENTE (righe, file, a che cosa serve)\n\n'
		git -C "$folder" ls-files 'src/*.luau' 'tests/*.luau' | grep -v /Vendor/ | while IFS= read -r file; do
			echo "$(wc -l <"$folder/$file") $file $(grep -m1 '^-- ' "$folder/$file")"
		done
	} >"$folder/build/compito.md"

	echo "Cartella: $folder"
	echo "Ramo: $(git -C "$folder" branch --show-current)"
	echo "Pull request aperte:"
	gh pr list --json number,title,files --jq '.[] | "  \(.number) \(.title): \([.files[].path | split("/") | last] | join(", "))"' 2>/dev/null ||
		echo "  (gh non disponibile)"
	# Oltre questa misura l'uscita del terminale verrebbe tagliata.
	if [ "$(wc -c <"$folder/build/compito.md")" -lt 24000 ]; then
		echo
		cat "$folder/build/compito.md"
	else
		echo "Da leggere per intero: $folder/build/compito.md"
	fi
}

main "$@"
exit
