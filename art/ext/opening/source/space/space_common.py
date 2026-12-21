"""Shared by the round-2 space shots (S1-S4): scene setup, easing, the pod, small helpers. Blender 5.3 as a module."""
import os, sys, math
import bpy
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "../../../../.."))
OPENING = os.path.join(REPO, "art/ext/opening")
SCRATCH = os.environ.get("GF_SCRATCH", "/tmp/gf2/space")
FPS = 24


def arg(name, default, cast=float):
	return cast(sys.argv[sys.argv.index(name) + 1]) if name in sys.argv else default


def smooth(t):
	t = min(max(t, 0.0), 1.0)
	return t * t * (3 - 2 * t)


def smoother(t):
	t = min(max(t, 0.0), 1.0)
	return t * t * t * (t * (t * 6 - 15) + 10)


def ease_out(t):
	t = min(max(t, 0.0), 1.0)
	return 1 - (1 - t) ** 3


def wobble(t, seed=0.0, f=0.35):
	"""Slow hand-held drift, -1..1: a sum of sines with no common period (smooth, never linear)."""
	return (math.sin(2 * math.pi * f * t + seed) * 0.5 + math.sin(2 * math.pi * f * 1.73 * t + seed * 2.1 + 1.3) * 0.3 + math.sin(2 * math.pi * f * 3.1 * t + seed * 3.7 + 0.4) * 0.2)


