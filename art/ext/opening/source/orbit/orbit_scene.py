"""Greenfall opening / orbit: the space shots S2 LIMB, S3 KEEL, S4 DESCENT (original work; bpy + numpy).

  python3 orbit_scene.py SHOT OUT.png [--w 480] [--spp 64] [--t 0.5] [--tex DIR] [--threads 1]

SHOT = limb | keel | descent.  t = 0..1 is the time inside the shot (previz frames).  Writes a 16 bit RGBA PNG with a
transparent sky; orbit_post.py puts the star field behind it and grades it.  Units are kilometres; the camera sits
near the origin (so the ark keeps float precision) and the planet is far away.
"""
import sys, os, math, json
import numpy as np
import bpy
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "../../../../.."))
R = 6000.0


def arg(name, default, cast=float):
	return cast(sys.argv[sys.argv.index(name) + 1]) if name in sys.argv else default


SHOT = sys.argv[1]
OUT = sys.argv[2]
W = arg("--w", 480, int)
SPP = arg("--spp", 64, int)
T = arg("--t", 0.5)
TEX = arg("--tex", os.path.join(HERE, "../../textures"), str)
THREADS = arg("--threads", 1, int)
ASPECT = arg("--aspect", 16 / 9)


def ease_out(t):
	return 1 - (1 - t) ** 2


def smooth(t):
	t = min(max(t, 0.0), 1.0)
	return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ scene basics
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = 'CYCLES'
sc.cycles.device = 'CPU'
sc.cycles.samples = SPP
sc.cycles.use_adaptive_sampling = True
sc.cycles.adaptive_threshold = 0.02
sc.cycles.use_denoising = True
sc.cycles.denoiser = 'OPENIMAGEDENOISE'
sc.cycles.max_bounces = 6
sc.cycles.diffuse_bounces = 2
sc.cycles.glossy_bounces = 2
sc.cycles.volume_bounces = 1
sc.cycles.transparent_max_bounces = 12
sc.cycles.transmission_bounces = 2
sc.cycles.caustics_reflective = False
sc.cycles.caustics_refractive = False
sc.cycles.sample_clamp_indirect = 4.0
sc.render.threads_mode = 'FIXED'
sc.render.threads = THREADS
sc.render.resolution_x = W
sc.render.resolution_y = int(round(W / ASPECT))
sc.render.resolution_percentage = 100
sc.render.film_transparent = True
sc.render.image_settings.file_format = 'PNG'
sc.render.image_settings.color_mode = 'RGBA'
sc.render.image_settings.color_depth = '16'
sc.view_settings.view_transform = 'AgX'
sc.view_settings.look = 'AgX - Base Contrast'
world = bpy.data.worlds.new("w")
sc.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.012, 0.014, 0.02, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 1.0


