#!/usr/bin/env bash
# Big crews bench: one crew size, run then Continue, in its own throwaway profile.
# usage: tools/big_crews/run.sh N OUTDIR [GAME_SECONDS] [extra game args...]
# GODOT=/path/to/godot overrides the engine. See docs/qa/big_crews.md.
set -u
n=$1; out=$(mkdir -p "$2" && cd "$2" && pwd); secs=${3:-120}; shift; shift; [ $# -gt 0 ] && shift
godot=${GODOT:-godot}
root=$(mktemp -d "${TMPDIR:-/tmp}/big_crews_${n}_XXXX")
mkdir -p "$root"/{data,cache,config}
cd "$(dirname "$0")/../.."
for phase in run reload; do
  fresh="--fresh"; [ $phase = reload ] && fresh=""
  XDG_DATA_HOME=$root/data XDG_CACHE_HOME=$root/cache XDG_CONFIG_HOME=$root/config \
    timeout 2400 "$godot" --headless --fixed-fps 60 --path . res://tools/big_crews/bench.tscn -- $fresh --orbit --no-intro --no-steam \
    --save-dir=big_crews_$n --bc-n=$n --bc-phase=$phase --bc-game-s=$secs --bc-out="$out/${n}_$phase.json" "$@" > "$out/${n}_$phase.log" 2>&1
  echo "exit $?" >> "$out/${n}_$phase.log"
done
rm -rf "$root"
