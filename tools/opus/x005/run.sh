#!/usr/bin/env bash
# X005: one O251 stress size in its own throwaway profile, with a memory watchdog.
# usage: tools/opus/x005/run.sh N OUTDIR TAG [PHASES] [extra probe args...]
#   PHASES default "run reload"; "equiv" for the 30-minute far-only behaviour run.
#   Run from the checkout to measure (base copy, or a copy with the far-turns diff applied).
set -u
n=$1; out=$2; tag=$3; phases=${4:-"run reload"}; shift 4 2>/dev/null || shift $#
mkdir -p "$out"
root=/home/claude/xdg/x005/${tag}_$n
rm -rf "$root"; mkdir -p "$root"/{data,cache,config}
cd "$(dirname "$0")/../../.."
# The box is shared: start only with 3.5 GB free, kill our own run under 1.2 GB, retry 4 times.
for phase in $phases; do
  extra="--fresh"; [ $phase = reload ] && extra=""
  log="$out/${tag}_${n}_$phase.log"
  for try in 1 2 3 4; do
    while [ "$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)" -lt 3500 ]; do sleep 5; done
    env XDG_DATA_HOME=$root/data XDG_CACHE_HOME=$root/cache XDG_CONFIG_HOME=$root/config \
      nice -n 5 timeout 3000 /home/claude/bin/godot --headless --path . res://tools/opus/x005/stress.tscn -- $extra --orbit --no-intro --no-steam \
      --save-dir=x005_$n --o251-n=$n --o251-phase=$phase "$@" > "$log" 2>&1 &
    pid=$!
    killed=0
    while kill -0 $pid 2>/dev/null; do
      avail=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)
      if [ "$avail" -lt 1200 ]; then echo "[o251] WATCHDOG host MemAvailable ${avail} MB: killed" >> "$log"; kill $pid; killed=1; fi
      sleep 2
    done
    wait $pid; echo "exit $? try $try load $(cut -d' ' -f1-3 /proc/loadavg)" >> "$log"
    [ $killed = 0 ] && break
    cp "$log" "$log.try$try"
  done
done
