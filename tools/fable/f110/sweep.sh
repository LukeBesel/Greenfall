#!/usr/bin/env bash
# [F110] The sweep, three processes at a time, then the tables (stats.py). About 8 minutes.
#   tools/fable/f110/sweep.sh [OUT_DIR]
cd "$(dirname "$0")/../../.."
out=${1:-/tmp/f110}
mkdir -p "$out"; rm -f "$out"/*.jsonl
GD=${GODOT_WRAPPER:-godot}
for spec in 1:0 3:0 5:0 3:3; do echo "$spec"; done | xargs -P 3 -I{} sh -c 's={}; timeout 1500 '"$GD"' --headless --path . res://tools/fable/f110/measure.tscn -- --f110-cleaners=${s%%:*} --f110-tier=${s##*:} --f110-out='"$out"'/c${s%%:*}t${s##*:}.jsonl 2>&1 | grep -a -m 6 "f110\|SCRIPT ERROR"'
python3 tools/fable/f110/stats.py "$out"
