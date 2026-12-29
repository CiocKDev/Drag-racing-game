#!/usr/bin/env bash
# Controlla, pulisce ed esporta insieme tutti i modelli di Vector di un punto (docs/MODELLI.md):
#   bash scripts/modelli.sh NeonCityCrane NeonCityGate
# Legge blender/<Id>.blend; scrive build/<Id>.glb e .json, e build/modelli.png con tutti i modelli.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
mkdir -p build/logs
[ $# -gt 0 ] || { echo "Uso: bash scripts/modelli.sh <Id> [<Id> ...]"; exit 1; }

BLENDER="${BLENDER:-$(ls -d "/c/Program Files/Blender Foundation"/*/blender.exe 2>/dev/null | sort -V | tail -1)}"
[ -x "$BLENDER" ] || { echo "FERMO: Blender non trovato. Indicarlo con BLENDER=<percorso>."; exit 1; }
for id in "$@"; do
	[ -f "blender/$id.blend" ] || { echo "FERMO: manca blender/$id.blend. Ci sono:"; ls blender; exit 1; }
done

pids=()
for id in "$@"; do
	"$BLENDER" --disable-autoexec -b "blender/$id.blend" --python-exit-code 1 \
		-P scripts/controlla-modello.py -P scripts/esporta-auto.py >"build/logs/$id.log" 2>&1 &
	pids+=($!)
done
result=0
for index in "${!pids[@]}"; do
	id="${@:index+1:1}"
	if wait "${pids[$index]}"; then
		grep '^MODELLO' "build/logs/$id.log" | sed 's/^MODELLO //'
	else
		result=1
		echo "FALLITO $id"
		tail -15 "build/logs/$id.log"
	fi
done
[ "$result" -eq 0 ] || exit 1

"$BLENDER" -b --python-exit-code 1 -P scripts/foto-modelli.py -- "$@" >build/logs/foto.log 2>&1 ||
	{ echo "FALLITO build/modelli.png"; tail -15 build/logs/foto.log; exit 1; }
echo "Immagine: build/modelli.png"
echo "Da importare in Studio, da $(pwd -W 2>/dev/null || pwd)/build:"
for id in "$@"; do echo "  $id.glb -> $id-studio.rbxm"; done
