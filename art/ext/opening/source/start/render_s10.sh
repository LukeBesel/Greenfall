#!/bin/sh
# S10 HAND-OFF, from nothing to the clip. Run from the repo root. One render at a time, one thread (round-2 rules).
# The scene (yard, light, the real Lumi, the shared pod, the animation) is art/ext/start/build_start_scene.py.
set -e
B=art/ext/start/build_start_scene.py
V2=art/ext/start/renders/v2
# 1. The plate the glide lands on: the exact game camera, dusk, no guide.
python3 $B --look dusk --shot play --res 1920x1080 --samples 20 --out $V2/play_dusk.jpg
# 2. The same frame with the amber guide lit: only the part of the frame the guide touches is rendered again.
python3 $B --look dusk --shot play --res 1920x1080 --samples 20 --guide 1 --border 0.40,0.40,0.64,1.0 --out /tmp/gf2/start/guide_border.png
python3 art/ext/opening/source/start/guide_plate.py
# 3. The glide, frame by frame (frames 0..57; the rest of the shot is the plate). Existing frames are skipped, so it can be resumed.
python3 $B --look dusk --shot play --res 960x540 --samples 16 --anim s10 --frames 0-57 --frames-dir /tmp/gf2/start/s10
# 4. Letterbox, guide fade, hold, encode.
python3 art/ext/opening/source/start/s10_post.py --frames /tmp/gf2/start/s10
