#!/usr/bin/env bash
# O222: write a save while riding the sled with 3 carried bales, quit, Continue, and check the
# stack and the way off. usage: tools/opus/o222/run.sh lake|land|islet   (isolated XDG dirs)
set -eu
c="${1:-islet}"
x="/tmp/x222_run/$c"; rm -rf "$x"; mkdir -p "$x"/{d,c,f}
export XDG_DATA_HOME="$x/d" XDG_CACHE_HOME="$x/c" XDG_CONFIG_HOME="$x/f"
g="godot --headless --fixed-fps 120 --path . -s res://tools/opus/o222/probe.gd --"
timeout 900 $g --fresh --orbit --no-intro --orbit-sled=1 --save-dir=o222_$c --o222-phase=write --o222-case=$c > "$x/write.log" 2>&1
timeout 900 $g --orbit --no-intro --save-dir=o222_$c --o222-phase=read --o222-case=$c > "$x/read.log" 2>&1
grep -h "\[o222\]" "$x/write.log" "$x/read.log"
