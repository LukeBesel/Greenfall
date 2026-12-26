"""S4 DESCENT: the pod pass (Cycles, transparent film): THE pod (source/shared/pod.py), the heat on its shield, the
plasma sheath and the thin grey smoke trail. The cloud and the ground come from s4_clouds.py; s4_comp.py puts them together.

python3 s4_pod.py OUTDIR [--frames a,b | --from A --to B] [--w 960] [--spp 24]
"""
import os, sys, math, time, fcntl, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
from space_common import *
import s4_shot as S

OUTDIR = sys.argv[1]; os.makedirs(OUTDIR, exist_ok=True)
Wd = arg("--w", 960, int); SPP = arg("--spp", 16, int)
sc = setup(Wd, Wd * 9 // 16, SPP, transparent=True)
sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_depth = '16'; sc.render.image_settings.color_mode = 'RGBA'
sc.cycles.max_bounces = 3; sc.cycles.transparent_max_bounces = 12

# world: what the pod sees round it. Dusty sky above, the bright warm horizon, pale cloud and haze below.
wn = sc.world.node_tree; bg = wn.nodes["Background"]
geo = wn.nodes.new("ShaderNodeNewGeometry"); sep = wn.nodes.new("ShaderNodeSeparateXYZ"); L(wn, geo.outputs["Incoming"], sep.inputs[0])
mr = N(wn, "ShaderNodeMapRange", i1=-1.0, i2=1.0, i3=0.0, i4=1.0); L(wn, sep.outputs["Z"], mr.inputs[0])
ramp = wn.nodes.new("ShaderNodeValToRGB"); L(wn, mr.outputs[0], ramp.inputs[0])
e = ramp.color_ramp.elements
e[0].position = 0.0; e[0].color = (0.16, 0.20, 0.28, 1)        # up
e[1].position = 1.0; e[1].color = (0.50, 0.44, 0.38, 1)        # down: cloud and haze, warm grey
e2 = ramp.color_ramp.elements.new(0.44); e2.color = (0.36, 0.38, 0.44, 1)
e3 = ramp.color_ramp.elements.new(0.52); e3.color = (0.85, 0.66, 0.48, 1)
L(wn, ramp.outputs[0], bg.inputs[0])

podmod, shared = build_shared_pod(sc)
assert shared, "source/shared/pod.py is missing"
pod = podmod.build_pod(legs=0.0)
print("pod: shared")

# ---- heat: a glowing skin on the shield, a shock layer that wraps its rim, and the trail
def lathe(name, prof, seg=48, mat=None, parent=None):
	bm = bmesh.new(); rings = []
	for (r, z) in prof:
		rings.append([bm.verts.new((r * math.cos(2 * math.pi * j / seg), r * math.sin(2 * math.pi * j / seg), z)) for j in range(seg)] if r > 1e-6 else [bm.verts.new((0, 0, z))])
	for a, b in zip(rings[:-1], rings[1:]):
		for j in range(seg):
			if len(a) == 1: bm.faces.new((a[0], b[(j + 1) % seg], b[j]))
			elif len(b) == 1: bm.faces.new((a[j], a[(j + 1) % seg], b[0]))
			else: bm.faces.new((a[j], a[(j + 1) % seg], b[(j + 1) % seg], b[j]))
	me = bpy.data.meshes.new(name); bm.normal_update(); bm.to_mesh(me)
	for p in me.polygons: p.use_smooth = True
	if mat: me.materials.append(mat)
	o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); o.parent = parent
	return o

