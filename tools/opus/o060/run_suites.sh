#!/bin/bash
# O060: run GUT suites one at a time in a checkout and print pass/fail/assert counts per suite.
# usage: run_suites.sh <checkout> suite1 suite2 ...
set -u
dir=$1; shift
export XDG_DATA_HOME=/tmp/xdg-060/d XDG_CACHE_HOME=/tmp/xdg-060/c XDG_CONFIG_HOME=/tmp/xdg-060/f
mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME"
for s in "$@"; do
  out=$(cd "$dir" && timeout 500 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/$s.gd -gexit 2>&1)
  t=$(echo "$out" | grep -E "^Tests " | awk '{print $2}')
  p=$(echo "$out" | grep -E "^Passing Tests" | awk '{print $3}')
  f=$(echo "$out" | grep -E "^Failing Tests" | awk '{print $3}')
  pe=$(echo "$out" | grep -E "^Risky/Pending" | awk '{print $2}')
  a=$(echo "$out" | grep -E "^Asserts" | awk '{print $2}')
  echo "$s tests=$t pass=$p fail=${f:-0} pending=${pe:-0} asserts=$a"
  echo "$out" | grep -E "\[Failed\]" | head -5
done
