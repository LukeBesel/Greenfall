#!/usr/bin/env bash
# [claude Q15] The start-area hex audit (planet/sites/hex_audit.gd) over several seeds and radii.
# Usage: tools/claude/q15_seeds.sh [SEEDS="0 1 2 3"] [R=50]   (about 1.5 min a seed on 4 cores)
# Prints each seed's RESULT line and every STUCK hex; exit 1 if any hex within R m is stuck.
cd "$(dirname "$0")/../.."
SEEDS="${SEEDS:-0 1 2 3}"
R="${R:-50}"
mkdir -p screenshots
code=0
for s in $SEEDS; do
	log="screenshots/q15_seed${s}_r${R}.log"
	godot --headless --path . -- --fresh --orbit --no-intro --seed="$s" --hex-audit --hex-audit-r="$R" --hex-audit-quit >"$log" 2>&1 || code=1
	echo "seed $s: $(grep -m1 'RESULT' "$log")"
	grep 'STUCK' "$log"
done
exit $code
