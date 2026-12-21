#!/usr/bin/env bash
# [a6] Every animal from the play camera, one rendered run (fauna/fauna_tour.gd).
# Usage: tools/fauna_tour.sh OUTDIR [extra devhook args...]   (LIST=..., TIMES=0.5,0.735, BURST=6, START=120)
# Low preset, 960x540, opengl3, fixed 10 fps (a burst frame = 0.2 s of game time); takes the render lock.
set -e
cd "$(dirname "$0")/.."
OUT="${1:?outdir}"; shift || true
mkdir -p "$OUT"
LIST="${LIST:-cat,cat:sit,cat:sleep,cat:walk,pigeon,sparrow,songbird,rat,rabbit,deer,deer:graze,fox,bee,fish,duck,frog,heron}"
stdbuf -oL flock -o /tmp/gf-render.lock timeout "${TIMEOUT:-2400}" xvfb-run -a -s "-screen 0 1280x720x24" stdbuf -oL \
  godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 10 -- --fresh --orbit --no-intro --no-hud --quality="${QUALITY:-0}" \
  --life-clean="${CLEAN:-9,5}" --life-grown --fauna-dense --fauna-lakes \
  --fauna-tour="$OUT/t" --fauna-tour-list="$LIST" --fauna-tour-times="${TIMES:-0.5,0.735}" \
  --fauna-tour-burst="${BURST:-6}" --fauna-tour-start="${START:-120}" --quit-after=100000 "$@" > "$OUT/tour.log" 2>&1 || true
grep -aE "^\[tour\]|SCRIPT ERROR|SHADER ERROR" "$OUT/tour.log" || true
