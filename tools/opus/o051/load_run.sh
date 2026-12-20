#!/usr/bin/env bash
# O051: one cold headless load with --load-report in an isolated profile.
# usage: tools/opus/o051/load_run.sh PLANET STATE(fresh|cached) OUT.log [extra args]
set -u
planet=$1; state=$2; out=$3; shift 3
root=${O051_XDG:-/home/claude/xdg/o051run}
if [ "$state" = fresh ]; then rm -rf "$root"; fi
mkdir -p "$root"/{data,cache,config}
cd "$(dirname "$0")/../../.."
XDG_DATA_HOME=$root/data XDG_CACHE_HOME=$root/cache XDG_CONFIG_HOME=$root/config \
  nice -n 5 timeout 240 godot --headless --path . -- --fresh --orbit --no-intro \
  --orbit-planet="$planet" --load-report --quit-after=25 "$@" > "$out" 2>&1
echo "exit $?" >> "$out"
