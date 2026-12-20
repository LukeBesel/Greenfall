#!/bin/sh
# O082: run the probe suite headless with isolated XDG dirs. Usage: tools/opus/o082/run.sh [gut test name filter]
set -e
X=${O082_XDG:-/tmp/o082-xdg}
mkdir -p "$X/d" "$X/c" "$X/cf"
export XDG_DATA_HOME="$X/d" XDG_CACHE_HOME="$X/c" XDG_CONFIG_HOME="$X/cf"
F=""
[ -n "$1" ] && F="-gunit_test_name=$1"
timeout 600 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_opus_082.gd $F -gexit 2>&1 | grep -E "\[o082\]|   frame|SCRIPT ERROR|Failed\]|^Tests|Passing Tests|Failing Tests|^Asserts"
