#!/usr/bin/env bash
# O065: real-game yard reach on every Rime far base, one fresh run per base.
# FarYard's own --faryard-reach hook: every spot's E point and the bin with nothing built,
# then with bench, locker and Bot Bay all built (the most colliders any build order reaches).
# Usage: GODOT=/path/to/godot tools/opus/o065/reach_all.sh [first] [last]   (from the repo root)
set -u
GODOT=${GODOT:-godot}
first=${1:-1}; last=${2:-15}
fail=0
for h in $(seq "$first" "$last"); do
  log=$(mktemp)
  timeout 200 "$GODOT" --headless --path . -- --fresh --orbit --no-intro --orbit-planet=rime \
    --orbit-hop="$h" --hop-skip --faryard-reach --faryard-reach-quit --save-dir=o065 >"$log" 2>&1
  rc=$?
  echo "hub $h exit $rc"
  grep -E "prefab layout|reach base|FAIL|NO POINT" "$log"
  [ $rc -eq 0 ] || fail=1
  rm -f "$log"
done
exit $fail
