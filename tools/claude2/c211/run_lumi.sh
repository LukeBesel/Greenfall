#!/bin/bash
# [C211] One real-game Lumi rate run. Usage: run_lumi.sh NAME PLANET MINUTES UPGRADES [OUTDIR]
# Private XDG dirs; the `godot` wrapper on PATH rations processes. Prints the [c211] lines.
set -u
NAME=$1; PLANET=$2; MIN=$3; UPS=$4; OUT=${5:-/tmp/c211}
mkdir -p "$OUT" /tmp/xdg/C211/$NAME
export XDG_DATA_HOME=/tmp/xdg/C211/$NAME/data XDG_CONFIG_HOME=/tmp/xdg/C211/$NAME/config XDG_CACHE_HOME=/tmp/xdg/C211/$NAME/cache
cd "$(dirname "$0")/../../.."
S=$(date +%s)
timeout 1500 godot --headless --path . -s tools/claude2/c211/launch.gd -- --fresh --orbit --orbit-planet=$PLANET --no-intro \
  --autoplay --time-scale=8 --save-dir=c211_$NAME --c211-minutes=$MIN --c211-upgrades=$UPS --c211-out=$OUT/$NAME.json \
  > $OUT/$NAME.log 2>&1
echo "$NAME exit=$? wall=$(( $(date +%s) - S ))s $(grep -c 'SCRIPT ERROR' $OUT/$NAME.log) script errors; $(grep 'c211\] DONE' $OUT/$NAME.log | cut -c1-200)"
rm -rf /tmp/xdg/C211/$NAME
