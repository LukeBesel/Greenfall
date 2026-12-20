#!/usr/bin/env bash
# O081: matched workload table (walk / boost / boostall / sled 1-3 / sledhaul / sweeper MODEL).
# Usage: tools/opus/o081/sweep.sh [outdir]   (~10 min on one core)
set -euo pipefail
cd "$(dirname "$0")/../../.."
out="${1:-/tmp/o081}"
mkdir -p "$out"
for lv in mid entry; do
  timeout 1500 godot --headless --path . -s res://tools/opus/o081/run.gd -- \
    seed=4471,1234,777 levels=$lv cells=4 haul=60 > "$out/o081_$lv.log" 2>&1
  python3 tools/opus/o081/table.py "$out/o081_$lv.log"
done
