#!/bin/bash
# F013: every arm of tests/test_fable_013.gd on three world seeds, as the
# table of docs/fable/F013.md. Headless, about 5 minutes.
#   tools/fable/f013/sweep.sh          the tables
#   tools/fable/f013/sweep.sh --raw    the [f013] lines
cd "$(dirname "$0")/../../.." || exit 1
home=$(mktemp -d)
log=$(mktemp)
XDG_DATA_HOME="$home" godot --headless --path . -s addons/gut/gut_cmdln.gd \
	-gtest=res://tests/test_fable_013.gd -gexit >"$log" 2>&1
status=$?
if [ "$1" = "--raw" ]; then grep '^\[f013\]' "$log"; else python3 tools/fable/f013/table.py "$log"; fi
rm -rf "$home" "$log"
exit $status
