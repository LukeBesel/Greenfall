#!/usr/bin/env bash
# Renders Ochre's finish film (story/finish/ochre_finish.gd) as pictures and a contact sheet,
# through the shared render lock, without the globe (tools/ochre_finish_preview.tscn).
#   tools/ochre_finish_render.sh [OUT_DIR] [EVERY] [extra flags, e.g. --ochre-finish-at=20 --intro-to-t=30]
# OUT_DIR default screenshots/ochre_finish; EVERY keeps every Kth frame of 10 a film second
# (default 5 = two pictures a second). Writes OUT_DIR/frames/f_*.jpg and OUT_DIR/sheet_01.jpg ...
cd "$(dirname "$0")/.."
out=${1:-screenshots/ochre_finish}
every=${2:-5}
shift 2 2>/dev/null
rm -rf "$out/frames"
mkdir -p "$out/frames"
flock -o /tmp/gf-render.lock timeout -k 10 ${OCHRE_FINISH_TIMEOUT:-3000} xvfb-run -a -s "-screen 0 960x540x24" ${GODOT_WRAPPER:-godot} --path . --rendering-driver opengl3 \
	--resolution 960x540 --fixed-fps 10 res://tools/ochre_finish_preview.tscn -- --no-intro --quality=0 \
	--intro-frames="$out/frames" --intro-every="$every" --intro-tail=0.5 "$@" >"$out/render.log" 2>&1
grep -a "SCRIPT ERROR" -A3 "$out/render.log" | head -20
grep -a "^\[ochre-finish\]" "$out/render.log" | tail -4
python3 tools/intro_sheet.py "$out/frames" "$out/sheet" --cols 6 --rows 7 --w 320
