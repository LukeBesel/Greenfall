#!/usr/bin/env bash
# X008 (copied for X015; absolute source paths allowed): apply the ordered list to a disposable worktree at 6762a034, one by one.
# usage: apply_seq.sh <worktree> <work_dir> <order.txt> <out.tsv>
# Per item: git apply, else git apply --recount, else sr_apply.py (search/replace of each hunk).
# A failed item is skipped (tree unchanged) and the earlier items touching the same files are listed.
set -u
wt=$1; work=$2; order=$3; out=$4
here=$(cd "$(dirname "$0")" && pwd)
git -C "$wt" reset -q; git -C "$wt" checkout -q -- . && git -C "$wt" clean -qfd -e .godot
: > "$out"
declare -A touched
while IFS='|' read -r id grp src origin flag; do
	case "$id" in ''|'#'*) continue;; esac
	case "$src" in /*) f="$src";; *) f="$work/$src";; esac
	files=$(grep -E '^\+\+\+ b/|^diff --git' "$f" | sed -E 's#^\+\+\+ b/##; s#^diff --git a/[^ ]+ b/##; s#[[:space:]].*##' | sort -u | tr '\n' ' ')
	how=""
	if git -C "$wt" apply "$f" 2>/dev/null; then how=git
	elif git -C "$wt" apply --recount "$f" 2>/dev/null; then how=recount
	else
		lo=""; [ "${flag:-}" = loose ] && lo=--loose
		msg=$(python3 -I "$here/sr_apply.py" "$wt" "$f" $lo 2>&1)
		if [ $? -eq 0 ]; then how=sr; echo "$msg" | grep -q NOTE && how=sr-ctx; [ -n "$lo" ] && how="$how-loose"
		else
			who=""
			for x in $files; do who="$who ${touched[$x]:-}"; done
			printf '%s\t%s\tFAIL\t%s\t%s\t%s\n' "$id" "$grp" "$files" "$(echo $who | tr ' ' '\n' | sort -u | tr '\n' ' ')" "$(echo "$msg" | grep FAIL | head -3 | tr '\n' ';')" >> "$out"
			continue
		fi
	fi
	for x in $files; do touched[$x]="${touched[$x]:-} $id"; done
	printf '%s\t%s\t%s\t%s\n' "$id" "$grp" "$how" "$files" >> "$out"
done < "$order"