def srgb(h):
	h = h.lstrip('#')
	c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
	return tuple(((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c) + (1.0,)


def new_mat(name):
	m = bpy.data.materials.new(name)
	m.use_nodes = True
	nt = m.node_tree
	for n in list(nt.nodes):
		nt.nodes.remove(n)
	out = nt.nodes.new("ShaderNodeOutputMaterial")
	return m, nt, out


SEG = arg("--seg", 384, int)                        # previz uses 192


def sphere(name, radius, seg=None, rings=None):
	seg = seg or SEG; rings = rings or SEG // 2
	bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=radius)
	o = bpy.context.object
	o.name = name
	o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
	return o


def img(path, colorspace):
	im = bpy.data.images.load(os.path.abspath(path))
	im.colorspace_settings.name = colorspace
	return im


# ------------------------------------------------------------------ the planet
def build_planet(centre, rot, sun_dir, cloud_turn=0.0, cloud_h=7.0, haze=1.0, cloud_gain=1.0, sea_glint=0.0, sun_see=None, sun_lift=30.0, detail=0.0, haze_h=95.0, cloud_col='#c9c0b3'):
	alb = img(os.path.join(TEX, "verdance_albedo.jpg"), 'sRGB')
	hgt = img(os.path.join(TEX, "verdance_height.png"), 'Non-Color')
	cld = img(os.path.join(TEX, "verdance_clouds.png"), 'Non-Color')
	root = bpy.data.objects.new("planet", None)
	sc.collection.objects.link(root)
	root.location = centre
	root.rotation_euler = rot
	# ground
	g = sphere("ground", R)
	g.parent = root
	m, nt, out = new_mat("ground")
	# Plain diffuse ground: at a grazing view a Fresnel layer turns the whole sea into pale sheen and the dark ocean is lost.
	bsdf = nt.nodes.new("ShaderNodeBsdfDiffuse")
	bsdf.inputs["Roughness"].default_value = 0.6
	ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = alb; ta.interpolation = 'Cubic'
	th = nt.nodes.new("ShaderNodeTexImage"); th.image = hgt; th.interpolation = 'Cubic'
	gam = nt.nodes.new("ShaderNodeGamma"); gam.inputs[1].default_value = 1.08
	nt.links.new(ta.outputs[0], gam.inputs[0])
	if detail > 0:      # low passes: the map runs out of texels, so break it up with fine 3D noise (colour and bump)
		tco = nt.nodes.new("ShaderNodeTexCoord")
		nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = detail
		nz.inputs["Detail"].default_value = 12.0; nz.inputs["Roughness"].default_value = 0.62
		nt.links.new(tco.outputs["Object"], nz.inputs["Vector"])
		mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs[1].default_value = 0.25; mr.inputs[2].default_value = 0.75
		mr.inputs[3].default_value = 0.72; mr.inputs[4].default_value = 1.28
		nt.links.new(nz.outputs[0], mr.inputs[0])
		mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'; mul.inputs[0].default_value = 1.0
		nt.links.new(gam.outputs[0], mul.inputs[6]); nt.links.new(mr.outputs[0], mul.inputs[7])
		nt.links.new(mul.outputs[2], bsdf.inputs["Color"])
	else:
		nt.links.new(gam.outputs[0], bsdf.inputs["Color"])
	bump = nt.nodes.new("ShaderNodeBump")
	bump.inputs["Strength"].default_value = 0.6
	bump.inputs["Distance"].default_value = 14.0
	nt.links.new(th.outputs[0], bump.inputs["Height"])
	nt.links.new(bump.outputs[0], bsdf.inputs["Normal"])
	# a small, rough sun glint on the sea only (height 0 = ocean)
	sea = nt.nodes.new("ShaderNodeMapRange")
	sea.inputs[1].default_value = 0.0; sea.inputs[2].default_value = 0.03
	sea.inputs[3].default_value = sea_glint; sea.inputs[4].default_value = 0.0
	nt.links.new(th.outputs[0], sea.inputs[0])
	gl = nt.nodes.new("ShaderNodeBsdfGlossy")
	gl.inputs["Roughness"].default_value = 0.32
	gl.inputs["Color"].default_value = (0.9, 0.9, 0.9, 1)
	mixg = nt.nodes.new("ShaderNodeMixShader")
	nt.links.new(sea.outputs[0], mixg.inputs[0])
	nt.links.new(bsdf.outputs[0], mixg.inputs[1]); nt.links.new(gl.outputs[0], mixg.inputs[2])
	nt.links.new(mixg.outputs[0], out.inputs[0])
	g.data.materials.append(m)
	# clouds: a thin shell that shades and throws shadows
	c = sphere("clouds", R + cloud_h)
	c.parent = root
	c.rotation_euler = (0, 0, cloud_turn)
	m, nt, out = new_mat("clouds")
	tc = nt.nodes.new("ShaderNodeTexImage"); tc.image = cld; tc.interpolation = 'Cubic'
	gain = nt.nodes.new("ShaderNodeMath"); gain.operation = 'MULTIPLY'; gain.use_clamp = True
	gain.inputs[1].default_value = cloud_gain
	if detail > 0:      # erode the soft cloud map with billowy noise so the edges break up into puffs
		tco = nt.nodes.new("ShaderNodeTexCoord")
		nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = detail * 0.6
		nz.inputs["Detail"].default_value = 10.0; nz.inputs["Roughness"].default_value = 0.6
		nt.links.new(tco.outputs["Object"], nz.inputs["Vector"])
		er = nt.nodes.new("ShaderNodeMath"); er.operation = 'MULTIPLY_ADD'      # c * (0.2 + 1.6 n)
		sc_ = nt.nodes.new("ShaderNodeMath"); sc_.operation = 'MULTIPLY_ADD'; sc_.inputs[1].default_value = 2.2; sc_.inputs[2].default_value = -0.15
		nt.links.new(nz.outputs[0], sc_.inputs[0])
		er.inputs[2].default_value = 0.0
		lift_ = nt.nodes.new("ShaderNodeMath"); lift_.operation = 'ADD'; lift_.inputs[1].default_value = 0.20   # thin broken cover everywhere
		nt.links.new(tc.outputs[0], lift_.inputs[0])
		nt.links.new(lift_.outputs[0], er.inputs[0]); nt.links.new(sc_.outputs[0], er.inputs[1])
		ss_ = nt.nodes.new("ShaderNodeMapRange"); ss_.interpolation_type = 'SMOOTHSTEP'
		ss_.inputs[1].default_value = 0.06; ss_.inputs[2].default_value = 0.55
		nt.links.new(er.outputs[0], ss_.inputs[0])
		nt.links.new(ss_.outputs[0], gain.inputs[0])
	else:
		nt.links.new(tc.outputs[0], gain.inputs[0])
	dif = nt.nodes.new("ShaderNodeBsdfDiffuse")
	dif.inputs[0].default_value = srgb(cloud_col)          # brownish grey, never white
	tr = nt.nodes.new("ShaderNodeBsdfTransparent")
	mix = nt.nodes.new("ShaderNodeMixShader")
	nt.links.new(gain.outputs[0], mix.inputs[0])
	nt.links.new(tr.outputs[0], mix.inputs[1])
	nt.links.new(dif.outputs[0], mix.inputs[2])
	nt.links.new(mix.outputs[0], out.inputs[0])
	c.data.materials.append(m)
	# atmosphere: one shell with a view-angle ramp (no volumes: clean, fast, and the look is art-directed).
	# x = |n.v| on the shell: 0 at its own silhouette, sqrt(2h/R) at the ground's limb, 1 looking straight down.
	if haze > 0 and sun_dir is not None:
		h = haze_h
		a = sphere("haze", R + h)
		a.parent = root
		xl = math.sqrt(2 * h / R)
		m, nt, out = new_mat("haze")
		geo = nt.nodes.new("ShaderNodeNewGeometry")
		dot = nt.nodes.new("ShaderNodeVectorMath"); dot.operation = 'DOT_PRODUCT'
		nt.links.new(geo.outputs["Normal"], dot.inputs[0]); nt.links.new(geo.outputs["Incoming"], dot.inputs[1])
		ab = nt.nodes.new("ShaderNodeMath"); ab.operation = 'ABSOLUTE'
		nt.links.new(dot.outputs["Value"], ab.inputs[0])
		ramp = nt.nodes.new("ShaderNodeValToRGB")            # density along the line of sight
		ramp.color_ramp.interpolation = 'EASE'
		e = ramp.color_ramp.elements
		e[0].position = 0.0; e[0].color = (0, 0, 0, 1)
		e[1].position = 1.0; e[1].color = (0.0, 0.0, 0.0, 1)
		for p, v in ((xl * 0.30, 0.03), (xl * 0.62, 0.20), (xl * 0.88, 0.75), (xl * 1.0, 1.0), (xl * 1.10, 0.36), (xl * 1.4, 0.10), (xl * 2.2, 0.035), (0.62, 0.012)):
			k = e.new(p); k.color = (v, v, v, 1)
		nt.links.new(ab.outputs[0], ramp.inputs[0])
		crmp = nt.nodes.new("ShaderNodeValToRGB")            # colour: cool dusty edge -> amber -> brown over the ground
		c = crmp.color_ramp.elements
		c[0].position = xl * 0.25; c[0].color = srgb('#7f8ea6')
		c[1].position = 0.7; c[1].color = srgb('#8f7a66')
		k = c.new(xl * 0.7); k.color = srgb('#cda287')
		k = c.new(xl * 1.05); k.color = srgb('#c4905f')
		k = c.new(xl * 2.0); k.color = srgb('#a08468')
		nt.links.new(ab.outputs[0], crmp.inputs[0])
		# day factor on the shell (soft twilight wrap) and a forward-scatter lift toward the visible sun
		sd = nt.nodes.new("ShaderNodeVectorMath"); sd.operation = 'DOT_PRODUCT'
		sd.inputs[1].default_value = tuple(Vector(sun_dir).normalized())
		nt.links.new(geo.outputs["Normal"], sd.inputs[0])
		day = nt.nodes.new("ShaderNodeMapRange"); day.interpolation_type = 'SMOOTHSTEP'
		day.inputs[1].default_value = -0.30; day.inputs[2].default_value = 0.45
		day.inputs[3].default_value = 0.0; day.inputs[4].default_value = 1.0
		nt.links.new(sd.outputs["Value"], day.inputs[0])
		fs = nt.nodes.new("ShaderNodeVectorMath"); fs.operation = 'DOT_PRODUCT'
		fs.inputs[1].default_value = tuple(-Vector(sun_see if sun_see is not None else sun_dir).normalized())
		nt.links.new(geo.outputs["Incoming"], fs.inputs[0])
		pw = nt.nodes.new("ShaderNodeMath"); pw.operation = 'POWER'; pw.inputs[1].default_value = 450.0
		cl = nt.nodes.new("ShaderNodeClamp")
		nt.links.new(fs.outputs["Value"], cl.inputs[0]); nt.links.new(cl.outputs[0], pw.inputs[0])
		lift = nt.nodes.new("ShaderNodeMath"); lift.operation = 'MULTIPLY_ADD'
		lift.inputs[1].default_value = sun_lift; lift.inputs[2].default_value = 1.0
		nt.links.new(pw.outputs[0], lift.inputs[0])
		stn = nt.nodes.new("ShaderNodeMath"); stn.operation = 'MULTIPLY'
		nt.links.new(day.outputs[0], stn.inputs[0]); nt.links.new(lift.outputs[0], stn.inputs[1])
		st2 = nt.nodes.new("ShaderNodeMath"); st2.operation = 'MULTIPLY'; st2.inputs[1].default_value = 2.2 * haze
		nt.links.new(stn.outputs[0], st2.inputs[0])
		em = nt.nodes.new("ShaderNodeEmission")
		nt.links.new(crmp.outputs[0], em.inputs[0]); nt.links.new(st2.outputs[0], em.inputs[1])
		tr = nt.nodes.new("ShaderNodeBsdfTransparent")
		mix = nt.nodes.new("ShaderNodeMixShader")
		opa = nt.nodes.new("ShaderNodeMath"); opa.operation = 'MULTIPLY'; opa.inputs[1].default_value = 0.85
		nt.links.new(ramp.outputs[0], opa.inputs[0])
		nt.links.new(opa.outputs[0], mix.inputs[0])
		nt.links.new(tr.outputs[0], mix.inputs[1]); nt.links.new(em.outputs[0], mix.inputs[2])
		nt.links.new(mix.outputs[0], out.inputs[0])
		a.data.materials.append(m)
		a.visible_shadow = False
		a.visible_diffuse = a.visible_glossy = False
	return root


def N(nt, kind, **kw):
	n = nt.nodes.new(kind)
	for k, v in kw.items():
		if k == "op":
			n.operation = v
		elif k == "blend":
			n.blend_type = v; n.data_type = 'RGBA'
		elif k == "interp":
			n.interpolation_type = v
		elif isinstance(k, str) and k.startswith("i"):
			n.inputs[int(k[1:])].default_value = v
	return n


def noise(nt, coord, scale, detail=10.0, rough=0.6, offset=None):
	n = nt.nodes.new("ShaderNodeTexNoise")
	n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = detail; n.inputs["Roughness"].default_value = rough
	if offset is not None:
		ad = N(nt, "ShaderNodeVectorMath", op='ADD'); ad.inputs[1].default_value = offset
		nt.links.new(coord, ad.inputs[0]); nt.links.new(ad.outputs[0], n.inputs["Vector"])
	else:
		nt.links.new(coord, n.inputs["Vector"])
	return n.outputs[0]


def low_ground(root, tex_dir):
	"""Ground for the descent (seen from 20-45 km): the map only says where the land is; coast, colour and towns are
	procedural so they stay sharp. Dark grey-green sea, grey-brown and ochre land, pale town scars on the coast."""
	g = [c for c in root.children if c.name == "ground"][0]
	m, nt, out = new_mat("ground_low")
	L = nt.links.new
	co = nt.nodes.new("ShaderNodeTexCoord").outputs["Object"]
	th = nt.nodes.new("ShaderNodeTexImage"); th.interpolation = 'Cubic'
	p = os.path.join(tex_dir, "verdance_height_full.png")
	th.image = img(p if os.path.exists(p) else os.path.join(tex_dir, "verdance_height.png"), 'Non-Color')
	# coast: threshold of the (soft) land height, pushed about by two scales of noise
	n1 = noise(nt, co, 0.045, 8, 0.6); n2 = noise(nt, co, 0.4, 6, 0.6, (31, 7, 3))
	a1 = N(nt, "ShaderNodeMath", op='MULTIPLY_ADD', i1=0.10, i2=-0.05); L(n1, a1.inputs[0])
	a2 = N(nt, "ShaderNodeMath", op='MULTIPLY_ADD', i1=0.022, i2=-0.011); L(n2, a2.inputs[0])
	sm = N(nt, "ShaderNodeMath", op='ADD'); L(th.outputs[0], sm.inputs[0]); L(a1.outputs[0], sm.inputs[1])
	sm2 = N(nt, "ShaderNodeMath", op='ADD'); L(sm.outputs[0], sm2.inputs[0]); L(a2.outputs[0], sm2.inputs[1])
	land = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.030, i2=0.034); L(sm2.outputs[0], land.inputs[0])
	shelf = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=-0.02, i2=0.032); L(sm2.outputs[0], shelf.inputs[0])
	inland = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.034, i2=0.11); L(sm2.outputs[0], inland.inputs[0])
	# land colour
	nb = noise(nt, co, 0.03, 6, 0.55, (5, 11, 2)); nf = noise(nt, co, 0.30, 9, 0.6, (2, 9, 14)); nm = noise(nt, co, 0.16, 8, 0.6, (17, 3, 8))
	c1 = N(nt, "ShaderNodeMix", blend='MIX'); c1.inputs[6].default_value = srgb('#6a5f57'); c1.inputs[7].default_value = srgb('#94785a')
	r1 = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.38, i2=0.62); L(nb, r1.inputs[0]); L(r1.outputs[0], c1.inputs[0])
	c2 = N(nt, "ShaderNodeMix", blend='MIX'); c2.inputs[7].default_value = srgb('#3f3833')        # dark basalt / burnt patches
	r2 = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.56, i2=0.70, i4=0.75); L(nm, r2.inputs[0]); L(r2.outputs[0], c2.inputs[0]); L(c1.outputs[2], c2.inputs[6])
	# towns: pale scars hugging the coast, broken into blocks by fine noise
	nt_ = noise(nt, co, 0.11, 5, 0.5, (41, 13, 29)); nblk = noise(nt, co, 3.5, 4, 0.7, (3, 3, 3))
	tw = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.44, i2=0.52); L(nt_, tw.inputs[0])
	coastal = N(nt, "ShaderNodeMath", op='SUBTRACT', i0=1.0); L(inland.outputs[0], coastal.inputs[1])
	tw2 = N(nt, "ShaderNodeMath", op='MULTIPLY'); L(tw.outputs[0], tw2.inputs[0]); L(coastal.outputs[0], tw2.inputs[1])
	blk = N(nt, "ShaderNodeMapRange", i1=0.35, i2=0.65, i3=0.35, i4=0.95); L(nblk, blk.inputs[0])
	tw3 = N(nt, "ShaderNodeMath", op='MULTIPLY'); L(tw2.outputs[0], tw3.inputs[0]); L(blk.outputs[0], tw3.inputs[1])
	c3 = N(nt, "ShaderNodeMix", blend='MIX'); c3.inputs[7].default_value = srgb('#b3aa9d'); L(tw3.outputs[0], c3.inputs[0]); L(c2.outputs[2], c3.inputs[6])
	fine = N(nt, "ShaderNodeMapRange", i1=0.25, i2=0.75, i3=0.86, i4=1.14); L(nf, fine.inputs[0])
	c4 = N(nt, "ShaderNodeMix", blend='MULTIPLY', i0=1.0); L(c3.outputs[2], c4.inputs[6]); L(fine.outputs[0], c4.inputs[7])
	# sea: dark grey-green, a paler dirty shelf at the coast
	s1 = N(nt, "ShaderNodeMix", blend='MIX'); s1.inputs[6].default_value = srgb('#222b2b'); s1.inputs[7].default_value = srgb('#4a4f45'); L(shelf.outputs[0], s1.inputs[0])
	s2 = N(nt, "ShaderNodeMix", blend='MULTIPLY', i0=1.0); L(s1.outputs[2], s2.inputs[6])
	sv = N(nt, "ShaderNodeMapRange", i1=0.3, i2=0.7, i3=0.85, i4=1.15); L(nm, sv.inputs[0]); L(sv.outputs[0], s2.inputs[7])
	col = N(nt, "ShaderNodeMix", blend='MIX'); L(land.outputs[0], col.inputs[0]); L(s2.outputs[2], col.inputs[6]); L(c4.outputs[2], col.inputs[7])
	dif = nt.nodes.new("ShaderNodeBsdfDiffuse"); L(col.outputs[2], dif.inputs[0])
	# the sea mirrors the low sky a little
	gl = nt.nodes.new("ShaderNodeBsdfGlossy"); gl.inputs["Roughness"].default_value = 0.42; gl.inputs["Color"].default_value = (0.75, 0.75, 0.75, 1)
	gm = N(nt, "ShaderNodeMapRange", i1=0.0, i2=1.0, i3=0.035, i4=0.0); L(land.outputs[0], gm.inputs[0])
	mx = nt.nodes.new("ShaderNodeMixShader"); L(gm.outputs[0], mx.inputs[0]); L(dif.outputs[0], mx.inputs[1]); L(gl.outputs[0], mx.inputs[2])
	bmp = nt.nodes.new("ShaderNodeBump"); bmp.inputs["Strength"].default_value = 0.22; bmp.inputs["Distance"].default_value = 0.4
	bh = N(nt, "ShaderNodeMath", op='MULTIPLY'); L(nf, bh.inputs[0]); L(land.outputs[0], bh.inputs[1])
	L(bh.outputs[0], bmp.inputs["Height"]); L(bmp.outputs[0], dif.inputs["Normal"])
	L(mx.outputs[0], out.inputs[0])
	g.data.materials.clear(); g.data.materials.append(m)


