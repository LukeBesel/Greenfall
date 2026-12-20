#!/usr/bin/env bash
# X021: tools/opus/x021/run.sh <src_dir> <tag> <tree> -- <game args>
# copies the save tree <src_dir> (XDG layout d/c/f) to /tmp/x021/run/<tag> so every run starts from the same bytes,
# then runs the probe from checkout <tree>; prints the [x021]/[crew] unstrand lines.
set -eu
src="$1"; tag="$2"; tree="$3"; shift 4
x="/tmp/x021/run/$tag"; rm -rf "$x"; mkdir -p "$x"
if [ "$src" != none ]; then cp -a "$src"/d "$src"/c "$src"/f "$x"/; else mkdir -p "$x"/{d,c,f}; fi
export XDG_DATA_HOME="$x/d" XDG_CACHE_HOME="$x/c" XDG_CONFIG_HOME="$x/f"
timeout 900 /home/claude/bin/godot --headless --fixed-fps 60 --path "$tree" -s res://tools/opus/x021/probe.gd -- "$@" > "$x/log.txt" 2>&1 || echo "exit $?"
grep -h "\[x021\]\|unstrand\|SCRIPT ERROR\|Parse Error" "$x/log.txt" | cut -c1-600 | head -80
