#!/usr/bin/env bash
# X008: apply only the listed items to a scratch tree, run some check_exit steps, print their result lines.
# usage: exit_steps.sh <tree> <work_dir> <order.txt> "<ids>" step1,step2
tree=$1; work=$2; order=$3; ids=$4; steps=$5
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp)
for id in $ids; do grep "^$id|" "$order"; done > "$tmp"
"$here/apply_seq.sh" "$tree" "$work" "$tmp" "$tmp.tsv" >/dev/null 2>&1
echo "[exit_steps] items=$(wc -l < "$tmp") not-applied=$(grep -c FAIL "$tmp.tsv")"
x=/home/claude/xdg/x008e; mkdir -p $x/d $x/c $x/k
(cd "$tree" && XDG_DATA_HOME=$x/d XDG_CONFIG_HOME=$x/c XDG_CACHE_HOME=$x/k CHECK_EXIT_JOBS=2 nice -n 10 tools/check_exit.sh --only=$steps 2>&1) | grep -E '^\[check_exit\] (PASS|FAIL)'
rm -f "$tmp" "$tmp.tsv"
