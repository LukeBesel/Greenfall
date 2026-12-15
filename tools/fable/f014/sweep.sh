#!/bin/bash
# F014: the whole grid of tests/test_fable_014.gd (test_sweep) as the
# tables of docs/fable/F014.md. Headless, about 3 minutes.
#   tools/fable/f014/sweep.sh          the tables
#   tools/fable/f014/sweep.sh --raw    the [f014] lines
cd "$(dirname "$0")/../../.." || exit 1
home=$(mktemp -d)
log=$(mktemp)
XDG_DATA_HOME="$home" godot --headless --path . -s addons/gut/gut_cmdln.gd \
	-gtest=res://tests/test_fable_014.gd -gunit_test_name=test_sweep -gexit >"$log" 2>&1
status=$?
if [ "$1" = "--raw" ]; then grep '^\[f014\]' "$log"; else python3 tools/fable/f014/table.py "$log"; fi
rm -rf "$home" "$log"
exit $status
