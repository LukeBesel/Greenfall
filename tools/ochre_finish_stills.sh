#!/usr/bin/env bash
# One picture at each given second of Ochre's finish film, through the shared render lock
# (about a minute; the whole film is tools/ochre_finish_render.sh).
#   tools/ochre_finish_stills.sh 3,9.5,14,20 [OUT_DIR]      default OUT_DIR screenshots/ochre_finish/stills
cd "$(dirname "$0")/.."
out=${2:-screenshots/ochre_finish/stills}
mkdir -p "$out"
flock -o /tmp/gf-render.lock timeout -k 10 ${OCHRE_FINISH_TIMEOUT:-900} xvfb-run -a -s "-screen 0 960x540x24" ${GODOT_WRAPPER:-godot} --path . --rendering-driver opengl3 \
	--resolution 960x540 --fixed-fps 10 res://tools/ochre_finish_preview.tscn -- --no-intro --quality=0 \
	--ochre-finish-stills="$1" --ochre-finish-out="$out" $OCHRE_FINISH_FLAGS >"$out/stills.log" 2>&1
grep -a "SCRIPT ERROR" -A3 "$out/stills.log" | head -20
ls "$out"/still_*.jpg
