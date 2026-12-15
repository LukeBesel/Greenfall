#!/usr/bin/env bash
# Q04 (issue #98): render the existing restart of each of the seven Verdance bases (V01-V07's
# sites) from the play camera at 1280x720, one rendered run per base, under the render lock.
#   tools/claude/q04_run.sh OUTDIR [site ...]   (default: 8 5 3 2 4 1 6)
# Sites (data/planets.json verdance hubs): 8 signal_heights, 5 bus_depot, 3 tank_hill,
# 2 fairground, 4 stack_works, 1 crane_court, 6 lake_light.
set -u
OUT="$(realpath -m "${1:-docs/qa/claude/q04_shots}")"; shift || true
SITES="${*:-8 5 3 2 4 1 6}"
mkdir -p "$OUT"
cd "$(dirname "$0")/../.."
for s in $SITES; do
  echo "== site $s"
  flock /tmp/gf-render.lock timeout 3000 xvfb-run -a -s "-screen 0 1280x720x24" \
    godot --path . --rendering-driver opengl3 --resolution 1280x720 \
    -s res://tools/claude/q04_probe.gd -- --fresh --orbit --no-intro --orbit-hop="$s" --hop-skip \
    --quality=0 --q04-out="$OUT" > "$OUT/site$s.log" 2>&1
  echo "exit $? site $s"
  grep -E '^\[q04\]' "$OUT/site$s.log" | grep -v ' shot ' 
done
