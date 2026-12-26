"""Round 3 space shots: the foreground pass of a shot (Cycles, transparent film, scene-linear): the ark in its state
at that frame, debris, pods; then a one-sample depth pass of the same frame for the drawn effects (comp3.py).
python3 render3.py SHOT OUTDIR [--frames a,b | --from A --to B --stride N] [--w 960] [--spp N] [--force]
Resumable: a frame whose two files load is skipped.  ->  OUTDIR/fg%04d.npy (H,W,4 float16), z%04d.npy (H,W float16)"""
import os, sys, math, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../space")); sys.path.insert(0, HERE)
os.environ.setdefault("GF_SCRATCH", "/tmp/gf3/space")
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix, Quaternion
import orbit_r1, ark3, shots3
from space_common import arg, OPENING

S = shots3.get(sys.argv[1]); OUTDIR = sys.argv[2]; os.makedirs(OUTDIR, exist_ok=True)
Wd = arg("--w", 960, int); SPP = arg("--spp", S.spp, int)
O = orbit_r1.load(w=Wd, spp=SPP, seg=32)
sc = O.sc
c = sc.cycles
c.use_adaptive_sampling = False; sc.render.use_persistent_data = True
c.max_bounces = 3; c.diffuse_bounces = 1; c.glossy_bounces = 1; c.volume_bounces = 0; c.transparent_max_bounces = 8; c.transmission_bounces = 1
c.denoising_prefilter = 'FAST'
try: c.denoising_quality = 'FAST'
except Exception: pass
c.sample_clamp_indirect = 3.0
sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_depth = '16'
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.010, 0.011, 0.014, 1)

if getattr(S, "no_ark", False):
	A = None
else:
	A = ark3.build(O, garden=S.garden)
sun = O.sun_lamp(Vector(S.SUN), S.sun_e)
O.sun_lamp(Vector(S.DOWN), S.shine_e, (1.0, 0.84, 0.68), 120)          # planetshine
O.sun_lamp(Vector((0.6, -1, 0.4)), S.fill_e, (0.6, 0.7, 0.9), 40)       # a faint cool fill so the shade is not dead

# ---- debris: shards with a given flight (shots3.debris_burst)
def pbr(name, col, rough, metal=0.0):
	m = bpy.data.materials.new(name); m.use_nodes = True
	b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = col + (1,); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
	return m
DM = {"hull": pbr("deb_hull", (0.60, 0.56, 0.50), 0.55), "dark": pbr("deb_dark", (0.10, 0.095, 0.09), 0.6), "steel": pbr("deb_steel", (0.18, 0.17, 0.16), 0.4, 0.8),
	"glass": pbr("deb_glass", (0.75, 0.82, 0.80), 0.08)}
gb = DM["glass"].node_tree.nodes["Principled BSDF"]; gb.inputs["Alpha"].default_value = 0.55
import random
rnd = random.Random(11)
deb = []
for i, d in enumerate(S.debris):
	bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
	for v in bm.verts:                                     # a bent, broken plate, not a box
		v.co = Vector((v.co.x * d["size"][0] * rnd.uniform(0.6, 1.3), v.co.y * d["size"][1] * rnd.uniform(0.5, 1.3), v.co.z * d["size"][2] * rnd.uniform(0.6, 1.4) + 0.25 * d["size"][2] * v.co.x * v.co.y * 4))
	me = bpy.data.meshes.new("deb%d" % i); bm.to_mesh(me); bm.free(); me.materials.append(DM[d["kind"]])
	o = bpy.data.objects.new("deb%d" % i, me); sc.collection.objects.link(o); o.hide_render = True
	deb.append(o)

# ---- pods (THE pod, source/shared/pod.py)
pods = {}
if S.pods:
	sys.path.insert(0, os.path.join(OPENING, "source/shared"))
	import pod as podmod
	def tree(o):
		yield o
		for ch in o.children: yield from tree(ch)
	def dup(root):
		m = {}
		for o in tree(root):
			cp = o.copy(); sc.collection.objects.link(cp); m[o] = cp
		for o, cp in m.items():
			if o.parent in m: cp.parent = m[o.parent]; cp.matrix_parent_inverse = o.matrix_parent_inverse.copy()
		return m[root]
	pod0 = podmod.build_pod(legs=0.0)
	ks = list(S.pods["rack"]) + (["loose"] if S.pods.get("loose") else [])
	for i, k in enumerate(ks):
		p = pod0 if i == 0 else dup(pod0)
		pods[k] = p
		if k != "loose":
			p.location = (0, shots3.RACK_Y[k], shots3.POD_Z); p.rotation_euler = (0, 0, math.radians(90))
	if S.pods.get("jaws"):
		mj = pbr("jaw", (0.27, 0.25, 0.22), 0.5, 0.3)
		def jaw_mesh():
			bm = bmesh.new()
			def box(sx, sy, sz, cx, cy, cz):
				r = bmesh.ops.create_cube(bm, size=1.0)
				for v in r["verts"]: v.co = Vector((v.co.x * sx + cx, v.co.y * sy + cy, v.co.z * sz + cz))
			box(0.10, 0.30, 0.40, 0.0, 0, -0.20); box(0.17, 0.26, 0.08, -0.075, 0, -0.33); box(0.20, 0.42, 0.10, 0.0, 0, -0.02)
			me = bpy.data.meshes.new("jaw"); bm.to_mesh(me); me.materials.append(mj)
			return me
		JM = jaw_mesh(); jaws = {}
		for k in range(6):
			pair = []
			for sgn in (-1, 1):
				o = bpy.data.objects.new("jaw%d%s" % (k, "ab"[sgn > 0]), JM); sc.collection.objects.link(o)
				o.location = (sgn * 0.60, shots3.RACK_Y[k], -5.9 + 0.02); o["sgn"] = sgn
				o.rotation_euler = (0, 0, math.pi if sgn < 0 else 0.0)
				pair.append(o)
			jaws[k] = pair

