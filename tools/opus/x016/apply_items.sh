#!/usr/bin/env bash
# X016: reset the worktree to base and apply the named X008 items in X008's order (order.txt).
# usage: apply_items.sh ID... (IDs as in /home/claude/x008/tools/opus/x008/order.txt)
wt=$(cd "$(dirname "$0")/../../.." && pwd); X=/home/claude/x008/tools/opus/x008
git -C $wt checkout -q -- . ; rm -rf $wt/systems/opus/o122 $wt/systems/profile_index_recovery.gd
want=" $* "
grep -v '^#' $X/order.txt | while IFS='|' read -r id grp src rest; do
	case "$want" in *" $id "*) ;; *) continue;; esac
	f=$X/src/$src
	git -C $wt apply "$f" 2>/dev/null || git -C $wt apply --recount "$f" 2>/dev/null || python3 -I $X/sr_apply.py $wt "$f" --loose >/dev/null || echo "FAIL $id"
done
