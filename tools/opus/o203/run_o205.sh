#!/bin/bash
# O205: the same game and the same frame deltas (--fixed-fps 60, global RNG seeded by the probe),
# with different wall time per frame or a different time scale. Compares the [o203] trace lines.
# Usage: GODOT=godot tools/opus/o203/run_o205.sh OUTDIR   (one Godot at a time; ~1 min per run here)
set -u
OUT=${1:-/tmp/o205}; mkdir -p "$OUT"
G=${GODOT:-godot}
run() { name=$1; shift; timeout 900 "$G" --headless --fixed-fps 60 --path . res://tools/opus/o203/probe.tscn -- --fresh --orbit --no-intro --robots=scoopie:3,haulbug:1 --seed=7 --o203-mode=trace "$@" > "$OUT/$name.log" 2>&1; echo "$name exit=$?"; grep "\[o203\] trace 5" "$OUT/$name.log" | cut -c1-260; }
run s_base
run s_base_again
run s_wall12 --o203-wall-ms=12
run s_scale4 --time-scale=4
