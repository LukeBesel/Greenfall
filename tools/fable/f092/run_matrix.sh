#!/usr/bin/env bash
# [F092] First launch, Continue and a second fresh profile of the same build, each with the
# system's file cache emptied first ("cold") and left as it is ("warm").
#
#   tools/fable/f092/run_matrix.sh OUT_DIR [REPEATS]
#
# States of the user folder (a throwaway XDG_DATA_HOME each run, copied from a template):
#   first    empty: nothing of the game on this machine yet
#   fresh2   the caches the first launch leaves (grid and globe .bin files), no save
#   continue those caches and a save made by playing 75 s (one autosave)
# Cold needs root (it writes /proc/sys/vm/drop_caches); without it only the warm rows are real.
set -u
OUT="${1:?out dir}"; REPS="${2:-3}"
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
mkdir -p "$OUT"
run() { # home log json play
  XDG_DATA_HOME="$1" timeout 400 godot --headless --path "$ROOT" -s tools/fable/f092/launch_probe.gd -- \
    --orbit --no-intro --load-report --launch-json="$3" --launch-play="$4" > "$2" 2>&1
}
cold() { sync; echo 3 > /proc/sys/vm/drop_caches 2>/dev/null || echo "cannot drop caches"; }
if [ ! -d "$OUT/tpl_continue" ]; then
  rm -rf "$OUT/tpl_first" "$OUT/tpl_fresh2"; mkdir -p "$OUT/tpl_first"
  run "$OUT/tpl_continue" "$OUT/make_save.log" "$OUT/make_save.json" 75
  cp -r "$OUT/tpl_continue" "$OUT/tpl_fresh2"
  find "$OUT/tpl_fresh2" -type d -name 'saves*' -prune -exec rm -rf {} +
  find "$OUT/tpl_fresh2" "$OUT/tpl_continue" -type d -name logs -prune -exec rm -rf {} +
fi
for rep in $(seq 1 "$REPS"); do
  for temp in cold warm; do
    for state in first fresh2 continue; do
      H="$OUT/home_run"; rm -rf "$H"; cp -r "$OUT/tpl_$state" "$H"
      [ "$temp" = cold ] && cold
      run "$H" "$OUT/${state}_${temp}_$rep.log" "$OUT/${state}_${temp}_$rep.json" 6
      echo "$state $temp $rep: $(grep -h 'f092\] loader done' "$OUT/${state}_${temp}_$rep.log")"
    done
  done
done
rm -rf "$OUT/home_run"
