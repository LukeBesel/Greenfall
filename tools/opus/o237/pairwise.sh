#!/usr/bin/env bash
# [O237] Pairwise text check: does patch B still apply (git apply, no fuzz) after patch A?
# usage: pairwise.sh <repo with base 6762a034> <patch dir>
REPO=$1; P=$(cd "$2" && pwd)
BASE=$(mktemp -d)
for t in $(grep -h '^+++ b/' $P/*.diff | sed 's#+++ b/##' | sort -u); do
  mkdir -p $BASE/$(dirname $t); git -C $REPO show 6762a03497ed4ea6f291029ba11f03225b569f63:$t > $BASE/$t
done
(cd $BASE && git init -q && git add -A && git -c user.name=x -c user.email=x@x commit -qm base)
names=$(cd $P && ls *.diff | sed 's/\.diff$//')
for a in $names; do for b in $names; do [ $a = $b ] && continue
  W=$(mktemp -d); cp -a $BASE/. $W/
  (cd $W && git apply $P/$a.diff 2>/dev/null) || { echo "$a then $b: A_FAILS"; rm -rf $W; continue; }
  r=$(cd $W && git apply --check $P/$b.diff 2>&1 | head -1)
  [ -n "$r" ] && echo "$a then $b: CONFLICT $r"
  rm -rf $W
done; done
echo "pairs checked: $(( $(echo $names | wc -w) * ($(echo $names | wc -w) - 1) ))"
rm -rf $BASE
