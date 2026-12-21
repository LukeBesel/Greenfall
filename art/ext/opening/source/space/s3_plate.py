"""S3 KEEL: the background plate. Verdance 300 km under the ark (round 1's keel set-up from source/orbit/orbit_scene.py,
without the ark), rendered once, wide (the shot's camera only tilts, so each frame is a re-projection of this plate).
python3 s3_plate.py OUTDIR [--w 1440] [--spp 16]  ->  OUTDIR/BG.npy (scene-linear RGBA), bg.json (its camera)"""
import os, sys, math, json, time, fcntl
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix
import orbit_r1
from space_common import arg, SCRATCH
import s3_shot as S

OUTDIR = sys.argv[1]; os.makedirs(OUTDIR, exist_ok=True)
O = orbit_r1.load(w=arg("--w", 1440, int), spp=arg("--spp", 16, int), seg=384)
sc = O.sc; R = O.R
sc.cycles.use_adaptive_sampling = False
sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_depth = '16'
KM = 0.001; ALT = 300.0
down = Vector(S.DOWN); up = -down; fwd_h = Vector(S.FWD_H); sun = Vector(S.SUN)
pl = O.build_planet(down * (R + ALT), (0, 0, 0), sun, haze=0.8, cloud_gain=0.0, detail=0.035, haze_h=60.0)
bpy.context.view_layer.update()
far = Vector((0, 0, 1e5))
O.cloud_deck(pl, "deck", 9.0, 0.0105, 0.41, far, 1.0, col='#c9c0b3', seed=(3, 8, 1), soft=0.20, opacity=0.9)
O.cloud_deck(pl, "deck_hi", 12.0, 0.004, 0.30, far, 1.0, col='#d2c9bc', seed=(13, 2, 21), soft=0.35, opacity=0.5, stretch=(1, 2.2, 1))
O.orient_planet(pl, (0.735, 0.615), (up + fwd_h * 0.10).normalized(), 20.0)
O.sun_lamp(sun, 8.0)
FOVP = 64.0
cam = O.make_camera(FOVP)
p0, R0 = S.camera(0.0); p1, R1 = S.camera(S.T_REL + 2.6)
f = -(R0[:, 2] + R1[:, 2]); f /= np.linalg.norm(f)        # halfway between the start and the end of the tilt
O.look(cam, Vector(p0) * KM, Vector(f))
cam.data.clip_start = 0.00005
exr = os.path.join(OUTDIR, "BG.exr"); sc.render.filepath = exr
lock = open(os.path.join(SCRATCH, "render.lock"), "w")
fcntl.flock(lock, fcntl.LOCK_EX); t0 = time.time()
bpy.ops.render.render(write_still=True)
fcntl.flock(lock, fcntl.LOCK_UN)
print("BG %.1f s" % (time.time() - t0), flush=True)
im = bpy.data.images.load(exr); px = np.zeros(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(px)
np.save(os.path.join(OUTDIR, "BG.npy"), px.reshape(im.size[1], im.size[0], 4)[::-1].astype(np.float16)); os.remove(exr)
bpy.context.view_layer.update()
json.dump({"cam_rot": [list(r) for r in cam.matrix_world.to_3x3()], "fov_v": FOVP, "w": sc.render.resolution_x, "h": sc.render.resolution_y, "alt_km": ALT, "R_km": R}, open(os.path.join(OUTDIR, "bg.json"), "w"))
