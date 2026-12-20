#!/usr/bin/env bash
# X015: run GUT test files headless in a tree with an isolated XDG dir. usage: gut_files.sh <tree> <test.gd>...
t=$1; shift
X=/home/claude/xdg/x015; rm -rf $X/d $X/c $X/k; mkdir -p $X/d $X/c $X/k
args=""; for f in "$@"; do args="$args -gtest=res://tests/$f"; done
cd "$t" && XDG_DATA_HOME=$X/d XDG_CONFIG_HOME=$X/c XDG_CACHE_HOME=$X/k timeout 1500 nice -n 10 godot --headless --path . -s addons/gut/gut_cmdln.gd $args -gexit -glog=1 2>&1