def glow_mat(name, z0, z1, col_hot, col_cool, streak, facing_pow, smoke=False, z_in=None):
	"""Emission + transparency. Alpha falls from z0 to z1 (object z), is streaked along z, and fades at the silhouette
	so the shell reads as a soft body, not a surface. Returns (material, strength socket, scroll socket)."""
	m, nt, out = new_mat(name)
	co = nt.nodes.new("ShaderNodeTexCoord").outputs["Object"]
	sp = nt.nodes.new("ShaderNodeSeparateXYZ"); L(nt, co, sp.inputs[0])
	fall = N(nt, "ShaderNodeMapRange", interp='SMOOTHERSTEP', i1=z0, i2=z1, i3=1.0, i4=0.0); L(nt, sp.outputs["Z"], fall.inputs[0])
	mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (streak[0], streak[0], streak[1]); L(nt, co, mp.inputs["Vector"])
	nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 1.0; nz.inputs["Detail"].default_value = 3.0; nz.inputs["Roughness"].default_value = 0.6
	L(nt, mp.outputs[0], nz.inputs["Vector"])
	nm = N(nt, "ShaderNodeMapRange", i1=0.36, i2=0.62, i3=0.0 if smoke else 0.35, i4=1.0); L(nt, nz.outputs["Fac"], nm.inputs[0])
	lw = nt.nodes.new("ShaderNodeLayerWeight"); lw.inputs["Blend"].default_value = 0.5
	fc = N(nt, "ShaderNodeMath", op='POWER', i1=facing_pow); fi = N(nt, "ShaderNodeMath", op='SUBTRACT', i0=1.0); L(nt, lw.outputs["Facing"], fi.inputs[1]); L(nt, fi.outputs[0], fc.inputs[0])
	a1 = N(nt, "ShaderNodeMath", op='MULTIPLY'); L(nt, fall.outputs[0], a1.inputs[0]); L(nt, nm.outputs[0], a1.inputs[1])
	if z_in:                                              # fades in over z_in[0]..z_in[1]
		fin = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=z_in[0], i2=z_in[1], i3=0.0, i4=1.0); L(nt, sp.outputs["Z"], fin.inputs[0])
		a0 = N(nt, "ShaderNodeMath", op='MULTIPLY'); L(nt, a1.outputs[0], a0.inputs[0]); L(nt, fin.outputs[0], a0.inputs[1]); a1 = a0
	a2 = N(nt, "ShaderNodeMath", op='MULTIPLY'); L(nt, a1.outputs[0], a2.inputs[0]); L(nt, fc.outputs[0], a2.inputs[1])
	st = N(nt, "ShaderNodeMath", op='MULTIPLY', i1=1.0); L(nt, a2.outputs[0], st.inputs[0])
	cm = N(nt, "ShaderNodeMix", blend='MIX'); cm.inputs[6].default_value = col_cool + (1,); cm.inputs[7].default_value = col_hot + (1,); L(nt, fall.outputs[0], cm.inputs[0])
	em = nt.nodes.new("ShaderNodeEmission"); L(nt, cm.outputs[2], em.inputs[0])
	tr = nt.nodes.new("ShaderNodeBsdfTransparent")
	if smoke:                                             # grey smoke: it hides what is behind it a little
		em.inputs[1].default_value = 1.0
		mx = nt.nodes.new("ShaderNodeMixShader"); L(nt, st.outputs[0], mx.inputs[0]); L(nt, tr.outputs[0], mx.inputs[1]); L(nt, em.outputs[0], mx.inputs[2])
		L(nt, mx.outputs[0], out.inputs[0])
	else:                                                 # plasma: light only, added
		L(nt, st.outputs[0], em.inputs[1])
		ad = nt.nodes.new("ShaderNodeAddShader"); L(nt, tr.outputs[0], ad.inputs[0]); L(nt, em.outputs[0], ad.inputs[1])
		L(nt, ad.outputs[0], out.inputs[0])
	return m, st.inputs[1], mp.inputs["Location"]

# the skin: just under the shield's own surface profile, emission only where the shield faces the air
skin_m, skin_s, _ = glow_mat("heat_skin", -0.2, 0.5, (1.0, 0.40, 0.09), (1.0, 0.30, 0.05), (2.0, 2.0), 0.0)
skin = lathe("heat_skin", [(0.0, 0.035), (0.45, 0.045), (0.75, 0.095), (0.93, 0.175), (0.995, 0.265), (0.995, 0.335)], mat=skin_m, parent=pod)
# the shock layer: stands off the shield and curls back round the rim; brightest seen edge-on
shock_m, shock_s, shock_loc = glow_mat("heat_shock", -0.05, 1.0, (1.0, 0.40, 0.10), (1.0, 0.24, 0.04), (2.4, 0.7), 1.3)
shock = lathe("heat_shock", [(0.0, -0.09), (0.5, -0.075), (0.85, -0.025), (1.04, 0.09), (1.11, 0.30), (1.13, 0.6), (1.14, 1.05)], mat=shock_m, parent=pod)
# the trail: thin grey smoke behind the pod, a long narrow cone
trail_m, trail_s, trail_loc = glow_mat("trail", 5.0, 52.0, (0.40, 0.36, 0.33), (0.45, 0.44, 0.43), (2.2, 0.06), 1.5, smoke=True, z_in=(2.2, 6.0))
trail = lathe("trail", [(0.62, 1.9), (0.46, 3.2), (0.40, 5.0), (0.48, 9.0), (0.72, 18.0), (1.05, 32.0), (1.5, 52.0)], seg=40, mat=trail_m, parent=None)       # the wake follows the air (-V), not the pod's trimmed axis
for o in (skin, shock, trail):
	o.visible_shadow = False
