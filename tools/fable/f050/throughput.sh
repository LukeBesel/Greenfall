#!/usr/bin/env bash
# [F050] Prints the boats x drivers throughput table ([f050] lines).
cd "$(dirname "$0")/../../.." || exit 1
F050_REPORT=1 "${GODOT:-godot}" --headless --path . -s addons/gut/gut_cmdln.gd \
	-gtest=res://tests/test_fable_050.gd -gunit_test_name=test_report -gexit 2>&1 | grep -E "^\[f050\]|Passing|Failing"
