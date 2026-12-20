#!/bin/bash
# Is a branch's production change already on the pinned base? For each production file the branch
# changed since its merge base, count its added lines (stripped, >= 25 chars) that occur verbatim in
# the base's copy of that file. Output: branch sha file added_lines found_in_base pct verdict
# verdict: IN-BASE (>=80%), PARTIAL (10-79%), ABSENT (<10%), GONE (file removed on base).
B=6762a03497ed4ea6f291029ba11f03225b569f63
for r in "$@"; do
  mb=$(git merge-base $B "$r"); sha=$(git rev-parse --short=8 "$r")
  for f in $(git diff --name-only "$mb" "$r" | grep -vE '^(docs|tests|tools|systems/(fable|opus|claude2))/|\.(uid|md|json|png|tscn|import)$'); do
    git cat-file -e "$B:$f" 2>/dev/null || { echo "$r $sha $f - - - GONE"; continue; }
    git show "$B:$f" | sed 's/^[ \t]*//' > /tmp/c316_basefile
    git diff "$mb" "$r" -- "$f" | grep '^+[^+]' | sed 's/^+[ \t]*//' | awk 'length>=25' | sort -u > /tmp/c316_added
    n=$(wc -l < /tmp/c316_added); [ "$n" = 0 ] && continue
    k=$(grep -cxFf /tmp/c316_basefile /tmp/c316_added)
    p=$((100*k/n)); v=ABSENT; [ $p -ge 10 ] && v=PARTIAL; [ $p -ge 80 ] && v=IN-BASE
    echo "${r#origin/} $sha $f $n $k $p% $v"
  done
done
