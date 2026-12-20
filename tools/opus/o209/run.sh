#!/usr/bin/env bash
# [O209] tools/opus/o209/run.sh NAME SRC_XDG_DATA SAVE_DIR [extra]: copies a profile made by an
# O206 five-world run (SRC_XDG_DATA = its XDG_DATA_HOME, SAVE_DIR = its --save-dir) into a fresh
# isolated XDG dir and loads it (no --fresh). Output /tmp/o209/NAME.log
set -u
here="$(cd "$(dirname "$0")/../../.." && pwd)"
name="$1"; src="$2"; sd="$3"; shift 3
mkdir -p /tmp/o209
data="$(mktemp -d /tmp/o209/xdg_${name}_XXXX)"
cp -a "$src/." "$data/"
mkdir -p "$data/cache" "$data/config"
XDG_DATA_HOME="$data" XDG_CACHE_HOME="$data/cache" XDG_CONFIG_HOME="$data/config" \
  timeout "${O209_TIMEOUT:-1200}" nice -n 5 godot --headless --path "$here" res://tools/opus/o209/map.tscn -- \
  --orbit --no-intro --no-steam --save-dir="$sd" "$@" > "/tmp/o209/$name.log" 2>&1
echo "exit $?" >> "/tmp/o209/$name.log"
