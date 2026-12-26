"""Round 3 space shots: a shot's planet plate. Verdance 300 km under the ark (round 1's planet, round 2's keel set-up),
rendered once, wide enough for the shot's whole camera move; comp3.py re-projects it every frame (the planet is so
far away that only the camera's turning matters) and slides the ground aft.
python3 plate3.py SHOT OUTDIR [--w 1600] [--spp 16]  ->  OUTDIR/BG.npy (scene-linear RGBA), bg.json"""
import os, sys, math, json, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../space")); sys.path.insert(0, HERE)
os.environ.setdefault("GF_SCRATCH", "/tmp/gf3/space")
import bpy
import numpy as np
from mathutils import Vector
import orbit_r1, shots3
from space_common import arg

S = shots3.get(sys.argv[1]); OUTDIR = sys.argv[2]; os.makedirs(OUTDIR, exist_ok=True)
Wp = arg("--w", 1600, int)
O = orbit_r1.load(w=Wp, spp=arg("--spp", 16, int), seg=384)
sc = O.sc; R = O.R
sc.cycles.use_adaptive_sampling = False
sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_depth = '16'
ALT = S.ALT
down = Vector(S.DOWN); up = -down; fwd_h = (Vector((0, 1, 0)) - up * up.y).normalized(); sun = Vector(S.SUN)
P = S.plate
pl = O.build_planet(down * (R + ALT), (0, 0, 0), sun, haze=P.get("haze", 0.8), cloud_gain=0.0, detail=0.035, haze_h=60.0)
bpy.context.view_layer.update()
far = Vector((0, 0, 1e5))
O.cloud_deck(pl, "deck", 9.0, 0.0105, 0.41, far, 1.0, col='#c9c0b3', seed=(3, 8, 1), soft=0.20, opacity=0.9)
O.cloud_deck(pl, "deck_hi", 12.0, 0.004, 0.30, far, 1.0, col='#d2c9bc', seed=(13, 2, 21), soft=0.35, opacity=0.5, stretch=(1, 2.2, 1))
O.orient_planet(pl, P.get("uv", (0.735, 0.615)), (up + fwd_h * 0.10).normalized(), P.get("twist", 20.0))
O.sun_lamp(sun, 8.0)
# the plate looks along the middle of the shot's views and is wide enough for all of them
fs = [-S.camera(S.DUR * k / 8)[1][:, 2] for k in range(9)]
f = np.sum(fs, 0); f /= np.linalg.norm(f)
turn = max(math.degrees(math.acos(min(1.0, float(np.dot(f, x))))) for x in fs)
FOVP = min(110.0, max(S.fov(0), S.fov(S.DUR)) + 2 * turn * 1.15 + P.get("margin", 12.0))
cam = O.make_camera(FOVP)
O.look(cam, Vector((0, 0, 0)), Vector(f))
cam.data.clip_start = 0.00005
exr = os.path.join(OUTDIR, "BG.exr"); sc.render.filepath = exr
t0 = time.time(); bpy.ops.render.render(write_still=True)
print("BG %.1f s  fov %.1f turn %.1f" % (time.time() - t0, FOVP, turn), flush=True)
im = bpy.data.images.load(exr); px = np.zeros(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(px)
np.save(os.path.join(OUTDIR, "BG.npy"), px.reshape(im.size[1], im.size[0], 4)[::-1].astype(np.float16)); os.remove(exr)
bpy.context.view_layer.update()
json.dump({"cam_rot": [list(r) for r in cam.matrix_world.to_3x3()], "fov_v": FOVP, "w": sc.render.resolution_x, "h": sc.render.resolution_y, "alt_km": ALT, "R_km": R}, open(os.path.join(OUTDIR, "bg.json"), "w"))
print("DONE", flush=True)
