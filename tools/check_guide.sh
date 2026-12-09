#!/usr/bin/env bash
# [guide] Owner, 8 Dec: "It should guide you easily through the game". Two headless runs with the
# clarity log's guide checks on (tools/clarity_log.gd, --clarity-strict):
#   1. a new game played by the autoplayer for GUIDE_PLAY_S wall-clock seconds (about a quarter of
#      an hour of game time): no stretch without a card or with nothing to act on, never two guides
#      drawn at once, the beam where the card's step sends Lumi and on ground he can walk to;
#   2. that game's save loaded: the card and its guide are up within 3 game seconds.
# Exit 1 on a FAULT line, a script error or a missing verdict. Logs: screenshots/check_guide.log, check_guide_load.log
cd "$(dirname "$0")/.."
mkdir -p screenshots
DIR="check_guide_$$"
LOG=screenshots/check_guide.log
LOAD=screenshots/check_guide_load.log
code=0
timeout -k 30 1500 godot --headless --path . -- --fresh --orbit --no-intro --autoplay --time-scale=8 --clarity-log --clarity-strict \
	--quit-after="${GUIDE_PLAY_S:-200}" --save-dir="$DIR" >"$LOG" 2>&1 || { echo "[guide] FAIL the played run exited $?"; code=1; }
timeout -k 30 900 godot --headless --path . -- --orbit --no-intro --clarity-log --clarity-strict --clarity-load-quit \
	--quit-after=600 --save-dir="$DIR" >"$LOAD" 2>&1 || { echo "[guide] FAIL the loaded run exited $?"; code=1; }
for f in "$LOG" "$LOAD"; do
	if grep -q "SCRIPT ERROR" "$f"; then echo "[guide] FAIL script error in $f"; grep -m3 -A2 "SCRIPT ERROR" "$f"; code=1; fi
	if grep -q "FAULT(" "$f"; then echo "[guide] FAIL faults in $f:"; grep -m12 "FAULT(" "$f"; code=1; fi
	grep "\[clarity\].* guide: [0-9]* faults" "$f" | tail -n 1
done
grep -q "\[clarity\].* guide: [0-9]* faults" "$LOG" || { echo "[guide] FAIL the played run wrote no guide summary"; code=1; }
if grep -q "after the load: card and guide up" "$LOAD"; then
	grep -m1 "after the load:" "$LOAD"
else
	echo "[guide] FAIL the loaded run never said the card and guide were up (no save loaded, or no card)"; code=1
fi
[ "$code" -eq 0 ] && echo "[guide] PASS"
exit $code
