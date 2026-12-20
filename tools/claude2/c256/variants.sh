#!/bin/sh
# C257: build one folder of the five save-path scripts per fix combination, for
# tests/test_c2_256.gd C256_VARIANTS. Uses a temporary git index only: no checkout, no branch
# and no tracked file is written.
#   sh tools/claude2/c256/variants.sh REPO OUTDIR [config ...]
# A config is a +-joined list of patch names in tools/claude2/c256/patches (without .diff), or
# "base". O011+O029 conflict textually in systems/cradle_mode.gd (both add lines at the same two
# places); whenever both are named, O011_O029_merged.diff (both hunks, O011's first) replaces them.
# O029v2 is O029's own later rebase (docs/opus/O029.md#diff1 @ 950e96ee): it applies only after
# O011 and O012p1, in that order, and moves the picker's fallback before the unreadable-slot check.
set -eu
REPO=$1; OUT=$2; shift 2
HERE=$(cd "$(dirname "$0")" && pwd)
BASE=6762a03497ed4ea6f291029ba11f03225b569f63
HOT="systems/homeward.gd systems/profile_slots.gd systems/cradle_mode.gd steam/steam_cloud.gd autoload/SaveManager.gd"
[ $# -gt 0 ] || set -- base O011 O012p1 O011+O012p1 O029 O135 O114 O029+O135 O029+O114 O135+O114 O029+O135+O114 \
	O011+O012p1+O029 O011+O012p1+O135 O011+O012p1+O114 O011+O012p1+O029+O135 O011+O012p1+O029+O114 \
	O011+O012p1+O135+O114 O011+O012p1+O029+O135+O114 \
	O011+O012p1+O029v2 O011+O012p1+O029v2+O135 O011+O012p1+O029v2+O114 O011+O012p1+O029v2+O135+O114 \
	O124 O124+O135 O011+O012p1+O029v2+O135+O114+O124
mkdir -p "$OUT"
export GIT_INDEX_FILE="$OUT/.tmp.index"
for cfg in "$@"; do
	git -C "$REPO" read-tree $BASE
	list=$(echo "$cfg" | tr '+' ' ')
	case " $list " in *" O011 "*) case " $list " in *" O029 "*)
		list="O011_O029_merged $(echo " $list " | sed 's/ O011 / /; s/ O029 / /')";; esac;; esac
	for p in $list; do
		[ "$p" = base ] && continue
		git -C "$REPO" apply --cached --whitespace=nowarn "$HERE/patches/$p.diff" || { echo "FAIL $cfg at $p"; exit 1; }
	done
	for f in $HOT; do
		mkdir -p "$OUT/$cfg/$(dirname "$f")"
		git -C "$REPO" show ":$f" > "$OUT/$cfg/$f"
	done
	echo "$cfg $(git -C "$REPO" write-tree)"
done
rm -f "$GIT_INDEX_FILE"