def cloud_deck(root, name, h, scale, cover, hole_at, hole_r, col='#cfc6b8', seed=(0, 0, 0), soft=0.16, opacity=1.0, stretch=(1, 1, 1)):
	"""A procedural cloud layer on a shell h km up: billowy coverage with bump shading, and a clearing of radius hole_r
	(km) round the world point hole_at, where the deck opens onto the coast."""
	c = sphere(name, R + h)
	c.parent = root
	m, nt, out = new_mat(name)
	L = nt.links.new
	co = nt.nodes.new("ShaderNodeTexCoord").outputs["Object"]
	mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch; L(co, mp.inputs[0])
	n1 = noise(nt, mp.outputs[0], scale, 6, 0.55, seed)
	n2 = noise(nt, mp.outputs[0], scale * 0.22, 4, 0.5, (seed[0] + 9, seed[1] + 4, seed[2] + 1))
	sm = N(nt, "ShaderNodeMath", op='MULTIPLY_ADD', i1=0.55); L(n2, sm.inputs[0]); L(n1, sm.inputs[2])       # n1 + 0.55 n2
	# clearing
	geo = nt.nodes.new("ShaderNodeNewGeometry")
	dist = N(nt, "ShaderNodeVectorMath", op='DISTANCE'); dist.inputs[1].default_value = tuple(hole_at); L(geo.outputs["Position"], dist.inputs[0])
	hole = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=hole_r * 0.35, i2=hole_r * 1.5, i3=0.42, i4=0.0); L(dist.outputs["Value"], hole.inputs[0])
	sub = N(nt, "ShaderNodeMath", op='SUBTRACT'); L(sm.outputs[0], sub.inputs[0]); L(hole.outputs[0], sub.inputs[1])
	thr = 0.775 + 0.6 * (0.5 - cover)
	al = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=thr, i2=thr + soft, i4=opacity); L(sub.outputs[0], al.inputs[0])
	dif = nt.nodes.new("ShaderNodeBsdfDiffuse"); dif.inputs[0].default_value = srgb(col)
	trl = nt.nodes.new("ShaderNodeBsdfTranslucent"); trl.inputs[0].default_value = srgb(col)
	body = nt.nodes.new("ShaderNodeMixShader"); body.inputs[0].default_value = 0.35; L(dif.outputs[0], body.inputs[1]); L(trl.outputs[0], body.inputs[2])
	bmp = nt.nodes.new("ShaderNodeBump"); bmp.inputs["Strength"].default_value = 0.14; bmp.inputs["Distance"].default_value = 1.2
	L(sub.outputs[0], bmp.inputs["Height"]); L(bmp.outputs[0], dif.inputs["Normal"])
	tr = nt.nodes.new("ShaderNodeBsdfTransparent")
	mx = nt.nodes.new("ShaderNodeMixShader"); L(al.outputs[0], mx.inputs[0]); L(tr.outputs[0], mx.inputs[1]); L(body.outputs[0], mx.inputs[2])
	L(mx.outputs[0], out.inputs[0])
	c.data.materials.append(m)
	return c


