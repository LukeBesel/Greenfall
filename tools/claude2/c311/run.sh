#!/usr/bin/env bash
# [C311-C315] One run: tools/claude2/c311/run.sh NAME [extra args after --]; /tmp/c311/NAME.{log,json}
# Prefix C2_SKIP= to fly full flights (default adds --hop-skip, the player's skip key).
set -u
here="$(cd "$(dirname "$0")/../../.." && pwd)"
name="$1"; shift
mkdir -p /tmp/c311
data="/tmp/xdg/C311/run_$name"
rm -rf "$data"; mkdir -p "$data/data" "$data/cache" "$data/config"
start=$(date +%s)
XDG_DATA_HOME="$data/data" XDG_CACHE_HOME="$data/cache" XDG_CONFIG_HOME="$data/config" \
  timeout "${C2_TIMEOUT:-3000}" nice -n 5 godot --headless --path "$here" -s res://tools/claude2/c311/probe.gd -- \
  ${C2_BOOT---fresh --orbit --no-intro} ${C2_SKIP---hop-skip} --save-dir="c311_$name" --c2-out="/tmp/c311/$name.json" "$@" \
  > "/tmp/c311/$name.log" 2>&1
echo "exit $? wall $(( $(date +%s) - start )) s" >> "/tmp/c311/$name.log"
rm -rf "$data"
tail -1 "/tmp/c311/$name.log"
