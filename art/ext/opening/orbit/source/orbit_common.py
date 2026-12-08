"""Greenfall opening / orbit: shared scene parts for the key art (original work; bpy 5.x as a module, Cycles CPU).

Everything is modelled here in code: the planet Verdance (maps from orbit_textures.py), the ark Cradle, the drop pod,
and the star field behind a rendered frame (catalogue from orbit_stars.py, drawn at screen resolution).
Blender axes: Z up. The ark lies along X with its nose at +X. Units are metres.
"""
import os, math
import numpy as np
import bpy, bmesh
from mathutils import Vector, Matrix
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.environ.get("ORBIT_TEX", "/tmp/orb/tex")          # planet maps (orbit_textures.py 4096 TEX)
SCRATCH = os.environ.get("ORBIT_SCRATCH", "/tmp/orb/out")
FONT = "/usr/share/fonts/opentype/inter/Inter-Bold.otf"

# art bible palette (sRGB hex)
SHELL = "#d9d2c4"; GRAPHITE = "#2b2d30"; ORANGE = "#d9772b"; LAMP = "#ffc98a"; STEEL = "#6d6f70"


def lin(hexs):
	h = hexs.lstrip("#")
	c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
	return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def rgb8(hexs):
	h = hexs.lstrip("#")
	return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


# ---------------------------------------------------------------------------------------------- scene
def reset(w=1920, h=1080, samples=160, threads=4):
	bpy.ops.wm.read_factory_settings(use_empty=True)
	sc = bpy.context.scene
	sc.render.engine = 'CYCLES'
	sc.cycles.device = 'CPU'
	sc.cycles.samples = samples
	sc.cycles.use_adaptive_sampling = True
	sc.cycles.adaptive_threshold = 0.02
	sc.cycles.use_denoising = True
	sc.cycles.max_bounces = 6
	sc.cycles.volume_bounces = 1
	sc.cycles.sample_clamp_indirect = 6.0
	sc.render.threads_mode = 'FIXED'; sc.render.threads = threads
	sc.render.resolution_x = w; sc.render.resolution_y = h; sc.render.resolution_percentage = 100
	sc.render.film_transparent = True
	sc.render.image_settings.file_format = 'PNG'
	sc.render.image_settings.color_mode = 'RGBA'
	sc.render.image_settings.color_depth = '16'
	sc.view_settings.view_transform = 'AgX'
	try:
		sc.view_settings.look = 'AgX - Base Contrast'
	except Exception:
		pass
	wd = bpy.data.worlds.new("space"); sc.world = wd; wd.use_nodes = True
	wd.node_tree.nodes["Background"].inputs[0].default_value = (0, 0, 0, 1)
	return sc


def link(o):
	bpy.context.scene.collection.objects.link(o); return o


def camera(loc, look, lens=50.0, roll=0.0, sensor=36.0):
	cd = bpy.data.cameras.new("cam"); cd.lens = lens; cd.sensor_width = sensor
	cd.clip_start = 0.1; cd.clip_end = 1e7
	cam = link(bpy.data.objects.new("cam", cd))
	cam.location = Vector(loc)
	d = Vector(look) - Vector(loc)
	q = d.to_track_quat('-Z', 'Y')
	cam.rotation_euler = (q.to_matrix() @ Matrix.Rotation(roll, 3, 'Z')).to_euler()
	bpy.context.scene.camera = cam
	bpy.context.view_layer.update()
	return cam


def sun(direction_to_sun, strength=6.0, color=(1.0, 0.94, 0.86), angle_deg=0.6):
	ld = bpy.data.lights.new("sun", 'SUN'); ld.energy = strength; ld.color = color; ld.angle = math.radians(angle_deg)
	o = link(bpy.data.objects.new("sun", ld))
	d = Vector(direction_to_sun).normalized()
	o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()        # a sun lamp shines along its -Z
	return o


def area(loc, look, size, power, color=(1, 1, 1)):
	ld = bpy.data.lights.new("area", 'AREA'); ld.energy = power; ld.color = color; ld.size = size
	o = link(bpy.data.objects.new("area", ld)); o.location = Vector(loc)
	o.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
	o.visible_camera = False
	return o


# ---------------------------------------------------------------------------------------------- materials
def mat_plain(name, hexs, rough=0.5, metal=0.0, emit=None, emit_strength=0.0):
	m = bpy.data.materials.new(name); m.use_nodes = True
	b = m.node_tree.nodes["Principled BSDF"]
	b.inputs["Base Color"].default_value = lin(hexs) + (1,)
	b.inputs["Roughness"].default_value = rough
	b.inputs["Metallic"].default_value = metal
	if emit:
		b.inputs["Emission Color"].default_value = lin(emit) + (1,)
		b.inputs["Emission Strength"].default_value = emit_strength
	return m


def mat_emit(name, hexs, strength):
	m = bpy.data.materials.new(name); m.use_nodes = True
	nt = m.node_tree; nt.nodes.clear()
	e = nt.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value = lin(hexs) + (1,); e.inputs[1].default_value = strength
	o = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(e.outputs[0], o.inputs[0])
	return m


def mat_glass(name, tint="#9fb0a8", rough=0.04):
	"""Cheap, clean glass: a fresnel mix of see-through and a sharp reflection (no caustics, no noise)."""
	m = bpy.data.materials.new(name); m.use_nodes = True
	nt = m.node_tree; nt.nodes.clear()
	tr = nt.nodes.new("ShaderNodeBsdfTransparent"); tr.inputs[0].default_value = lin(tint) + (1,)
	gl = nt.nodes.new("ShaderNodeBsdfGlossy"); gl.inputs["Roughness"].default_value = rough
	fr = nt.nodes.new("ShaderNodeFresnel"); fr.inputs[0].default_value = 1.45
	mx = nt.nodes.new("ShaderNodeMixShader")
	o = nt.nodes.new("ShaderNodeOutputMaterial")
	nt.links.new(fr.outputs[0], mx.inputs[0]); nt.links.new(tr.outputs[0], mx.inputs[1]); nt.links.new(gl.outputs[0], mx.inputs[2])
	nt.links.new(mx.outputs[0], o.inputs[0])
	return m


def np_image(name, arr, colorspace='sRGB'):
	"""arr (H,W,3|1) float 0..1, row 0 = top. Written to the scratch folder and loaded from there."""
	os.makedirs(SCRATCH, exist_ok=True)
	path = os.path.join(SCRATCH, "_tex_%s.png" % name)
	a8 = (np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)
	Image.fromarray(a8 if a8.ndim == 3 else a8, 'RGB' if a8.ndim == 3 else 'L').save(path, compress_level=1)
	im = bpy.data.images.load(path, check_existing=False)
	im.colorspace_settings.name = colorspace
	return im


