#!/usr/bin/env bash
# [F109] The whole sweep, three processes at a time, then the tables (stats.py).
#   tools/fable/f109/sweep.sh [OUT_DIR] [SEEDS]      about 12 minutes on 4 cores for 1-30
cd "$(dirname "$0")/../../.."
out=${1:-/tmp/f109}; seeds=${2:-1-30}
mkdir -p "$out"; rm -f "$out"/*.jsonl
GD=${GODOT_WRAPPER:-godot}
for crew in 2,1,0 4,1,0 6,1,0 2,2,0 4,2,0 6,2,0 4,2,3 6,2,3 6,3,3; do
	echo "$crew"
done | xargs -P 3 -I{} sh -c "timeout 1500 $GD --headless --path . res://tools/fable/f109/measure.tscn -- --f109-seeds=$seeds --f109-crew={} --f109-tiles=24 --f109-out=$out/c{}.jsonl 2>&1 | grep -a -m 5 'f109\|SCRIPT ERROR'"
python3 tools/fable/f109/stats.py "$out"
