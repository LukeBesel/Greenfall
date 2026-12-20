#!/usr/bin/env bash
# X002: O222's save-on-sled write/read probe on another world.
# usage: tools/opus/x002/run.sh <checkout root> <planet> <lake|islet|land> <tag> [--x002-jets]
# Write: --fresh --orbit-planet=<planet> --orbit-sled=1, ride, autosave call mid-ride, quit.
# Read: a new process Continues the same save (no --orbit-planet, no --orbit-sled).
set -u
root="$1"; pl="$2"; c="$3"; tag="$4"; shift 4; extra="$*"; plarg="--orbit-planet=$pl"; [[ "$extra" == *orbit-planet-hop* ]] && plarg=""
x="/home/claude/xdg/x002/$tag"; rm -rf "$x"; mkdir -p "$x"/{d,c,f}
export XDG_DATA_HOME="$x/d" XDG_CACHE_HOME="$x/c" XDG_CONFIG_HOME="$x/f"
g="/home/claude/bin/godot --headless --fixed-fps 120 --path $root -s res://tools/opus/x002/probe.gd --"
timeout 1200 $g --fresh --orbit --no-intro $plarg --orbit-sled=1 --save-dir=x002_$tag --x002-phase=write --x002-case=$c $extra > "$x/write.log" 2>&1
timeout 1200 $g --orbit --no-intro --save-dir=x002_$tag --x002-phase=read --x002-case=$c > "$x/read.log" 2>&1
echo "## $tag ($pl $c $extra) root=$root"
grep -h "\[x002\]" "$x/write.log" "$x/read.log"