def aerial_haze(root, h, col, strength, k=1.0):
	"""Aerial perspective for the low shots: a shell below the camera that is clear looking down and thickens toward
	the horizon, so the far deck melts into a warm, bright band (the horizon is the brightest band)."""
	a = sphere("aerial", R + h)
	a.parent = root
	m, nt, out = new_mat("aerial")
	L = nt.links.new
	geo = nt.nodes.new("ShaderNodeNewGeometry")
	dt = N(nt, "ShaderNodeVectorMath", op='DOT_PRODUCT'); L(geo.outputs["Normal"], dt.inputs[0]); L(geo.outputs["Incoming"], dt.inputs[1])
	ab = N(nt, "ShaderNodeMath", op='ABSOLUTE'); L(dt.outputs["Value"], ab.inputs[0])
	ramp = nt.nodes.new("ShaderNodeValToRGB"); ramp.color_ramp.interpolation = 'EASE'
	e = ramp.color_ramp.elements
	e[0].position = 0.03; e[0].color = (0.96, 0.96, 0.96, 1)
	e[1].position = 1.0; e[1].color = (0, 0, 0, 1)
	for p, v in ((0.10, 0.80), (0.20, 0.45), (0.36, 0.16), (0.6, 0.04)):
		q = e.new(p); q.color = (v * k,) * 3 + (1,)
	L(ab.outputs[0], ramp.inputs[0])
	em = nt.nodes.new("ShaderNodeEmission"); em.inputs[0].default_value = srgb(col); em.inputs[1].default_value = strength
	tr = nt.nodes.new("ShaderNodeBsdfTransparent")
	mx = nt.nodes.new("ShaderNodeMixShader"); L(ramp.outputs[0], mx.inputs[0]); L(tr.outputs[0], mx.inputs[1]); L(em.outputs[0], mx.inputs[2])
	L(mx.outputs[0], out.inputs[0])
	a.data.materials.append(m)
	a.visible_shadow = a.visible_diffuse = a.visible_glossy = False


