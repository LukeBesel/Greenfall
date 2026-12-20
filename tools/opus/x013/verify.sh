#!/usr/bin/env bash
# X013: apply ONE diff to the worktree (6762a034), add an O branch's own report files (untracked, temporary),
# run the given GUT files, then revert everything. Prints the GUT failures and totals.
# usage: verify.sh <diff|-> <oref|-> test_a.gd [test_b.gd ...]
#   oref = git ref in /home/claude/greenfall holding the O branch (refs/x013/O114); its tests/test_opus_*,
#   systems/opus/o*/ and tools/opus/o*/ files are copied in. tools/opus/x013/overlay/<name>.txt replaces
#   tests/<name> for the run (report tests adapted to the applied diff; .txt so Godot and extract_strings skip them).
set -u
tree=/home/claude/x013; diff=$1; oref=$2; shift 2
here=$(cd "$(dirname "$0")" && pwd)
cd "$tree" || exit 2
added=()
if [ "$oref" != "-" ]; then
  for f in $(git -C /home/claude/greenfall ls-tree -r --name-only "$oref" | grep -E '^(tests/test_opus_[0-9]+\.gd(\.uid)?|systems/opus/o[0-9]+/|tools/opus/o[0-9]+/.*\.gd(\.uid)?$)'); do
    [ -e "$f" ] && continue
    mkdir -p "$(dirname "$f")"; git -C /home/claude/greenfall show "$oref:$f" > "$f"; added+=("$f")
  done
fi
# overlay/tree/<ID>/<path>: replaces an O branch's own prototype file for the run (set X013_TREE=<ID>).
if [ -n "${X013_TREE:-}" ] && [ -d "$here/overlay/tree/$X013_TREE" ]; then
  (cd "$here/overlay/tree/$X013_TREE" && find . -type f -name '*.txt') | while read -r f; do cp "$here/overlay/tree/$X013_TREE/$f" "$tree/${f%.txt}"; done
fi
saved=()
for t in "$@"; do
  if [ -f "$here/overlay/$t.txt" ]; then
    if [ -e "tests/$t" ]; then cp "tests/$t" "/tmp/x013_save_$t"; saved+=("$t"); else added+=("tests/$t"); fi
    cp "$here/overlay/$t.txt" "tests/$t"
  fi
done
applied=0
if [ "$diff" != "-" ]; then
  if git apply "$diff"; then applied=1; else echo "[verify] DIFF DOES NOT APPLY"; fi
fi
log=$(mktemp)
"/home/claude/x008/tools/opus/x008/run_files.sh" "$tree" /home/claude/xdg/x013 "$@" > "$log" 2>&1
python3 -I /home/claude/x008/tools/opus/x008/gut_fails.py "$log" | sed 's#res://tests/##'
grep -E "SCRIPT ERROR|Parse Error|Invalid access" "$log" | sort | uniq -c | head -10
echo "[verify] $(grep -A4 '^Totals' "$log" | tr -s ' ' | tr '\n' ' ')"
cp "$log" /tmp/x013_last.log; rm -f "$log"
[ $applied = 1 ] && git apply -R "$diff"
for t in "${saved[@]+"${saved[@]}"}"; do cp "/tmp/x013_save_$t" "tests/$t"; done
for f in "${added[@]+"${added[@]}"}"; do rm -f "$f"; done
git status --porcelain | grep -v 'tools/opus/x013' || true