trail.visible_diffuse = False; trail.visible_glossy = False
sun = sun_lamp(sc, Vector(S.SUN), 5.0, (1.0, 0.80, 0.58), 1.5)
fill = sun_lamp(sc, Vector((-0.5, -0.6, 0.62)).normalized(), 0.55, srgb('#93a0b4')[:3], 60, "fill")      # cool sky fill from the camera's side
cam = make_camera(sc, S.FOV, clip=(0.1, 2000.0))

table = json.load(open(os.path.join(SCRATCH, "s4_light.json")))
def smoothed(key, f, r=4, fn=lambda x: x):
	ks = range(max(0, f - r), min(S.NF, f + r + 1))
	w = [math.exp(-((k - f) / (r * 0.5)) ** 2) for k in ks]
	return sum(fn(table[k][key]) * wi for k, wi in zip(ks, w)) / sum(w)

def set_time(f):
	t = f / S.FPS
	pos, R = S.camera(t)
	m = Matrix.Identity(4)
	for i in range(3):
		for j in range(3): m[i][j] = R[i, j]
		m[i][3] = pos[i]
	cam.matrix_world = m
	pod.matrix_world = Matrix([list(r) for r in S.pod_matrix(t)])
	T = smoothed("tau", f, fn=lambda x: math.exp(-x)); dens = smoothed("dens", f)
	sun.data.energy = 5.2 * (0.10 + 0.90 * T)
	bg.inputs[1].default_value = 0.85 + 0.5 * dens       # inside cloud the light comes from everywhere
	fill.data.energy = 0.55 * (1 - 0.5 * dens)
	h = S.heat(t) * (1.0 + 0.05 * wobble(t, 9.0, 2.3))    # a faint breathing, not a flicker
	skin_s.default_value = 5.5 * h ** 1.5
	shock_s.default_value = 2.6 * h ** 1.3
	trail_s.default_value = 1.25 * (0.25 + 0.75 * h)
	z = -S.V; x = np.cross([0, 1.0, 0], z); x /= np.linalg.norm(x); y = np.cross(z, x)
	tm = Matrix.Identity(4)
	for i in range(3):
		tm[i][0], tm[i][1], tm[i][2] = x[i], y[i], z[i]; tm[i][3] = -1.05 * z[i]
	trail.matrix_world = tm
	shock_loc.default_value = (0, 0, -t * 2.5); trail_loc.default_value = (0, 0, -t * 4.0)        # the streaks stream back

if "--frames" in sys.argv: frames = [int(x) for x in arg("--frames", "", str).split(",")]
else: frames = list(range(arg("--from", 0, int), arg("--to", S.NF - 1, int) + 1, arg("--stride", 1, int)))
lock = open(os.path.join(SCRATCH, "render.lock"), "w")
for f in frames:
	out = os.path.join(OUTDIR, "pod%04d.npy" % f); exr = os.path.join(OUTDIR, "pod%04d.exr" % f)
	if os.path.exists(out) and "--force" not in sys.argv: continue
	set_time(f)
	sc.render.filepath = exr
	fcntl.flock(lock, fcntl.LOCK_EX); t0 = time.time()
	bpy.ops.render.render(write_still=True)
	fcntl.flock(lock, fcntl.LOCK_UN)
	im = bpy.data.images.load(exr); a = np.zeros(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(a)        # scene-linear, premultiplied
	np.save(out, a.reshape(im.size[1], im.size[0], 4)[::-1].astype(np.float16)); bpy.data.images.remove(im); os.remove(exr)
	print("frame %d  %.1f s" % (f, time.time() - t0), flush=True)
