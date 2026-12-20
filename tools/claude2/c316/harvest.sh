#!/bin/bash
# C316 harvest: for every evidence branch (opus/*, fable/*, claude/*, claude2/*) list report .md files
# added/changed since its merge base with the pinned base, and print every line that states a serious
# finding. Output TSV: branch<TAB>sha<TAB>file<TAB>line
# Usage: harvest.sh [pattern...]   (run inside a Greenfall clone with remotes fetched)
B=6762a03497ed4ea6f291029ba11f03225b569f63
PATS=${*:-"refs/remotes/origin/opus refs/remotes/origin/fable refs/remotes/origin/claude refs/remotes/origin/claude2"}
RX='SERIOUS|[Ss]ave loss|[Ss]oftlock|[Dd]uplicat(e|ion)|[Cc]rash|currency (loss|dup)|lost (wallet|credits|balance)|double (pay|grant|spend)'
for r in $(git for-each-ref --format='%(refname:short)' $PATS); do
  sha=$(git rev-parse --short=8 "$r")
  mb=$(git merge-base $B "$r" 2>/dev/null || echo $B)
  for f in $(git diff --name-only --diff-filter=AM "$mb" "$r" -- '*.md' 2>/dev/null); do
    git show "$r:$f" 2>/dev/null | grep -nE "$RX" | head -40 | while IFS= read -r l; do
      printf '%s\t%s\t%s\t%s\n' "${r#origin/}" "$sha" "$f" "$l"
    done
  done
done
