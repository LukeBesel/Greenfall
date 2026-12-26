#!/usr/bin/env bash
# A focus loss during a load (the player clicks on another window while the loading screen is
# up) must not write anything: before the scene has loaded the save, GameState is a blank game.
# Writes a save, loads it with a focus loss on every loading frame (tools/midload_save_probe.gd),
# and checks that the game loaded what was written and that the file on disk is byte for byte
# the same. Exit 1 on a failure.
cd "$(dirname "$0")/.."
DIR="midload_$$"
case "$(uname -s)" in  # where Godot keeps the player's files
	Darwin) DATA="$HOME/Library/Application Support/Godot" ;;
	MINGW* | MSYS* | CYGWIN*) DATA="$(cygpath -u "$APPDATA")/Godot" ;;
	*) DATA="${XDG_DATA_HOME:-$HOME/.local/share}/godot" ;;
esac
ROOT="$DATA/app_userdata/Greenfall/saves_${DIR}_round"
godot --headless --path . -- --fresh --orbit --no-intro --save-dir="$DIR" --orbit-reload=write 2>&1 | grep -E "^\[reload\]|SCRIPT ERROR"
cp "$ROOT/p1/slot_0.save" "/tmp/midload_$$.save" || { echo "[midload] FAIL no save written at $ROOT"; exit 1; }
godot --headless --path . res://tools/midload_save_probe.tscn -- --orbit --no-intro --save-dir="$DIR" --orbit-reload=read 2>&1 | grep -E "^\[reload\]|^\[probe\]|SCRIPT ERROR" | tee "/tmp/midload_$$.log"
code=0
grep -q "PASS" "/tmp/midload_$$.log" || code=1
grep -q "SCRIPT ERROR" "/tmp/midload_$$.log" && code=1
grep -qE "^\[probe\] [1-9]" "/tmp/midload_$$.log" || { echo "[midload] FAIL the probe never lost focus during the load"; code=1; }
cmp -s "$ROOT/p1/slot_0.save" "/tmp/midload_$$.save" || { echo "[midload] FAIL the save on disk changed during the load"; code=1; }
[ $code -eq 0 ] && echo "[midload] PASS the save loaded as written and the file is unchanged"
rm -rf "$ROOT" "/tmp/midload_$$.save" "/tmp/midload_$$.log"
exit $code
