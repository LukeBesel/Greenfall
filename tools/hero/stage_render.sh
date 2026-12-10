#!/usr/bin/env bash
# [a1] One staged render of everything about Lumi: studio views, the six designs and every Locker
# part choice (tools/hero/lineup.tscn), the play camera by day / dusk / night, the film shots he is in, the title screen.
# Usage: tools/hero/stage_render.sh OUTDIR [studio designs play scoop workers film title]   (PLAY_ARGS="--lumi-set=held:holo" adds flags to the play and scoop runs)
# Software GL, one render at a time (each tool takes /tmp/gf-render.lock). About 40 minutes for all.
cd "$(dirname "$0")/../.."
OUT="${1:?outdir}"; shift || true
SETS="${*:-studio designs play workers film title}"
mkdir -p "$OUT"
gl() { # name, scene-or-empty, resolution, args...
  local name="$1" scene="$2" res="$3"; shift 3
  flock -o /tmp/gf-render.lock timeout "${TIMEOUT:-900}" xvfb-run -a -s "-screen 0 1280x800x24" \
    godot --path . --rendering-driver opengl3 --resolution "$res" $scene -- --fresh "$@" > "$OUT/$name.log" 2>&1
  grep -aE "SCRIPT ERROR|SHADER ERROR" "$OUT/$name.log" | head -5
}
for s in $SETS; do
  echo "== $s $(date +%T)"
  case "$s" in
    studio)
      for v in portrait head chest hands turn; do
        gl "studio_$v" res://scenes/hero_preview.tscn 1120x700 --quality=2 --view=$v --out="$OUT/studio_$v"
      done ;;
    designs)
      gl lineup res://tools/hero/lineup.tscn 1280x560 --quality=2 --play --out="$OUT/line" ;;
    play)
      # the play camera on the start pad: noon, dusk, night; then the same three from closer
      mkdir -p "$OUT/play"
      TIMEOUT=1500 gl play "" 960x540 --quality=0 --orbit --no-intro --no-hud --life-tour="$OUT/play/p" --life-tour-start=${YARD_START:-105} \
        --life-tour-stops="0,0,0,0.5,8;0,0,0,0.735,8;0,0,0,0.0,8;0,0,150,0.5,8,3.2,-0.3;0,0,150,0.735,8,3.2,-0.3;0,0,150,0.0,8,3.2,-0.3;0,0,-40,0.5,8,3.2,-0.3" --quit-after=100000 ${PLAY_ARGS:-} ;;
    scoop)
      # at work: walking out of the yard into the trash with the scoop on, from the play camera (three hours)
      for t in 0.45:day 0.735:dusk 0.0:night; do
        TIMEOUT=900 gl "scoop_${t##*:}" "" 960x540 --quality=0 --orbit --no-intro --no-hud --orbit-spawn=${SCOOP_AT:-30,-40} --orbit-walk=1 --orbit-scoop --orbit-time=${t%%:*} \
          --orbit-cam=${SCOOP_CAM:-4.2,-0.3} --shot="$OUT/scoop_${t##*:}.png" --shot-delay=${SCOOP_DELAY:-118} --quit-after=$((${SCOOP_DELAY:-118} + 4)) ${PLAY_ARGS:-}
      done ;;
    workers)
      # the play camera by a Scoopie and a Haul Bug at work: noon, dusk, night (Lumi stands beside them)
      mkdir -p "$OUT/workers"
      TIMEOUT=1500 gl workers "" 960x540 --quality=0 --orbit --no-intro --no-hud --robots=${WORKERS:-scoopie:2,haulbug:2} --crew-tour="$OUT/workers/w" --crew-tour-start=${YARD_START:-105} \
        --crew-tour-stops="0,0.5,7,4.5,-0.32;0,0.735,7,4.5,-0.32;0,0.0,7,4.5,-0.32;2,0.5,7,4.5,-0.32;2,0.735,7,4.5,-0.32;2,0.0,7,4.5,-0.32" --quit-after=100000 ;;
    film)
      # the shots Lumi is in (film seconds from data/intro_shots.json: tend 21.5-29.7, seal 49.5-55, voice 94.5-100.8)
      for sh in tend:29.5 seal:54.8; do
        gl "film_${sh%%:*}" "--fixed-fps 10 res://tools/intro_preview.tscn" 960x540 --intro --intro-shot=${sh%%:*} --intro-to-t=${sh##*:} --quality=1 --intro-frames="$OUT/film_${sh%%:*}" --intro-every=5 --quit-after=600
      done
      TIMEOUT=1800 gl film_voice "--fixed-fps 10" 960x540 --orbit --intro --intro-shot=voice --intro-to-t=100.6 --quality=1 --intro-frames="$OUT/film_voice" --intro-every=5 --quit-after=3000 ;;
    title)
      gl title "" 1280x720 --menu --quality=1 --shot="$OUT/title.png" --shot-delay=40 --quit-after=43 ;;
  esac
done
echo "== done $(date +%T)"