def srgb(h):
	h = h.lstrip('#')
	c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
	return tuple(((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c) + (1.0,)


def setup(w=960, h=540, spp=16, threads=1, transparent=False):
	bpy.ops.wm.read_factory_settings(use_empty=True)
	sc = bpy.context.scene
	sc.render.engine = 'CYCLES'
	c = sc.cycles
	c.device = 'CPU'
	c.samples = spp
	c.use_adaptive_sampling = False
	c.use_denoising = True
	c.denoiser = 'OPENIMAGEDENOISE'
	c.max_bounces = 4; c.diffuse_bounces = 1; c.glossy_bounces = 2; c.volume_bounces = 0
	c.transparent_max_bounces = 8; c.transmission_bounces = 1
	c.caustics_reflective = False; c.caustics_refractive = False
	c.sample_clamp_indirect = 3.0; c.sample_clamp_direct = 0.0
	sc.render.threads_mode = 'FIXED'; sc.render.threads = threads
	sc.render.resolution_x = w; sc.render.resolution_y = h; sc.render.resolution_percentage = 100
	sc.render.film_transparent = transparent
	sc.render.image_settings.file_format = 'PNG'
	sc.render.image_settings.color_mode = 'RGBA' if transparent else 'RGB'
	sc.render.image_settings.color_depth = '8'
	sc.render.use_persistent_data = True
	sc.view_settings.view_transform = 'AgX'
	sc.view_settings.look = 'AgX - Base Contrast'
	sc.render.fps = FPS
	w_ = bpy.data.worlds.new("w"); sc.world = w_; w_.use_nodes = True
	return sc


def new_mat(name):
	m = bpy.data.materials.new(name); m.use_nodes = True
	nt = m.node_tree
	for n in list(nt.nodes):
		nt.nodes.remove(n)
	out = nt.nodes.new("ShaderNodeOutputMaterial")
	return m, nt, out


def N(nt, kind, **kw):
	n = nt.nodes.new(kind)
	for k, v in kw.items():
		if k == 'op': n.operation = v
		elif k == 'blend': n.data_type = 'RGBA'; n.blend_type = v
		elif k == 'interp': n.interpolation_type = v
		elif k.startswith('i') and k[1:].isdigit(): n.inputs[int(k[1:])].default_value = v
		else: setattr(n, k, v)
	return n


def L(nt, a, b):
	nt.links.new(a, b)


def pbr(name, col, rough=0.5, metal=0.0, emit=None, emit_s=0.0):
	m, nt, out = new_mat(name)
	b = nt.nodes.new("ShaderNodeBsdfPrincipled")
	b.inputs["Base Color"].default_value = srgb(col) if isinstance(col, str) else col
	b.inputs["Roughness"].default_value = rough
	b.inputs["Metallic"].default_value = metal
	if emit:
		b.inputs["Emission Color"].default_value = srgb(emit) if isinstance(emit, str) else emit
		b.inputs["Emission Strength"].default_value = emit_s
	nt.links.new(b.outputs[0], out.inputs[0])
	return m


def make_camera(sc, fov_v_deg, clip=(0.05, 1e6)):
	cd = bpy.data.cameras.new("cam")
	cd.sensor_fit = 'VERTICAL'; cd.sensor_height = 24.0
	cd.lens = 12.0 / math.tan(math.radians(fov_v_deg) / 2)
	cd.clip_start, cd.clip_end = clip
	o = bpy.data.objects.new("cam", cd)
	sc.collection.objects.link(o); sc.camera = o
	return o


def look(cam, pos, fwd, up=(0, 0, 1), roll=0.0):
	f = Vector(fwd).normalized(); r = f.cross(Vector(up)).normalized(); u = r.cross(f)
	m = Matrix((r, u, -f)).transposed().to_4x4()
	cam.matrix_world = Matrix.Translation(Vector(pos)) @ m @ Matrix.Rotation(roll, 4, 'Z')


def sun_lamp(sc, direction, strength, col=(1.0, 0.86, 0.72), angle=1.0, name="sun"):
	d = bpy.data.lights.new(name, 'SUN'); d.energy = strength; d.color = col; d.angle = math.radians(angle)
	o = bpy.data.objects.new(name, d); sc.collection.objects.link(o)
	o.rotation_euler = Vector(direction).to_track_quat('Z', 'Y').to_euler()
	return o


# ------------------------------------------------------------------ the pod
# story/escape_pod.gd PROFILE: (radius, y) bottom to top. The shared pod (source/shared/pod.py) is used when it exists.
PROFILE = [(0.0, 0.05), (0.45, 0.06), (0.75, 0.11), (0.92, 0.19), (0.98, 0.27), (0.98, 0.33), (0.9, 0.36), (0.87, 0.42), (0.86, 0.6),
	(0.84, 0.8), (0.8, 1.0), (0.755, 1.2), (0.7, 1.4), (0.635, 1.6), (0.58, 1.76), (0.52, 1.92), (0.47, 2.04), (0.36, 2.08), (0.36, 2.2),
	(0.3, 2.24), (0.0, 2.26)]


def placeholder_pod(sc):
	"""Blocking stand-in only: a 12-sided lathe of PROFILE, Z up, shield at z=0."""
	import bmesh
	bm = bmesh.new(); SEG = 12; rings = []
	for (r, y) in PROFILE:
		rings.append([bm.verts.new((r * math.cos(2 * math.pi * j / SEG), r * math.sin(2 * math.pi * j / SEG), y)) for j in range(SEG)] if r > 0 else [bm.verts.new((0, 0, y))])
	for a, b in zip(rings[:-1], rings[1:]):
		for j in range(SEG):
			if len(a) == 1: bm.faces.new((a[0], b[(j + 1) % SEG], b[j]))
			elif len(b) == 1: bm.faces.new((a[j], a[(j + 1) % SEG], b[0]))
			else: bm.faces.new((a[j], a[(j + 1) % SEG], b[(j + 1) % SEG], b[j]))
	me = bpy.data.meshes.new("pod"); bm.normal_update(); bm.to_mesh(me)
	mats = [pbr("pod_shield", '#2b2d30', 0.7), pbr("pod_band", '#d9772b', 0.5), pbr("pod_shell", '#d9d2c4', 0.45)]
	for m in mats: me.materials.append(m)
	for p in me.polygons:
		z = p.center.z
		p.material_index = 0 if z < 0.345 else (1 if z < 0.5 else 2)
	o = bpy.data.objects.new("pod", me); sc.collection.objects.link(o)
	return o


def build_shared_pod(sc):
	"""Returns (root, info). root: Z up, the heat shield's lowest point near z=0, about 1.96 m across."""
	p = os.path.join(OPENING, "source/shared/pod.py")
	if os.path.exists(p) and not os.environ.get("GF_PLACEHOLDER_POD"):
		sys.path.insert(0, os.path.dirname(p))
		import pod as podmod
		return podmod, True
	return placeholder_pod(sc), False


# ------------------------------------------------------------------ scene-linear -> display through Blender's own AgX
_agx = {}
def agx_display(rgb, look='AgX - Base Contrast'):
	"""rgb: float32 (H,W,3) scene-linear -> uint8 (H,W,3), the same view transform the Cycles renders get."""
	import numpy as np
	from PIL import Image
	h, w = rgb.shape[:2]
	if "scene" not in _agx:
		s = bpy.data.scenes.new("agx"); s.view_settings.view_transform = 'AgX'; s.view_settings.look = look
		s.render.image_settings.file_format = 'PNG'; s.render.image_settings.color_mode = 'RGB'; s.render.image_settings.color_depth = '8'
		_agx["scene"] = s
	key = (w, h)
	if key not in _agx:
		_agx[key] = bpy.data.images.new("agx_%dx%d" % key, w, h, float_buffer=True, alpha=False)
	im = _agx[key]
	px = np.ones((h, w, 4), np.float32); px[..., :3] = rgb[::-1]
	im.pixels.foreach_set(px.ravel())
	tmp = os.path.join(SCRATCH, "_agx_%d.png" % os.getpid())
	im.save_render(tmp, scene=_agx["scene"])
	return np.asarray(Image.open(tmp).convert("RGB"))


def gblur(a, sigma):
	"""Gaussian blur of a float array (H,W) or (H,W,C) by FFT, edge-padded."""
	import numpy as np
	sq = a.ndim == 2
	if sq: a = a[..., None]
	p = int(sigma * 3) + 1
	a = np.pad(a, ((p, p), (p, p), (0, 0)), mode='edge')
	fy = np.fft.fftfreq(a.shape[0])[:, None]; fx = np.fft.rfftfreq(a.shape[1])[None, :]
	g = np.exp(-2 * (math.pi * sigma) ** 2 * (fx * fx + fy * fy))[..., None]
	r = np.fft.irfft2(np.fft.rfft2(a, axes=(0, 1)) * g, s=a.shape[:2], axes=(0, 1))[p:-p, p:-p].astype(np.float32)
	return r[..., 0] if sq else r
