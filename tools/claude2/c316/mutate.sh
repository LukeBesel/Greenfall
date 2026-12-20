#!/bin/bash
# C318: "does each critical test still fail when its fix alone is removed?"
# In a disposable worktree at the pinned base (WT, with the source branches' tests/tools copied in,
# untracked): apply ALL fix diffs, run every case's test (expect PASS), then for each case apply all
# diffs but its own and run its test (expect FAIL), then revert. Cases: CASES file, one per line:
#   NAME  DIFF_PATH  TEST_SCRIPT  [GUT extra args, e.g. -gunit_test_name=foo]
# DIFF_PATH /dev/null = observation only (run in ALL, no removal). TEST_SCRIPT '-' = background fix: always applied, never removed or run on its own.
# Usage: WT=/tmp/c316/mut OUT=/tmp/c316/c318 mutate.sh CASES
set -u; CASES=$1; OUT=${OUT:-/tmp/c316/c318}; mkdir -p "$OUT"
export XDG_DATA_HOME=/tmp/xdg/C316/data XDG_CONFIG_HOME=/tmp/xdg/C316/config XDG_CACHE_HOME=/tmp/xdg/C316/cache
cd "$WT" || exit 2
reset() { git checkout -q -- . ; }
ap() { [ "$1" = /dev/null ] && return 0; git apply "$1" 2>/dev/null || git apply --recount "$1"; }
run() { # tag name test extra
  local t0=$(date +%s); timeout 1200 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/$3.gd ${4:-} -gexit > "$OUT/$1_$2.log" 2>&1
  local rc=$?; local fail=$(grep -m1 -E '^Failing Tests' "$OUT/$1_$2.log" | tr -dc 0-9); local pass=$(grep -m1 -E '^Passing Tests' "$OUT/$1_$2.log" | tr -dc 0-9)
  echo "$1 $2 $3 rc=$rc pass=${pass:-?} fail=${fail:-0} errors=$(grep -c 'SCRIPT ERROR' "$OUT/$1_$2.log") $(( $(date +%s)-t0 ))s"
}
mapfile -t L < <(grep -v '^#' "$CASES" | grep .)
reset; for l in "${L[@]}"; do set -- $l; ap "$2" || { echo "ALL: $1 does not apply"; exit 3; }; done
echo "# ALL applied: $(git diff --stat | tail -1)"
for l in "${L[@]}"; do set -- $l; [ "$3" = "-" ] && continue; run all "$1" "$3" "${4:-}"; done
for x in "${L[@]}"; do set -- $x; xn=$1; [ "$3" = "-" -o "$2" = /dev/null ] && continue
  reset; for l in "${L[@]}"; do set -- $l; [ "$1" = "$xn" ] && continue; ap "$2"; done
  set -- $x; run minus "$1" "$3" "${4:-}"
done
reset; echo "# reverted: $(git status --short | grep -vc '^??') tracked changes"
