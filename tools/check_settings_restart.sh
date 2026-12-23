#!/usr/bin/env bash
# Every setting, key binding and pad binding on the settings screen: changed one at a time in the real
# panel, each followed by a real restart that must still have it and everything before it.
#   tools/check_settings_restart.sh [godot] [data-folder] [first row]     (a few seconds per row; a first row above 0 goes on in the same data folder)
set -u
G=${1:-godot}; D=${2:-$(mktemp -d)}; cd "$(dirname "$0")/.."
for n in $(seq ${3:-0} 300); do
  o=$(XDG_DATA_HOME=$D "$G" --headless --path . -s tools/settings_restart.gd -- --row=$n 2>&1); r=$?
  echo "$o" | grep "^\[settings-restart\]\|SCRIPT ERROR\|Parse Error"
  [ $r = 9 ] && exit 0
  [ $r = 0 ] || { echo "stopped at row $n (exit $r)"; exit 1; }
done
exit 1