def heat_and_trail(pod, heat, KM=0.001):
	"""Re-entry dressing in the pod's frame (shield toward -Z): a soft orange shock cap on the shield's leading face
	(white-hot core, orange edge) and a thin grey smoke trail streaming back along +Z. Few and heavy; no cyan."""
	import bmesh
	# shock cap: a shallow dish just ahead of the shield, brightness falls from the centre to the rim
	bm = bmesh.new()
	seg, rings = 48, 14
	prev = None
	for i in range(rings + 1):
		a = math.radians(i * 78.0 / rings)
		r = 1.42 * math.sin(a) / math.sin(math.radians(78)); z = -0.80 + 0.42 * (1 - math.cos(a)) / (1 - math.cos(math.radians(78)))
		ring = [bm.verts.new((r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), z)) for k in range(seg)] if i else [bm.verts.new((0, 0, z))]
		if prev is not None:
			if len(prev) == 1:
				for k in range(seg):
					bm.faces.new((prev[0], ring[(k + 1) % seg], ring[k]))
			else:
				for k in range(seg):
					bm.faces.new((prev[k], prev[(k + 1) % seg], ring[(k + 1) % seg], ring[k]))
		prev = ring
	me = bpy.data.meshes.new("shock"); bm.to_mesh(me); bm.free()
	for p in me.polygons:
		p.use_smooth = True
	o = bpy.data.objects.new("shock", me); sc.collection.objects.link(o); o.parent = pod
	m, nt, out = new_mat("shock")
	L = nt.links.new
	co = nt.nodes.new("ShaderNodeTexCoord").outputs["Object"]
	sx = nt.nodes.new("ShaderNodeSeparateXYZ"); L(co, sx.inputs[0])
	t = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=-0.36, i2=-0.80, i3=0.0, i4=1.0); L(sx.outputs[2], t.inputs[0])
	nz = noise(nt, co, 2.2, 4, 0.6)
	nzr = N(nt, "ShaderNodeMapRange", i1=0.3, i2=0.7, i3=0.7, i4=1.15); L(nz, nzr.inputs[0])
	tt = N(nt, "ShaderNodeMath", op='MULTIPLY'); L(t.outputs[0], tt.inputs[0]); L(nzr.outputs[0], tt.inputs[1])
	ramp = nt.nodes.new("ShaderNodeValToRGB")
	e = ramp.color_ramp.elements
	e[0].position = 0.0; e[0].color = (0.85, 0.16, 0.02, 1)
	e[1].position = 1.0; e[1].color = (1.0, 0.72, 0.42, 1)
	k = e.new(0.6); k.color = (1.0, 0.36, 0.07, 1)
	L(tt.outputs[0], ramp.inputs[0])
	sq = N(nt, "ShaderNodeMath", op='POWER', i1=1.8); L(tt.outputs[0], sq.inputs[0])
	st = N(nt, "ShaderNodeMath", op='MULTIPLY', i1=16.0 * heat); L(sq.outputs[0], st.inputs[0])
	em = nt.nodes.new("ShaderNodeEmission"); L(ramp.outputs[0], em.inputs[0]); L(st.outputs[0], em.inputs[1])
	tr = nt.nodes.new("ShaderNodeBsdfTransparent")
	al = N(nt, "ShaderNodeMath", op='MULTIPLY', i1=0.85 * min(1.0, heat * 1.5)); al.use_clamp = True; L(tt.outputs[0], al.inputs[0])
	mx = nt.nodes.new("ShaderNodeMixShader"); L(al.outputs[0], mx.inputs[0]); L(tr.outputs[0], mx.inputs[1]); L(em.outputs[0], mx.inputs[2])
	L(mx.outputs[0], out.inputs[0])
	me.materials.append(m)
	o.visible_shadow = False
	# warm light the bloom throws back on the shell
	ld = bpy.data.lights.new("heat", 'POINT'); ld.energy = 6e-4 * heat; ld.color = (1.0, 0.5, 0.18); ld.shadow_soft_size = 0.0008
	lo = bpy.data.objects.new("heat", ld); sc.collection.objects.link(lo); lo.parent = pod; lo.location = (0, 0, -1.6)
	# smoke trail: a long thin cone behind the pod; soft at its silhouette, broken by noise, fading with distance
	LEN = 260.0
	bm = bmesh.new()
	seg, steps = 20, 60
	prev = None
	for i in range(steps + 1):
		u = i / steps
		z = 0.9 + LEN * u ** 1.6
		r = 0.26 + 1.5 * u ** 0.8
		cx = 2.0 * u ** 1.2 * math.sin(7.0 * u + 1.0); cy = 1.5 * u ** 1.2 * math.sin(5.3 * u + 2.0)      # a slow meander, so it is smoke and not a beam
		ring = [bm.verts.new((cx + r * math.cos(2 * math.pi * k / seg), cy + r * math.sin(2 * math.pi * k / seg), z)) for k in range(seg)]
		if prev:
			for k in range(seg):
				bm.faces.new((prev[k], prev[(k + 1) % seg], ring[(k + 1) % seg], ring[k]))
		prev = ring
	me = bpy.data.meshes.new("trail"); bm.to_mesh(me); bm.free()
	for p in me.polygons:
		p.use_smooth = True
	o = bpy.data.objects.new("trail", me); sc.collection.objects.link(o); o.parent = pod
	m, nt, out = new_mat("trail")
	L = nt.links.new
	co = nt.nodes.new("ShaderNodeTexCoord").outputs["Object"]
	mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1, 1, 0.12); L(co, mp.inputs[0])
	nz = noise(nt, mp.outputs[0], 0.55, 8, 0.65)
	geo = nt.nodes.new("ShaderNodeNewGeometry")
	dt = N(nt, "ShaderNodeVectorMath", op='DOT_PRODUCT'); L(geo.outputs["Normal"], dt.inputs[0]); L(geo.outputs["Incoming"], dt.inputs[1])
	ab = N(nt, "ShaderNodeMath", op='ABSOLUTE'); L(dt.outputs["Value"], ab.inputs[0])
	edge = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.05, i2=0.85); L(ab.outputs[0], edge.inputs[0])
	sx = nt.nodes.new("ShaderNodeSeparateXYZ"); L(co, sx.inputs[0])
	fade = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.9, i2=LEN * 0.9, i3=1.0, i4=0.0); L(sx.outputs[2], fade.inputs[0])
	start = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.9, i2=3.5); L(sx.outputs[2], start.inputs[0])
	nr = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.36, i2=0.62, i3=0.12); L(nz, nr.inputs[0])
	a1 = N(nt, "ShaderNodeMath", op='MULTIPLY'); L(edge.outputs[0], a1.inputs[0]); L(fade.outputs[0], a1.inputs[1])
	a2 = N(nt, "ShaderNodeMath", op='MULTIPLY'); L(a1.outputs[0], a2.inputs[0]); L(nr.outputs[0], a2.inputs[1])
	a3 = N(nt, "ShaderNodeMath", op='MULTIPLY'); L(a2.outputs[0], a3.inputs[0]); L(start.outputs[0], a3.inputs[1])
	a4 = N(nt, "ShaderNodeMath", op='MULTIPLY', i1=0.34 * min(1.0, 0.3 + heat)); L(a3.outputs[0], a4.inputs[0])
	dif = nt.nodes.new("ShaderNodeBsdfDiffuse"); dif.inputs[0].default_value = srgb('#77736f')
	tr = nt.nodes.new("ShaderNodeBsdfTransparent")
	mx = nt.nodes.new("ShaderNodeMixShader"); L(a4.outputs[0], mx.inputs[0]); L(tr.outputs[0], mx.inputs[1]); L(dif.outputs[0], mx.inputs[2])
	L(mx.outputs[0], out.inputs[0])
	me.materials.append(m)
	o.visible_shadow = False


