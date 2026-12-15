#!/usr/bin/env bash
# [Q05] One rendered late-game speed test with the frame split (docs/qa/claude/q05.md).
# Usage: tools/claude/q05_render.sh CREW_FACTOR LOGNAME   (env SCALE=route length factor, NICE=renice value)
# Software GL (Mesa llvmpipe) under Xvfb, 960x540 Low, inside the shared render lock.
cd "$(dirname "$0")/../.."
[ -n "$NICE" ] && renice -n "$NICE" -p $$ >/dev/null 2>&1
export LP_NUM_THREADS="${LP_NUM_THREADS:-3}"
L=docs/qa/claude/q05_logs
mkdir -p $L
uptime > $L/$2.log
flock -o /tmp/gf-render.lock timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" \
  godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/claude/q05_probe.gd -- \
  --fresh --orbit --no-intro --quality=0 --bench --bench-late --bench-crew="$1" --bench-scale="${SCALE:-1}" --hitch --q05=bench \
  >> $L/$2.log 2>&1
echo "exit $?" >> $L/$2.log
uptime >> $L/$2.log
grep -a "^\[q05\]\|^\[bench\] Greenfall" $L/$2.log
