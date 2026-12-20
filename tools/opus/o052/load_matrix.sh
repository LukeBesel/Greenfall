#!/usr/bin/env bash
# O052: per-planet fresh (empty user://) vs cached --load-report runs, one Godot at a time.
# Usage: tools/opus/o052/load_matrix.sh <logdir> <reps> [planets...]
# Needs: godot on PATH, XDG_DATA_HOME set to a disposable dir (never a real profile).
set -u
LOG=${1:?logdir}; REPS=${2:-3}; shift 2
PLANETS=${@:-verdance ochre tidewell rime anvil}
: "${XDG_DATA_HOME:?set a disposable XDG_DATA_HOME}"
U="$XDG_DATA_HOME/godot/app_userdata/Greenfall"
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
mkdir -p "$LOG"
run() {  # planet state rep
	local f="$LOG/$1_$2_$3.log"
	local t0=$(date +%s.%N)
	nice -n 5 godot --headless --path "$ROOT" -- --fresh --orbit --orbit-planet="$1" --load-report --quit-after=40 > "$f" 2>&1
	echo "wall_s $(echo "$(date +%s.%N) - $t0" | bc)" >> "$f"
	echo "$1 $2 $3 $(tail -1 "$f")"
}
for p in $PLANETS; do
	for r in $(seq 1 "$REPS"); do
		rm -rf "$U"; run "$p" fresh "$r"   # empty user://: every grid/geosphere/shell-map cache rebuilt
		run "$p" cached "$r"               # same user:// right after: caches present
	done
done
