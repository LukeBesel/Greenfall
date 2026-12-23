#!/bin/bash
# Plays the lost player (tools/lost_player.gd) at the story steps that --quit-points recorded, all in one game.
# lost_check.sh POINTS_DIR SAVE_DIR_NAME DATA_DIR RUNNER [extra game flags]
#   DATA_DIR  a new data folder (XDG_DATA_HOME) for the run     RUNNER  a command that takes: DATA_DIR SECONDS godot-args
# --lost-points=REGEX picks steps (card|list|intro-over), --lost-part=0/2 and 1/2 share them between two games.
# The table: python3 tools/lost_table.py LOG...
set -eu
pts=$1; nr=$2; data=$3; run=$4; shift 4
user="$data/godot/app_userdata/$(basename "$(dirname "$pts")")"
mkdir -p "$user"
cp -r "$pts" "$user/quit_points"
first=$(ls "$pts" | grep intro-over | head -1)
cp -r "$pts/${first:-$(ls "$pts" | head -1)}/saves" "$user/saves_${nr}_round"
"$run" "$data" 7000 -- --orbit --no-intro --seed=4471 --save-dir="$nr" --lost-player --lost-points --time-scale=6 "$@"
