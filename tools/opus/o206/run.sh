#!/usr/bin/env bash
# [O206] One leak run: tools/opus/o206/run.sh NAME [extra -- args]; writes /tmp/o206/NAME.{log,json}.
set -u
here="$(cd "$(dirname "$0")/../../.." && pwd)"
name="$1"; shift
mkdir -p /tmp/o206
data="$(mktemp -d /tmp/o206/xdg_${name}_XXXX)"
mkdir -p "$data/cache" "$data/config"
XDG_DATA_HOME="$data" XDG_CACHE_HOME="$data/cache" XDG_CONFIG_HOME="$data/config" \
  timeout "${O206_TIMEOUT:-5400}" nice -n 5 godot --headless --path "$here" -s tools/opus/o206/leak_probe.gd -- \
  --fresh --orbit --no-intro ${O206_SKIP---hop-skip} --save-dir="o206_$name" --o206-out="/tmp/o206/$name.json" "$@" \
  > "/tmp/o206/$name.log" 2>&1
echo "exit $?" >> "/tmp/o206/$name.log"
