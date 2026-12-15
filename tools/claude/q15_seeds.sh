#!/usr/bin/env bash
# [claude Q15] The start-area hex audit (planet/sites/hex_audit.gd) over several seeds and radii.
# Usage: SEEDS="0 1 2 3" R=65 LIFT=2 bash tools/claude/q15_seeds.sh
# Prints each seed's RESULT line and every STUCK hex; exit 1 if any hex within R m is stuck.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
SEEDS="${SEEDS:-0 1 2 3}"
R="${R:-50}"
LIFT="${LIFT:-0}"
if [[ ! $R =~ ^[0-9]+([.][0-9]+)?$ || ! $LIFT =~ ^[012]$ || ! $SEEDS =~ ^[0-9]+([[:space:]]+[0-9]+)*$ ]]; then
	echo 'Use numeric seed(s), a radius in metres and LIFT=0, 1 or 2.' >&2
	exit 2
fi
mkdir -p screenshots
code=0
for s in $SEEDS; do
	log="screenshots/q15_seed${s}_r${R}_lift${LIFT}.log"
	godot --headless --path . -- --fresh --save-dir=qa_q15 --orbit --no-intro --seed="$s" --hex-audit --hex-audit-r="$R" --hex-audit-lift="$LIFT" --hex-audit-quit >"$log" 2>&1 || code=1
	echo "seed $s: $(grep -m1 'RESULT' "$log")"
	grep 'STUCK' "$log"
	if ! grep -Eq '\[hexaudit\] RESULT hexes=[1-9][0-9]* ' "$log" || grep -Eq 'SCRIPT ERROR|SHADER ERROR|^ERROR:' "$log"; then
		echo "Incomplete audit or engine error in $log" >&2
		code=1
	elif ! grep -Eq '\[hexaudit\] RESULT hexes=[1-9][0-9]* stuck=0 big=0 ' "$log"; then
		echo "Blocked cells or oversized starter junk in $log" >&2
		code=1
	fi
done
exit $code
