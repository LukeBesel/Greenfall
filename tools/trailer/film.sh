#!/usr/bin/env bash
# Runs tools/trailer/director.gd in the cloud (no graphics card), one rendered game at a time.
#   tools/trailer/film.sh TAKES.json OUTDIR [director and game flags...]
# RES=1280x720 FPS=30 Q=1 SAVE=/path/with/saves_NAME (a save root, copied first; then pass --save-dir=NAME)
cd "$(dirname "$0")/../.."
takes=$1 out=$2; shift 2
mkdir -p "$out"
data=$(mktemp -d /tmp/trailer_save.XXXX)
mkdir -p "$data/godot/app_userdata/Greenfall"
if [ -n "${SAVE:-}" ]; then cp -r "$SAVE"/. "$data/godot/app_userdata/Greenfall/"; fresh=""; else fresh="--fresh"; fi
XDG_DATA_HOME=$data ${LOCK-flock -o /tmp/gf-render.lock} timeout "${TIMEOUT:-7200}" xvfb-run -a -s "-screen 0 ${SCREEN:-1920x1080}x24" \
  godot --path . --rendering-driver opengl3 --resolution "${RES:-1280x720}" --fixed-fps "${FPS:-30}" -s tools/trailer/director.gd -- \
  $fresh --quality="${Q:-1}" --orbit --no-intro --trailer="$takes" --trailer-out="$out" --trailer-fps="${FPS:-30}" "$@" > "$out/log.txt" 2>&1
grep -aE '\[trailer\]|SCRIPT ERROR|Parse Error' "$out/log.txt" | head -80
rm -rf "$data"
