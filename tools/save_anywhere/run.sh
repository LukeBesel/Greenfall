#!/bin/bash
# Checks every copy that tools/save_anywhere/save_anywhere.gd took, each in a process of its own:
#   tools/save_anywhere/run.sh TAG [GAME_SECONDS_TO_PLAY] [PARALLEL]
# GODOT: the engine (default godot). GF_USER: the folder with the saves_TAG_NNN_round folders.
# With GD_WRAP=/path/to/wrapper, runs "WRAPPER NAME TIMEOUT args" instead (one user folder per NAME).
tag=$1; play=${2:-0}; par=${3:-2}
godot=${GODOT:-godot}
out=${SA_OUT:-/tmp/save_anywhere_$tag}; mkdir -p "$out"
one() {
	n=$1; k=$2
	args=(-- --orbit --no-intro --save-dir="$n" --save-anywhere=check --sa-play="$play" --autoplay --time-scale=8)
	if [ -n "$GD_WRAP" ]; then
		w=${WRAP_NAME:-roundtrip}_c$k; d=/workspace/xdg/$w/data/godot/app_userdata/Greenfall
		mkdir -p "$d"; rm -rf "$d"/saves_*; cp -r "$GF_USER/saves_${n}_round" "$d"/
		"$GD_WRAP" "$w" 400 "${args[@]}" > "$out/$n.log" 2>&1
	else
		timeout 400 "$godot" --headless --path . "${args[@]}" > "$out/$n.log" 2>&1
	fi
	grep -E '^\[save-anywhere\]|SCRIPT ERROR' "$out/$n.log"
	grep -qE '^\[save-anywhere\] (PASS|FAIL)' "$out/$n.log" || echo "[save-anywhere] FAIL $n (no answer)"
}
list=($(ls -d "$GF_USER"/saves_${tag}_*_round | sed -E 's/.*saves_(.*)_round/\1/'))
for ((k = 0; k < par; k++)); do
	(for ((i = k; i < ${#list[@]}; i += par)); do one "${list[i]}" "$k"; done) &
done
wait
cat "$out"/*.log | grep -cE '^\[save-anywhere\] PASS' | sed 's/^/passed: /'
