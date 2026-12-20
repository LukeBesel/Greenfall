#!/usr/bin/env bash
# [O237] Apply a patch configuration to the worktree, run test_opus_237 with O237_LABEL=<name>
# (card sequences go to $XDG_DATA_HOME/godot/app_userdata/*/o237/<name>.jsonl), optionally the
# listed suites (foreign tests are read from their origin/opus/* branches, never committed),
# then restore every production file and remove the foreign tests.
# usage: run_cfg.sh <worktree> <repo> <out.tsv> "name:p1,p2[:suite1,suite2]" ...
set -u
WT=$1; REPO=$2; OUT=$3; shift 3
GODOT=/home/claude/bin/godot
P=$WT/tools/opus/o237/patches; PS=$WT/tools/opus/o237/patches_src
export XDG_DATA_HOME=/home/claude/xdg/O237/d XDG_CACHE_HOME=/home/claude/xdg/O237/c XDG_CONFIG_HOME=/home/claude/xdg/O237/cf
mkdir -p $XDG_DATA_HOME $XDG_CACHE_HOME $XDG_CONFIG_HOME
cd "$WT" || exit 1
FILES="systems/story_arc.gd systems/homeward.gd systems/homeward_director.gd story/objectives.gd story/survey_route.gd planet/sites/hub_plan.gd tools/beam_audit.gd"
restore() { git checkout -q -- $FILES; for f in tests/test_opus_*.gd; do case $f in tests/test_opus_237.gd) ;; *) git ls-files --error-unmatch $f >/dev/null 2>&1 || rm -f $f $f.uid;; esac; done; }
trap restore EXIT
for cfg in "$@"; do
  name=$(echo "$cfg" | cut -d: -f1); list=$(echo "$cfg" | cut -d: -f2); suites=$(echo "$cfg" | cut -s -d: -f3)
  restore; ok=1
  for p in ${list//,/ }; do f=$P/$p.diff; [ -f $f ] || f=$PS/$p.diff
    git apply --whitespace=nowarn $f || { echo "APPLY FAIL $name $p"; ok=0; }; done
  [ $ok = 1 ] || continue
  for s in test_opus_237 ${suites//,/ }; do
    id=${s#test_opus_}
    if [ "$s" != test_opus_237 ] && [ "$id" != "$s" ]; then git -C $REPO show origin/opus/O$id-6762a034:tests/$s.gd > tests/$s.gd; fi
    log=/tmp/o237_${name}_$s.log
    O237_LABEL=$name timeout 900 $GODOT --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/$s.gd -gexit > $log 2>&1; rc=$?
    t=$(sed 's/\x1b\[[0-9;]*m//g' $log)
    printf '%s\t%s\t%s\trc=%s\ttests=%s\tpass=%s\tfail=%s\tpending=%s\tasserts=%s\tscript_errors=%s\n' "$(date -u +%H:%M:%S)" "$name" "$s" "$rc" \
      "$(echo "$t" | grep -E '^Tests ' | tail -1 | awk '{print $2}')" "$(echo "$t" | grep -E '^Passing Tests' | tail -1 | awk '{print $3}')" \
      "$(echo "$t" | grep -E '^Failing Tests' | tail -1 | awk '{print $3}')" "$(echo "$t" | grep -E '^Risky/Pending' | tail -1 | awk '{print $2}')" \
      "$(echo "$t" | grep -E '^Asserts' | tail -1 | awk '{print $2}')" "$(echo "$t" | grep -c 'SCRIPT ERROR')" | tee -a "$OUT"
  done
done
