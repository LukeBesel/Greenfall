#!/usr/bin/env bash
# X008: apply only the listed items (ids, in list order) to a scratch tree and run the test files.
# usage: bisect_files.sh <tree> <work_dir> <order.txt> "<id id ...>" test_a.gd ...
tree=$1; work=$2; order=$3; ids=$4; shift 4
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp)
for id in $ids; do grep "^$id|" "$order"; done > "$tmp"
"$here/apply_seq.sh" "$tree" "$work" "$tmp" "$tmp.tsv" >/dev/null 2>&1
nf=$(grep -c FAIL "$tmp.tsv")
"$here/run_files.sh" "$tree" /home/claude/xdg/x008q "$@" > "$tmp.log"
python3 -I "$here/gut_fails.py" "$tmp.log" | sed 's#res://tests/##'
echo "[bisect] items=$(wc -l < "$tmp") not-applied=$nf $(grep -A3 '^Totals' "$tmp.log" | tail -1 | tr -s ' ')" 
rm -f "$tmp" "$tmp.tsv" "$tmp.log"
