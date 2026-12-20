#!/bin/bash
# O026: walk F016's cheapest-payback Lumi path with sales, the clean-block
# reward and the workload time kept apart, then print the horizon tables.
#   tools/opus/o026/sweep.sh                         both scenarios (~12 min)
#   O026_SCENARIO=lanes_boost_60m tools/opus/o026/sweep.sh
# Needs godot 4.7.2 on PATH. Uses throwaway XDG dirs.
cd "$(dirname "$0")/../../.." || exit 1
x=$(mktemp -d)
log=${O026_LOG:-$(mktemp)}
O026_SWEEP=1 XDG_DATA_HOME=$x/d XDG_CACHE_HOME=$x/c XDG_CONFIG_HOME=$x/cf nice -n 10 godot --headless --path . \
	-s addons/gut/gut_cmdln.gd -gtest=res://tests/test_opus_026.gd -gexit >"$log" 2>&1
status=$?
python3 tools/opus/o026/horizon.py "$log" "$@"
rm -rf "$x"
exit $status
