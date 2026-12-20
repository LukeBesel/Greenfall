#!/bin/bash
# O018: three distinct profiles in a private save folder: $1 = user dir, $2 = save-dir name,
# p1 = an autoplay save ($3), p2 = an Ochre arrival ($4), p3 = a Verdance return with an Ochre crew ($5).
set -e
dst="$1/saves_$2_round"
rm -rf "$dst"; mkdir -p "$dst"
cp -a "$3" "$dst/p1"; cp -a "$4" "$dst/p2"; cp -a "$5" "$dst/p3"
