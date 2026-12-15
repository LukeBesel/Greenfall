#!/bin/sh
# [F090 / F087] Prints the replay tables. Usage: tools/fable/f090/report.sh [seeds]
# Needs godot on PATH and an imported project (godot --headless --import --path .).
cd "$(dirname "$0")/../../.." || exit 1
for t in 090 087; do
	F090_SEEDS="${1:-12}" F090_REPORT=1 F087_REPORT=1 godot --headless --path . -s addons/gut/gut_cmdln.gd \
		-gtest=res://tests/test_fable_$t.gd -gexit 2>&1 | grep -E "^F0(87|90) \||Passing|Failing|Pending|Asserts"
done
