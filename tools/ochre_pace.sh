#!/usr/bin/env bash
# Ochre pacing check: the autoplay bot lands on Ochre as a player from Verdance would and plays
# for a while; prints the numbers that say how cleaning feels (docs/planets/OCHRE.md "Pace").
#
#   tools/ochre_pace.sh [game minutes, default 45] [run name, default "check"] [extra game flags...]
#   tools/ochre_pace.sh 200 long --quit-at-pct=15     # stop when Ochre is 15% clean (the leave point)
#   tools/ochre_pace.sh --read some.log               # only print the numbers of an older log
#
# The landing: --planet-start=ochre gives the arrival kit of data/homeward.json (4 robots, 4,000
# Glass, tier-3 research). Two things a real arrival has and that flag alone does not:
#   --rocket            the ship Lumi came in (without it the bot can never fly to base 2)
#   --carry-upgrades    Lumi's own tools from Verdance (they travel; CARRY below is what the bot
#                       owned when it left Verdance). Needs the dev hook in systems/cradle_mode.gd;
#                       without the hook the flag is ignored and Lumi lands with bare tools.
#                       OCHRE_PACE_CARRY="" lands with bare tools on purpose.
# One headless godot, about 1 wall minute per 5 game minutes on a free 4-core machine.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
CARRY_DEFAULT="baler:1,lift_strength:2,compartment_size:10,scoop_speed:8,scoop_width:8,tread_speed:8,compactor_pressure:6"
CARRY="${OCHRE_PACE_CARRY-$CARRY_DEFAULT}"

summary() {
	python3 - "$1" <<'PY'
import json, re, sys
log = open(sys.argv[1], errors="replace").read().splitlines()
rep = {}
snaps = []
for ln in log:
    if ln.startswith("[Autoplay] report: "):
        try:
            rep = json.loads(ln[len("[Autoplay] report: "):])
        except ValueError:
            pass
    m = re.match(r"\[Autoplay\]\s+([\d.]+) min cubes=(-?\d+) rate=([\d.]+)/s .* hexes=(\d+) .* hub=(\d+)", ln)
    if m:
        snaps.append((float(m[1]), int(m[2]), float(m[3]), int(m[4]), int(m[5])))
def at(minute):
    best = None
    for s in snaps:
        if s[0] <= minute + 0.5:
            best = s
    return best
print("== Ochre pace: %s" % sys.argv[1])
for ln in log:
    if ln.startswith("[planet-looks]") or ln.startswith("[late] arrived"):
        print("   " + ln[:160])
print("   min  tiles  Glass in hand  income/s  home base level")
for minute in (5, 10, 15, 20, 30, 45, 60, 90, 120, 150, 180):
    s = at(minute)
    if s and s[0] >= minute - 1.5:
        print("  %4.0f  %5d  %13d  %8.1f  %d" % (minute, s[3], s[1], s[2], s[4]))
if snaps:
    last = snaps[-1]
    earned = float(rep.get("earned_total", 0.0))
    print("   end: %.1f min, %d tiles (%.2f a minute)" % (last[0], last[3], last[3] / max(last[0], 0.1)))
    if earned > 0:
        print("   Glass earned: %.0f (%.0f a minute, the arrival's 4,000 included)" % (earned, earned / max(last[0], 0.1)))
for key, label in (("first_hex_s", "first tile"), ("first_hexlv_2_s", "first tile at level 2")):
    if key in rep:
        print("   %s: %.1f min" % (label, float(rep[key]) / 60.0))
if rep:
    print("   upgrades bought here: %s" % json.dumps(rep.get("upgrades", {})))
    stuck = rep.get("stuck_robots", {})
    print("   robots stuck: %d %s" % (len(stuck), json.dumps(stuck) if stuck else ""))
    print("   times Lumi had to wriggle free: %s, pieces given up on: %s" % (rep.get("stuck_escapes", "?"), rep.get("ignored_pieces", "?")))
for ln in log:
    if ln.startswith("[arc]") and ("restored" in ln or "landed" in ln or "chain" in ln):
        print("   " + ln[:150])
    if ln.startswith("[autoplay]") and "saving and quitting" in ln:
        print("   " + ln[:150])
    if "[Autoplay] STUCK" in ln:
        print("   " + ln[:150])
PY
}

if [ "${1:-}" = "--read" ]; then
	summary "$2"
	exit 0
fi
MIN="${1:-45}"
NAME="${2:-check}"
shift $(( $# > 2 ? 2 : $# ))
LOG="${OCHRE_PACE_LOG:-/tmp/ochre_pace_$NAME.log}"
ARGS=(--fresh --planet-start=ochre --orbit-planet=ochre --no-intro --rocket --stay --autoplay "--game-minutes=$MIN" --time-scale=8 "--save-dir=ochre_pace_$NAME")
[ -n "$CARRY" ] && ARGS+=("--carry-upgrades=$CARRY")
echo "[ochre_pace] $GODOT --headless --path . -- ${ARGS[*]} $*  > $LOG"
"$GODOT" --headless --path . -- "${ARGS[@]}" "$@" > "$LOG" 2>&1
echo "[ochre_pace] godot exit $?"
summary "$LOG"
