#!/bin/bash
# Pairwise textual compatibility of fix diffs on the pinned base: for every ordered pair (A,B),
# apply A in a disposable detached worktree, then `git apply --check --recount B`.
# Usage: pairwise.sh SCRATCH_WT diff1 diff2 ...   (SCRATCH_WT: detached worktree at the base)
WT=$1; shift
for a in "$@"; do for b in "$@"; do
  [ "$a" = "$b" ] && continue
  git -C "$WT" checkout -q -- . ; git -C "$WT" clean -qfd
  { git -C "$WT" apply "$a" 2>/dev/null || git -C "$WT" apply --recount "$a" 2>/dev/null; } || { echo "$(basename $a) BASEFAIL"; continue; }
  if git -C "$WT" apply --check "$b" 2>/dev/null || git -C "$WT" apply --check --recount "$b" 2>/dev/null; then :; else echo "CONFLICT $(basename $a .diff) then $(basename $b .diff)"; fi
done; done
git -C "$WT" checkout -q -- . ; git -C "$WT" clean -qfd
