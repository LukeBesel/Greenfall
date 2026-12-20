#!/usr/bin/env bash
# O251: one stress size, run + reload, in its own throwaway profile, with a memory watchdog.
# usage: tools/opus/o251/run.sh N OUTDIR [RSS_CAP_MB]
set -u
n=$1; out=$2; cap=${3:-6000}
mkdir -p "$out"
root=/home/claude/xdg/o251_$n
rm -rf "$root"; mkdir -p "$root"/{data,cache,config}
cd "$(dirname "$0")/../../.."
env_x="XDG_DATA_HOME=$root/data XDG_CACHE_HOME=$root/cache XDG_CONFIG_HOME=$root/config"
# warm the grid caches once (first-launch state would skew timings)
cp -a /home/claude/xdg/o051run/data/godot "$root/data/" 2>/dev/null
for phase in run reload; do
  extra="--fresh"; [ $phase = reload ] && extra=""
  env XDG_DATA_HOME=$root/data XDG_CACHE_HOME=$root/cache XDG_CONFIG_HOME=$root/config \
    nice -n 5 timeout 1500 godot --headless --path . res://tools/opus/o251/stress.tscn -- $extra --orbit --no-intro --no-steam \
    --save-dir=o251_$n --o251-n=$n --o251-phase=$phase --o251-rss-mb=$cap > "$out/${n}_$phase.log" 2>&1 &
  pid=$!
  # watchdog: stop on host pressure (MemAvailable under 2 GB)
  while kill -0 $pid 2>/dev/null; do
    avail=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)
    if [ "$avail" -lt 2000 ]; then echo "[o251] WATCHDOG host MemAvailable ${avail} MB: killed" >> "$out/${n}_$phase.log"; kill $pid; fi
    sleep 2
  done
  wait $pid; echo "exit $?" >> "$out/${n}_$phase.log"
done
