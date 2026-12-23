#!/usr/bin/env bash
# Pictures of a late work's model without the game (docs/LATE_WORKS.md). Takes the shared render lock.
set -e
cd "$(dirname "$0")/.."
M="${1:?model script}"; OUT="${2:?out dir}"; ST="${3:-1}"; CAMS="${4:-far:160,8,20;play:22,14,10}"; shift 4 || true
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
flock -o /tmp/gf-render.lock timeout 400 xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
  --resolution 1120x630 res://tools/late_view.tscn -- --model="res://${M#res://}" --out="$OUT" --stages="$ST" --cams="$CAMS" "$@" > "$OUT/view.log" 2>&1 || true
grep -aE "late-view|SCRIPT ERROR|SHADER ERROR|Parse Error|error\(|at: .*late" "$OUT/view.log" | head -40
