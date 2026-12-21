"""Round 3, shot 01: the ark's own plate for the limb shot, with its lights. Round 2's limb plates (s2_limb.py) carry
the ark as a dark shape with three lamps; here the round-3 ark (ark3.py: warm windows, the lit dome, engine light)
stands at the same place and attitude and is rendered twice: under the sun, and its own lights alone. s01_post.py
uses  ARK = HULL * 0.16 + LIGHTS  (a dark ship against the bright limb, as before, now with its decks lit).
python3 s01_ark.py PLATES_DIR   ->  PLATES_DIR/ARK3.npy (H,W,4 float16, premultiplied; the plates' own size and camera)"""
import os, sys, math, json, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../space")); sys.path.insert(0, HERE)
os.environ.setdefault("GF_SCRATCH", "/tmp/gf3/space")
import bpy
import numpy as np
from mathutils import Vector, Matrix
import orbit_r1, ark3

PD = sys.argv[1]
meta = json.load(open(os.path.join(PD, "plates.json")))
O = orbit_r1.load(w=meta["w"], spp=64, seg=32)
sc = O.sc; cone = O.cone
sc.cycles.use_adaptive_sampling = False
sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_depth = '16'
sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.0
a = meta["a"]
sun_lit = cone(a + 33.0, -14)
lamp = O.sun_lamp(sun_lit, 24.0)
fill = O.sun_lamp(cone(150, 40), 0.045, (0.55, 0.65, 0.9), 20)
cam = O.make_camera(meta["fov_v"]); cam.data.clip_start = 1.0; cam.data.clip_end = 1.0e5
O.look(cam, Vector((0, 0, 0)), cone(a + 1.6, 9))
A = ark3.build(O)
A.root.location = cone(meta["ark_el"], meta["ark_az"]) * 3700.0                # metres (round 2: 3.7 km at 1 unit = 1 km)
A.root.rotation_euler = (Matrix.Rotation(math.radians(-52), 4, 'X') @ Matrix.Rotation(math.radians(8), 4, 'Y') @ Matrix.Rotation(math.radians(108), 4, 'Z')).to_euler()
ark3.set_state(A, power=1.0, thrust=1.0)
for s in A.win:
	if s: s[1].default_value = 22.0                        # 3.7 km off, a window is a fraction of a pixel: it needs its light to be seen at all

def render(name):
	exr = os.path.join(PD, name + ".exr"); sc.render.filepath = exr; t0 = time.time()
	bpy.ops.render.render(write_still=True)
	im = bpy.data.images.load(exr); px = np.zeros(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(px)
	px = px.reshape(im.size[1], im.size[0], 4)[::-1]; bpy.data.images.remove(im); os.remove(exr)
	print("%s %.1f s" % (name, time.time() - t0), flush=True)
	return px

HULL = render("ark_hull")
lamp.data.energy = 0.0; fill.data.energy = 0.0
LIGHTS = render("ark_lights")
K = HULL.copy(); K[..., :3] = HULL[..., :3] * 0.16 + LIGHTS[..., :3]
np.save(os.path.join(PD, "ARK3.npy"), K.astype(np.float16))
ys, xs = np.nonzero(K[..., 3] > 0.5)
print("ark covers x %d..%d y %d..%d, lights max %.2f" % (xs.min(), xs.max(), ys.min(), ys.max(), float(LIGHTS[..., :3].max())))
