#!/usr/bin/env bash
# [O230] One reboot case: write (fresh world, place, save) then read (new process, Continue).
# Usage: tools/opus/o230/run.sh CASE [LOGDIR]. Needs XDG_* set to isolated dirs and godot on PATH or GODOT.
cd "$(dirname "$0")/../../.." || exit 1
G="${GODOT:-godot}"
K="$1"; L="${2:-/tmp/o230}"; mkdir -p "$L"
D="o230_case$K"
timeout -k 10 240 "$G" --headless --path . -s res://tools/opus/o230/reboot.gd -- --fresh --orbit --no-intro --orbit-sled=1 \
	--save-dir="$D" --o230-phase=write --o230-case="$K" >"$L/w$K.log" 2>&1; echo "write rc=$?"
timeout -k 10 300 "$G" --headless --path . -s res://tools/opus/o230/reboot.gd -- --orbit --no-intro \
	--save-dir="$D" --o230-phase=read --o230-case="$K" >"$L/r$K.log" 2>&1; echo "read rc=$?"
grep -ah "^\[o230\]\|SCRIPT ERROR\|^\[hop\]" "$L/w$K.log" "$L/r$K.log"
