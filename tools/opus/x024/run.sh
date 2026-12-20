#!/bin/bash
# X024: tools/opus/x024/run.sh <planet> [extra args]  -> /tmp/x024_<planet>.log (one Godot at a time)
cd "$(dirname "$0")/../../.." || exit 1
export XDG_DATA_HOME=/home/claude/xdg/x024/data XDG_CONFIG_HOME=/home/claude/xdg/x024/cfg XDG_CACHE_HOME=/home/claude/xdg/x024/cache
P=$1; shift
if [ "$P" = tidewell_campaign ]; then A="--x024-campaign"; else A="--orbit-planet=$P"; fi
timeout 900 /home/claude/bin/godot --headless --path . -s res://tools/opus/x024/robot_proof_probe.gd -- --fresh --orbit --no-intro $A --save-dir=x024_$P "$@" > /tmp/x024_$P.log 2>&1
echo "EXIT $?" >> /tmp/x024_$P.log
grep -E "^\[x024\]|SCRIPT ERROR|Parse Error|^EXIT" /tmp/x024_$P.log
