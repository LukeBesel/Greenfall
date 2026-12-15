#!/bin/bash
# F017: time real trips on foot and on the sled (tests/test_fable_017.gd),
# then run the pacing comparison and its checks. Headless, about 1 minute.
#   tools/fable/f017/sweep.sh           tables and [f017-check] PASS / FAIL
#   tools/fable/f017/sweep.sh --raw     the [f017] JSON lines
cd "$(dirname "$0")/../../.." || exit 1
home=$(mktemp -d)
log=$(mktemp)
F017_SWEEP=1 XDG_DATA_HOME="$home" godot --headless --path . -s addons/gut/gut_cmdln.gd \
	-gtest=res://tests/test_fable_017.gd -gunit_test_name=test_trip_table -gexit >"$log" 2>&1 || { tail -20 "$log"; exit 1; }
if [ "$1" = "--raw" ]; then grep '^\[f017\] {' "$log"; status=0; else python3 tools/fable/f017/sled_pace.py "$log" --check; status=$?; fi
rm -rf "$home" "$log"
exit $status