extra = S.build(O, sc, pods) if hasattr(S, "build") else None

# ---- the depth pass's material: every surface emits its distance along the view axis
zm = bpy.data.materials.new("zpass"); zm.use_nodes = True
nt = zm.node_tree
for n in list(nt.nodes): nt.nodes.remove(n)
zo = nt.nodes.new("ShaderNodeOutputMaterial"); ze = nt.nodes.new("ShaderNodeEmission"); zc = nt.nodes.new("ShaderNodeCameraData")
nt.links.new(zc.outputs["View Z Depth"], ze.inputs[0]); nt.links.new(ze.outputs[0], zo.inputs[0])

cam = O.make_camera(40.0); cam.data.clip_start = 0.05; cam.data.clip_end = 20000

def set_time(f):
	t = f / shots3.FPS
	pos, R = S.camera(t)
	m = Matrix.Identity(4)
	for i in range(3):
		for j in range(3): m[i][j] = R[i, j]
		m[i][3] = pos[i]
	cam.matrix_world = m
	cam.data.lens = 12.0 / math.tan(math.radians(S.fov(t)) / 2)
	if A: ark3.set_state(A, **S.state(t))
	for o, d in zip(deb, S.debris):
		a = t - d["t0"]
		o.hide_render = a < 0
		if a >= 0:
			o.location = Vector(d["p"] + d["v"] * a)
			o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = Quaternion(Vector(d["axis"]), d["rot0"] + d["rate"] * a)
	if S.pods:
		if S.pods.get("jaws"):
			for k, pair in jaws.items():
				op = S.jaw_open(t, k)
				for o in pair: o.rotation_euler = (0, math.radians(-40.0 * op), math.pi if o["sgn"] < 0 else 0.0)
		lp = S.loose_pod(t)
		if lp is not None and "loose" in pods:
			pods["loose"].matrix_world = Matrix([list(r) for r in lp])
	if hasattr(S, "animate"): S.animate(extra, t, sc)

def read(exr):
	im = bpy.data.images.load(exr); a = np.zeros(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(a)
	a = a.reshape(im.size[1], im.size[0], 4)[::-1]; bpy.data.images.remove(im); os.remove(exr)
	return a

def ok(p):
	try:
		np.load(p, mmap_mode='r'); return True
	except Exception:
		return False

if "--frames" in sys.argv: frames = [int(x) for x in arg("--frames", "", str).split(",")]
else: frames = list(range(arg("--from", 0, int), arg("--to", S.NF - 1, int) + 1, arg("--stride", 1, int)))
vl = bpy.context.view_layer
for f in frames:
	out = os.path.join(OUTDIR, "fg%04d.npy" % f); outz = os.path.join(OUTDIR, "z%04d.npy" % f); exr = os.path.join(OUTDIR, "tmp%d_%04d.exr" % (os.getpid(), f))
	if ok(out) and ok(outz) and "--force" not in sys.argv: continue
	set_time(f)
	sc.render.filepath = exr; t0 = time.time()
	bpy.ops.render.render(write_still=True)
	a = read(exr); t1 = time.time()
	# depth
	vl.material_override = zm; c.samples = 1; c.use_denoising = False; fw = c.filter_width; c.filter_width = 0.01
	hid = [o for o in bpy.data.objects if o.name.startswith(("plume", "heat_", "trail")) and not o.hide_render]
	for o in hid: o.hide_render = True
	bpy.ops.render.render(write_still=True)
	z = read(exr)
	for o in hid: o.hide_render = False
	vl.material_override = None; c.samples = SPP; c.use_denoising = True; c.filter_width = fw
	zz = np.where(z[..., 3] > 0.5, np.minimum(z[..., 0] / np.maximum(z[..., 3], 1e-6), 6.0e4), 6.0e4)
	np.save(out + ".tmp.npy", a.astype(np.float16)); os.replace(out + ".tmp.npy", out)
	np.save(outz + ".tmp.npy", zz.astype(np.float16)); os.replace(outz + ".tmp.npy", outz)
	print("frame %d  %.1f s + z %.1f s" % (f, t1 - t0, time.time() - t1), flush=True)
print("DONE", flush=True)
