#!/bin/bash
# C317: run test_c2_316 (+ O135's own test C and neighbours) on the tree as is, then with O135's
# report diff applied, then revert. Run from the worktree root. Logs to $OUT (default /tmp/c316/c317).
set -u
OUT=${OUT:-/tmp/c316/c317}; mkdir -p "$OUT"
export XDG_DATA_HOME=/tmp/xdg/C316/data XDG_CONFIG_HOME=/tmp/xdg/C316/config XDG_CACHE_HOME=/tmp/xdg/C316/cache
DIFF=${DIFF:-$OUT/o135.diff}
git show origin/opus/O135-6762a034:docs/opus/O135.md | python3 -I tools/claude2/c316/extract_diff.py 1 > "$DIFF" 2>/dev/null
run() { # tag test [extra]
  local t0=$(date +%s.%N)
  timeout 900 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/$2.gd ${3:-} -gexit > "$OUT/$1_$2.log" 2>&1
  local rc=$?; local t1=$(date +%s.%N)
  printf '%-8s %-22s rc=%s %6.1fs %s | errors=%s\n' "$1" "$2" $rc $(echo "$t1-$t0"|bc) \
    "$(grep -E '^(Passing|Failing|Pending) Tests|^Asserts' "$OUT/$1_$2.log" | tr -s ' ' | tr '\n' ' ')" \
    "$(grep -c 'SCRIPT ERROR' "$OUT/$1_$2.log")"
}
SUITES=${SUITES:-"test_c2_316 test_campaign_parts test_homeward test_save_damage test_cradle_mode"}
for s in $SUITES; do run base $s; done
git apply "$DIFF" || { echo "diff does not apply"; exit 2; }
for s in $SUITES; do run patched $s; done
git checkout -- autoload/SaveManager.gd systems/cradle_mode.gd systems/homeward.gd
git status --short | grep -v '^??' || echo "reverted clean"
