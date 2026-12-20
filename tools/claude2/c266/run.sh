#!/bin/bash
# Usage: tools/claude2/c266/run.sh <case> <log> [extra godot user args...]
# Runs the C266 harness on a forced first Rime landing (--planet-start=rime, the CradleMode path
# that a rocket arrival takes) with private XDG dirs. Pass extra args to change the start.
CASE=$1; LOG=$2; shift 2
export XDG_DATA_HOME=/tmp/xdg/C266/data XDG_CONFIG_HOME=/tmp/xdg/C266/config XDG_CACHE_HOME=/tmp/xdg/C266/cache
mkdir -p $XDG_DATA_HOME $XDG_CONFIG_HOME $XDG_CACHE_HOME
cd "$(dirname "$0")/../../.."
START=${C266_START:---fresh --orbit --no-intro --planet-start=rime}
T0=$(date +%s.%N)
timeout ${C266_TIMEOUT:-1500} godot --headless --path . ${C266_ENGINE_ARGS} -s res://tools/claude2/c266/probe.gd -- $START --save-dir=${C266_SAVE:-c266_$CASE} --c266=$CASE "$@" > "$LOG" 2>&1
RC=$?
echo "wall $(echo "$(date +%s.%N) - $T0" | bc) s" >> "$LOG"
echo "rc=$RC" >> "$LOG"
grep -E "^\[c266\]|SCRIPT ERROR|^\[walk-opening\]|^wall " "$LOG" | head -150
exit $RC
