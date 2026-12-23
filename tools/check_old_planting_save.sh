#!/usr/bin/env bash
# [v13goals] Planting is gone (owner, 26 Nov: the player only cleans): a save from the planting game
# loads clean and plays on. Makes a save by playing, writes the old planting state into it
# (tools/planting_old_save.gd: seeds, the seed step on the card, a planting Request, a thirsty
# planted cell, a Drip and a Seedling), plays on from it and checks: no script error, the seeds became
# cubes, the robots clean, the old plants grow by themselves, the card moved on. Done twice: for a
# version 5 save (before "no progress while the game is closed", away keys in it) and a version 6
# save (after it; planting's removal is version 7). Exit 1 on a failure.
#   tools/check_old_planting_save.sh [5|6]   one version only
cd "$(dirname "$0")/.."
mkdir -p screenshots
code=0
ASKS='\bplant (a|the|it|some|seeds?)\b|planting|watering|water (it|them|the (plants?|seeds?|garden))|seed tin|out of seeds|no seeds'
for V in ${1:-5 6}; do
	DIR="old_plant_${V}_$$"
	LOG=screenshots/check_old_planting_save_v$V.log
	godot --headless --path . -- --fresh --orbit --no-intro --autoplay --time-scale=8 --quit-after=60 --save-dir="$DIR" >"${LOG%.log}_make.log" 2>&1
	godot --headless --path . -s tools/planting_old_save.gd -- --save-dir="$DIR" --version=$V 2>&1 | grep "^\[old-planting\]" | tee "$LOG"
	godot --headless --path . -- --orbit --no-intro --autoplay --time-scale=8 --clarity-log --quit-after=90 --save-dir="$DIR" >"${LOG%.log}_load.log" 2>&1
	if grep -q "SCRIPT ERROR" "${LOG%.log}_load.log"; then echo "[old-planting] FAIL script error on load (version $V save)"; grep -m3 -A2 "SCRIPT ERROR" "${LOG%.log}_load.log"; code=1; fi
	if grep -E "^\[clarity\]" "${LOG%.log}_load.log" | grep -qiE "$ASKS"; then echo "[old-planting] FAIL the player is told to plant or water (version $V save):"; grep -E "^\[clarity\]" "${LOG%.log}_load.log" | grep -iE "$ASKS" | head -5; code=1; fi
	godot --headless --path . -s tools/planting_old_save.gd -- --save-dir="$DIR" --verify 2>&1 | grep "^\[old-planting\]" | tee -a "$LOG"
	[ "$(grep -c '^\[old-planting\] PASS' "$LOG")" -ge 2 ] || { echo "[old-planting] FAIL version $V save (see $LOG, ${LOG%.log}_load.log)"; code=1; }
done
[ "$code" -eq 0 ] && echo "[old-planting] PASS old saves of version ${1:-5 and 6} load without planting and play on"
exit $code
