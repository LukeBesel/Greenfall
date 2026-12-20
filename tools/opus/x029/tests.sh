#!/bin/bash
# tests.sh <checkout> <tag> test...: runs each GUT file, prints pass/fail counts.
export XDG_DATA_HOME=/home/claude/xdg/x029/data XDG_CONFIG_HOME=/home/claude/xdg/x029/cfg XDG_CACHE_HOME=/home/claude/xdg/x029/cache
co=$1; tag=$2; shift 2
cd $co
for t in "$@"; do
  timeout 900 /home/claude/bin/godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/$t.gd -gexit > /tmp/x029_t_${tag}_$t.log 2>&1
  ec=$?
  echo "$t exit=$ec $(grep -E '^(Tests|Passing Tests|Failing Tests|Asserts|Pending)' /tmp/x029_t_${tag}_$t.log | tr -s ' ' | tr '\n' ' ')"
done
