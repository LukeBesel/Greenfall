#!/usr/bin/env bash
# Late save maker: the fullest believable game, from an earned one. For tests of saves and speed.
# usage: tools/late_save/make.sh SOURCE_SAVES_DIR OUT_DIR ROBOTS BALES [planets, default "0 1 2 3 4"]
#   SOURCE_SAVES_DIR  a user folder's saves_*_round (its p1 is filled); it is copied, never changed
#   OUT_DIR           gets saves_late_round/ ; play it with `-- --orbit --no-intro --save-dir=late`
# GODOT=... overrides the engine command; it must use XDG_DATA_HOME.
set -eu
src=$(cd "$1" && pwd); mkdir -p "$2"; out=$(cd "$2" && pwd); robots=$3; bales=$4; planets=${5:-0 1 2 3 4}
cd "$(dirname "$0")/../.."
root=$(mktemp -d "${TMPDIR:-/tmp}/late_save_XXXX")
user=$root/data/godot/app_userdata/Greenfall
mkdir -p "$user" "$root/config" "$root/cache"
cp -r "$src" "$user/saves_late_round"
for k in $planets 0; do
  extra=""; [ "$k" = 0 ] && [ -e "$root/did0" ] && extra="--ls-play=2"
  XDG_DATA_HOME=$root/data XDG_CONFIG_HOME=$root/config XDG_CACHE_HOME=$root/cache timeout ${LS_TIMEOUT:-1500} ${GODOT:-godot} --headless --fixed-fps 60 --path . \
    res://tools/late_save/fill.tscn -- --orbit --no-intro --no-steam --save-dir=late --ls-planet=$k --ls-robots=$robots --ls-bales=$bales $extra > "$out/make_$k.log" 2>&1 \
    || { echo "planet $k failed, see $out/make_$k.log"; exit 1; }
  grep "\[late-save\]" "$out/make_$k.log" | tail -1
  [ "$k" = 0 ] && touch "$root/did0"
done
rm -rf "$out/saves_late_round"; mv "$user/saves_late_round" "$out/"; rm -rf "$root"
