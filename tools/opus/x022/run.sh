#!/bin/bash
# usage: run.sh TAG SIZE RULE [STEP] [MIN]  (one Godot at a time; logs to tools/opus/x022/logs/TAG.txt)
cd "$(dirname "$0")/../../.."
export XDG_DATA_HOME=/home/claude/xdg/x022/data XDG_CONFIG_HOME=/home/claude/xdg/x022/cfg XDG_CACHE_HOME=/home/claude/xdg/x022/cache
TAG=$1; SIZE=$2; RULE=$3; STEP=${4:-0.5}; MIN=${5:-90}
start=$(date -u +%H:%M:%S)
TIMEFORMAT="cpu_user_s %U cpu_sys_s %S wall_s %R"
{ time X022_SIZES=$SIZE X022_MIN=$MIN X022_SEEDS=1 X022_RULE=$RULE X022_STEP=$STEP \
  /home/claude/bin/godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/x022/reloc_probe.gd -gexit > /tmp/x022/$TAG.full 2>&1 ; } 2>> /tmp/x022/$TAG.full
grep -h "^\[x022\]\|cpu_user_s\|SCRIPT ERROR" /tmp/x022/$TAG.full > tools/opus/x022/logs/$TAG.txt
echo "start $start end $(date -u +%H:%M:%S)" >> tools/opus/x022/logs/$TAG.txt
