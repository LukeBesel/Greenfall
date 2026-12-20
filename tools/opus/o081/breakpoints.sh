#!/usr/bin/env bash
# O081 (input for O087): where does a vehicle beat the boosted walker? Haul distance x junk density
# on a Verdance-sized globe (grid level 7, r 1840 m), 3 neighbouring blocks, MID loadout, seed 4471.
# Usage: tools/opus/o081/breakpoints.sh [outdir]   (~8 min on one core)
set -euo pipefail
cd "$(dirname "$0")/../../.."
out="${1:-/tmp/o081}"
mkdir -p "$out"
: > "$out/bp.log"
for haul in 60 150 300 600; do
  for dens in 1 0.3 0.1; do
    timeout 900 godot --headless --path . -s res://tools/opus/o081/run.gd -- \
      modes=boost,sled1,sled3,sledhaul1,sledhaul3,sweeper,sweeperm level=7 cells=3 haul=$haul density=$dens >> "$out/bp.log" 2>&1
  done
done
python3 tools/opus/o081/table.py "$out/bp.log"
