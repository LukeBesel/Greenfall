#!/usr/bin/env bash
# VD29 (issue #98): save between a hex's cleanup and its first greenery, then Continue twice from
# that save, then Continue once more from the save made after the greenery. [vd29] lines.
# Usage: tools/claude/vd29_run.sh [OUTDIR]   (run from the repo root)
set -u
cd "$(dirname "$0")/../.."
OUT="${1:-/tmp/vd29}"
mkdir -p "$OUT"
NAME="vd29_$$"
UD="$(godot --headless --path . -s res://tools/claude/vd29_userdir.gd 2>/dev/null | grep '^USERDIR ' | cut -d' ' -f2-)"
SD="$UD/saves_${NAME}_round"
P="res://tools/claude/vd29_probe.gd"
godot --headless --path . -s $P -- --fresh --orbit --no-intro --save-dir=$NAME --vd29=save > "$OUT/save.log" 2>&1
grep '^\[vd29\]' "$OUT/save.log"
rm -rf "$OUT/s0" && cp -r "$SD" "$OUT/s0"
for n in 1 2; do
	rm -rf "$SD" && cp -r "$OUT/s0" "$SD"
	echo "=== Continue $n from the save before greenery"
	godot --headless --path . -s $P -- --orbit --no-intro --save-dir=$NAME --vd29=load --vd29-save-after > "$OUT/load$n.log" 2>&1
	grep '^\[vd29\]' "$OUT/load$n.log"
done
echo "=== Continue 3 from the save made after Continue 2's greenery"
godot --headless --path . -s $P -- --orbit --no-intro --save-dir=$NAME --vd29=load --vd29-watch=120 > "$OUT/load3.log" 2>&1
grep '^\[vd29\]' "$OUT/load3.log"
rm -rf "$SD"