def orient_planet(root, uv, n_world, twist_deg=0.0):
	"""Turn the planet so the map point uv (u right 0..1, v DOWN 0..1 as in the picture) faces n_world."""
	me = root.children[0].data if root.children[0].name == "ground" else [c for c in root.children if c.name == "ground"][0].data
	uvs = np.zeros(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get("uv", uvs); uvs = uvs.reshape(-1, 2)
	vi = np.zeros(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", vi)
	k = int(np.argmin((uvs[:, 0] - uv[0]) ** 2 + (uvs[:, 1] - (1 - uv[1])) ** 2))
	l = me.vertices[int(vi[k])].co.normalized()
	n = Vector(n_world).normalized()
	q = l.rotation_difference(n)
	root.rotation_euler = (Matrix.Rotation(math.radians(twist_deg), 4, n) @ q.to_matrix().to_4x4()).to_euler()


def sun_lamp(direction, strength, col=(1.0, 0.86, 0.72), angle=0.6):
	"""direction: unit vector from the scene toward the sun."""
	d = bpy.data.lights.new("sun", 'SUN')
	d.energy = strength
	d.color = col
	d.angle = math.radians(angle)
	o = bpy.data.objects.new("sun", d)
	sc.collection.objects.link(o)
	o.rotation_euler = Vector(direction).to_track_quat('Z', 'Y').to_euler()
	return o


def sun_disc(direction, deg=0.21, strength=3000.0, col=(1.0, 0.90, 0.78)):
	"""The visible sun: a far emissive ball, camera only (the lamp does the lighting)."""
	dist = 4.0e5
	o = sphere("sun_disc", dist * math.tan(math.radians(deg * 0.5)), 48, 24)
	o.location = Vector(direction) * dist
	m, nt, out = new_mat("sun_disc")
	e = nt.nodes.new("ShaderNodeEmission")
	e.inputs[0].default_value = col + (1,)
	e.inputs[1].default_value = strength
	nt.links.new(e.outputs[0], out.inputs[0])
	o.data.materials.append(m)
	o.visible_diffuse = o.visible_glossy = o.visible_transmission = o.visible_volume_scatter = o.visible_shadow = False
	return o


# ------------------------------------------------------------------ the ark and the pod
def build_ark(scale=0.001, dark=False):
	before = set(bpy.data.objects)
	bpy.ops.import_scene.gltf(filepath=os.path.join(REPO, "art/models/ship/ark.glb"))
	root = bpy.data.objects.new("ark", None)
	sc.collection.objects.link(root)
	for o in set(bpy.data.objects) - before:
		if o.parent is None and o is not root:
			o.parent = root
	root.scale = (scale,) * 3
	# The GLB carries the game's vertex-colour look; here the ark wears the art bible's livery by material name:
	# warm white shell, graphite, ONE orange accent, and no emitters (nothing on the ark may read as cyan).
	LIV = {"paint": ('#d9d2c4', 0.55, 0.0), "panel": ('#a9a297', 0.5, 0.1), "trim": ('#2b2d30', 0.6, 0.2), "dark": ('#2b2d30', 0.5, 0.3),
		"steel": ('#77736e', 0.4, 0.8), "accent": ('#d9772b', 0.5, 0.0), "glow": ('#1a1b1d', 0.3, 0.0), "lamp": ('#1a1b1d', 0.3, 0.0),
		"glass": ('#0c0d0f', 0.12, 0.0), "vault_glass": ('#101312', 0.12, 0.0), "thruster": ('#1c1c1e', 0.6, 0.5)}
	for m in bpy.data.materials:
		key = m.name.split('.')[0]
		if key not in LIV or not m.node_tree:
			continue
		col, rough, metal = LIV[key]
		for n in m.node_tree.nodes:
			if n.type == 'BSDF_PRINCIPLED':
				for nm in ("Base Color", "Emission Color", "Alpha", "Roughness", "Metallic"):
					for l in list(n.inputs[nm].links):
						m.node_tree.links.remove(l)
				c = srgb(col)
				if dark:                               # far off, against the planet: one dark hull tone
					c = (0.055, 0.052, 0.05, 1); rough = 0.55; metal = 0.0
				n.inputs["Base Color"].default_value = c
				if not dark and key in ("paint", "panel"):
					# hull plating: irregular plates with thin seams and a little grime (3D, so it holds on any surface)
					nt = m.node_tree
					co = nt.nodes.new("ShaderNodeTexCoord").outputs["Object"]
					vo = nt.nodes.new("ShaderNodeTexVoronoi"); vo.inputs["Scale"].default_value = 0.42; vo.inputs["Randomness"].default_value = 0.85
					ve = nt.nodes.new("ShaderNodeTexVoronoi"); ve.feature = 'DISTANCE_TO_EDGE'; ve.inputs["Scale"].default_value = 0.42; ve.inputs["Randomness"].default_value = 0.85
					nt.links.new(co, vo.inputs["Vector"]); nt.links.new(co, ve.inputs["Vector"])
					seam = N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.008, i2=0.022, i3=0.55, i4=1.0); nt.links.new(ve.outputs["Distance"], seam.inputs[0])
					sx = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(vo.outputs["Color"], sx.inputs[0])
					tint = N(nt, "ShaderNodeMapRange", i1=0.0, i2=1.0, i3=0.80, i4=1.0); nt.links.new(sx.outputs[0], tint.inputs[0])
					gr = noise(nt, co, 0.9, 8, 0.65)
					grm = N(nt, "ShaderNodeMapRange", i1=0.3, i2=0.75, i3=1.0, i4=0.72); nt.links.new(gr, grm.inputs[0])
					m1 = N(nt, "ShaderNodeMath", op='MULTIPLY'); nt.links.new(seam.outputs[0], m1.inputs[0]); nt.links.new(tint.outputs[0], m1.inputs[1])
					m2 = N(nt, "ShaderNodeMath", op='MULTIPLY'); nt.links.new(m1.outputs[0], m2.inputs[0]); nt.links.new(grm.outputs[0], m2.inputs[1])
					mc = N(nt, "ShaderNodeMix", blend='MULTIPLY', i0=1.0); mc.inputs[6].default_value = c; nt.links.new(m2.outputs[0], mc.inputs[7])
					nt.links.new(mc.outputs[2], n.inputs["Base Color"])
				n.inputs["Roughness"].default_value = rough
				n.inputs["Metallic"].default_value = metal
				n.inputs["Emission Strength"].default_value = 0.0
				n.inputs["Alpha"].default_value = 1.0
	return root


def running_light(parent, pos_m, r_m, strength, col='#ffc98a'):
	bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r_m)
	o = bpy.context.object
	o.parent = parent
	o.location = pos_m
	m, nt, out = new_mat("runlight")
	e = nt.nodes.new("ShaderNodeEmission")
	e.inputs[0].default_value = srgb(col)
	e.inputs[1].default_value = strength
	nt.links.new(e.outputs[0], out.inputs[0])
	o.data.materials.append(m)
	return o


def pbr(name, col, rough=0.5, metal=0.0):
	m, nt, out = new_mat(name)
	b = nt.nodes.new("ShaderNodeBsdfPrincipled")
	b.inputs["Base Color"].default_value = srgb(col) if isinstance(col, str) else col
	b.inputs["Roughness"].default_value = rough
	b.inputs["Metallic"].default_value = metal
	nt.links.new(b.outputs[0], out.inputs[0])
	return m


