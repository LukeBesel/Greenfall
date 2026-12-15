#!/usr/bin/env bash
# [F081] Prints the Parts supply and remedy tables ([f081] lines) over 200 world seeds.
cd "$(dirname "$0")/../../.." || exit 1
F081_REPORT=1 "${GODOT:-godot}" --headless --path . -s addons/gut/gut_cmdln.gd \
	-gtest=res://tests/test_fable_081.gd -gunit_test_name=test_report -gexit 2>&1 | grep -E "^\[f081\]|Passing|Failing"
