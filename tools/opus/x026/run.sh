#!/usr/bin/env bash
# [X026] One run: tools/opus/x026/run.sh NAME [extra -- args]; writes /tmp/x026/NAME.{log,json}.
set -u
here="$(cd "$(dirname "$0")/../../.." && pwd)"
name="$1"; shift
mkdir -p /tmp/x026
data="$(mktemp -d /tmp/x026/xdg_${name}_XXXX)"
mkdir -p "$data/cache" "$data/config"
XDG_DATA_HOME="$data" XDG_CACHE_HOME="$data/cache" XDG_CONFIG_HOME="$data/config" \
  timeout "${X026_TIMEOUT:-5400}" nice -n 5 /home/claude/bin/godot --headless --path "$here" -s tools/opus/x026/leak_probe.gd -- \
  --fresh --orbit --no-intro ${X026_SKIP---hop-skip} --save-dir="x026_$name" --x026-out="/tmp/x026/$name.json" "$@" \
  > "/tmp/x026/$name.log" 2>&1
echo "exit $?" >> "/tmp/x026/$name.log"