def build_pod(scale=0.001):
	"""The escape pod: a blunt capsule about 2.6 m across. Warm white shell, graphite heat shield, ONE orange band,
	a dark hatch window, four folded legs. Lathe profile around Z; the shield faces -Z (the way it falls)."""
	import bmesh
	root = bpy.data.objects.new("pod", None)
	sc.collection.objects.link(root)
	root.scale = (scale,) * 3
	shell = pbr("pod_shell", '#d9d2c4', 0.55)
	graph = pbr("pod_graphite", '#2b2d30', 0.7)
	band = pbr("pod_band", '#d9772b', 0.5)
	dark = pbr("pod_glass", (0.01, 0.01, 0.012, 1), 0.08)
	steel = pbr("pod_steel", '#6f6c68', 0.4, 0.8)

	def lathe(name, prof, mat, seg=64):
		bm = bmesh.new()
		rings = []
		for (r, z) in prof:
			rings.append([bm.verts.new((r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg), z)) for i in range(seg)])
		for a, b in zip(rings[:-1], rings[1:]):
			for i in range(seg):
				bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
		bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
		me = bpy.data.meshes.new(name)
		bm.to_mesh(me); bm.free()
		for p in me.polygons:
			p.use_smooth = True
		o = bpy.data.objects.new(name, me)
		sc.collection.objects.link(o)
		o.parent = root
		me.materials.append(mat)
		md = o.modifiers.new("e", 'EDGE_SPLIT'); md.split_angle = math.radians(40)
		return o

	# heat shield: a shallow spherical dish with a rounded shoulder
	sh = [(0.02, -0.62)]
	for i in range(1, 13):
		a = math.radians(i * 3.6)
		sh.append((2.1 * math.sin(a) * 0.98, -0.62 + 2.1 * (1 - math.cos(a)) * 0.55))
	for i in range(1, 7):
		a = math.radians(i * 15)
		sh.append((1.30 - 0.07 * (1 - math.sin(a)) , -0.50 + 0.07 + 0.07 * -math.cos(a) + 0.10))
	sh.append((1.30, -0.28))
	lathe("shield", sh, graph)
	# band, then the shell: a truncated cone with a domed top
	lathe("band", [(1.305, -0.28), (1.315, -0.27), (1.29, -0.06), (1.28, -0.05)], band)
	body = [(1.27, -0.05), (1.275, -0.03), (1.05, 0.62), (0.98, 0.78)]
	for i in range(1, 9):
		a = math.radians(i * 10)
		body.append((0.98 - 0.42 * (1 - math.cos(a)) * 1.0 - 0.10 * math.sin(a), 0.78 + 0.36 * math.sin(a)))
	body.append((0.34, 1.15))
	lathe("shell", body, shell)
	lathe("cap", [(0.34, 1.15), (0.33, 1.24), (0.26, 1.27), (0.02, 1.28)], steel)
	# seam rings on the shell (plain, shallow)
	for z, r in ((0.30, 1.163), (0.62, 1.052)):
		lathe("seam", [(r - 0.01, z - 0.012), (r + 0.006, z - 0.01), (r + 0.006 - 0.007, z + 0.01), (r - 0.02, z + 0.012)], graph, 64)
	# hatch window and frame on +Y... the side of the cone
	tilt = math.atan2(1.275 - 1.05, 0.65)
	for k, (rr, mat_, off) in enumerate(((0.30, steel, 0.0), (0.22, dark, 0.012))):
		bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=rr, depth=0.06)
		o = bpy.context.object
		o.parent = root
		o.rotation_euler = (math.radians(90) - tilt, 0, 0)
		o.location = (0, -(1.165 + off), 0.30)
		o.data.materials.append(mat_)
		for p in o.data.polygons:
			p.use_smooth = False
	# four folded legs: struts lying against the cone
	for i in range(4):
		a = math.radians(45 + 90 * i)
		bpy.ops.mesh.primitive_cube_add(size=1)
		o = bpy.context.object
		o.parent = root
		o.scale = (0.11, 0.07, 0.62)
		o.location = (1.19 * math.cos(a), 1.19 * math.sin(a), 0.25)
		o.rotation_euler = (0, -tilt, a)
		o.data.materials.append(graph)
		bv = o.modifiers.new("b", 'BEVEL'); bv.width = 0.015; bv.segments = 2
		bpy.ops.mesh.primitive_cube_add(size=1)
		f = bpy.context.object
		f.parent = root
		f.scale = (0.2, 0.26, 0.05)
		f.location = (1.30 * math.cos(a), 1.30 * math.sin(a), -0.07)
		f.rotation_euler = (0, -tilt, a)
		f.data.materials.append(steel)
	return root


# ------------------------------------------------------------------ camera helpers
def make_camera(fov_v_deg):
	cd = bpy.data.cameras.new("cam")
	cd.sensor_fit = 'VERTICAL'
	cd.sensor_height = 24.0
	cd.lens = 12.0 / math.tan(math.radians(fov_v_deg) / 2)
	cd.clip_start = 0.0005
	cd.clip_end = 2.0e6
	o = bpy.data.objects.new("cam", cd)
	sc.collection.objects.link(o)
	sc.camera = o
	return o


def look(cam, pos, fwd, up=(0, 0, 1), roll=0.0):
	f = Vector(fwd).normalized()
	r = f.cross(Vector(up)).normalized()
	u = r.cross(f)
	m = Matrix((r, u, -f)).transposed().to_4x4()
	cam.matrix_world = Matrix.Translation(Vector(pos)) @ m @ Matrix.Rotation(roll, 4, 'Z')


def cone(theta_deg, phi_deg, F=Vector((0, 1, 0)), X=Vector((1, 0, 0)), Z=Vector((0, 0, 1))):
	"""Unit vector theta away from F toward the azimuth phi (0 = up, + = right)."""
	t = math.radians(theta_deg); p = math.radians(phi_deg)
	return (math.cos(t) * F + math.sin(t) * (math.sin(p) * X + math.cos(p) * Z)).normalized()


# ------------------------------------------------------------------ shots
META = {}

if SHOT == "limb":
	D = 4.3 * R
	a = math.degrees(math.asin(R / D))                 # angular radius of the planet
	centre = Vector((0, D, 0))
	rise = -0.25 + 0.69 * smooth((T - 0.12) / 0.40)      # the sun clears the limb about 2 s into the shot; T 0.5 = the key art
	sun_see = cone(a + rise, -14)            # where the sun's disc shows: just clear of the limb, left third
	sun_lit = cone(a + 33.0, -14)                       # where the light comes from (a little further round: wider crescent)
	pl = build_planet(centre, (0, 0, 0), sun_lit, cloud_turn=0.0, haze=arg("--haze", 1.0), cloud_gain=arg("--cloud", 1.0), sun_see=sun_see, sun_lift=30.0 * smooth((rise + 0.2) / 0.5))
	UV = (arg("--u", 0.68), arg("--v", 0.57))
	orient_planet(pl, UV, cone(180 - (90 - a) + 9, 2, F=Vector((0, 1, 0))) * 1.0, arg("--twist", 0.0))
	sun_lamp(sun_lit, 24.0)
	sun_disc(sun_see)
	fill = sun_lamp(cone(150, 40), 0.045, (0.55, 0.65, 0.9), 20)       # night side: faint cool airglow / starlight
	cam = make_camera(10.2)
	push = 0.03 * ease_out(T)
	aim = cone(a + 1.6, 9)
	cpos = Vector((0, (D - R) * push, 0))
	look(cam, cpos, aim)
	ark = build_ark(dark=True)
	ad = cone(a - 0.42, 24.5 - 2.2 * T)                 # low in the right third, in front of the lit crescent
	ark.location = cpos + ad * 3.7
	ark.rotation_euler = (Matrix.Rotation(math.radians(-52), 4, 'X') @ Matrix.Rotation(math.radians(8), 4, 'Y') @ Matrix.Rotation(math.radians(108), 4, 'Z')).to_euler()
	for p, rr in (((0, 21.2, 0.4), 0.16), ((-27.0, -11.5, -3.0), 0.14), ((27.0, -11.5, -3.0), 0.14)):
		running_light(ark, p, rr * 1.6, 60.0)
elif SHOT == "globe":                                    # check view: the whole planet, sun over the camera's shoulder
	D = 12 * R
	pl = build_planet(Vector((0, D, 0)), (0, 0, 0), cone(180 - 40, -60), haze=arg("--haze", 1.0))
	orient_planet(pl, (arg("--u", 0.68), arg("--v", 0.57)), Vector((0, -1, 0)), arg("--twist", 0.0))
	sun_lamp(cone(180 - 40, -60), 5.0)
	cam = make_camera(11.0)
	look(cam, Vector((0, 0, 0)), Vector((0, 1, 0)))
