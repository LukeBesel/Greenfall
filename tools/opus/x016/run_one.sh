#!/usr/bin/env bash
# X016: run one GUT test file headless in this worktree with an isolated XDG dir. usage: run_one.sh NNN
cd "$(dirname "$0")/../../.."
X=/home/claude/xdg/x016
rm -rf $X; mkdir -p $X/d $X/c $X/k
XDG_DATA_HOME=$X/d XDG_CONFIG_HOME=$X/c XDG_CACHE_HOME=$X/k timeout 600 nice -n 10 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_opus_$1.gd -gexit -glog=1 2>&1
