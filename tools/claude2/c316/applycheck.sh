#!/bin/bash
# For each ID: extract every fenced diff block from docs/opus/ID.md on its branch, and report
# whether each block applies to the pinned base (git apply --check, then --3way-free recount).
# Usage: applycheck.sh WORKTREE_AT_BASE ID...   Output: ID SHA block# files status
WT=$1; shift; T=$(dirname "$0")
for id in "$@"; do
  r=origin/opus/$id-6762a034; sha=$(git -C "$WT" rev-parse --short=8 $r)
  nb=$(git -C "$WT" show $r:docs/opus/$id.md | python3 -I $T/extract_diff.py 0 2>&1 >/dev/null | sed 's/blocks=//')
  for i in $(seq 1 $nb); do
    f=/tmp/c316_${id}_$i.diff
    git -C "$WT" show $r:docs/opus/$id.md | python3 -I $T/extract_diff.py $i > $f 2>/dev/null
    files=$(grep '^+++ ' $f | sed -E 's#^\+\+\+ (b/)?##; s#\s.*##' | tr '\n' ',')
    if git -C "$WT" apply --check $f 2>/dev/null || git -C "$WT" apply --check --recount $f 2>/dev/null; then st=APPLIES; else st=FAILS; fi
    echo "$id $sha #$i $files $st"
  done
done
