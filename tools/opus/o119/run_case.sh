#!/bin/bash
# O119: one case = restore the seed profile, run the case phase (quit mid-transition), then a fresh
# Continue. Usage: run_case.sh TRANSITION FRAMES OUTDIR   (seed in $O119_ROOT/seed_data first)
# Env: GODOT (default godot), O119_ROOT (per-worker xdg root). Prints the two JSON lines.
set -u
T=$1; AT=$2; OUT=$3
G=${GODOT:-godot}
R=${O119_ROOT:?set O119_ROOT}
mkdir -p "$OUT"
rm -rf "$R/data" && cp -a "$R/seed_data" "$R/data"
export XDG_DATA_HOME=$R/data XDG_CACHE_HOME=$R/cache XDG_CONFIG_HOME=$R/config
DEV="--save-dir=o119"; TAG=""
if [ "${O119_NODEV:-}" = "1" ]; then
  # A player's build: no --save-dir (its [beat] bypass of the title's save guard is dev-only).
  # Same seed, moved to the default folder of this private user dir.
  U="$R/data/godot/app_userdata/Greenfall"
  rm -rf "$U/saves_round" && cp -a "$U/saves_o119_round" "$U/saves_round"
  DEV=""; TAG="nodev_"
fi
timeout 400 "$G" --headless --path . -s res://tools/opus/o119/quit_probe.gd -- $DEV --no-intro \
  --o119-phase=case --o119-t="$T" --o119-at="$AT" > "$OUT/${TAG}${T}_${AT}_case.log" 2>&1
echo "case_exit=$?"
timeout 400 "$G" --headless --path . -s res://tools/opus/o119/quit_probe.gd -- $DEV --no-intro \
  --o119-phase=continue > "$OUT/${TAG}${T}_${AT}_cont.log" 2>&1
echo "cont_exit=$?"
grep -h -E "^O119_" "$OUT/${TAG}${T}_${AT}_case.log" "$OUT/${TAG}${T}_${AT}_cont.log"
