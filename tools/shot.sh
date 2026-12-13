#!/usr/bin/env bash
# Rendered screenshot(s) of the game (the round world). Usage: tools/shot.sh NAME [extra devhook args...]
# [v6flat] Compatibility renderer (opengl3, Mesa llvmpipe) under Xvfb, inside the shared render
# lock (/tmp/gf-render.lock: one render at a time on the box). Low preset at 960x540 and a long
# settle time by default. Output: screenshots/NAME.png. Log: screenshots/NAME.log
set -e
cd "$(dirname "$0")/.."
NAME="${1:-shot}"; shift || true
# [perf] Low priority, and (renders) one core left free: helper boxes were restarted in the middle of
# long renders and full test runs with every core at 100% for many minutes. Nothing leaks between
# runs (checked: no Xvfb left, /tmp and disk flat), so the suspect is the box's own agent starved of
# CPU. Not proven; this costs nothing. LP_NUM_THREADS is Mesa llvmpipe's thread count.
renice -n 10 -p $$ >/dev/null 2>&1 || true
cores=$(nproc 2>/dev/null || echo 2)
export LP_NUM_THREADS="${LP_NUM_THREADS:-$(( cores > 2 ? cores - 1 : 1 ))}"
RES="${RES:-960x540}"
DELAY="${DELAY:-40}"
mkdir -p screenshots
log="screenshots/${NAME}.log"
rc=0
stdbuf -oL flock -o /tmp/gf-render.lock timeout "${TIMEOUT:-900}" xvfb-run -a -s "-screen 0 1280x720x24" stdbuf -oL \
  godot --path . --rendering-driver opengl3 --resolution "$RES" -- --fresh --quality="${QUALITY:-0}" --perf \
  --shot="screenshots/${NAME}.png" --shot-delay="$DELAY" --quit-after="$((DELAY + 5))" "$@" > "$log" 2>&1 || rc=$?
grep -aE 'screenshot|perf\]|ERROR:' "$log" | grep -av 'ERROR: Condition "status' | tail -4 || true
awk -f tools/check_render_log.awk "$log"
exit "$rc"
