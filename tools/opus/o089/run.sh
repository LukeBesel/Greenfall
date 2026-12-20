#!/bin/bash
# O089: restore the pristine walk-all save and run the cargo probe once.
# usage: tools/opus/o089/run.sh PRISTINE_DIR LOG [--o089-only=...]
set -u
export XDG_DATA_HOME=${XDG_DATA_HOME:-/tmp/xdg-089/d} XDG_CACHE_HOME=${XDG_CACHE_HOME:-/tmp/xdg-089/c} XDG_CONFIG_HOME=${XDG_CONFIG_HOME:-/tmp/xdg-089/f}
U="$XDG_DATA_HOME/godot/app_userdata/Greenfall"
rm -rf "$U/saves_o089_round"
cp -a "$1" "$U/saves_o089_round"
cd "$(dirname "$0")/../../.."
timeout 560 godot --headless --path . -s res://tools/opus/o089/cargo_probe.gd -- --orbit --no-intro --save-dir=o089 "${@:3}" > "$2" 2>&1
echo "exit $?" >> "$2"
