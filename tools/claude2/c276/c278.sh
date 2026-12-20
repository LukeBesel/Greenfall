#!/bin/bash
# [C278] tools/claude2/c276/c278.sh NAME SPEND [minutes]
NAME=$1; SPEND=$2; MIN=${3:-70}
export XDG_DATA_HOME=/tmp/xdg/C276/data XDG_CONFIG_HOME=/tmp/xdg/C276/config XDG_CACHE_HOME=/tmp/xdg/C276/cache
mkdir -p $XDG_DATA_HOME $XDG_CONFIG_HOME $XDG_CACHE_HOME /tmp/c276
cd "$(dirname "$0")/../../.."
start=$(date +%s)
timeout ${C2_TIMEOUT:-7000} godot --headless --path . -s res://tools/claude2/c276/c278_launch.gd -- \
  --fresh --orbit --no-intro --autoplay --time-scale=8 --save-dir=c278_$NAME \
  --c278-spend=$SPEND --c278-minutes=$MIN --c278-out=/tmp/c276/c278_$NAME.json > /tmp/c276/c278_$NAME.log 2>&1
echo "exit=$? wall=$(( $(date +%s) - start ))s" >> /tmp/c276/c278_$NAME.log
