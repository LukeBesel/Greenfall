#!/usr/bin/env bash
# O051: world hash of the start site after a cold load. usage: hash_run.sh PLANET OUT.log [extra]
set -u
planet=$1; out=$2; shift 2
root=${O051_XDG:-/home/claude/xdg/o051run}
mkdir -p "$root"/{data,cache,config}
cd "$(dirname "$0")/../../.."
XDG_DATA_HOME=$root/data XDG_CACHE_HOME=$root/cache XDG_CONFIG_HOME=$root/config \
  nice -n 5 timeout 300 godot --headless --path . -s res://tools/opus/o051/world_hash.gd -- --fresh --orbit --no-intro \
  --orbit-planet="$planet" "$@" > "$out" 2>&1
echo "exit $?" >> "$out"
