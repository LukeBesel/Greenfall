#!/bin/bash
# X020: run GUT test files one at a time (nice'd, isolated XDG). Usage: run_tests.sh OUTDIR test_a test_b ...
cd /home/claude/x020 || exit 2
out="$1"; shift; mkdir -p "$out"
export XDG_DATA_HOME=/home/claude/xdg/x020/data XDG_CONFIG_HOME=/home/claude/xdg/x020/config XDG_CACHE_HOME=/home/claude/xdg/x020/cache
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
for t in "$@"; do
  s=$(date +%s)
  timeout 900 nice -n 10 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/$t.gd -gexit > "$out/$t.log" 2>&1
  rc=$?
  sum=$(grep -E "^(Passing|Failing|Risky|Asserts|Tests)|Totals" -A0 "$out/$t.log" | tr '\n' ' ' | tr -s ' ')
  echo "$t rc=$rc $(( $(date +%s)-s ))s $sum"
done
