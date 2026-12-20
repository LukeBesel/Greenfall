#!/usr/bin/env bash
# X028: tools/opus/x028/run.sh <phase> <case> <dir> [from_dir] -- extra args
# phase census|write|read|read2. read* copy <from_dir> to <dir> first, so each read starts from untouched bytes.
# Save dir name is always x028 inside each isolated XDG dir.
set -u
ph="$1"; c="$2"; d="/home/claude/xdg/x028/run/$3"; from="${4:-}"; shift 4 2>/dev/null || shift $#
rm -rf "$d"
if [ -n "$from" ]; then cp -a "/home/claude/xdg/x028/run/$from" "$d"; else mkdir -p "$d"/{d,c,f}; fi
export XDG_DATA_HOME="$d/d" XDG_CACHE_HOME="$d/c" XDG_CONFIG_HOME="$d/f"
g="/home/claude/bin/godot --headless --fixed-fps 120 --path /home/claude/x028 -s res://tools/opus/x028/probe.gd --"
if [ "$ph" = write ] || [ "$ph" = census ]; then base="--fresh --orbit --no-intro"; else base="--orbit --no-intro"; fi
timeout 1500 $g $base --save-dir=x028 --x028-phase=$ph --x028-case=$c "$@" > "$d/$ph.log" 2>&1 || echo "exit $?"
grep -h "\[x028\]\|\[unstrand\]\|\[bellford\] bridge\|SCRIPT ERROR\|Parse Error" "$d/$ph.log" | head -60
