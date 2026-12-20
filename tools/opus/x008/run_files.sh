#!/usr/bin/env bash
# X008: run a few GUT files in a tree (private XDG), print pass/fail per test file.
# usage: run_files.sh <tree> <xdg_dir> test_a.gd test_b.gd ...
tree=$1; x=$2; shift 2
sel=""; for t in "$@"; do sel="$sel,res://tests/$t"; done
cd "$tree" && XDG_DATA_HOME=$x/d XDG_CONFIG_HOME=$x/c XDG_CACHE_HOME=$x/k nice -n 10 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=${sel#,} -gexit -glog=1 2>&1 | sed 's/\x1b\[[0-9;]*m//g'
