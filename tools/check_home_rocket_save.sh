#!/usr/bin/env bash
# [journey] A save from before the walk to Garden Row that had already built its rocket on the home
# pad still flies: makes a save by playing, writes that old state into it
# (tools/home_rocket_old_save.gd), loads it, opens the rocket and flies to the first base on its list.
# Checks: no script error, the rocket stands at home with Garden Row on its list, the hop lands, and
# the card moves on to waking that base. Exit 1 on a failure.
cd "$(dirname "$0")/.."
mkdir -p screenshots
DIR="home_rocket_$$"
LOG=screenshots/check_home_rocket_save.log
LOAD=screenshots/check_home_rocket_save_load.log
godot --headless --path . -- --fresh --orbit --no-intro --autoplay --time-scale=8 --quit-after=150 --save-dir="$DIR" >"$LOG" 2>&1  # [merge] 60 s left a 30 s game on a busy runner (card past the story chain)
godot --headless --path . -s tools/home_rocket_old_save.gd -- --save-dir="$DIR" 2>&1 | grep "^\[home-rocket\]" | tee -a "$LOG"
godot --headless --path . -- --orbit --no-intro --orbit-rocket-open=8 --orbit-survey-launch=1 --clarity-log --quit-after=90 --save-dir="$DIR" >"$LOAD" 2>&1
code=0
grep -q "^\[home-rocket\] written" "$LOG" || { echo "[home-rocket] FAIL the old state was not written"; code=1; }
if grep -q "SCRIPT ERROR" "$LOAD"; then echo "[home-rocket] FAIL script error on load"; grep -m3 -A2 "SCRIPT ERROR" "$LOAD"; code=1; fi
grep -q "^\[rocket\] parked true at site 0, list \[9" "$LOAD" || { echo "[home-rocket] FAIL no rocket at home with Garden Row on its list:"; grep -m2 "^\[rocket\]" "$LOAD"; code=1; }
grep -q "^\[hop\] hub 0 -> 9: ok" "$LOAD" || { echo "[home-rocket] FAIL the hop to Garden Row didn't land:"; grep -m3 "^\[hop\]" "$LOAD"; code=1; }
# The wake step's card title is its short job since the December snapshot (data/objectives.json
# hub_wake_2 "short": "Recover the lift coil"; the long "Wake base 2 of 6" is the Codex text).
grep -q "card: Recover the lift coil" "$LOAD" || { echo "[home-rocket] FAIL the card didn't move on to waking Garden Row (Recover the lift coil)"; grep "card:" "$LOAD" | tail -3; code=1; }
[ $code -eq 0 ] && echo "[home-rocket] PASS the rocket built at home still flies to Garden Row"
exit $code
