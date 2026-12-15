#!/usr/bin/env bash
# Q12: render one planet's home yard at night with and without Glim (tools/claude/q12_steps.gd).
# Usage: [NAME=label] tools/claude/q12_run.sh PLANET OUTDIR [extra args]   (takes the shared render lock)
set -u
cd "$(dirname "$0")/../.."
P="${1:?planet}"; OUT="${2:?outdir}"; shift 2
N="${NAME:-$P}"
mkdir -p "$OUT"
PL=""; [ "$P" != "verdance" ] && PL="--orbit-planet=$P"
flock /tmp/gf-render.lock timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" \
  godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/claude/q12_probe.gd -- \
  --fresh --orbit --no-intro --no-hud --quality=0 $PL --q12-out="$OUT/$N" "$@" > "$OUT/$N.log" 2>&1
echo "exit $?"
grep -a "\[q12\]" "$OUT/$N.log" | tail -40
