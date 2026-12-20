#!/bin/bash
# [O111] One replay run in a fresh process. Usage: run.sh OUT.jsonl [extra args...]
# Env: GODOT (default /home/claude/bin/godot), O111_SEED (7), O111_FRAMES (600), O111_EVERY (60), O111_FPS (60)
set -u
cd "$(dirname "$0")/../../.."
OUT=$1; shift
: "${XDG_DATA_HOME:=/tmp/o111-xdg/data}" "${XDG_CACHE_HOME:=/tmp/o111-xdg/cache}" "${XDG_CONFIG_HOME:=/tmp/o111-xdg/config}"
export XDG_DATA_HOME XDG_CACHE_HOME XDG_CONFIG_HOME
mkdir -p "$XDG_DATA_HOME"
S=${O111_SEED:-7}
timeout ${O111_TIMEOUT:-900} "${GODOT:-/home/claude/bin/godot}" --headless --fixed-fps ${O111_FPS:-60} --path . \
  -s res://tools/opus/o111/replay_main.gd -- --fresh --orbit --autoplay --seed=$S --o111-seed=$S \
  --o111-frames=${O111_FRAMES:-600} --o111-every=${O111_EVERY:-60} --o111-out="$OUT" "$@"
