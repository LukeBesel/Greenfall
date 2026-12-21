#!/usr/bin/env bash
# [art1] The art overhaul's fixed views, for before/after frames. Usage: tools/art_shots.sh OUTDIR [set...]
# Sets: yard (noon, dusk, night and a morning wide from the start pad, one load), lake_night, lake_day.
# [a0] The art director's tour (docs/ART_DIRECTION.md), same views on every branch: add
#   play (HUD on: yard, streets, junk field, open land, cleaned land; day, dusk, night), lake_dusk,
#   far (a far base after landing: rocket, pad, bench, Locker, Bot Bay), travel (the travel walk's frames:
#   rocket, picker, flight, landing, workbench, map; slow), film (three film shots), title.
# Low preset, 960x540, opengl3, no HUD; each run takes the render lock (tools/shot.sh).
set -e
# [perf] Low priority and one core left free: boxes restarted mid-render with every core busy (tools/shot.sh).
renice -n 10 -p $$ >/dev/null 2>&1 || true
export LP_NUM_THREADS="${LP_NUM_THREADS:-$(( $(nproc 2>/dev/null || echo 2) > 2 ? $(nproc) - 1 : 1 ))}"
cd "$(dirname "$0")/.."
OUT="${1:?outdir}"; shift || true
SETS="${*:-yard lake_night lake_day}"
mkdir -p "$OUT"
for s in $SETS; do
  case "$s" in
    yard)
      DELAY=${YARD_DELAY:-150} tools/shot.sh art_tmp --orbit --no-intro --no-hud --life-tour="$OUT/yard" --life-tour-start=${YARD_START:-105} \
        --life-tour-stops="0,0,0,0.5,8;0,0,0,0.735,8;0,0,0,0.0,8;0,0,0,0.33,8,9,-0.25" > /dev/null
      for p in 0:yard_noon 1:yard_dusk 2:yard_night 3:yard_morning; do mv "$OUT/yard_${p%%:*}.png" "$OUT/${p##*:}.png"; done ;;
    lake_night) DELAY=110 tools/shot.sh art_tmp --orbit --no-intro --no-hud --lake-view --orbit-time=0.0 > /dev/null; mv screenshots/art_tmp.png "$OUT/lake_night.png" ;;
    lake_day) DELAY=110 tools/shot.sh art_tmp --orbit --no-intro --no-hud --lake-view --orbit-time=0.45 > /dev/null; mv screenshots/art_tmp.png "$OUT/lake_day.png" ;;
    play)
      DELAY=${PLAY_DELAY:-330} TIMEOUT=1500 tools/shot.sh art_tmp --orbit --no-intro --life-tour="$OUT/play" --life-tour-start=${YARD_START:-105} \
        --life-clean="4,ramp,170,-170" --life-grown \
        --life-tour-stops="0,0,0,0.5,8;0,0,180,0.735,8;0,0,90,0.0,8;40,-30,60,0.45,9;-45,35,200,0.45,9;60,60,300,0.735,9;40,-30,240,0.0,9;60,60,120,0.45,10;-45,35,20,0.735,9;170,-170,0,0.45,10;170,-170,180,0.0,9;170,-170,90,0.5,9,14,-0.5" > /dev/null
      i=0; for n in yard_noon yard_dusk yard_night street_a_day street_b_day street_c_dusk street_d_night field_day field_dusk green_day green_night green_wide; do
        [ -f "$OUT/play_$i.png" ] && mv "$OUT/play_$i.png" "$OUT/play_$n.png"; i=$((i+1)); done ;;
    lake_dusk) DELAY=110 tools/shot.sh art_tmp --orbit --no-intro --no-hud --lake-view --orbit-time=0.735 > /dev/null; mv screenshots/art_tmp.png "$OUT/lake_dusk.png" ;;
    far)
      DELAY=${FAR_DELAY:-420} TIMEOUT=1500 tools/shot.sh art_tmp --orbit --no-intro --orbit-hop=${FAR_HUB:-2} --hop-skip --faryard-look="$OUT/far" > /dev/null ;;
    travel)
      DELAY=${TRAVEL_DELAY:-2400} TIMEOUT=3000 tools/shot.sh art_tmp --orbit --no-intro --walk-travel --walk-travel-shots="$OUT/travel" > /dev/null ;;
    film)
      for id in ${FILM_SHOTS:-ark impact bench}; do
        mkdir -p "$OUT/film_$id"
        flock -o /tmp/gf-render.lock timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 10 \
          -- --fresh --orbit --intro --intro-shot=$id --quality=1 --intro-frames="$OUT/film_$id/f" --intro-every=12 > "screenshots/art_tmp_film_$id.log" 2>&1 || true
      done ;;
    title)
      flock -o /tmp/gf-render.lock timeout 600 xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 \
        -- --menu --quality=1 --shot="$OUT/title.png" --shot-delay=40 --quit-after=43 > screenshots/art_tmp_title.log 2>&1 || true ;;
    *) echo "unknown set $s"; exit 1 ;;
  esac
  grep -aE "SCRIPT ERROR|SHADER ERROR|ERROR: .*shader" screenshots/art_tmp*.log | head -5 || true
done
python3 tools/frame_stats.py "$OUT"/*.png || true
