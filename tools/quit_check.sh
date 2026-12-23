#!/bin/bash
# Loads every point that --quit-points recorded and compares it (tools/quit_points.gd).
# quit_check.sh POINTS_DIR SAVE_DIR_NAME OUT_DIR RUNNER... [-- extra game flags]
#   POINTS_DIR  .../app_userdata/NAME/quit_points      RUNNER  a command that takes: NAME SECONDS godot-args
# Each point runs in a data folder of its own, OUT_DIR/point. Summary: OUT_DIR/summary.txt. ONLY=regex picks points.
set -u
pts=$1; nr=$2; out=$3; run=$4; shift 4
mkdir -p "$out"; app=$(basename "$(dirname "$pts")")
for p in "$pts"/*/; do
	n=$(basename "$p"); [[ -n "${ONLY:-}" && ! $n =~ $ONLY ]] && continue
	mkdir "$out/$n" 2>/dev/null || continue   # another loop has it, or it is done
	user="$out/$n/godot/app_userdata/$app"; mkdir -p "$user"
	cp -r "$p/saves" "$user/saves_${nr}_round"; cp "$p/books.json" "$user/quit_books.json"
	"$run" "$out/$n" 420 -- --orbit --no-intro --seed=4471 --save-dir="$nr" --quit-check --time-scale=4 "$@" > "$out/$n.log" 2>&1
	r=$(grep -a '\[quit\] RESULT' "$out/$n.log" || echo "NO RESULT"); e=$(grep -ac 'SCRIPT ERROR' "$out/$n.log")
	echo "$n | $r | script errors $e" >> "$out/summary.txt"
	rm -rf "$out/$n/godot"
done
