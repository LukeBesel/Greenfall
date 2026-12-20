#!/bin/bash
# O018 runner: tools/opus/o018/run.sh WORK P1 P2 P3   (profile folders to copy; run from the project root)
# References: each profile alone in a fresh process, twice (noise). Sequences: 1,2,3 / 2,3,1 / 3,1,2.
WORK=$1; P1=$2; P2=$3; P3=$4
mkdir -p "$WORK"
one() {  # name seq
  local W="$WORK/$1"; rm -rf "$W"; mkdir -p "$W/data/godot/app_userdata/Greenfall"
  local U="$W/data/godot/app_userdata/Greenfall"
  cp "$GRIDS"/*.bin "$U/" 2>/dev/null
  tools/opus/o018/make_profiles.sh "$U" o018 "$P1" "$P2" "$P3"
  XDG_DATA_HOME=$W/data XDG_CONFIG_HOME=$W/cfg XDG_CACHE_HOME=$W/cache timeout 1200 \
    godot --headless --path . -s res://tools/opus/o018/probe.gd -- --menu --save-dir=o018 --o018-seq=$2 --o018-out="$WORK/$1.json" > "$WORK/$1.log" 2>&1
  echo "$1 rc=$?"
}
export -f one; export WORK P1 P2 P3
for r in ref1a:1 ref1b:1 ref2a:2 ref2b:2 ref3a:3 ref3b:3 seq123:1,2,3 seq231:2,3,1 seq312:3,1,2; do echo "$r"; done \
  | xargs -P "${JOBS:-3}" -I{} bash -c 'one "$(echo {} | cut -d: -f1)" "$(echo {} | cut -d: -f2)"'
