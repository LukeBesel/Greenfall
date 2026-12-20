#!/bin/bash
# run.sh <checkout> <probe.gd> <tag> [args...]: fresh copy of the walk save, then the probe.
set -u
export XDG_DATA_HOME=/home/claude/xdg/x029/data XDG_CONFIG_HOME=/home/claude/xdg/x029/cfg XDG_CACHE_HOME=/home/claude/xdg/x029/cache
D=$XDG_DATA_HOME/godot/app_userdata/Greenfall
co=$1; probe=$2; tag=$3; shift 3
rm -rf $D/saves_x029r_round; cp -a $D/saves_x029_round $D/saves_x029r_round
cd $co && timeout 900 /home/claude/bin/godot --headless --path . -s res://tools/opus/x029/$probe -- --orbit --no-intro --save-dir=x029r "$@" > /tmp/x029_$tag.log 2>&1
echo "exit $?"
