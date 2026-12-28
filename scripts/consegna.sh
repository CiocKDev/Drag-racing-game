#!/usr/bin/env bash
# Consegna un ramo con un comando solo: riporta main, controlla, invia, apre la pull request e aspetta l'esito.
# Uso: bash scripts/consegna.sh "feat: 1.6 il click soddisfa" <<'FINE'
# descrizione della pull request
# FINE
# Se la pull request esiste già la aggiorna; senza titolo invia solo i nuovi commit.
set -uo pipefail
export PATH="$HOME/.rokit/bin:$PATH:/c/Program Files/GitHub CLI"

# Esegue in silenzio; mostra i messaggi solo se fallisce.
quiet() {
	local output
	output="$("$@" 2>&1)" || { echo "$output"; return 1; }
}

main() {
	cd "$(dirname "$0")/.." || exit 1
	local title="${1:-}" branch body="" state
	branch="$(git branch --show-current)"
	[ -n "$branch" ] && [ "$branch" != main ] || { echo "FERMO: serve un ramo, non main."; exit 1; }
	[ -z "$(git status --porcelain)" ] || { echo "FERMO: ci sono modifiche senza commit."; git status --short; exit 1; }
	[ -z "$title" ] || body="$(cat)"

	git fetch -q origin || exit 1
	git merge -q --no-edit origin/main || { echo "FERMO: conflitti con main da risolvere."; git status --short; exit 1; }
	bash scripts/check.sh || exit 1
	rojo build default.project.json --output build/Prova.rbxl >/dev/null && echo "Da provare in Studio: $(pwd -W 2>/dev/null || pwd)/build/Prova.rbxl"
	quiet git push -u origin HEAD || exit 1

	state="$(gh pr view "$branch" --json state --jq .state 2>/dev/null)"
	if [ "$state" = OPEN ]; then
		[ -z "$title" ] || quiet gh pr edit "$branch" --title "$title" --body "$body" || exit 1
	elif [ -n "$title" ]; then
		quiet gh pr create --base main --head "$branch" --title "$title" --body "$body" || exit 1
	else
		echo "Ramo inviato, senza pull request (manca il titolo)."
		exit 0
	fi
	gh pr view "$branch" --json url --jq '"Pull request: " + .url' 2>/dev/null

	local attempt
	for attempt in 1 2 3 4 5 6; do # i controlli compaiono dopo qualche secondo
		sleep 5
		[ -z "$(gh pr checks "$branch" --json name --jq '.[].name' 2>/dev/null)" ] || break
	done
	if gh pr checks "$branch" --watch --interval 15 >build/logs/github.log 2>&1; then
		echo "Controlli su GitHub: OK"
	else
		echo "Controlli su GitHub: NON riusciti"
		tail -5 build/logs/github.log
		exit 1
	fi
}

main "$@"
exit
