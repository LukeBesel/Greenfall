#!/bin/bash
# O181-O185 · run one Opus achievement suite (or a neighbour) with isolated XDG dirs.
# usage: tools/opus/o181/run.sh test_opus_181 [more suites...]
set -u
cd "$(dirname "$0")/../../.."
export XDG_DATA_HOME=${XDG_DATA_HOME:-/home/claude/xdg/o181/d} XDG_CACHE_HOME=${XDG_CACHE_HOME:-/home/claude/xdg/o181/c} XDG_CONFIG_HOME=${XDG_CONFIG_HOME:-/home/claude/xdg/o181/g}
mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME"
GODOT=${GODOT:-godot}
for s in "$@"; do
  echo "=== $s"
  timeout 600 "$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/$s.gd -gexit 2>&1 \
    | grep -E "^\[(Passed|Failed|Pending)|Tests |Passing|Failing|Asserts|SCRIPT ERROR|ERROR|Parse Error|---- |FAILED|\[Failed\]|^\s+at |Totals|Scripts" | sort | uniq -c | sort -rn | head -40
done