def mat_textured(name, albedo, emission=None, bump=None, rough=0.5, emit_hex=LAMP, emit_strength=3.0, bump_strength=0.25,
		rough_map=None):
	"""albedo / emission / bump are numpy images (row 0 = top), mapped with the mesh's UVs."""
	m = bpy.data.materials.new(name); m.use_nodes = True
	nt = m.node_tree; b = nt.nodes["Principled BSDF"]
	b.inputs["Roughness"].default_value = rough
	ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = np_image(name + "_alb", albedo)
	nt.links.new(ta.outputs[0], b.inputs["Base Color"])
	if emission is not None:
		te = nt.nodes.new("ShaderNodeTexImage"); te.image = np_image(name + "_emi", emission, 'Non-Color')
		mul = nt.nodes.new("ShaderNodeMixRGB"); mul.blend_type = 'MULTIPLY'; mul.inputs[0].default_value = 1.0
		mul.inputs[1].default_value = lin(emit_hex) + (1,)
		nt.links.new(te.outputs[0], mul.inputs[2]); nt.links.new(mul.outputs[0], b.inputs["Emission Color"])
		b.inputs["Emission Strength"].default_value = emit_strength
	if bump is not None:
		tb = nt.nodes.new("ShaderNodeTexImage"); tb.image = np_image(name + "_bmp", bump, 'Non-Color')
		bn = nt.nodes.new("ShaderNodeBump"); bn.inputs["Strength"].default_value = bump_strength; bn.inputs["Distance"].default_value = 0.02
		nt.links.new(tb.outputs[0], bn.inputs["Height"]); nt.links.new(bn.outputs[0], b.inputs["Normal"])
	if rough_map is not None:
		tr = nt.nodes.new("ShaderNodeTexImage"); tr.image = np_image(name + "_rgh", rough_map, 'Non-Color')
		nt.links.new(tr.outputs[0], b.inputs["Roughness"])
	return m


# ---------------------------------------------------------------------------------------------- mesh helpers
def mesh_obj(name, verts, faces, uvs=None, smooth=True, mat=None):
	me = bpy.data.meshes.new(name)
	me.from_pydata(verts, [], faces)
	if uvs is not None:
		uvl = me.uv_layers.new(name="UVMap")
		for poly in me.polygons:
			for li, f_uv in zip(poly.loop_indices, uvs[poly.index]):
				uvl.data[li].uv = f_uv
	if smooth:
		for p in me.polygons:
			p.use_smooth = True
	me.update()
	o = link(bpy.data.objects.new(name, me))
	if mat:
		me.materials.append(mat)
	return o


