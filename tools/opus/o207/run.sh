#!/usr/bin/env bash
# [O207] tools/opus/o207/run.sh NAME [extra args]: one isolated probe run -> /tmp/o207/NAME.log
set -u
here="$(cd "$(dirname "$0")/../../.." && pwd)"
name="$1"; shift
mkdir -p /tmp/o207
data="$(mktemp -d /tmp/o207/xdg_${name}_XXXX)"
mkdir -p "$data/cache" "$data/config"
XDG_DATA_HOME="$data" XDG_CACHE_HOME="$data/cache" XDG_CONFIG_HOME="$data/config" \
  timeout "${O207_TIMEOUT:-2400}" nice -n 5 godot --headless --path "$here" res://tools/opus/o207/alloc.tscn -- \
  --fresh --orbit --no-intro --no-steam --save-dir="o207_$name" "$@" > "/tmp/o207/$name.log" 2>&1
echo "exit $?" >> "/tmp/o207/$name.log"
