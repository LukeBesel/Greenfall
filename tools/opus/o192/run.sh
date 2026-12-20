#!/usr/bin/env bash
# O192 fresh-process matrix. Each scenario: seed -> one interrupted process -> fresh check process.
cd "$(dirname "$0")/../../.." || exit 1
W=$(mktemp -d)
g(){ XDG_DATA_HOME=$W/d XDG_CACHE_HOME=$W/c XDG_CONFIG_HOME=$W/f timeout 120 godot --headless --audio-driver Dummy --path . -s res://tools/opus/o192/fresh.gd -- --save-dir=o192 "--phase=$1" 2>&1 | grep "^O192"; echo "  exit=${PIPESTATUS[0]}"; }
for s in ${O192_SCENARIOS:-save close kill wait_kill kill_late}; do
  rm -rf "$W"; mkdir -p "$W"
  echo "== $s"; g seed; g "$s"; g check
done
rm -rf "$W"