def prim(kind, name, mat=None, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), bevel=0.0, smooth=True, **kw):
	bm = bmesh.new()
	if kind == 'box':
		bmesh.ops.create_cube(bm, size=1.0)
	elif kind == 'cyl':
		bmesh.ops.create_cone(bm, cap_ends=True, segments=kw.get('seg', 40), radius1=kw.get('r1', 0.5), radius2=kw.get('r2', kw.get('r1', 0.5)), depth=1.0)
	elif kind == 'sphere':
		bmesh.ops.create_uvsphere(bm, u_segments=kw.get('seg', 40), v_segments=kw.get('seg', 40) // 2, radius=0.5)
	elif kind == 'ico':
		bmesh.ops.create_icosphere(bm, subdivisions=kw.get('sub', 2), radius=0.5)
	me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
	o = link(bpy.data.objects.new(name, me))
	o.location = loc; o.rotation_euler = rot; o.scale = scale
	if smooth and kind != 'box':
		for p in me.polygons:
			p.use_smooth = True
	if bevel > 0:
		md = o.modifiers.new("bevel", 'BEVEL'); md.width = bevel; md.segments = 3; md.limit_method = 'ANGLE'
		if kind != 'box':
			md.angle_limit = math.radians(50)
	if kind != 'box' and smooth:
		try:
			md2 = o.modifiers.new("wn", 'WEIGHTED_NORMAL'); md2.keep_sharp = True
		except Exception:
			pass
	if mat:
		me.materials.append(mat)
	return o


def tube(name, pts, r, mat=None, seg=12):
	"""A round tube along a polyline."""
	cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = max(1, seg // 4)
	sp = cu.splines.new('POLY'); sp.points.add(len(pts) - 1)
	for p, q in zip(sp.points, pts):
		p.co = (q[0], q[1], q[2], 1)
	o = link(bpy.data.objects.new(name, cu))
	if mat:
		cu.materials.append(mat)
	return o


def parent_all(objs, name):
	root = link(bpy.data.objects.new(name, None))
	for o in objs:
		if o.parent is None:
			o.parent = root
	return root


# ---------------------------------------------------------------------------------------------- the planet
def planet(radius=6000.0, center=(0, 0, 0), rot=(0, 0, 0), haze=1.0, clouds=True, cloud_height=0.0022, atmo_height=0.016,
		haze_hex="#b99672", night_glow=0.004, seg=512, detail=0.0, detail_scale=1.0,
		cloud_detail=0.0, glossy_sea=False):
	"""Verdance: land and sea, a cloud shell that shadows the ground, and two nested shells of thin amber-brown haze."""
	objs = []

	def sphere(name, r, mat):
		o = prim('sphere', name, mat, loc=center, rot=rot, scale=(2 * r, 2 * r, 2 * r), seg=seg)
		objs.append(o); return o

	def env(nt, path, cs):
		tc = nt.nodes.new("ShaderNodeTexCoord")
		nm = nt.nodes.new("ShaderNodeVectorMath"); nm.operation = 'NORMALIZE'
		nt.links.new(tc.outputs["Object"], nm.inputs[0])
		t = nt.nodes.new("ShaderNodeTexEnvironment"); t.image = bpy.data.images.load(path, check_existing=True)
		t.image.colorspace_settings.name = cs; t.interpolation = 'Cubic'
		nt.links.new(nm.outputs[0], t.inputs[0])
		return t

	# ground
	m = bpy.data.materials.new("verdance"); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]
	ta = env(nt, os.path.join(TEX, "verdance_albedo.jpg"), 'sRGB')
	hp = os.path.join(TEX, "verdance_height_full.png")
	th = env(nt, hp if os.path.exists(hp) else os.path.join(TEX, "verdance_height.png"), 'Non-Color')
	sea_mask = nt.nodes.new("ShaderNodeMapRange"); sea_mask.inputs[1].default_value = 0.0; sea_mask.inputs[2].default_value = 0.012
	sea_mask.inputs[3].default_value = 0.25; sea_mask.inputs[4].default_value = 1.0        # how much fine detail: sea a little, land all
	nt.links.new(th.outputs[0], sea_mask.inputs[0])
	tcd = nt.nodes.new("ShaderNodeTexCoord")
	nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 420.0 * detail_scale; nz.inputs["Detail"].default_value = 9.0
	nz.inputs["Roughness"].default_value = 0.62
	nt.links.new(tcd.outputs["Object"], nz.inputs["Vector"])
	amt = nt.nodes.new("ShaderNodeMath"); amt.operation = 'MULTIPLY'; amt.inputs[1].default_value = detail
	nt.links.new(sea_mask.outputs[0], amt.inputs[0])
	dm = nt.nodes.new("ShaderNodeMapRange"); dm.inputs[1].default_value = 0.25; dm.inputs[2].default_value = 0.75
	dm.inputs[3].default_value = 0.7; dm.inputs[4].default_value = 1.3
	nt.links.new(nz.outputs[0], dm.inputs[0])
	one = nt.nodes.new("ShaderNodeMix"); one.data_type = 'FLOAT'; one.inputs[2].default_value = 1.0
	nt.links.new(amt.outputs[0], one.inputs[0]); nt.links.new(dm.outputs[0], one.inputs[3])
	mulc = nt.nodes.new("ShaderNodeVectorMath"); mulc.operation = 'SCALE'
	nt.links.new(ta.outputs[0], mulc.inputs[0]); nt.links.new(one.outputs[0], mulc.inputs["Scale"])
	nt.links.new(mulc.outputs[0], b.inputs["Base Color"])
	sea = nt.nodes.new("ShaderNodeMapRange"); sea.inputs[1].default_value = 0.0; sea.inputs[2].default_value = 0.012
	sea.inputs[3].default_value = 0.58; sea.inputs[4].default_value = 0.95                   # the sea has a soft sheen, land is matt
	spec = nt.nodes.new("ShaderNodeMapRange"); spec.inputs[1].default_value = 0.0; spec.inputs[2].default_value = 0.012
	spec.inputs[3].default_value = 0.06; spec.inputs[4].default_value = 0.0
	nt.links.new(th.outputs[0], spec.inputs[0]); nt.links.new(spec.outputs[0], b.inputs["Specular IOR Level"])
	nt.links.new(th.outputs[0], sea.inputs[0]); nt.links.new(sea.outputs[0], b.inputs["Roughness"])
	bn = nt.nodes.new("ShaderNodeBump"); bn.inputs["Strength"].default_value = 0.6; bn.inputs["Distance"].default_value = radius * 0.004
	nt.links.new(th.outputs[0], bn.inputs["Height"]); nt.links.new(bn.outputs[0], b.inputs["Normal"])
	# plain diffuse ground: at a grazing sun a glossy sea turns into one white glare and reads as snow
	dfg = nt.nodes.new("ShaderNodeBsdfDiffuse"); dfg.inputs["Roughness"].default_value = 0.6
	nt.links.new(mulc.outputs[0], dfg.inputs["Color"]); nt.links.new(bn.outputs[0], dfg.inputs["Normal"])
	if not glossy_sea:
		nt.links.new(dfg.outputs[0], nt.nodes["Material Output"].inputs["Surface"])
	sphere("verdance", radius, m)

	# clouds: a thin shell, see-through where the map is dark
	if clouds:
		m = bpy.data.materials.new("clouds"); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
		tcl = env(nt, os.path.join(TEX, "verdance_clouds.png"), 'Non-Color')
		tcc = nt.nodes.new("ShaderNodeTexCoord")
		cn = nt.nodes.new("ShaderNodeTexNoise"); cn.inputs["Scale"].default_value = 260.0 * detail_scale; cn.inputs["Detail"].default_value = 8.0
		cn.inputs["Roughness"].default_value = 0.6
		nt.links.new(tcc.outputs["Object"], cn.inputs["Vector"])
		cadd = nt.nodes.new("ShaderNodeMath"); cadd.operation = 'MULTIPLY_ADD'; cadd.inputs[1].default_value = cloud_detail; cadd.inputs[2].default_value = -0.5 * cloud_detail
		nt.links.new(cn.outputs[0], cadd.inputs[0])
		csum = nt.nodes.new("ShaderNodeMath"); csum.operation = 'ADD'; csum.use_clamp = True
		nt.links.new(tcl.outputs[0], csum.inputs[0]); nt.links.new(cadd.outputs[0], csum.inputs[1])
		cmul = nt.nodes.new("ShaderNodeMath"); cmul.operation = 'MULTIPLY'      # detail only where there is cloud
		cst = nt.nodes.new("ShaderNodeMapRange"); cst.inputs[1].default_value = 0.02; cst.inputs[2].default_value = 0.2
		nt.links.new(tcl.outputs[0], cst.inputs[0]); nt.links.new(csum.outputs[0], cmul.inputs[0]); nt.links.new(cst.outputs[0], cmul.inputs[1])
		g = nt.nodes.new("ShaderNodeMath"); g.operation = 'POWER'; g.inputs[1].default_value = 0.8
		nt.links.new(cmul.outputs[0], g.inputs[0])
		df = nt.nodes.new("ShaderNodeBsdfDiffuse"); df.inputs[0].default_value = lin("#e4dccf") + (1,)
		tr = nt.nodes.new("ShaderNodeBsdfTransparent")
		mx = nt.nodes.new("ShaderNodeMixShader"); o = nt.nodes.new("ShaderNodeOutputMaterial")
		bn = nt.nodes.new("ShaderNodeBump"); bn.inputs["Strength"].default_value = 0.5; bn.inputs["Distance"].default_value = radius * 0.003
		nt.links.new(tcl.outputs[0], bn.inputs["Height"]); nt.links.new(bn.outputs[0], df.inputs["Normal"])
		nt.links.new(g.outputs[0], mx.inputs[0]); nt.links.new(tr.outputs[0], mx.inputs[1]); nt.links.new(df.outputs[0], mx.inputs[2])
		nt.links.new(mx.outputs[0], o.inputs[0])
		sphere("clouds", radius * (1 + cloud_height), m)

	# haze: two homogeneous shells (denser low, thinner high). Forward scattering gives the sunrise glow at the limb.
	if haze > 0:
		for k, (hh, dens, g_) in enumerate([(atmo_height * 0.42, 1.0, 0.72), (atmo_height * 0.72, 0.45, 0.66), (atmo_height, 0.16, 0.6)]):
			m = bpy.data.materials.new("haze%d" % k); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
			vs = nt.nodes.new("ShaderNodeVolumeScatter")
			vs.inputs["Color"].default_value = lin(haze_hex) + (1,)
			# optical depth about 1 along a limb chord of the low shell
			chord = 2 * math.sqrt((radius * (1 + hh)) ** 2 - radius ** 2)
			vs.inputs["Density"].default_value = haze * dens * 1.1 / chord
			vs.inputs["Anisotropy"].default_value = g_
			o = nt.nodes.new("ShaderNodeOutputMaterial")
			if night_glow > 0:
				em = nt.nodes.new("ShaderNodeEmission"); em.inputs[0].default_value = lin("#6f7f8c") + (1,)
				em.inputs[1].default_value = night_glow * dens / chord * radius * 0.02
				ad = nt.nodes.new("ShaderNodeAddShader")
				nt.links.new(vs.outputs[0], ad.inputs[0]); nt.links.new(em.outputs[0], ad.inputs[1]); nt.links.new(ad.outputs[0], o.inputs["Volume"])
			else:
				nt.links.new(vs.outputs[0], o.inputs["Volume"])
			s = sphere("haze%d" % k, radius * (1 + hh), m)
			s.visible_shadow = False
	return objs


# ---------------------------------------------------------------------------------------------- hull paint (PIL)
def _noise_img(w, h, scale, seed, octaves=4):
	r = np.random.RandomState(seed); out = np.zeros((h, w), np.float32); amp = 1.0; tot = 0.0
	for o in range(octaves):
		gw = max(2, int(w / scale * 2 ** o)); gh = max(2, int(h / scale * 2 ** o))
		g = Image.fromarray((r.rand(gh, gw) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
		out += amp * (np.asarray(g, np.float32) / 255.0); tot += amp; amp *= 0.5
	return out / tot


def _stencil(img, text, cx, cy, height_px, fill, flip_h=False, flip_v=False, spacing=0.12):
	f = ImageFont.truetype(FONT, int(height_px * 1.36))
	widths = [f.getbbox(c)[2] for c in text]
	gap = int(height_px * spacing)
	tw = sum(widths) + gap * (len(text) - 1)
	tmp = Image.new("L", (tw + 8, int(height_px * 1.9)), 0)
	d = ImageDraw.Draw(tmp); x = 4
	for c, wd in zip(text, widths):
		d.text((x, 0), c, font=f, fill=255); x += wd + gap
	bb = tmp.getbbox(); tmp = tmp.crop(bb)
	# stencil bridges: thin vertical cuts so it reads as sprayed through a plate
	dd = ImageDraw.Draw(tmp)
	if flip_h:
		tmp = tmp.transpose(Image.FLIP_LEFT_RIGHT)
	if flip_v:
		tmp = tmp.transpose(Image.FLIP_TOP_BOTTOM)
	col = Image.new("RGB", tmp.size, fill)
	img.paste(col, (int(cx - tmp.size[0] / 2), int(cy - tmp.size[1] / 2)), tmp)


def ark_paint(W=8192, H=4096, length=44.4, x_tail=-21.4, seed=7):
	"""-> albedo (H,W,3), emission (H,W), bump (H,W), roughness (H,W); u: tail -> nose, v: 0 top, 0.25 +Y flank,
	0.5 belly, 0.75 -Y flank."""
	r = np.random.RandomState(seed)
	ppm = W / length

	def ux(x):
		return (x - x_tail) * ppm

	img = Image.new("RGB", (W, H), rgb8(SHELL)); d = ImageDraw.Draw(img)
	bump = Image.new("L", (W, H), 255); db = ImageDraw.Draw(bump)
	emi = Image.new("L", (W, H), 0); de = ImageDraw.Draw(emi)
	rgh = Image.new("L", (W, H), int(0.52 * 255)); dr = ImageDraw.Draw(rgh)
	rows = 28; rh = H / rows
	# plates: each a hair different in value, like panels replaced over three hundred years
	for j in range(rows):
		x = -r.uniform(0, 3.0) * ppm
		while x < W:
			pw = r.choice([2.2, 2.9, 2.9, 3.6, 4.4]) * ppm
			dv = int(r.normal(0, 3.2))
			if r.rand() < 0.06:
				dv -= 9
			c = tuple(max(0, min(255, v + dv + int(r.normal(0, 0.6)))) for v in rgb8(SHELL))
			d.rectangle([x, j * rh, x + pw, (j + 1) * rh], fill=c)
			db.line([x, j * rh, x, (j + 1) * rh], fill=0, width=4)
			x += pw
		db.line([0, j * rh, W, j * rh], fill=0, width=4)
	# graphite: the keel strip along the belly, the engine block, the nose cap
	gcol = rgb8(GRAPHITE)
	d.rectangle([0, H * 0.455, W, H * 0.545], fill=gcol)
	d.rectangle([0, 0, ux(-16.6), H], fill=gcol)
	d.rectangle([ux(21.3), 0, W, H], fill=gcol)
	dr.rectangle([0, H * 0.455, W, H * 0.545], fill=int(0.42 * 255)); dr.rectangle([0, 0, ux(-16.6), H], fill=int(0.42 * 255))
	# the one orange band
	d.rectangle([ux(13.0), 0, ux(14.5), H], fill=rgb8(ORANGE))
	db.line([ux(13.0), 0, ux(13.0), H], fill=0, width=5); db.line([ux(14.5), 0, ux(14.5), H], fill=0, width=5)
	# bridge visor: a dark glass strip over the nose
	for v0, v1 in ((0.0, 0.085), (0.915, 1.0)):
		d.rounded_rectangle([ux(17.6), H * v0 - 40, ux(19.3), H * v1 + 40], radius=30, fill=(16, 18, 20))
		dr.rounded_rectangle([ux(17.6), H * v0 - 40, ux(19.3), H * v1 + 40], radius=30, fill=int(0.08 * 255))
	# sleeper decks: four rows of small windows on each flank, in groups, about four in ten still lit
	for side in (0.25, 0.75):
		for k in range(4):
			v = side + (k - 1.5) * 0.016
			x = -11.5
			while x < 10.5:
				n = r.randint(7, 18)
				lit_group = r.rand() < 0.75
				for i in range(n):
					if x > 10.5:
						break
					x0 = ux(x); y0 = H * v
					box = [x0, y0 - 0.11 * ppm, x0 + 0.34 * ppm, y0 + 0.11 * ppm]
					d.rounded_rectangle(box, radius=3, fill=(20, 22, 25))
					dr.rounded_rectangle(box, radius=3, fill=int(0.1 * 255))
					if lit_group and r.rand() < 0.5:
						de.rounded_rectangle(box, radius=3, fill=int(r.uniform(90, 255)))
					x += 0.62
				x += r.uniform(1.2, 3.6)
	# name and number, sprayed in graphite behind the band (once on each flank), and a small number at the tail
	hp = 1.45 * ppm
	_stencil(img, "CRADLE", ux(8.2), H * 0.172, hp, gcol, flip_h=True)
	_stencil(img, "CRADLE", ux(8.2), H * 0.828, hp, gcol, flip_v=True)
	_stencil(img, "SV-01", ux(-13.2), H * 0.19, hp * 0.5, gcol, flip_h=True)
	_stencil(img, "SV-01", ux(-13.2), H * 0.81, hp * 0.5, gcol, flip_v=True)
	a = np.asarray(img, np.float32) / 255.0
	# age: soot that thickens toward the engines, pale streaks running aft, a little blotching. Low contrast.
	n1 = _noise_img(W, H, 900, seed + 1); n2 = _noise_img(W, H, 160, seed + 2)
	streak = np.asarray(Image.fromarray((_noise_img(W // 64, H, 40, seed + 3, 3) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC), np.float32) / 255.0
	u = np.linspace(0, 1, W)[None, :]
	soot = np.clip(1.0 - u * 3.2, 0, 1) ** 1.5
	age = 1.0 - 0.10 * (n1 - 0.5) * 2 - 0.05 * (n2 - 0.5) * 2 - 0.10 * (streak - 0.5) * 2 - 0.30 * soot * (0.5 + n1)
	warm = np.array([1.0, 0.985, 0.955], np.float32)                # stains pull warm, not grey
	a = a * np.clip(age, 0.4, 1.1)[..., None] * (1 - (1 - warm) * np.clip(1.2 - age, 0, 1)[..., None] * 2)
	b = np.asarray(bump.filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255.0
	a *= (0.55 + 0.45 * b)[..., None]                                # seams read dark
	return np.clip(a, 0, 1), np.asarray(emi, np.float32) / 255.0, b, np.asarray(rgh, np.float32) / 255.0


# hull outline, tail -> nose: (x, radius). The same whale-backed outline as story/cradle_ship.gd PROFILE.
ARK_PROFILE = [(-21.4, 2.6), (-21.0, 3.5), (-18.0, 3.62), (-17.6, 3.3), (-15.5, 3.7), (-13.0, 4.18), (-12.0, 4.32),
	(-9.5, 4.6), (-5.0, 4.8), (5.0, 4.8), (10.0, 4.72), (13.7, 4.47), (16.5, 4.1), (18.8, 3.55), (20.6, 2.8),
	(21.9, 1.9), (22.7, 0.95), (23.0, 0.3)]
HULL_SX = 1.3
HULL_N = 3.0          # superellipse exponent: a rounded box, not a tube
POD_XS = [8.5, 5.8, 3.1, 0.4, -2.3, -5.0]
KEEL_Z = -5.75        # underside of the keel beam


def _prof(x):
	xs = [p[0] for p in ARK_PROFILE]; rs = [p[1] for p in ARK_PROFILE]
	return float(np.interp(x, xs, rs))


def hull_point(x, theta):
	r = _prof(x); e = 2.0 / HULL_N
	s, c = math.sin(theta), math.cos(theta)
	return Vector((x, HULL_SX * r * math.copysign(abs(s) ** e, s), r * math.copysign(abs(c) ** e, c)))


def ark(detail=1.0, tex_w=8192, pods_missing=(), lit=True):
	"""The ark Cradle, about 46 m: one long plated hull, the garden dome on its back, the engine block, and the keel
	with its rack of drop pods. Three masses, shell white + graphite + one orange band. No ring."""
	objs = []
	g = mat_plain("ark_graphite", GRAPHITE, 0.42, 0.6)
	steel = mat_plain("ark_steel", STEEL, 0.38, 0.9)
	white = mat_plain("ark_white", SHELL, 0.52)
	orange = mat_plain("ark_orange", ORANGE, 0.5)
	alb, emi, bmp, rgh = ark_paint(tex_w, tex_w // 2)
	hull_m = mat_textured("ark_hull", alb, emi if lit else None, bmp, emit_strength=2.2, rough_map=rgh, bump_strength=0.35)

	# --- hull
	NS = int(220 * detail); NA = int(128 * detail)
	x0, x1 = ARK_PROFILE[0][0], ARK_PROFILE[-1][0]
	# stations, denser at the ends
	ts = np.linspace(0, 1, NS + 1); ts = 0.5 - 0.5 * np.cos(ts * math.pi) * 0.35 + (ts - 0.5) * 0.65
	xs = x0 + (x1 - x0) * (ts - ts[0]) / (ts[-1] - ts[0])
	verts = []; faces = []; uvs = []
	for x in xs:
		for j in range(NA):
			verts.append(hull_point(x, 2 * math.pi * j / NA))
	for i in range(NS):
		for j in range(NA):
			a = i * NA + j; b_ = i * NA + (j + 1) % NA; c = (i + 1) * NA + (j + 1) % NA; d_ = (i + 1) * NA + j
			faces.append((a, d_, c, b_))
			u0 = (xs[i] - x0) / (x1 - x0); u1 = (xs[i + 1] - x0) / (x1 - x0)
			v0 = 1 - j / NA; v1 = 1 - (j + 1) / NA
			uvs.append([(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
	# caps
	n0 = len(verts); verts.append(Vector((x0, 0, 0))); verts.append(Vector((x1 + 0.05, 0, 0)))
	for j in range(NA):
		faces.append((n0, j, (j + 1) % NA)); uvs.append([(0.0, 0.5)] * 3)
		faces.append((n0 + 1, NS * NA + (j + 1) % NA, NS * NA + j)); uvs.append([(1.0, 0.5)] * 3)
	hull = mesh_obj("ark_hull", verts, faces, uvs, True, hull_m); objs.append(hull)

	# --- the garden dome (the seed vault): ribbed glass, small trees, one warm grow lamp
	dx, dz = 4.5, _prof(4.5) - 0.35
	DR, DS = 4.2, 0.85
	dome = prim('sphere', "ark_dome", mat_glass("ark_dome_glass", "#b9c8bd"), loc=(dx, 0, dz), scale=(2 * DR, 2 * DR, 2 * DR * DS), seg=64)
	objs.append(dome)
	collar = prim('cyl', "ark_collar", g, loc=(dx, 0, dz + 0.05), scale=(2 * DR + 0.7, 2 * DR + 0.7, 0.9), bevel=0.12, seg=64); objs.append(collar)
	soil = prim('cyl', "ark_soil", mat_plain("soil", "#2f2a22", 0.95), loc=(dx, 0, dz + 0.5), scale=(2 * DR - 0.2, 2 * DR - 0.2, 0.1), seg=48); objs.append(soil)
	for k in range(12):                                         # meridian ribs
		a = 2 * math.pi * k / 12; pts = []
		for i in range(0, 25):
			ph = math.pi / 2 * i / 24
			pts.append((dx + DR * 1.005 * math.cos(ph) * math.cos(a), DR * 1.005 * math.cos(ph) * math.sin(a), dz + DR * DS * 1.005 * math.sin(ph)))
		objs.append(tube("ark_rib", pts, 0.055, white, 8))
	for ph in (math.radians(28), math.radians(56)):              # two hoops
		pts = [(dx + DR * 1.005 * math.cos(ph) * math.cos(a), DR * 1.005 * math.cos(ph) * math.sin(a), dz + DR * DS * 1.005 * math.sin(ph))
			for a in np.linspace(0, 2 * math.pi, 73)]
		objs.append(tube("ark_hoop", pts, 0.05, white, 8))
	leaf = [mat_plain("leaf%d" % i, h, 0.8) for i, h in enumerate(("#3d5a2a", "#5c7a3a", "#4c6a30"))]
	bark = mat_plain("bark", "#4a3c30", 0.9)
	rr = np.random.RandomState(11)
	for k in range(int(16 * detail)):
		a = rr.uniform(0, 2 * math.pi); rad = rr.uniform(0.4, DR - 1.0); hgt = rr.uniform(0.9, 2.1) * (1 - 0.35 * rad / DR)
		px, py = dx + rad * math.cos(a), rad * math.sin(a)
		objs.append(prim('cyl', "trunk", bark, loc=(px, py, dz + 0.5 + hgt / 2), scale=(0.11, 0.11, hgt), seg=8))
		for q in range(3):
			s = rr.uniform(0.7, 1.25) * (0.75 + 0.2 * hgt)
			objs.append(prim('ico', "crown", leaf[rr.randint(3)], loc=(px + rr.uniform(-.3, .3), py + rr.uniform(-.3, .3), dz + 0.5 + hgt + rr.uniform(-0.1, 0.45)),
				scale=(s, s, s * 0.8), rot=(rr.uniform(0, 3), rr.uniform(0, 3), 0), sub=2))
	if lit:
		ld = bpy.data.lights.new("grow", 'POINT'); ld.energy = 900; ld.color = (1.0, 0.86, 0.66); ld.shadow_soft_size = 0.6
		lo = link(bpy.data.objects.new("grow", ld)); lo.location = (dx, 0, dz + DR * DS - 0.9); objs.append(lo)

	# --- engine block: one main bell and four nacelles on stub pylons. The engines are almost out.
	bell_in = mat_plain("bell_in", "#1a1512", 0.6, 0.5, emit="#ff9a52", emit_strength=0.22 if lit else 0.0)
	objs.append(prim('cyl', "ark_bell", steel, loc=(-22.6, 0, 0), rot=(0, math.pi / 2, 0), scale=(1, 1, 2.6), r1=2.7, r2=1.5, seg=64, bevel=0.05))
	objs.append(prim('cyl', "ark_bell_in", bell_in, loc=(-22.62, 0, 0), rot=(0, math.pi / 2, 0), scale=(1, 1, 2.6), r1=2.55, r2=1.3, seg=64))
	for sy in (-1, 1):
		for sz in (-1, 1):
			y, z = sy * 6.3, sz * 2.2
			objs.append(prim('cyl', "ark_nacelle", g, loc=(-17.2, y, z), rot=(0, math.pi / 2, 0), scale=(1, 1, 7.0), r1=1.0, r2=1.0, seg=40, bevel=0.18))
			objs.append(prim('cyl', "ark_nbell", steel, loc=(-21.3, y, z), rot=(0, math.pi / 2, 0), scale=(1, 1, 1.4), r1=1.05, r2=0.6, seg=40, bevel=0.03))
			objs.append(prim('cyl', "ark_nbell_in", bell_in, loc=(-21.33, y, z), rot=(0, math.pi / 2, 0), scale=(1, 1, 1.4), r1=0.95, r2=0.5, seg=40))
			objs.append(prim('box', "ark_pylon", g, loc=(-16.6, sy * 5.0, z * 0.9), scale=(4.2, 2.6, 0.7), bevel=0.15))
			objs.append(prim('cyl', "ark_nband", orange, loc=(-14.4, y, z), rot=(0, math.pi / 2, 0), scale=(1, 1, 0.5), r1=1.02, r2=1.02, seg=40))

	# --- radiators: two plain dark panels aft of the dome on short booms (they give the ship its outline from far away)
	rad_m = mat_plain("ark_radiator", "#34373a", 0.35, 0.7)
	for sy in (-1, 1):
		objs.append(prim('box', "ark_boom", g, loc=(-8.5, sy * 7.4, 1.4), scale=(0.5, 3.4, 0.4), bevel=0.08))
		objs.append(prim('box', "ark_rad", rad_m, loc=(-8.5, sy * 12.6, 1.4), scale=(9.5, 7.6, 0.16), bevel=0.04))
		for i in range(5):
			objs.append(prim('box', "ark_radrib", g, loc=(-8.5 - 4.0 + i * 2.0, sy * 12.6, 1.4), scale=(0.12, 7.6, 0.26)))

	# --- dish and mast on the back
	objs.append(prim('cyl', "ark_dishpost", g, loc=(-4.0, 0, _prof(-4.0) + 0.9), scale=(0.3, 0.3, 2.0), seg=16))
	objs.append(prim('cyl', "ark_dish", white, loc=(-4.0, 0, _prof(-4.0) + 2.2), rot=(0, math.radians(-38), 0), scale=(1, 1, 0.5), r1=0.25, r2=1.7, seg=48))
	objs.append(prim('cyl', "ark_mast", g, loc=(14.0, 0, _prof(14.0) + 1.3), scale=(0.1, 0.1, 2.8), seg=10))

	# --- the keel: a service beam under the belly with the pod rack
	kz = -_prof(0) - 0.45
	objs.append(prim('box', "ark_keel", g, loc=(1.5, 0, kz), scale=(31.0, 1.9, 1.3), bevel=0.14))
	for sy in (-1, 1):                                           # feed pipes along the beam
		objs.append(tube("ark_pipe", [(-13.5, sy * 1.08, kz - 0.2), (16.5, sy * 1.08, kz - 0.2)], 0.11, steel, 12))
		objs.append(tube("ark_pipe2", [(-13.5, sy * 1.12, kz + 0.25), (16.5, sy * 1.12, kz + 0.25)], 0.06, white, 12))
	for x in np.arange(-13.0, 16.6, 1.35):                        # frames
		objs.append(prim('box', "ark_frame", g, loc=(x, 0, kz + 0.05), scale=(0.22, 2.5, 1.5), bevel=0.05))
	objs.append(prim('cyl', "ark_dock", steel, loc=(13.0, 0, kz - 0.75), scale=(1.6, 1.6, 0.5), seg=40, bevel=0.06))
	lamp = mat_emit("ark_lamp", LAMP, 14.0 if lit else 0.0)
	for k, x in enumerate(POD_XS):
		# a cradle for each pod: a yoke under the beam, two clamp arms with pads, a small work lamp
		objs.append(prim('box', "ark_yoke", g, loc=(x, 0, kz - 0.78), scale=(0.9, 1.5, 0.36), bevel=0.07))
		objs.append(prim('cyl', "ark_latch", steel, loc=(x, 0, kz - 1.02), scale=(0.62, 0.62, 0.2), seg=32, bevel=0.03))
		gone = k in pods_missing
		for sy in (-1, 1):
			ang = math.radians(34 if gone else 0) * sy
			arm = prim('box', "ark_arm", white, loc=(x, sy * 0.62, kz - 1.3), scale=(0.3, 0.16, 0.95), bevel=0.04)
			arm.rotation_euler = (-ang, 0, 0)
			if gone:
				arm.location = (x, sy * 0.84, kz - 1.24)
			objs.append(prim('box', "ark_armhinge", steel, loc=(x, sy * 0.62, kz - 0.9), scale=(0.36, 0.22, 0.2), bevel=0.04))
		objs.append(prim('sphere', "ark_worklamp", lamp, loc=(x + 0.62, 0.55, kz - 0.62), scale=(0.09, 0.09, 0.09), seg=12))
		if not gone:
			p = pod(detail=detail, number=k + 1)
			p.location = (x, 0, kz - 1.12 - POD_H); objs.append(p)
	# running lights: three, warm, small
	for (x, z) in ((21.0, _prof(21.0) * 0.7 + 0.2), (0.0, -_prof(0) + 0.0), (-20.5, 3.7)):
		objs.append(prim('sphere', "ark_runlamp", lamp, loc=(x, 0, z) if z > 0 else (x, 5.9, 0.6), scale=(0.16, 0.16, 0.16), seg=12))
	return parent_all(objs, "ark")


# ---------------------------------------------------------------------------------------------- the drop pod
# outline (radius, height) of story/escape_pod.gd, smoothed a little; heat shield down
POD_PROFILE = [(0.0, 0.03), (0.45, 0.05), (0.75, 0.10), (0.92, 0.18), (0.985, 0.27), (0.985, 0.33), (0.9, 0.37),
	(0.87, 0.46), (0.86, 0.6), (0.84, 0.8), (0.8, 1.0), (0.755, 1.2), (0.7, 1.4), (0.635, 1.6), (0.58, 1.76),
	(0.52, 1.92), (0.47, 2.03), (0.37, 2.08), (0.36, 2.2), (0.3, 2.24), (0.0, 2.26)]
POD_H = 2.26


def pod_paint(W=2048, H=1024, number=7, scorch=0.0, seed=3):
	"""u: around (door at u = 0.5), v: 0 top -> 1 heat shield (by height)."""
	r = np.random.RandomState(seed + number)

	def vy(y):
		return (1 - y / POD_H) * H

	img = Image.new("RGB", (W, H), rgb8(SHELL)); d = ImageDraw.Draw(img)
	bump = Image.new("L", (W, H), 255); db = ImageDraw.Draw(bump)
	rgh = Image.new("L", (W, H), int(0.5 * 255)); dr = ImageDraw.Draw(rgh)
	gc = rgb8(GRAPHITE)
	d.rectangle([0, vy(0.37), W, H], fill=gc)                           # heat shield
	d.rectangle([0, 0, W, vy(2.07)], fill=gc)                           # parachute cap and collar
	d.rectangle([0, vy(0.60), W, vy(0.44)], fill=rgb8(ORANGE))          # the one band, low on the skirt
	for y in (0.37, 0.44, 0.60, 1.35, 1.97, 2.07):
		db.line([0, vy(y), W, vy(y)], fill=0, width=3)
	for k in range(12):
		x = W * (k + 0.5) / 12
		db.line([x, vy(2.07), x, vy(0.60)], fill=0, width=3)
	# door: a rounded seam, with a round porthole
	cx = W * 0.5; dw = W * 0.105
	db.rounded_rectangle([cx - dw, vy(1.62), cx + dw, vy(0.66)], radius=46, outline=0, width=5)
	pr = W * 0.036; py = vy(1.2)
	d.ellipse([cx - pr * 1.25, py - pr * 2.2, cx + pr * 1.25, py + pr * 2.2], fill=gc)
	d.ellipse([cx - pr, py - pr * 1.78, cx + pr, py + pr * 1.78], fill=(14, 16, 18))
	dr.ellipse([cx - pr, py - pr * 1.78, cx + pr, py + pr * 1.78], fill=int(0.06 * 255))
	# small windows over the door
	for i in (-1, 0, 1):
		box = [cx + i * W * 0.035 - W * 0.012, vy(1.86), cx + i * W * 0.035 + W * 0.012, vy(1.74)]
		d.rounded_rectangle(box, radius=8, fill=(14, 16, 18)); dr.rounded_rectangle(box, radius=8, fill=int(0.06 * 255))
	# number, sprayed either side of the door
	for ux_ in (0.5 - 0.22, 0.5 + 0.22):
		_stencil(img, "%02d" % number, W * ux_, vy(1.02), H * 0.14, gc)
	a = np.asarray(img, np.float32) / 255.0
	n1 = _noise_img(W, H, 300, seed + 5); n2 = _noise_img(W, H, 60, seed + 6)
	v = np.linspace(0, 1, H)[:, None]
	age = 1.0 - 0.08 * (n1 - 0.5) * 2 - 0.04 * (n2 - 0.5) * 2
	a = a * age[..., None]
	if scorch > 0:        # re-entry: heat tint creeping up from the shield
		s = np.clip((v - (1 - 0.62 * scorch)) / 0.3, 0, 1) * (0.6 + 0.8 * n1)
		tint = np.array([0.42, 0.33, 0.27], np.float32)
		a = a * (1 - np.clip(s, 0, 0.85)[..., None]) + a * tint * np.clip(s, 0, 0.85)[..., None]
	b = np.asarray(bump.filter(ImageFilter.GaussianBlur(1.0)), np.float32) / 255.0
	a *= (0.5 + 0.5 * b)[..., None]
	return np.clip(a, 0, 1), b, np.asarray(rgh, np.float32) / 255.0


_pod_mats = {}


def pod(detail=1.0, number=7, scorch=0.0, legs=True, glow=0.0):
	"""The drop pod (2.3 m): a squat capsule, graphite heat shield down, one orange band, three folded legs."""
	objs = []
	key = (number, scorch)
	if key not in _pod_mats:
		alb, bmp, rgh = pod_paint(2048 if detail >= 1 else 1024, 1024 if detail >= 1 else 512, number, scorch)
		_pod_mats[key] = mat_textured("pod_%d" % number, alb, None, bmp, rough_map=rgh, bump_strength=0.3)
	m = _pod_mats[key]
	g = bpy.data.materials.get("ark_graphite") or mat_plain("ark_graphite", GRAPHITE, 0.42, 0.6)
	steel = bpy.data.materials.get("ark_steel") or mat_plain("ark_steel", STEEL, 0.38, 0.9)
	# smooth the outline with a few extra points
	prof = []
	for i in range(len(POD_PROFILE) - 1):
		(r0, y0), (r1, y1) = POD_PROFILE[i], POD_PROFILE[i + 1]
		for t in np.linspace(0, 1, 4, endpoint=False):
			prof.append((r0 + (r1 - r0) * t, y0 + (y1 - y0) * t))
	prof.append(POD_PROFILE[-1])
	NA = int(72 * detail); verts = []; faces = []; uvs = []
	for (r_, y) in prof:
		for j in range(NA):
			a = 2 * math.pi * j / NA
			verts.append((max(r_, 0.002) * math.cos(a), max(r_, 0.002) * math.sin(a), y))
	for i in range(len(prof) - 1):
		for j in range(NA):
			a = i * NA + j; b_ = i * NA + (j + 1) % NA; c = (i + 1) * NA + (j + 1) % NA; d_ = (i + 1) * NA + j
			faces.append((a, b_, c, d_))
			u0, u1 = j / NA, (j + 1) / NA; v0, v1 = prof[i][1] / POD_H, prof[i + 1][1] / POD_H
			uvs.append([(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
	body = mesh_obj("pod_body", verts, faces, uvs, True, m)
	sub = body.modifiers.new("sub", 'SUBSURF'); sub.levels = 1; sub.render_levels = 1
	objs.append(body)
	# thruster blocks round the shoulder
	for k in range(4):
		a = math.pi / 4 + k * math.pi / 2
		objs.append(prim('box', "pod_thr", g, loc=(0.61 * math.cos(a), 0.61 * math.sin(a), 1.83), rot=(0, 0, a), scale=(0.16, 0.24, 0.16), bevel=0.03))
	# three legs, folded flat against the skirt: strut, shock, pad
	if legs:
		for k in range(3):
			a = math.pi / 3 + k * 2 * math.pi / 3
			ca, sa = math.cos(a), math.sin(a)
			objs.append(tube("pod_leg", [(0.9 * ca, 0.9 * sa, 1.02), (0.99 * ca, 0.99 * sa, 0.5)], 0.045, steel, 12))
			objs.append(tube("pod_shock", [(0.86 * ca, 0.86 * sa, 0.72), (0.99 * ca, 0.99 * sa, 0.52)], 0.03, g, 12))
			objs.append(prim('cyl', "pod_pad", g, loc=(1.03 * ca, 1.03 * sa, 0.46), rot=(0, math.pi / 2, a), scale=(0.3, 0.3, 0.06), seg=24, bevel=0.012))
			objs.append(prim('box', "pod_hinge", g, loc=(0.86 * ca, 0.86 * sa, 1.04), rot=(0, 0, a), scale=(0.12, 0.2, 0.12), bevel=0.02))
	if glow > 0:          # the heat on the shield during re-entry
		gm = mat_emit("pod_heat", "#ff7a2e", glow)
		objs.append(prim('sphere', "pod_heat", gm, loc=(0, 0, 0.03), scale=(1.9, 1.9, 0.22), seg=48))
	return parent_all(objs, "pod%d" % number)


# ---------------------------------------------------------------------------------------------- stars + finish
def star_layer(cam, w, h, exposure=10.0, milky_gain=1.0, seed_scale=1.0, min_flux=0.0):
	"""The orbit_stars.py sky seen through `cam`, drawn at screen resolution. -> (h, w, 3) display-referred 0..1."""
	import orbit_stars as S
	d, flux, rgb = S.catalog()
	M = np.array(cam.matrix_world.to_3x3())            # columns: camera right, up, back
	sens = cam.data.sensor_width; f = cam.data.lens
	tanx = sens / (2 * f); tany = tanx * h / w
	c = d @ M                                          # camera space (x right, y up, z back)
	vis = c[:, 2] < -1e-3
	c = c[vis]; flux = flux[vis]; rgb = rgb[vis]
	px = (c[:, 0] / -c[:, 2] / tanx * 0.5 + 0.5) * w
	py = (0.5 - c[:, 1] / -c[:, 2] / tany * 0.5) * h
	ok = (px > -4) & (px < w + 4) & (py > -4) & (py < h + 4) & (flux >= min_flux)
	px, py, flux, rgb = px[ok], py[ok], flux[ok], rgb[ok]
	img = np.zeros((h, w, 3), np.float32)
	# background glow of the galaxy at quarter resolution
	qw, qh = w // 4, h // 4
	xx = ((np.arange(qw) + 0.5) / qw * 2 - 1) * tanx; yy = (1 - (np.arange(qh) + 0.5) / qh * 2) * tany
	X, Y = np.meshgrid(xx, yy)
	dirs = X[..., None] * M[:, 0] + Y[..., None] * M[:, 1] - M[:, 2]
	dirs /= np.linalg.norm(dirs, axis=-1, keepdims=True)
	mk = S.milky(dirs.astype(np.float32)) * milky_gain
	mk = np.stack([np.asarray(Image.fromarray(mk[..., k]).resize((w, h), Image.BICUBIC)) for k in range(3)], -1)
	img += mk
	# stars: small gaussians; brighter ones a little wider, never spiky
	scale_px = w / (2 * math.atan(tanx)) / 652.0        # the catalogue was tuned for a 4096 px panorama
	sig = (0.5 + 0.14 * np.clip(np.log10(flux + 1e-9), 0, 3)) * max(0.75, w / 1920.0)
	amp = flux * 0.030 * 0.5 * (0.6 / sig) ** 2 * min(2.5, max(0.6, scale_px ** 0.5)) * seed_scale
	R = 4
	ix = np.round(px).astype(int); iy = np.round(py).astype(int)
	for dy in range(-R, R + 1):
		for dx in range(-R, R + 1):
			x = ix + dx; y = iy + dy
			m = (x >= 0) & (x < w) & (y >= 0) & (y < h)
			wgt = amp * np.exp(-((x - px) ** 2 + (y - py) ** 2) / (2 * sig ** 2))
			np.add.at(img, (y[m], x[m]), (wgt[:, None] * rgb)[m])
	x = img * exposure; x = x / (1 + x)
	return np.where(x < 0.0031308, 12.92 * x, 1.055 * np.power(x, 1 / 2.4) - 0.055).astype(np.float32)


def _blur(a, radius):
	"""Gaussian blur of a float image (H,W,C), done small and scaled back up: it is only used for soft glow."""
	h, w = a.shape[:2]
	f = max(1, int(radius / 2.5))
	sm = a[:h - h % f, :w - w % f].reshape(h // f, f, w // f, f, -1).mean((1, 3))
	sg = radius / f
	k = np.arange(-int(3 * sg) - 1, int(3 * sg) + 2); k = np.exp(-k ** 2 / (2 * sg ** 2)); k /= k.sum()
	pad = len(k) // 2
	sm = np.pad(sm, ((pad, pad), (pad, pad), (0, 0)), mode='edge')
	sm = np.apply_along_axis(lambda v: np.convolve(v, k, 'valid'), 0, sm)
	sm = np.apply_along_axis(lambda v: np.convolve(v, k, 'valid'), 1, sm)
	out = np.stack([np.asarray(Image.fromarray(sm[..., c].astype(np.float32)).resize((w, h), Image.BILINEAR)) for c in range(sm.shape[2])], -1)
	return out


def star_world(cam, exposure=5.0, milky_gain=0.35, min_flux=0.5, gain=1.0):
	"""Draw the star field for this camera at screen resolution and hang it behind the scene (camera rays only), so
	haze, glass and the denoiser treat it like any other background. It lights nothing."""
	sc = bpy.context.scene
	w, h = sc.render.resolution_x, sc.render.resolution_y
	st = star_layer(cam, w, h, exposure, milky_gain, 1.0, min_flux)
	im = np_image("stars_screen", st, 'sRGB')
	nt = sc.world.node_tree; bg = nt.nodes["Background"]
	tc = nt.nodes.new("ShaderNodeTexCoord")
	ti = nt.nodes.new("ShaderNodeTexImage"); ti.image = im; ti.extension = 'EXTEND'; ti.interpolation = 'Linear'
	nt.links.new(tc.outputs["Window"], ti.inputs[0])
	lp = nt.nodes.new("ShaderNodeLightPath")
	ml = nt.nodes.new("ShaderNodeMath"); ml.operation = 'MULTIPLY'; ml.inputs[1].default_value = gain
	nt.links.new(lp.outputs["Is Camera Ray"], ml.inputs[0])
	nt.links.new(ti.outputs[0], bg.inputs[0]); nt.links.new(ml.outputs[0], bg.inputs[1])
	sc.render.film_transparent = False


def finish(png, cam, out_jpg, bloom=0.10, grain=0.008, quality=91, lift=0.0, glows=(), **_):
	"""A little halation and grain on the render, save a JPG, print the numbers."""
	im = Image.open(png)
	a = np.asarray(im).astype(np.float32)
	a /= 65535.0 if a.max() > 255 else 255.0
	h, w = a.shape[:2]
	out = a[..., :3]
	if glows:          # soft halation round a light source: (x, y in 0..1 from the top left, sigma / width, strength, rgb)
		yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
		for (gx, gy, sg, st_, col) in glows:
			r2 = (xx - gx * w) ** 2 + (yy - gy * h) ** 2
			gl = st_ * np.exp(-r2 / (2 * (sg * w) ** 2))
			out = out + gl[..., None] * np.array(col, np.float32) * (1 - out)
	if bloom > 0:
		hi = np.clip(out - 0.72, 0, 1) * 3.0
		out = out + bloom * (_blur(hi, w / 220.0) + 0.6 * _blur(hi, w / 60.0))
	if lift > 0:
		out = lift + out * (1 - lift)
	if grain > 0:
		r = np.random.RandomState(5)
		out = out + r.normal(0, grain, (h, w, 1)).astype(np.float32)
	out = np.clip(out, 0, 1)
	o8 = (out * 255 + 0.5).astype(np.uint8)
	Image.fromarray(o8).save(out_jpg, quality=quality, subsampling=0)
	g = o8.astype(np.float32).mean(2)
	print("[stats] %s  mean %.1f  crushed(0) %.2f%%  clipped(255) %.2f%%" % (os.path.basename(out_jpg), g.mean(),
		100.0 * (o8.max(2) == 0).mean(), 100.0 * (o8.min(2) == 255).mean()))
	return out


def render(png):
	sc = bpy.context.scene
	sc.render.filepath = png
	bpy.ops.render.render(write_still=True)
