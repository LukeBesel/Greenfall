"""S3 KEEL (6.0 s, 144 frames): the foreground pass, rendered every frame (Cycles, transparent film): the ark's keel
(art/models/ship/ark.glb in round 1's livery), six pods in the rack (THE pod, source/shared/pod.py, legs folded), the
clamp jaws; at 1.5 s the jaws of cradle 3 snap open and the pod drops away, turning slightly.
python3 s3_fg.py OUTDIR [--frames a,b | --from A --to B] [--w 960] [--spp 16]  ->  OUTDIR/fg%04d.npy (scene-linear RGBA)"""
import os, sys, math, json, time, fcntl
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix, Euler
import orbit_r1
from space_common import arg, SCRATCH, OPENING, pbr
import s3_shot as S

OUTDIR = sys.argv[1]; os.makedirs(OUTDIR, exist_ok=True)
O = orbit_r1.load(w=arg("--w", 960, int), spp=arg("--spp", 12, int), seg=64)
sc = O.sc
sc.cycles.use_adaptive_sampling = False; sc.render.use_persistent_data = True
sc.cycles.max_bounces = 3; sc.cycles.diffuse_bounces = 1
sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_depth = '16'
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.010, 0.011, 0.014, 1)

ark = O.build_ark(1.0)
# only the keel side is ever seen: hide what the camera cannot see (it still would cost BVH and shading)
sun = O.sun_lamp(Vector(S.SUN_FG), 7.0)
O.sun_lamp(Vector(S.DOWN), 2.8, (1.0, 0.84, 0.68), 120)                 # planetshine on the belly
O.sun_lamp(Vector((0.6, -1, 0.2)), 0.22, (0.6, 0.7, 0.9), 40)           # faint sky fill so the shade is not dead

sys.path.insert(0, os.path.join(OPENING, "source/shared"))
import pod as podmod
def tree(o):
	yield o
	for c in o.children: yield from tree(c)
def dup(root):
	"""Linked copy of a pod (same meshes and materials)."""
	m = {}
	for o in tree(root):
		c = o.copy(); sc.collection.objects.link(c); m[o] = c
	for o, c in m.items():
		if o.parent in m: c.parent = m[o.parent]; c.matrix_parent_inverse = o.matrix_parent_inverse.copy()
	return m[root]
pod0 = podmod.build_pod(legs=0.0)
pods = [pod0] + [dup(pod0) for _ in range(5)]
HELD_ROT = math.radians(90)
for k, p in enumerate(pods):
	p.location = (0, S.RACK_Y[k], S.POD_Z); p.rotation_euler = (0, 0, HELD_ROT + math.radians((k * 37) % 20 - 10) * 0)

# clamp jaws: two graphite hooks per cradle that grip the pod's docking collar; hinged under the rack's clamp block
m_jaw = pbr("jaw", '#8d877d', 0.5, 0.3); m_pad = pbr("jaw_pad", '#77736e', 0.4, 0.8)
def jaw_mesh():
	bm = bmesh.new()
	def box(sx, sy, sz, cx, cy, cz):
		r = bmesh.ops.create_cube(bm, size=1.0)
		for v in r["verts"]: v.co = Vector((v.co.x * sx + cx, v.co.y * sy + cy, v.co.z * sz + cz))
	box(0.10, 0.30, 0.40, 0.0, 0, -0.20)                 # the arm, hanging from the hinge
	box(0.17, 0.26, 0.08, -0.075, 0, -0.33)              # the pad that presses on the pod's shoulder
	box(0.20, 0.42, 0.10, 0.0, 0, -0.02)                 # the hinge block
	me = bpy.data.meshes.new("jaw"); bm.to_mesh(me); me.materials.append(m_jaw)
	return me
JM = jaw_mesh()
jaws = []
for k in range(6):
	pair = []
	for sgn in (-1, 1):
		o = bpy.data.objects.new("jaw%d%s" % (k, "ab"[sgn > 0]), JM); sc.collection.objects.link(o)
		o.location = (sgn * 0.60, S.RACK_Y[k], S.CLAMP_Z + 0.02)
		o["sgn"] = sgn
		pair.append(o)
	jaws.append(pair)
def set_jaws(k, opened):
	for o in jaws[k]:
		sgn = o["sgn"]
		o.rotation_euler = (0, math.radians(-40.0 * opened), math.pi if sgn < 0 else 0.0)
for k in range(6): set_jaws(k, 0.0)

cam = O.make_camera(S.FOV); cam.data.clip_start = 0.05; cam.data.clip_end = 5000
def set_time(f):
	t = f / S.FPS
	pos, R = S.camera(t)
	m = Matrix.Identity(4)
	for i in range(3):
		for j in range(3): m[i][j] = R[i, j]
		m[i][3] = pos[i]
	cam.matrix_world = m
	set_jaws(S.DROP_K, S.clamp_open(t))
	off, rot = S.pod_state(t)
	p = pods[S.DROP_K]
	p.location = Vector((0, S.RACK_Y[S.DROP_K], S.POD_Z)) + Vector(off)
	p.rotation_euler = (math.radians(rot[0]), math.radians(rot[1]), HELD_ROT + math.radians(rot[2]))

if "--frames" in sys.argv: frames = [int(x) for x in arg("--frames", "", str).split(",")]
else: frames = list(range(arg("--from", 0, int), arg("--to", S.NF - 1, int) + 1, arg("--stride", 1, int)))
lock = open(os.path.join(SCRATCH, "render.lock"), "w")
for f in frames:
	out = os.path.join(OUTDIR, "fg%04d.npy" % f); exr = os.path.join(OUTDIR, "fg%04d.exr" % f)
	if os.path.exists(out) and "--force" not in sys.argv: continue
	set_time(f)
	sc.render.filepath = exr
	fcntl.flock(lock, fcntl.LOCK_EX); t0 = time.time()
	bpy.ops.render.render(write_still=True)
	fcntl.flock(lock, fcntl.LOCK_UN)
	im = bpy.data.images.load(exr); a = np.zeros(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(a)
	np.save(out, a.reshape(im.size[1], im.size[0], 4)[::-1].astype(np.float16)); bpy.data.images.remove(im); os.remove(exr)
	print("frame %d  %.1f s" % (f, time.time() - t0), flush=True)
