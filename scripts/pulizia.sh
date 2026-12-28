#!/usr/bin/env bash
# Elimina le copie di gioco (worktree) vecchie: restano quella del punto indicato e quella precedente.
# Uso: bash scripts/pulizia.sh 1.5   -> tiene 1.5 e 1.4, elimina 1.3 e più vecchie.
# Elimina solo punti [x] già uniti in main e senza modifiche non salvate. I rami non si toccano.
set -uo pipefail

main() {
	local point="${1:-}"
	[[ "$point" =~ ^[0-9]+\.[0-9]+$ ]] || { echo "Uso: bash scripts/pulizia.sh <punto>, es. 1.5"; exit 1; }
	cd "$(dirname "$0")/.." || exit 1
	local root roadmap older previous number path place
	root="$(git worktree list --porcelain | sed -n '1s/^worktree //p')"
	# Cartelle vuote rimaste da pulizie precedenti.
	find "$root/.claude/worktrees" -mindepth 1 -maxdepth 1 -type d -empty -delete 2>/dev/null
	roadmap="$(git show origin/main:docs/ROADMAP.md)"

	# "numero percorso" delle copie con numero più basso di quello indicato, in ordine.
	older="$(git worktree list --porcelain | sed -n 's/^worktree //p' | while IFS= read -r path; do
		number="$(basename "$path" | grep -oE '^[0-9]+\.[0-9]+-' | tr -d '-')"
		[ -n "$number" ] && [ "$number" != "$point" ] || continue
		[ "$(printf '%s\n%s\n' "$number" "$point" | sort -V | head -1)" = "$number" ] && echo "$number $path"
	done | sort -V)"
	[ -n "$older" ] || return 0
	previous="$(tail -1 <<<"$older" | cut -d' ' -f1)"

	while read -r number path; do
		[ "$number" != "$previous" ] || continue
		if ! grep -qF "### [x] $number " <<<"$roadmap" ||
			! git merge-base --is-ancestor "$(git -C "$path" rev-parse HEAD)" origin/main; then
			echo "Copia $number tenuta: non è ancora tutta in main."
		elif [ -n "$(git -C "$path" status --porcelain)" ]; then
			echo "Copia $number tenuta: contiene modifiche non salvate."
		elif compgen -G "$path/*.lock" >/dev/null; then
			echo "Copia $number tenuta: è aperta in Studio (se non lo è, cancella il file .lock)."
		else
			# Un place diverso dall'ultima build può contenere lavoro salvato da Studio: si mette da parte.
			place="$path/DragRacingGame.rbxl"
			if [ -f "$place" ] && ! cmp -s "$place" "$path/build/check.rbxl"; then
				mkdir -p "$root/build"
				mv "$place" "$root/build/place-$number.rbxl" || continue
				echo "Place $number messo da parte in build/place-$number.rbxl."
			fi
			git -C "$root" worktree remove "$path" 2>/dev/null
			# Su Windows una cartella vuota può restare se un programma la sta usando.
			[ ! -d "$path" ] || find "$path" -depth -type d -empty -delete 2>/dev/null
			if [ -e "$path/.git" ]; then echo "Copia $number NON eliminata: $path"; else echo "Copia $number eliminata."; fi
		fi
	done <<<"$older"
}

main "$@"
