#!/usr/bin/env bash
# Pictures of one of Rime's own jobs without the globe (planet/planets/rime/jobs/jobs_stage.gd), about half
# a minute. Usage: tools/rime_job_shots.sh JOB OUTDIR(absolute) [extra args: --only=a,b --job-count=2 --ruined]
set -e
cd "$(dirname "$0")/.."
job="$1"; out="$2"; shift 2
mkdir -p "$out"
export LP_NUM_THREADS="${LP_NUM_THREADS:-3}"
flock -o /tmp/gf-render.lock timeout 300 xvfb-run -a -s "-screen 0 1280x720x24" nice -n 10 \
  godot --path . --rendering-driver opengl3 --resolution "${RES:-960x540}" res://planet/planets/rime/jobs/jobs_stage.tscn -- \
  --fresh --quality="${QUALITY:-2}" --job="$job" --out="$out" "$@" 2>&1 | grep -aE '^\[stage\]|ERROR|error' || true
