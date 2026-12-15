#!/bin/bash
# F011: play every policy of tests/test_fable_011.gd on three world seeds
# and print the table of docs/fable/F011.md. Headless, about 40 s.
#   tools/fable/f011/sweep.sh            the table
#   tools/fable/f011/sweep.sh --raw      the [f011] JSON lines
cd "$(dirname "$0")/../../.." || exit 1
home=$(mktemp -d)
log=$(mktemp)
XDG_DATA_HOME="$home" godot --headless --path . -s addons/gut/gut_cmdln.gd \
	-gtest=res://tests/test_fable_011.gd -gunit_test_name=test_sweep -gexit >"$log" 2>&1
status=$?
if [ "$1" = "--raw" ]; then grep '^\[f011\] {' "$log"; else python3 tools/fable/f011/table.py "$log"; fi
rm -rf "$home" "$log"
exit $status
