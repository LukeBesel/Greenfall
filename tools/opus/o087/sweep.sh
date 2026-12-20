#!/bin/bash
# O087: real-game scoop sweep (tools/feel_probe.gd --feel=sweep) walking vs riding the hover-sled.
# Needs the O087 probe hooks applied first (uncommitted, revert after):
#   git apply tools/opus/o087/feel_probe_o087.diff   ...   git checkout tools/feel_probe.gd
# usage: tools/opus/o087/sweep.sh <label> [extra dev args...]   e.g.  sweep.sh sled3 --orbit-sled=3
set -u
cd "$(dirname "$0")/../../.."
export XDG_DATA_HOME=/home/claude/xdg/o087/d XDG_CACHE_HOME=/home/claude/xdg/o087/c XDG_CONFIG_HOME=/home/claude/xdg/o087/f
label=$1; shift
timeout 600 /home/claude/bin/godot --headless --fixed-fps 60 --path . -- --fresh --orbit --no-intro --feel=sweep --feel-sweep-s=25 --feel-quit "$@" > /tmp/o087_sweep_$label.log 2>&1
echo "exit $?"
grep -E "^\[sweep\]" /tmp/o087_sweep_$label.log | grep -v "left behind:"
