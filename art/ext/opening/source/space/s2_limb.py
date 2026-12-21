"""S2 LIMB (8.0 s): the plates. Round 1's limb scene (source/orbit/orbit_scene.py) rendered once as scene-linear layers
that s2_post.py animates (a full 3D render of this scene took 30-40 s a frame on the shared machine; light adds
linearly, so the sunrise is built from layers instead, and the 3 % push is a re-sample of an oversize plate):
  A   the planet under the sun lamp alone (haze shell present but dark)
  B   night-side fill + the haze shell's own glow with no forward scatter
  C   the haze's forward-scatter lobe toward the rising sun (lift 30) minus its base
  ARK the ark alone (dark hull, three warm running lights)
python3 s2_limb.py OUTDIR [--w 1200] [--spp 32]   ->  OUTDIR/{A,B,C,ARK}.npy (H,W,4 float16, premultiplied), plates.json"""
import os, sys, math, json, time, fcntl
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix
import orbit_r1
from space_common import arg, SCRATCH

OUTDIR = sys.argv[1]; os.makedirs(OUTDIR, exist_ok=True)
O = orbit_r1.load(w=arg("--w", 1200, int), spp=arg("--spp", 32, int), seg=384)
sc = O.sc; R = O.R; cone = O.cone
sc.cycles.use_adaptive_sampling = False
sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_depth = '16'

D = 4.3 * R
a = math.degrees(math.asin(R / D))                      # angular radius of the planet
RISE_END = 0.50                                         # degrees of the sun's centre over the ground's limb at the end of the shot
sun_see = cone(a + RISE_END, -14)
sun_lit = cone(a + 33.0, -14)                           # where the light comes from: further round, so the crescent shows land and sea
pl = O.build_planet(Vector((0, D, 0)), (0, 0, 0), sun_lit, cloud_turn=0.0, haze=1.0, cloud_gain=1.0, sun_see=sun_see, sun_lift=30.0)
O.orient_planet(pl, (0.68, 0.57), cone(180 - (90 - a) + 9, 2, F=Vector((0, 1, 0))) * 1.0, 0.0)
lamp = O.sun_lamp(sun_lit, 24.0)
fill = O.sun_lamp(cone(150, 40), 0.045, (0.55, 0.65, 0.9), 20)
cam = O.make_camera(10.2)
aim = cone(a + 1.6, 9)
O.look(cam, Vector((0, 0, 0)), aim)
ark = O.build_ark(dark=True)
ARK_AZ = 23.3                                           # the middle of its drift
ark.location = cone(a - 0.42, ARK_AZ) * 3.7
ark.rotation_euler = (Matrix.Rotation(math.radians(-52), 4, 'X') @ Matrix.Rotation(math.radians(8), 4, 'Y') @ Matrix.Rotation(math.radians(108), 4, 'Z')).to_euler()
for p, rr in (((0, 21.2, 0.4), 0.16), ((-27.0, -11.5, -3.0), 0.14), ((27.0, -11.5, -3.0), 0.14)):
	O.running_light(ark, p, rr * 1.6, 60.0)
hz = bpy.data.materials["haze"].node_tree
lift = [n for n in hz.nodes if n.type == 'MATH' and n.operation == 'MULTIPLY_ADD'][0]
st2 = [n for n in hz.nodes if n.type == 'MATH' and n.operation == 'MULTIPLY' and not n.inputs[1].is_linked and abs(n.inputs[1].default_value - 2.2) < 1e-3][0]

def tree(o):
	yield o
	for c in o.children: yield from tree(c)
def show(root, on):
	for o in tree(root): o.hide_render = not on

lock = open(os.path.join(SCRATCH, "render.lock"), "w")
def render(name, lamp_e, fill_e, haze_e, lift_v, planet=True, ship=False):
	lamp.data.energy = lamp_e; fill.data.energy = fill_e; st2.inputs[1].default_value = haze_e; lift.inputs[1].default_value = lift_v
	show(pl, planet); show(ark, ship)
	exr = os.path.join(OUTDIR, name + ".exr"); sc.render.filepath = exr
	fcntl.flock(lock, fcntl.LOCK_EX); t0 = time.time()
	bpy.ops.render.render(write_still=True)
	fcntl.flock(lock, fcntl.LOCK_UN)
	im = bpy.data.images.load(exr); px = np.zeros(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(px)
	px = px.reshape(im.size[1], im.size[0], 4)[::-1]; bpy.data.images.remove(im); os.remove(exr)
	print("%s %.1f s" % (name, time.time() - t0), flush=True)
	return px

A = render("A", 24.0, 0.0, 0.0, 0.0)
np.save(os.path.join(OUTDIR, "A.npy"), A.astype(np.float16))
B = render("B", 0.0, 0.045, 2.2, 0.0)
np.save(os.path.join(OUTDIR, "B.npy"), B.astype(np.float16))
sc.cycles.samples = 8
C1 = render("C1", 0.0, 0.0, 2.2, 30.0); C0 = render("C0", 0.0, 0.0, 2.2, 0.0)
C = C1 - C0; C[..., 3] = C1[..., 3]
np.save(os.path.join(OUTDIR, "C.npy"), C.astype(np.float16))
sc.cycles.samples = 64
K = render("ARK", 24.0, 0.045, 2.2, 0.0, planet=False, ship=True)
np.save(os.path.join(OUTDIR, "ARK.npy"), K.astype(np.float16))
bpy.context.view_layer.update(); mw = cam.matrix_world
json.dump({"cam_rot": [list(r) for r in mw.to_3x3()], "fov_v": 10.2, "w": sc.render.resolution_x, "h": sc.render.resolution_y, "a": a, "D_over_R": 4.3,
	"rise_end": RISE_END, "ark_az": ARK_AZ, "sun_az": -14, "ark_el": a - 0.42}, open(os.path.join(OUTDIR, "plates.json"), "w"))
