#!/usr/bin/env bash
# Verdance's ending, closed in the middle of every step and opened again (story/verdance_ending.gd).
# Each run loads the save of the one before, closes the window in the next step, and must open in
# the step that was closed: the film plays again if it was not over, nothing else is shown twice.
# GODOT="path/to/wrapper" replaces `godot --headless --path .`. Exit 1 on a failure.
cd "$(dirname "$0")/.."
RUN="${GODOT:-godot --headless --path .}"
DIR="ending_$$"
code=0
run() {  # what must be on screen first, where to close, extra arguments
	local want="$1" at="$2"; shift 2
	local out; out=$($RUN -- --orbit --no-intro --save-dir="$DIR" --ending-auto --ending-close="$at" "$@" 2>&1)
	echo "$out" | grep -E "^\[ending|SCRIPT ERROR"
	echo "$out" | grep -q "first on screen '$want', closed in" || { echo "[ending-reload] FAIL wanted '$want' first"; code=1; }
}
run film film --fresh --ending-stage
run film stats
run stats credits
run credits next
run next play
run "" play
[ $code -eq 0 ] && echo "[ending-reload] PASS"
exit $code
