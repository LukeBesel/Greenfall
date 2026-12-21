#!/bin/bash
# Previz clip from a frame folder made by `harbour_scene.py PRESET DIR --anim NAME` (12 fps frames + depth).
#   [FPS=6] harbour_previz.sh DIR OUT_PREFIX [post args...]   -> OUT_PREFIX.mp4 (640x360, 24 fps) and OUT_PREFIX.gif (480 wide, 12 fps)
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
DIR="$1"; OUT="$2"; shift 2
mkdir -p "$DIR/post"
python3 - "$DIR" "$HERE" "$@" <<'PY'
import sys, os, glob
sys.path.insert(0, sys.argv[2])
import harbour_post as P
kw = {}
a = sys.argv[3:]
for i in range(0, len(a), 2):
    kw[a[i].lstrip('-').replace('-', '_')] = float(a[i + 1])
for f in sorted(glob.glob(os.path.join(sys.argv[1], 'f[0-9][0-9][0-9][0-9].png'))):
    P.finish(f, os.path.join(sys.argv[1], 'post', os.path.basename(f)), **kw)
PY
# frames (12 fps, or FPS=6 when only every other frame was rendered) blended up to 24 fps
FPS="${FPS:-12}"
ffmpeg -y -loglevel error -framerate $FPS -pattern_type glob -i "$DIR/post/f*.png" -vf "minterpolate=fps=24:mi_mode=blend,scale=640:360:flags=lanczos" \
  -c:v libx264 -pix_fmt yuv420p -crf 23 -movflags +faststart "$OUT.mp4"
ffmpeg -y -loglevel error -framerate $FPS -pattern_type glob -i "$DIR/post/f*.png" \
  -vf "minterpolate=fps=12:mi_mode=blend,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" "$OUT.gif"
ls -la "$OUT.mp4" "$OUT.gif"
