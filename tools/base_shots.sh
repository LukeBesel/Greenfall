#!/usr/bin/env bash
# [art-bases] Frames of the start yard at each build stage from the play camera (tools/base_shots.gd).
# Usage: tools/base_shots.sh OUTDIR [extra devhook args...]   (takes the shared render lock)
set -e
cd "$(dirname "$0")/.."
OUT="${1:?outdir}"; shift || true
mkdir -p "$OUT"
stdbuf -oL flock -o /tmp/gf-render.lock timeout "${TIMEOUT:-2400}" xvfb-run -a -s "-screen 0 1280x720x24" stdbuf -oL \
  godot --path . --rendering-driver opengl3 --resolution 960x540 -- --fresh --orbit --no-intro --no-hud --quality="${QUALITY:-0}" --perf \
  --base-shots="$OUT/b" --quit-after=99999 "$@" > "$OUT/run.log" 2>&1 || true
grep -aE "base-shots|SCRIPT ERROR|SHADER ERROR" "$OUT/run.log" | tail -8 || true
