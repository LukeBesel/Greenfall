#!/usr/bin/env bash
# [F046] Prints the straight-line / road-order comparison ([f046] lines) on the painted banks.
cd "$(dirname "$0")/../../.." || exit 1
F046_REPORT=1 "${GODOT:-godot}" --headless --path . -s addons/gut/gut_cmdln.gd \
	-gtest=res://tests/test_fable_046.gd -gunit_test_name=test_report -gexit 2>&1 | grep -E "^\[f046\]|Passing|Failing"
