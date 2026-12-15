#!/usr/bin/env bash
# F020: run the event-driven predictor against the real-object opening simulation and print the
# per-wait and per-route error lines. Usage: tools/fable/f020/report.sh [path to godot]
set -euo pipefail
cd "$(dirname "$0")/../../.."
"${1:-godot}" --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_020.gd -gexit 2>&1 \
  | grep -E "^\[f020|Passing Tests|Failing Tests|\[Failed\]"
