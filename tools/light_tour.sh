#!/usr/bin/env bash
# [light] The light track's fixed views at dawn, noon, dusk and night (tools/light_tour.gd).
# Usage: tools/light_tour.sh OUTDIR [extra devhook args...]   e.g. --light-tour-views=yard,lake
# LIFE=6,1,162,-162 with --light-tour-views=stages: the regrowth stages one after another.
# Low preset, 960x540, opengl3, one render at a time (the shared lock). Log: OUTDIR/run.log
set -e
cd "$(dirname "$0")/.."
OUT="${1:?outdir}"; shift || true
mkdir -p "$OUT"
# As tools/shot.sh (the perf track): the render yields to the session's own processes and leaves one
# core free; the container restarted during renders that used every core. Not proven; costs nothing.
renice -n 10 -p $$ >/dev/null 2>&1 || true
cores="$(nproc 2>/dev/null || echo 4)"
export LP_NUM_THREADS="${LP_NUM_THREADS:-$(( cores > 2 ? cores - 1 : 1 ))}"
flock -o /tmp/gf-render.lock timeout "${TIMEOUT:-2400}" xvfb-run -a -s "-screen 0 1280x720x24" \
  godot --path . --rendering-driver opengl3 --resolution "${RES:-960x540}" -- --fresh --quality="${QUALITY:-0}" --orbit --no-intro \
  --life-clean="${LIFE:-6,ramp,162,-162}" --life-grown --light-tour="$OUT" --quit-after=2300 "$@" > "$OUT/run.log" 2>&1 || true
grep -aE "SCRIPT ERROR|SHADER ERROR|\[light-tour\] (unknown|no )" "$OUT/run.log" | head -8 || true
python3 tools/frame_stats.py "$OUT"/*.png
