#!/usr/bin/env bash
# [O053] One leak run: tools/opus/o053/run.sh NAME [extra -- args]; writes /tmp/o053/NAME.{log,json}.
set -u
here="$(cd "$(dirname "$0")/../../.." && pwd)"
name="$1"; shift
mkdir -p /tmp/o053
data="$(mktemp -d /tmp/o053/xdg_${name}_XXXX)"
mkdir -p "$data/cache" "$data/config"
XDG_DATA_HOME="$data" XDG_CACHE_HOME="$data/cache" XDG_CONFIG_HOME="$data/config" \
  timeout "${O053_TIMEOUT:-5400}" nice -n 5 godot --headless --path "$here" -s tools/opus/o053/leak_probe.gd -- \
  --fresh --orbit --no-intro ${O053_SKIP---hop-skip} --save-dir="o053_$name" --o053-out="/tmp/o053/$name.json" "$@" \
  > "/tmp/o053/$name.log" 2>&1
echo "exit $?" >> "/tmp/o053/$name.log"
