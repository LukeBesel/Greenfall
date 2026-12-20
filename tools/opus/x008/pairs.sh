#!/usr/bin/env bash
# X008: for each item that failed in sequence, find which single earlier item it conflicts with.
# usage: pairs.sh <scratch_worktree> <work_dir> <order.txt> <seq.tsv>
set -u
wt=$1; work=$2; order=$3; seq=$4
here=$(cd "$(dirname "$0")" && pwd)
src_of() { grep "^$1|" "$order" | cut -d'|' -f3; }
ap() { # apply file $1 for real
	git -C "$wt" apply "$1" 2>/dev/null || git -C "$wt" apply --recount "$1" 2>/dev/null || python3 -I "$here/sr_apply.py" "$wt" "$1" >/dev/null 2>&1; }
ck() {
	git -C "$wt" apply --check "$1" 2>/dev/null || git -C "$wt" apply --check --recount "$1" 2>/dev/null || python3 -I "$here/sr_apply.py" "$wt" "$1" --check >/dev/null 2>&1; }
grep -P '\tFAIL\t' "$seq" | while IFS=$'\t' read -r id grp st files prior msg; do
	git -C "$wt" checkout -q -- . ; git -C "$wt" clean -qfd
	if ck "$work/$(src_of "$id")"; then base=ok; else base=FAILS-ON-BASE; fi
	hits=""
	for p in $prior; do
		git -C "$wt" checkout -q -- . ; git -C "$wt" clean -qfd
		# an item stacked on another (O126b on O011 ...) needs its parent first
		case $p in O126b|O029|O236) ap "$work/$(src_of O011)";; O125|O218A) ap "$work/$(src_of O012p1)";; O237) ap "$work/$(src_of O069)";; esac
		[ "$p" = O236 ] && ap "$work/$(src_of O029)"
		ap "$work/$(src_of "$p")"
		ck "$work/$(src_of "$id")" || hits="$hits $p"
	done
	printf '%s\tbase:%s\tconflicts with:%s\n' "$id" "$base" "${hits:- (none alone: needs a combination)}"
done
git -C "$wt" checkout -q -- . ; git -C "$wt" clean -qfd
