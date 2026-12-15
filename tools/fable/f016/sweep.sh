#!/bin/bash
# F016: walk the cheapest-payback path of Lumi's upgrades in every scenario
# of tests/test_fable_016.gd and print the tables of docs/fable/F016.md.
# Headless, about 8 minutes.
#   tools/fable/f016/sweep.sh                 path and summary per scenario
#   tools/fable/f016/sweep.sh --raw           the [f016] JSON lines
#   F016_STEPS=12 tools/fable/f016/sweep.sh   a shorter path
cd "$(dirname "$0")/../../.." || exit 1
home=$(mktemp -d)
log=$(mktemp)
F016_SWEEP=1 XDG_DATA_HOME="$home" godot --headless --path . -s addons/gut/gut_cmdln.gd \
	-gtest=res://tests/test_fable_016.gd -gunit_test_name=test_sweep -gexit >"$log" 2>&1
status=$?
if [ "$1" = "--raw" ]; then grep '^\[f016\] {' "$log"; else python3 tools/fable/f016/table.py "$log" "$@"; fi
rm -rf "$home" "$log"
exit $status
