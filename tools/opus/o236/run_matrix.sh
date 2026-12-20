#!/usr/bin/env bash
# [O236] Runtime matrix: for each config (a list of patch names), apply the patches to the
# worktree in the given order, drop in the other workers' test files (read from their
# origin/opus/* branches, never committed here), run every suite, record pass/fail and
# assert counts, then restore the production files and remove the foreign tests.
# usage: run_matrix.sh <worktree> <repo-with-opus-refs> <out.tsv> "name:p1,p2" ...
set -u
WT=$1; REPO=$2; OUT=$3; shift 3
GODOT=/home/claude/bin/godot
P=$WT/tools/opus/o236/patches
FOREIGN=${O236_FOREIGN:-"011 012 015 024 124 125 135 029"}
NEIGH="test_save_damage test_profiles test_campaign_parts test_profile_rewards test_decor test_money test_extras test_crash_site test_cradle_mode test_homeward test_save test_orbit_save test_save_tree test_story_arc"
OWN=${O236_OWN:-test_opus_236}
export XDG_DATA_HOME=/home/claude/xdg/O236/d XDG_CACHE_HOME=/home/claude/xdg/O236/c XDG_CONFIG_HOME=/home/claude/xdg/O236/cf
mkdir -p $XDG_DATA_HOME $XDG_CACHE_HOME $XDG_CONFIG_HOME
cd "$WT" || exit 1
restore() {
  git checkout -q -- autoload/GameState.gd autoload/SaveManager.gd systems/cradle_mode.gd systems/decor.gd systems/homeward.gd systems/profile_slots.gd
  for i in $FOREIGN; do rm -f tests/test_opus_$i.gd tests/test_opus_$i.gd.uid; done
}
trap restore EXIT
for cfg in "$@"; do
  name=${cfg%%:*}; list=${cfg#*:}
  restore
  for i in $FOREIGN; do git -C "$REPO" show origin/opus/O$i-6762a034:tests/test_opus_$i.gd > tests/test_opus_$i.gd; done
  ok=1
  for p in ${list//,/ }; do
    [ -z "$p" ] && continue
    f="$P/$p.diff"; [ -f "$f" ] || f="$WT/tools/opus/o236/extra/$p.diff"
    git apply --whitespace=nowarn "$f" || { echo "APPLY FAIL $name $p"; ok=0; }
  done
  [ $ok = 1 ] || continue
  suites="$OWN"; for i in $FOREIGN; do suites="$suites test_opus_$i"; done; suites="$suites ${O236_NEIGH-$NEIGH}"
  for s in $suites; do
    [ -f tests/$s.gd ] || continue
    log=/tmp/o236_${name}_$s.log
    timeout 600 $GODOT --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/$s.gd -gexit > $log 2>&1
    rc=$?
    tests=$(grep -E '^Tests ' $log | tail -1 | awk '{print $2}')
    passing=$(grep -E '^Passing Tests' $log | tail -1 | awk '{print $3}')
    failing=$(grep -E '^Failing Tests' $log | tail -1 | awk '{print $3}')
    asserts=$(grep -E '^Asserts' $log | tail -1 | awk '{print $2}')
    serr=$(grep -c 'SCRIPT ERROR' $log)
    printf '%s\t%s\t%s\trc=%s\ttests=%s\tpass=%s\tfail=%s\tasserts=%s\tscript_errors=%s\n' "$(date -u +%H:%M:%S)" "$name" "$s" "$rc" "$tests" "${passing:-0}" "${failing:-0}" "$asserts" "$serr" | tee -a "$OUT"
  done
done