elif SHOT == "keel":
	# Ark frame = world frame (metres -> km). Nose +Y, belly -Z, planet straight below.
	KM = 0.001
	ALT = 300.0
	NOSE_DOWN = math.radians(24)                     # the ark hangs nose-down, so the planet fills the view under the keel
	down = Vector((0, math.sin(NOSE_DOWN), -math.cos(NOSE_DOWN)))
	up = -down
	fwd_h = (Vector((0, 1, 0)) - Vector((0, 1, 0)).dot(up) * up).normalized()
	left = -fwd_h.cross(up)
	centre = down * (R + ALT)
	el, az = math.radians(20), math.radians(50)
	sun = (math.cos(el) * (math.cos(az) * fwd_h + math.sin(az) * left) + math.sin(el) * up).normalized()
	pl = build_planet(centre, (0, 0, 0), sun, haze=arg("--haze", 0.8), cloud_gain=0.0, detail=0.035, haze_h=60.0)
	bpy.context.view_layer.update()
	far = Vector((0, 0, 1e5))                          # no clearing: the decks are simply broken cloud
	cloud_deck(pl, "deck", 9.0, 0.0105, 0.41, far, 1.0, col='#c9c0b3', seed=(3, 8, 1), soft=0.20, opacity=0.9)
	cloud_deck(pl, "deck_hi", 12.0, 0.004, 0.30, far, 1.0, col='#d2c9bc', seed=(13, 2, 21), soft=0.35, opacity=0.5, stretch=(1, 2.2, 1))
	orient_planet(pl, (arg("--u", 0.735), arg("--v", 0.615)), (up + fwd_h * (0.10 - 0.008 * T)).normalized(), arg("--twist", 20.0))
	sun_lamp(sun, 8.0)
	sun_lamp(down, 1.6, (1.0, 0.84, 0.68), 120)          # planetshine on the belly
	sun_lamp(Vector((0.3, -1, 0.4)), 0.06, (0.6, 0.7, 0.9), 40)          # faint sky fill so the shade is not dead
	ark = build_ark(KM)
	rack_y = [8.5 - 2.7 * k for k in range(6)]
	POD_Z = -5.9 - 1.28
	DROP_K = 2
	for k, y in enumerate(rack_y):
		if k != DROP_K:
			p = build_pod(KM)
			p.location = Vector((0, y, POD_Z)) * KM
			p.rotation_euler = (0, 0, math.radians(90))
	pod = build_pod(KM)
	tr = max(0.0, (T - 0.25) * 6.0)                   # seconds after the clamp lets go (the shot is 6 s, release at 1.5 s)
	TK = (0.62 - 0.25) * 6.0                          # the key art's moment; after it the pod falls away ahead, toward the planet,
	tl = max(0.0, tr - TK)                            # so it shrinks into the picture and does not just leave the frame
	te = min(tr, TK)
	drop = 0.9 * te + 0.5 * 1.3 * te * te + 3.0 * tl - 0.30 * tl * tl
	ahead = 0.10 * tr + 2.0 * tl * tl
	pod.location = Vector((0.02 * tr, rack_y[DROP_K] + ahead, POD_Z - drop)) * KM
	pod.rotation_euler = (math.radians(1.6 * tr), math.radians(-1.0 * tr), math.radians(90 + 3.0 * tr))
	cam = make_camera(46.0)
	cpos = Vector((5.0, -13.5, -8.5)) * KM
	follow = min(0.9 * te + 0.5 * 1.3 * te * te, 0.9 * 2.0 + 0.5 * 1.3 * 4.0) * (0.55 + 0.45 * smooth(tr / 2.0))   # tilt with the pod for 2 s, then let it go
	target = Vector((-0.7, rack_y[DROP_K] + 1.5, POD_Z - 2.4 - follow * 0.5)) * KM
	look(cam, cpos, target - cpos)
	cam.data.clip_start = 0.00005
elif SHOT == "descent":
	KM = 0.001
	ALT = 46.0 - 26.0 * T                               # falling into the upper deck
	up = Vector((0, 0, 1)); fwd = Vector((0, 1, 0)); right = Vector((1, 0, 0))
	centre = -up * (R + ALT)
	el, az = math.radians(13), math.radians(52)         # low warm sun, ahead and to the right (the camera side)
	sun = (math.cos(el) * (math.cos(az) * fwd - math.sin(az) * -right) + math.sin(el) * up).normalized()
	pl = build_planet(centre, (0, 0, 0), sun, haze=arg("--haze", 0.9), cloud_gain=0.0, haze_h=70.0)
	orient_planet(pl, (arg("--u", 0.755), arg("--v", 0.572)), (up - right * 0.0105 + fwd * (0.0049 - 0.0065 * T)).normalized(), arg("--twist", 20.0))
	low_ground(pl, TEX)
	bpy.context.view_layer.update()
	# camera: beside the pod and a little above, looking past it down at the coast; a slow 6 degree drift round it
	vel = (fwd * math.cos(math.radians(38)) - up * math.sin(math.radians(38))).normalized()
	drift = math.radians(-3 + 6 * T)
	off = Matrix.Rotation(drift, 3, 'Z') @ Vector((8.6, 1.6, 3.3))
	cpos = off * KM
	target = (fwd * 3.6 - up * 1.3) * KM
	cam = make_camera(53.0)
	look(cam, cpos, target - cpos)
	cam.data.clip_start = 0.00005
	# where the view line meets the deck: the clearing opens there
	d = (target - cpos).normalized()
	def hit(h):
		oc = cpos - centre
		b = oc.dot(d); c_ = oc.dot(oc) - (R + h) ** 2
		return cpos + d * (-b - math.sqrt(max(b * b - c_, 0.0)))
	inv = pl.matrix_world.inverted()
	open_ = smooth((T - 0.30) / 0.5)                    # the deck parts on the music's entry (21.5 s = T 0.5)
	cloud_deck(pl, "deck", 11.0, 0.075, 0.60 - 0.16 * open_, inv @ hit(11.0), 16.0 + 40.0 * open_, col='#d6cdbf', seed=(3, 8, 1), stretch=(1, 1, 1))
	cloud_deck(pl, "deck_low", 7.0, 0.13, 0.50 - 0.14 * open_, inv @ hit(7.0), 12.0 + 30.0 * open_, col='#b9b0a3', seed=(21, 2, 14))
	cloud_deck(pl, "veil", 15.0, 0.03, 0.42, inv @ hit(15.0), 20.0 + 30.0 * open_, col='#d8cfc2', seed=(7, 7, 30), soft=0.4, opacity=0.35, stretch=(1, 1, 3.0))
	aerial_haze(pl, 16.5, '#cda287', 0.50, 0.62)
	sun_lamp(sun, 6.0, (1.0, 0.80, 0.60), 0.8)
	sun_lamp((up * 0.9 - fwd * 0.3 - right * 0.4).normalized(), 0.55, srgb('#7f8ea6')[:3], 90)      # cool sky fill
	sun_lamp((-up).normalized(), 0.5, srgb('#cda287')[:3], 120)                                      # warm bounce off the deck
	pod = build_pod(KM)
	pod.rotation_euler = (Vector((0, 0, -1)).rotation_difference(vel).to_matrix().to_4x4() @ Matrix.Rotation(math.radians(200 + 8 * T), 4, 'Z')).to_euler()
	heat_and_trail(pod, heat=0.25 + 0.75 * smooth(T / 0.7))

# camera data for the star plate
cam = sc.camera
bpy.context.view_layer.update()
mw = cam.matrix_world
META["cam_rot"] = [list(r) for r in mw.to_3x3()]
META["fov_v"] = 2 * math.degrees(math.atan(12.0 / cam.data.lens))
META["w"] = sc.render.resolution_x; META["h"] = sc.render.resolution_y
sc.render.filepath = OUT
bpy.ops.render.render(write_still=True)
json.dump(META, open(os.path.splitext(OUT)[0] + ".json", "w"))
print("rendered", OUT)
