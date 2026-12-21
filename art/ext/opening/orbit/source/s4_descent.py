"""S4 DESCENT key art: beside the pod as it falls into the upper cloud deck. A soft heat glow on the shield, a thin
grey trail, and a gap in the cloud that shows the harbour coast far below.

  python3 s4_descent.py [OUT.jpg] [WIDTH] [SAMPLES]

The coast is a painted map made here (numpy): a curved bay with a breakwater and a pale town on its shore.
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy
import orbit_common as C
import orbit_textures as T
from mathutils import Vector
from PIL import Image, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(C.SCRATCH, "key_descent.jpg")
W = int(sys.argv[2]) if len(sys.argv) > 2 else 1920
SAMPLES = int(sys.argv[3]) if len(sys.argv) > 3 else 64
GROUND = 48000.0
DBG = os.environ.get('DBG')          # metres across the painted coast
HAZE = C.lin("#c9a98c")


def coast_map(N=2048):
	"""-> albedo (N,N,3), sea mask (N,N). x right (east), y down (south); the bay opens to the west."""
	u = (np.arange(N, dtype=np.float32) + 0.5) / N * 2 - 1
	X, Y = np.meshgrid(u, u)
	p = (X * 3.0, Y * 3.0, np.zeros_like(X) + 0.37)
	big = T.fbm(p, 1.0, 6, 11); mid = T.fbm(p, 4.0, 5, 12); fine = T.fbm(p, 16.0, 4, 13)
	e = 0.42 * X + 0.20 + 0.34 * big + 0.10 * mid + 0.03 * fine                 # land to the east
	bay = np.sqrt((X + 0.62) ** 2 + (Y * 0.9) ** 2)                               # one broad curved bight, open to the west
	e = np.minimum(e, (bay - 0.47 + 0.05 * big + 0.02 * mid) * 1.2 + 0.012 * fine)
	sea = e < 0
	shore = np.clip(e / 0.05, 0, 1)
	land = T.mixc(T.srgb("#5f5248"), T.srgb("#7d6a57"), T.sstep(-0.2, 0.3, big))
	land = T.mixc(land, T.srgb("#55453d"), T.sstep(0.0, 0.5, mid) * 0.6)
	land = T.mixc(T.srgb("#94836c"), land, shore ** 0.35)              # pale strand
	# the harbour town: pale grey-brown blocks on the bay's shore, thinning inland; trash scars beyond it
	near = np.exp(-(((X + 0.10) / 0.075) ** 2 + (Y / 0.17) ** 2)) * (e > 0.004)
	blocks = T.fbm((X * 70, Y * 70, np.zeros_like(X)), 1.0, 2, 14, billow=True)
	streets = (np.abs(((X * 0.8 + Y * 0.6) * 150) % 1 - 0.5) < 0.42) & (np.abs(((X * -0.6 + Y * 0.8) * 110) % 1 - 0.5) < 0.40)
	town = np.clip(near * 1.5 * (0.5 + 1.4 * blocks) * (0.8 + 0.2 * streets), 0, 1)
	land = T.mixc(land, T.srgb("#9d8b7c"), town * 0.85)
	drifts = T.sstep(0.1, 0.4, T.fbm(p, 7.0, 4, 15)) * np.clip(near * 2.5, 0, 1) * 0.5     # pale drifts of trash round the town
	land = T.mixc(land, T.srgb("#b3a48f"), drifts)
	depth = np.clip(-e / 0.25, 0, 1)
	water = T.mixc(T.srgb("#72786c"), T.srgb("#535d55"), depth ** 0.5)
	alb = np.where(sea[..., None], water, land)
	# the harbour: two straight moles with an offset gap, and three piers inside them
	from PIL import ImageDraw
	mk = Image.new("L", (N, N), 0); dr = ImageDraw.Draw(mk)

	def px(x, y):
		return ((x + 1) / 2 * N, (y + 1) / 2 * N)

	dr.line([px(-0.130, -0.125), px(-0.275, -0.125), px(-0.275, -0.030)], fill=255, width=5)
	dr.line([px(-0.130, 0.135), px(-0.300, 0.135), px(-0.300, 0.045)], fill=255, width=5)
	for yy in (-0.07, -0.02, 0.03, 0.08):
		dr.line([px(-0.130, yy), px(-0.195, yy)], fill=255, width=3)
	bw = (np.asarray(mk) > 0) & sea
	alb[bw] = T.srgb("#a09385")
	# distance: everything drifts toward the haze colour and loses its hard edges
	alb = alb * 0.62 + T.srgb("#b3a08c") * 0.38
	a8 = Image.fromarray((np.clip(alb, 0, 1) * 255 + 0.5).astype(np.uint8)).filter(ImageFilter.GaussianBlur(N / 2048 * 1.6))
	alb = np.asarray(a8, np.float32) / 255.0
	return np.clip(alb, 0, 1).astype(np.float32), sea.astype(np.float32)


sc = C.reset(W, W * 9 // 16, SAMPLES)
sc.render.film_transparent = False
sc.cycles.volume_bounces = 1
sc.cycles.volume_step_rate = 2.5
sc.cycles.volume_max_steps = 160
sc.cycles.max_bounces = 4

# --- the coast, far below
alb, sea = coast_map(2048)
gm = bpy.data.materials.new("coast"); gm.use_nodes = True; nt = gm.node_tree; b = nt.nodes["Principled BSDF"]
ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = C.np_image("coast_alb", alb); ta.extension = 'EXTEND'
ts = nt.nodes.new("ShaderNodeTexImage"); ts.image = C.np_image("coast_sea", sea, 'Non-Color'); ts.extension = 'EXTEND'
rg = nt.nodes.new("ShaderNodeMapRange"); rg.inputs[3].default_value = 0.92; rg.inputs[4].default_value = 0.62
nt.links.new(ts.outputs[0], rg.inputs[0]); nt.links.new(rg.outputs[0], b.inputs["Roughness"])
nt.links.new(ta.outputs[0], b.inputs["Base Color"])
nt.links.new(ta.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = float(os.environ.get("SKYLIT", "0.7"))
ground = C.prim('box', "coast", gm, scale=(GROUND, GROUND, 1.0), loc=(0, 0, -0.5))
far = C.prim('box', "far", C.mat_plain("far", "#6a5847", 0.9), scale=(GROUND * 8, GROUND * 8, 1.0), loc=(0, 0, -2.0))
me = ground.data; uvl = me.uv_layers.new(name="UVMap")
for poly in me.polygons:
	for li in poly.loop_indices:
		v = me.vertices[me.loops[li].vertex_index].co
		uvl.data[li].uv = (v.x + 0.5, v.y + 0.5)
# air between the pod and the ground: a thin amber-brown haze, in one slab under the cloud
hz = bpy.data.materials.new("air"); hz.use_nodes = True; nt = hz.node_tree; nt.nodes.clear()
vs = nt.nodes.new("ShaderNodeVolumeScatter"); vs.inputs["Color"].default_value = C.lin("#c4a482") + (1,)
vs.inputs["Density"].default_value = 0.00015; vs.inputs["Anisotropy"].default_value = 0.4
o = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(vs.outputs[0], o.inputs["Volume"])
C.prim('box', "air", hz, scale=(GROUND * 8, GROUND * 8, 5200.0), loc=(0, 0, 2600.0))

# --- the cloud deck: a slab of noise with a hole over the bay
CL0, CL1 = 6000.0, 7500.0
cm = bpy.data.materials.new("cloud"); cm.use_nodes = True; nt = cm.node_tree; nt.nodes.clear()
tc = nt.nodes.new("ShaderNodeNewGeometry")
n1 = nt.nodes.new("ShaderNodeTexNoise"); n1.inputs["Scale"].default_value = 1 / 5200.0; n1.inputs["Detail"].default_value = 7.0
n1.inputs["Roughness"].default_value = 0.58
mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1.0, 1.0, 2.2)      # flatter than tall
nt.links.new(tc.outputs["Position"], mp.inputs[0]); nt.links.new(mp.outputs[0], n1.inputs["Vector"])
# hole: distance in plan from a point west of the pod
sx = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(tc.outputs["Position"], sx.inputs[0])
cx = nt.nodes.new("ShaderNodeCombineXYZ"); nt.links.new(sx.outputs[0], cx.inputs[0]); nt.links.new(sx.outputs[1], cx.inputs[1])
ds = nt.nodes.new("ShaderNodeVectorMath"); ds.operation = 'DISTANCE'; ds.inputs[1].default_value = (5700.0, -6830.0, 0.0)
nt.links.new(cx.outputs[0], ds.inputs[0])
hole = nt.nodes.new("ShaderNodeMapRange"); hole.inputs[1].default_value = 1000.0; hole.inputs[2].default_value = 3900.0
hole.inputs[3].default_value = 0.34; hole.inputs[4].default_value = 0.0
nt.links.new(ds.outputs["Value"], hole.inputs[0])
# height profile: full at the base, thinning to the top
hp = nt.nodes.new("ShaderNodeMapRange"); hp.inputs[1].default_value = CL0 + 250; hp.inputs[2].default_value = CL1
hp.inputs[3].default_value = 0.0; hp.inputs[4].default_value = 0.22
nt.links.new(sx.outputs[2], hp.inputs[0])
a1 = nt.nodes.new("ShaderNodeMath"); a1.operation = 'SUBTRACT'; nt.links.new(n1.outputs[0], a1.inputs[0]); nt.links.new(hole.outputs[0], a1.inputs[1])
a2 = nt.nodes.new("ShaderNodeMath"); a2.operation = 'SUBTRACT'; nt.links.new(a1.outputs[0], a2.inputs[0]); nt.links.new(hp.outputs[0], a2.inputs[1])
dn = nt.nodes.new("ShaderNodeMapRange"); dn.inputs[1].default_value = 0.36; dn.inputs[2].default_value = 0.46
dn.inputs[3].default_value = 0.0; dn.inputs[4].default_value = 0.012
nt.links.new(a2.outputs[0], dn.inputs[0])
vs = nt.nodes.new("ShaderNodeVolumeScatter"); vs.inputs["Color"].default_value = (0.92, 0.9, 0.87, 1); vs.inputs["Anisotropy"].default_value = 0.35
nt.links.new(dn.outputs[0], vs.inputs["Density"])
o = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(vs.outputs[0], o.inputs["Volume"])
C.prim('box', "clouds", cm, scale=(GROUND * 2.6, GROUND * 2.6, CL1 - CL0), loc=(0, 0, (CL0 + CL1) / 2))

# --- the pod, shield first along its path (down and a little forward)
P = Vector((8810.0, -9060.0, 7960.0))
vel = Vector((-0.45, -0.35, -1.0)).normalized()
pod = C.pod(detail=1.0, number=2, scorch=0.55)
q = (-vel).to_track_quat('Z', 'Y')
pod.rotation_euler = q.to_euler(); pod.location = P - q @ Vector((0, 0, C.POD_H / 2))
base = pod.location.copy()                                     # centre of the heat shield
# heat: a soft glow hugging the shield (an emitting cushion, thicker at the leading edge) and its light on the skirt
hm = bpy.data.materials.new("heat"); hm.use_nodes = True; nt = hm.node_tree; nt.nodes.clear()
tc = nt.nodes.new("ShaderNodeTexCoord")
ln = nt.nodes.new("ShaderNodeVectorMath"); ln.operation = 'LENGTH'; nt.links.new(tc.outputs["Object"], ln.inputs[0])
fo = nt.nodes.new("ShaderNodeMapRange"); fo.inputs[1].default_value = 0.5; fo.inputs[2].default_value = 0.12; fo.inputs[3].default_value = 0.0; fo.inputs[4].default_value = 1.0
nt.links.new(ln.outputs["Value"], fo.inputs[0])
pw = nt.nodes.new("ShaderNodeMath"); pw.operation = 'POWER'; pw.inputs[1].default_value = 2.2; nt.links.new(fo.outputs[0], pw.inputs[0])
ramp = nt.nodes.new("ShaderNodeMix"); ramp.data_type = 'RGBA'
ramp.inputs[6].default_value = C.lin("#e8521c") + (1,); ramp.inputs[7].default_value = C.lin("#ffc27a") + (1,)
nt.links.new(pw.outputs[0], ramp.inputs[0])
em = nt.nodes.new("ShaderNodeEmission"); nt.links.new(ramp.outputs[2], em.inputs[0])
st = nt.nodes.new("ShaderNodeMath"); st.operation = 'MULTIPLY'; st.inputs[1].default_value = float(os.environ.get("HEAT", "7.0"))
nt.links.new(pw.outputs[0], st.inputs[0]); nt.links.new(st.outputs[0], em.inputs[1])
o = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(em.outputs[0], o.inputs["Volume"])
cushion = C.prim('sphere', "heat", hm, loc=base + vel * 0.10, scale=(2.2, 2.2, 0.62), seg=32)
cushion.rotation_euler = q.to_euler()
ld = bpy.data.lights.new("heat", 'POINT'); ld.energy = 2600; ld.color = (1.0, 0.5, 0.2); ld.shadow_soft_size = 0.8
lo = C.link(bpy.data.objects.new("heat", ld)); lo.location = base + vel * 0.9
# the trail: thin grey smoke streaming back along the path
tm = bpy.data.materials.new("trail"); tm.use_nodes = True; nt = tm.node_tree; nt.nodes.clear()
tc = nt.nodes.new("ShaderNodeTexCoord")
nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 0.8; nz.inputs["Detail"].default_value = 5.0
mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1.0, 1.0, 1.0)
geo = nt.nodes.new("ShaderNodeNewGeometry"); nt.links.new(geo.outputs["Position"], mp.inputs[0]); nt.links.new(mp.outputs[0], nz.inputs["Vector"])
sx = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(tc.outputs["Generated"], sx.inputs[0])
fade = nt.nodes.new("ShaderNodeMapRange"); fade.inputs[1].default_value = 0.0; fade.inputs[2].default_value = 1.0; fade.inputs[3].default_value = 1.0; fade.inputs[4].default_value = 0.0
nt.links.new(sx.outputs[2], fade.inputs[0])
dn = nt.nodes.new("ShaderNodeMapRange"); dn.inputs[1].default_value = 0.42; dn.inputs[2].default_value = 0.7; dn.inputs[3].default_value = 0.0; dn.inputs[4].default_value = 1.1
nt.links.new(nz.outputs[0], dn.inputs[0])
ml = nt.nodes.new("ShaderNodeMath"); ml.operation = 'MULTIPLY'; nt.links.new(dn.outputs[0], ml.inputs[0]); nt.links.new(fade.outputs[0], ml.inputs[1])
vs = nt.nodes.new("ShaderNodeVolumeScatter"); vs.inputs["Color"].default_value = (0.5, 0.48, 0.46, 1)
nt.links.new(ml.outputs[0], vs.inputs["Density"])
o = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(vs.outputs[0], o.inputs["Volume"])
if os.environ.get('TRAIL'):
	TL = 46.0
	trail = C.prim('cyl', "trail", tm, loc=P - vel * (C.POD_H / 2 + 0.3 + TL / 2), scale=(1, 1, TL), r1=0.5, r2=1.5, seg=24)
	trail.rotation_euler = q.to_euler()

# --- light: a low warm sun, and a sky that is dark slate above and warm haze at the horizon
C.sun((-0.80, 0.52, 0.42), 6.5, (1.0, 0.84, 0.66), 1.0)      # low and ahead: the cloud tops are rim-lit, the sea glints
wn = sc.world.node_tree; bg = wn.nodes["Background"]
tcw = wn.nodes.new("ShaderNodeTexCoord"); sxw = wn.nodes.new("ShaderNodeSeparateXYZ"); wn.links.new(tcw.outputs["Generated"], sxw.inputs[0])
mr = wn.nodes.new("ShaderNodeMapRange"); mr.inputs[1].default_value = -0.05; mr.inputs[2].default_value = 0.55
wn.links.new(sxw.outputs[2], mr.inputs[0])
mxw = wn.nodes.new("ShaderNodeMix"); mxw.data_type = 'RGBA'
mxw.inputs[6].default_value = C.lin("#cda287") + (1,); mxw.inputs[7].default_value = C.lin("#3a4658") + (1,)
wn.links.new(mr.outputs[0], mxw.inputs[0]); wn.links.new(mxw.outputs[2], bg.inputs[0]); bg.inputs[1].default_value = 0.7

# --- camera: beside the pod and a little above, looking down past it at the gap
cam_pos = P + Vector((6.2, -7.0, 2.6))
cam = C.camera(cam_pos, P + Vector((-10.0, 4.6, -4.4)), 24.0, roll=math.radians(3.0))
cam.data.dof.use_dof = True; cam.data.dof.focus_distance = 9.8; cam.data.dof.aperture_fstop = 8.0
if DBG:
	cam = C.camera(P + Vector((0, -16000, 2500)), P + Vector((0, 0, -1500)), 24.0)
png = os.path.join(C.SCRATCH, "s4_descent.png")
C.render(png)
# finish: no stars here (daylight inside the air); a little halation and grain
a = np.asarray(Image.open(png)).astype(np.float32); a /= 65535.0 if a.max() > 255 else 255.0
out = a[..., :3]
hi = np.clip(out - 0.72, 0, 1) * 3.0
out = out + 0.10 * (C._blur(hi, W / 220.0) + 0.6 * C._blur(hi, W / 60.0))
out = out + np.random.RandomState(5).normal(0, 0.008, out.shape[:2] + (1,)).astype(np.float32)
o8 = (np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8)
Image.fromarray(o8).save(OUT, quality=91, subsampling=0)
g = o8.astype(np.float32).mean(2)
print("[stats] %s  mean %.1f  crushed(0) %.2f%%  clipped(255) %.2f%%" % (os.path.basename(OUT), g.mean(),
	100.0 * (o8.max(2) == 0).mean(), 100.0 * (o8.min(2) == 255).mean()))
