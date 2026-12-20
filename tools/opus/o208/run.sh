#!/usr/bin/env bash
# [O208] tools/opus/o208/run.sh NAME CFG SEED [extra args]: one isolated probe run -> /tmp/o208/NAME.log
# CFG: home98 | spread331 | home33. Example: run.sh base_208 home98 208 --o208-p=6
set -u
here="$(cd "$(dirname "$0")/../../.." && pwd)"
name="$1"; cfg="$2"; s="$3"; shift 3
mkdir -p /tmp/o208
d="$(mktemp -d /tmp/o208/xdg_${name}_XXXX)"
XDG_DATA_HOME="$d" XDG_CACHE_HOME="$d/c" XDG_CONFIG_HOME="$d/g" timeout "${O208_TIMEOUT:-1200}" nice -n 5 \
  godot --headless --path "$here" res://tools/opus/o208/zones.tscn -- --fresh --orbit --no-intro --no-steam \
  --save-dir="o208_$name" --o208-cfg="$cfg" --o208-seed="$s" "$@" > "/tmp/o208/$name.log" 2>&1
echo "exit $?" >> "/tmp/o208/$name.log"
rm -rf "$d"
