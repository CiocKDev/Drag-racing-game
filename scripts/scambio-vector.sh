#!/usr/bin/env bash
# Sposta i modelli tra questa copia di lavoro e la cartella fissa del progetto "ModelliVector", usata da Vector
# e da Studio. Serve perché il controllo del computer non può aprire file sotto .claude/ (skill vector).
#   bash scripts/scambio-vector.sh cartella            stampa la cartella fissa e la crea se manca
#   bash scripts/scambio-vector.sh esporta <Id> ...    dopo Vector: controlla i .blend e prepara i .glb per Studio
#   bash scripts/scambio-vector.sh riprendi <Id> ...   dopo Studio: riporta qui i <Id>-studio.rbxm
set -euo pipefail
export PATH="$HOME/.rokit/bin:$PATH"
cd "$(dirname "$0")/.."
root="$(git worktree list --porcelain | sed -n '1s/^worktree //p')"
folder="$root/build/ModelliVector"
command="${1:-}"
[ $# -gt 0 ] && shift
mkdir -p "$folder" build

need() {
	[ -s "$1" ] || { echo "FERMO: manca $1. Ci sono:"; ls "$folder"; exit 1; }
}

case "$command" in
cartella)
	echo "$folder"
	;;
esporta)
	[ $# -gt 0 ] || { echo "Mancano gli id dei modelli."; exit 1; }
	for id in "$@"; do need "$folder/$id.blend"; done
	for id in "$@"; do cp "$folder/$id.blend" "blender/$id.blend"; done
	bash scripts/modelli.sh "$@"
	for id in "$@"; do
		cp "build/$id.glb" "$folder/$id.glb"
		# Un salvataggio vecchio farebbe credere che l'importazione sia già finita.
		rm -f "$folder/$id-studio.rbxm"
	done
	echo '{"name":"Importa","tree":{"$className":"DataModel"}}' >build/importa.project.json
	rojo build build/importa.project.json --output "$folder/Importa.rbxl" >/dev/null
	echo "Place vuoto e modelli per Studio in: $folder"
	;;
riprendi)
	[ $# -gt 0 ] || { echo "Mancano gli id dei modelli."; exit 1; }
	for id in "$@"; do need "$folder/$id-studio.rbxm"; done
	for id in "$@"; do cp "$folder/$id-studio.rbxm" "build/$id-studio.rbxm"; done
	echo "Ripresi in build/: $*"
	;;
*)
	echo "Uso: bash scripts/scambio-vector.sh cartella | esporta <Id> ... | riprendi <Id> ..."
	exit 1
	;;
esac
