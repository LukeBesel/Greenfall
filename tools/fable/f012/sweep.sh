#!/bin/bash
# F012: three players, three world seeds and two candidate changes over the
# first 100 West Bank hexes. Prints one line per run. Headless, about 2 min.
cd "$(dirname "$0")/../../.." || exit 1
home=$(mktemp -d)
log=$(mktemp)
XDG_DATA_HOME="$home" godot --headless --path . -s addons/gut/gut_cmdln.gd \
	-gtest=res://tests/test_fable_012.gd -gunit_test_name=test_three_players -gexit >"$log" 2>&1
status=$?
python3 tools/fable/f012/table.py "$log"
grep '^\[f012\] depart' "$log"
rm -rf "$home" "$log"
exit $status
