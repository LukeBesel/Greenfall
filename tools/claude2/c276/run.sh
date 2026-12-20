#!/bin/bash
# [C276] One novice run. Usage: tools/claude2/c276/run.sh NAME [extra args...]
# Private XDG dirs, unique save dir, fixed 30 fps, 4x, keyboard + rhythm at 520 ms.
NAME=$1; shift
export XDG_DATA_HOME=/tmp/xdg/C276/data XDG_CONFIG_HOME=/tmp/xdg/C276/config XDG_CACHE_HOME=/tmp/xdg/C276/cache
mkdir -p $XDG_DATA_HOME $XDG_CONFIG_HOME $XDG_CACHE_HOME /tmp/c276
cd "$(dirname "$0")/../../.."
start=$(date +%s)
timeout ${C2_TIMEOUT:-3000} godot --headless --fixed-fps 30 --path . -s res://tools/claude2/c276/launch.gd -- \
  --fresh --orbit --no-intro --time-scale=4 --save-dir=c276_$NAME \
  --walk-opening-full --walk-opening-keys --walk-opening-rhythm --walk-opening-reaction-ms=520 \
  --c2-out=/tmp/c276/$NAME.json "$@" > /tmp/c276/$NAME.log 2>&1
rc=$?
echo "exit=$rc wall=$(( $(date +%s) - start ))s" >> /tmp/c276/$NAME.log
