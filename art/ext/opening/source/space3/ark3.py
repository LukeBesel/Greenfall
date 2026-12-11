"""Round 3: the film ark, alive and then wounded. Builds on round 2's re-materialled art/models/ship/ark.glb
(source/orbit/orbit_scene.py build_ark, loaded through source/space/orbit_r1.py) and adds what the story needs:

  * finer, older hull plating (box-shaped plates, seams, grime) so the ship reads big;
  * rows of small warm windows down the hull's flanks (a shader mask, object space), with a power level;
  * the garden dome as real glass with a lit garden inside; panes can be knocked out (the breach) and the
    panes round the hole crazed;
  * engine light: hot discs in the five nozzles and short pale plumes, with a thrust level;
  * the glTF's strip lights ("glow") and lamps: warm when all is well, pulsing red in an alarm;
  * lamps: red alarm splashes on the hull, the engine fire's light, one movable flash / meteor light.

Ark frame, metres, Blender: nose +Y, up +Z (glTF (x, y, z) -> (x, -z, y)).
"""
import os, sys, math, json
import bpy, bmesh
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "../../../../.."))
PTS = json.load(open(os.path.join(REPO, "art/models/ship/ark_points.json")))


def g2b(p):
	return Vector((p[0], -p[2], p[1]))


NOZZLES = [(g2b(n["pos"]), n["r"]) for n in PTS["nozzles"]]
ENGINE = Vector((0.0, -18.6, 3.3))                        # the middle of the engine block's aft face
DOME_C = Vector((0.0, 4.5, 6.3)); DOME_R = 4.4
BREACH = Vector((2.25, 5.55, 7.95))                       # on the glass, starboard and up (story/cradle_ship.gd breach_dir, ray-cast onto the GLB's dome)
BREACH_DIR = Vector((0.59, 0.12, 0.80)).normalized()
RACK_Y = [8.5 - 2.7 * k for k in range(6)]
CLAMP_Z = -5.9
POD_H = 2.26
POD_Z = CLAMP_Z - POD_H

WARM = (1.0, 0.70, 0.40)
RED = (1.0, 0.10, 0.045)
PALE = (0.86, 0.93, 1.0)                                   # engine light: white-hot, a touch cool (never cyan)
FIRE = (1.0, 0.42, 0.12)


def _N(nt, kind, **kw):
	n = nt.nodes.new(kind)
	for k, v in kw.items():
		if k == 'op': n.operation = v
		elif k == 'blend': n.data_type = 'RGBA'; n.blend_type = v
		elif k == 'interp': n.interpolation_type = v
		elif k.startswith('i') and k[1:].isdigit(): n.inputs[int(k[1:])].default_value = v
		else: setattr(n, k, v)
	return n


class Ark:
	pass


def _emit_mat(name, col, strength):
	m = bpy.data.materials.new(name); m.use_nodes = True
	nt = m.node_tree
	for n in list(nt.nodes): nt.nodes.remove(n)
	out = nt.nodes.new("ShaderNodeOutputMaterial")
	e = nt.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value = tuple(col) + (1,); e.inputs[1].default_value = strength
	nt.links.new(e.outputs[0], out.inputs[0])
	return m, e


def _hull_look(m, windows):
	"""Replaces round 2's large crazy-paving with small box-shaped plates; adds the window rows. Returns the
	window power socket (or None)."""
	nt = m.node_tree; L = nt.links.new
	bsdf = [n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'][0]
	for l in list(bsdf.inputs["Base Color"].links): nt.links.remove(l)
	base = tuple(bsdf.inputs["Base Color"].default_value)
	co = nt.nodes.new("ShaderNodeTexCoord").outputs["Object"]
	# plating: straight-edged panels in the ship's own axes (1.1 m across, 2.2 m along, 0.9 m high, rows staggered),
	# each with its own tone; a seam of the same width on any slope (the distance to a cell's wall, measured along the surface)
	SZ = (1.1, 2.2, 0.9)
	mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1 / SZ[0], 1 / SZ[1], 1 / SZ[2]); L(co, mp.inputs["Vector"])
	sp0 = nt.nodes.new("ShaderNodeSeparateXYZ"); L(mp.outputs[0], sp0.inputs[0])
	rz = _N(nt, "ShaderNodeMath", op='FLOOR'); L(sp0.outputs["Z"], rz.inputs[0])
	hz = _N(nt, "ShaderNodeMath", op='MULTIPLY', i1=0.5); L(rz.outputs[0], hz.inputs[0])
	odd = _N(nt, "ShaderNodeMath", op='FRACT'); L(hz.outputs[0], odd.inputs[0])            # 0 or 0.5: the stagger
	y2 = _N(nt, "ShaderNodeMath", op='ADD'); L(sp0.outputs["Y"], y2.inputs[0]); L(odd.outputs[0], y2.inputs[1])
	rx = _N(nt, "ShaderNodeMath", op='FLOOR'); L(sp0.outputs["X"], rx.inputs[0])
	ry = _N(nt, "ShaderNodeMath", op='FLOOR'); L(y2.outputs[0], ry.inputs[0])
	cid = nt.nodes.new("ShaderNodeCombineXYZ"); L(rx.outputs[0], cid.inputs[0]); L(ry.outputs[0], cid.inputs[1]); L(rz.outputs[0], cid.inputs[2])
	cw = nt.nodes.new("ShaderNodeTexWhiteNoise"); cw.noise_dimensions = '3D'; L(cid.outputs[0], cw.inputs["Vector"])
	geo0 = nt.nodes.new("ShaderNodeNewGeometry")
	vt0 = nt.nodes.new("ShaderNodeVectorTransform"); vt0.vector_type = 'NORMAL'; vt0.convert_from = 'WORLD'; vt0.convert_to = 'OBJECT'; L(geo0.outputs["True Normal"], vt0.inputs[0])
	sn0 = nt.nodes.new("ShaderNodeSeparateXYZ"); L(vt0.outputs[0], sn0.inputs[0])
	seam = None
	for ax, src, size in (("X", sp0.outputs["X"], SZ[0]), ("Y", y2.outputs[0], SZ[1]), ("Z", sp0.outputs["Z"], SZ[2])):
		pp = _N(nt, "ShaderNodeMath", op='PINGPONG', i1=0.5); L(src, pp.inputs[0])
		dm = _N(nt, "ShaderNodeMath", op='MULTIPLY', i1=size); L(pp.outputs[0], dm.inputs[0])      # metres to this axis's nearest wall
		n2 = _N(nt, "ShaderNodeMath", op='MULTIPLY'); L(sn0.outputs[ax], n2.inputs[0]); L(sn0.outputs[ax], n2.inputs[1])
		k1 = _N(nt, "ShaderNodeMath", op='SUBTRACT', i0=1.0); L(n2.outputs[0], k1.inputs[1])
		k2 = _N(nt, "ShaderNodeMath", op='SQRT'); k1.use_clamp = True; L(k1.outputs[0], k2.inputs[0])
		k3 = _N(nt, "ShaderNodeMath", op='MAXIMUM', i1=0.03); L(k2.outputs[0], k3.inputs[0])
		e = _N(nt, "ShaderNodeMath", op='DIVIDE'); L(dm.outputs[0], e.inputs[0]); L(k3.outputs[0], e.inputs[1])
		sm = _N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.008, i2=0.030, i3=0.55, i4=1.0); L(e.outputs[0], sm.inputs[0])
		if seam is None: seam = sm
		else:
			mm = _N(nt, "ShaderNodeMath", op='MULTIPLY'); L(seam.outputs[0], mm.inputs[0]); L(sm.outputs[0], mm.inputs[1]); seam = mm
	tint = _N(nt, "ShaderNodeMapRange", i1=0.0, i2=1.0, i3=0.80, i4=1.0); L(cw.outputs["Value"], tint.inputs[0])
	old = _N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.90, i2=0.93, i3=1.0, i4=0.72); L(cw.outputs["Value"], old.inputs[0])      # a patched panel now and then
	t2 = _N(nt, "ShaderNodeMath", op='MULTIPLY'); L(tint.outputs[0], t2.inputs[0]); L(old.outputs[0], t2.inputs[1]); tint = t2
	# grime: broad stains, and streaks that run aft
	mg = nt.nodes.new("ShaderNodeMapping"); mg.inputs["Scale"].default_value = (0.5, 0.11, 0.5); L(co, mg.inputs["Vector"])
	nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 1.0; nz.inputs["Detail"].default_value = 4.0; nz.inputs["Roughness"].default_value = 0.68
	L(mg.outputs[0], nz.inputs["Vector"])
	grm = _N(nt, "ShaderNodeMapRange", i1=0.32, i2=0.72, i3=1.0, i4=0.58); L(nz.outputs["Fac"], grm.inputs[0])
	m1 = _N(nt, "ShaderNodeMath", op='MULTIPLY'); L(seam.outputs[0], m1.inputs[0]); L(tint.outputs[0], m1.inputs[1])
	m2 = _N(nt, "ShaderNodeMath", op='MULTIPLY'); L(m1.outputs[0], m2.inputs[0]); L(grm.outputs[0], m2.inputs[1])
	mc = _N(nt, "ShaderNodeMix", blend='MULTIPLY', i0=1.0); mc.inputs[6].default_value = base; L(m2.outputs[0], mc.inputs[7])
	L(mc.outputs[2], bsdf.inputs["Base Color"])
	rr = _N(nt, "ShaderNodeMapRange", i1=0.3, i2=0.75, i3=0.42, i4=0.7); L(nz.outputs["Fac"], rr.inputs[0]); L(rr.outputs[0], bsdf.inputs["Roughness"])
	if not windows:
		return None
	# windows: decks 0.8 m apart, a window every 0.46 m, lit by a hash per window and by whole sections
	sp = nt.nodes.new("ShaderNodeSeparateXYZ"); L(co, sp.inputs[0])
	DECK, STEP = 0.66, 0.40
	zr = _N(nt, "ShaderNodeMath", op='DIVIDE', i1=DECK); L(sp.outputs["Z"], zr.inputs[0])
	yc = _N(nt, "ShaderNodeMath", op='DIVIDE', i1=STEP); L(sp.outputs["Y"], yc.inputs[0])
	fz = _N(nt, "ShaderNodeMath", op='FRACT'); L(zr.outputs[0], fz.inputs[0])
	fy = _N(nt, "ShaderNodeMath", op='FRACT'); L(yc.outputs[0], fy.inputs[0])
	def band(v, lo, hi, e):
		a = _N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=lo - e, i2=lo + e); L(v, a.inputs[0])
		b = _N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=hi - e, i2=hi + e, i3=1.0, i4=0.0); L(v, b.inputs[0])
		mlt = _N(nt, "ShaderNodeMath", op='MULTIPLY'); L(a.outputs[0], mlt.inputs[0]); L(b.outputs[0], mlt.inputs[1])
		return mlt.outputs[0]
	bz = band(fz.outputs[0], 0.42, 0.62, 0.03); by = band(fy.outputs[0], 0.30, 0.72, 0.04)
	cz = _N(nt, "ShaderNodeMath", op='FLOOR'); L(zr.outputs[0], cz.inputs[0])
	cy = _N(nt, "ShaderNodeMath", op='FLOOR'); L(yc.outputs[0], cy.inputs[0])
	sxn = _N(nt, "ShaderNodeMath", op='SIGN'); L(sp.outputs["X"], sxn.inputs[0])
	cell = nt.nodes.new("ShaderNodeCombineXYZ"); L(sxn.outputs[0], cell.inputs[0]); L(cy.outputs[0], cell.inputs[1]); L(cz.outputs[0], cell.inputs[2])
	wn = nt.nodes.new("ShaderNodeTexWhiteNoise"); wn.noise_dimensions = '3D'; L(cell.outputs[0], wn.inputs["Vector"])
	# whole sections dark or busy
	sec = nt.nodes.new("ShaderNodeTexNoise"); sec.inputs["Scale"].default_value = 0.23; sec.inputs["Detail"].default_value = 2.0; L(co, sec.inputs["Vector"])
	thr = _N(nt, "ShaderNodeMapRange", i1=0.35, i2=0.65, i3=0.95, i4=0.30); L(sec.outputs["Fac"], thr.inputs[0])       # lit if hash > thr
	power = nt.nodes.new("ShaderNodeValue"); power.outputs[0].default_value = 1.0; power.label = "win_power"
	# power < 1 puts windows out one by one: lit if hash > thr + (1 - power)
	off = _N(nt, "ShaderNodeMapRange", i1=0.0, i2=1.0, i3=0.62, i4=0.0); L(power.outputs[0], off.inputs[0])
	th2 = _N(nt, "ShaderNodeMath", op='ADD'); L(thr.outputs[0], th2.inputs[0]); L(off.outputs[0], th2.inputs[1])
	on = _N(nt, "ShaderNodeMath", op='GREATER_THAN'); L(wn.outputs["Value"], on.inputs[0]); L(th2.outputs[0], on.inputs[1])
	# only where the plating is a wall (not a deck or the belly), and between the nose and the ring
	geo = nt.nodes.new("ShaderNodeNewGeometry")
	vt = nt.nodes.new("ShaderNodeVectorTransform"); vt.vector_type = 'NORMAL'; vt.convert_from = 'WORLD'; vt.convert_to = 'OBJECT'; L(geo.outputs["True Normal"], vt.inputs[0])
	sn = nt.nodes.new("ShaderNodeSeparateXYZ"); L(vt.outputs[0], sn.inputs[0])
	an = _N(nt, "ShaderNodeMath", op='ABSOLUTE'); L(sn.outputs["Z"], an.inputs[0])
	wall = _N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.72, i2=0.86, i3=1.0, i4=0.0); L(an.outputs[0], wall.inputs[0])
	zin = band(sp.outputs["Z"], -2.6, 5.6, 0.1); yin = band(sp.outputs["Y"], -15.5, 19.0, 0.3)
	k = None
	for s in (bz, by, on.outputs[0], wall.outputs[0], zin, yin):
		if k is None: k = s
		else:
			mm = _N(nt, "ShaderNodeMath", op='MULTIPLY'); L(k, mm.inputs[0]); L(s, mm.inputs[1]); k = mm.outputs[0]
	# each window its own warmth and level
	wn2 = nt.nodes.new("ShaderNodeTexWhiteNoise"); wn2.noise_dimensions = '4D'; L(cell.outputs[0], wn2.inputs["Vector"]); wn2.inputs["W"].default_value = 3.7
	lev = _N(nt, "ShaderNodeMapRange", i1=0.0, i2=1.0, i3=0.25, i4=1.3); L(wn2.outputs["Value"], lev.inputs[0])
	st = _N(nt, "ShaderNodeMath", op='MULTIPLY'); L(k, st.inputs[0]); L(lev.outputs[0], st.inputs[1])
	gain = _N(nt, "ShaderNodeMath", op='MULTIPLY', i1=5.0); L(st.outputs[0], gain.inputs[0]); gain.label = "win_gain"
	wc = _N(nt, "ShaderNodeMix", blend='MIX'); wc.inputs[6].default_value = (1.0, 0.50, 0.20, 1); wc.inputs[7].default_value = (1.0, 0.72, 0.42, 1); L(wn2.outputs["Value"], wc.inputs[0])
	L(wc.outputs[2], bsdf.inputs["Emission Color"]); L(gain.outputs[0], bsdf.inputs["Emission Strength"])
	# a window is dark glass when it is out
	dk = _N(nt, "ShaderNodeMix", blend='MIX'); L(mc.outputs[2], dk.inputs[6]); dk.inputs[7].default_value = (0.02, 0.02, 0.022, 1)
	kk = None
	for s in (bz, by, wall.outputs[0], zin, yin):
		if kk is None: kk = s
		else:
			mm = _N(nt, "ShaderNodeMath", op='MULTIPLY'); L(kk, mm.inputs[0]); L(s, mm.inputs[1]); kk = mm.outputs[0]
	hole = _N(nt, "ShaderNodeMath", op='MULTIPLY'); L(kk, hole.inputs[0])
	some = _N(nt, "ShaderNodeMath", op='GREATER_THAN', i1=0.22); L(wn.outputs["Value"], some.inputs[0]); L(some.outputs[0], hole.inputs[1])
	L(hole.outputs[0], dk.inputs[0]); L(dk.outputs[2], bsdf.inputs["Base Color"])
	return power.outputs[0], gain.inputs[1]


def build(O, garden=True, plumes=True):
	"""O: the namespace from orbit_r1.load(). Returns an Ark with .root and set_state()."""
	sc = O.sc
	A = Ark()
	A.root = root = O.build_ark(1.0)
	objs = {o.name.split('.')[0]: o for o in root.children}
	A.objs = objs
	# per-object copies of the shared materials, so the hull alone carries windows
	def own(o, key, tag):
		for i, s in enumerate(o.material_slots):
			if s.material and s.material.name.split('.')[0] == key:
				c = s.material.copy(); c.name = key + "_" + tag; o.material_slots[i].material = c
				return c
	hull = objs["ark_hull"]
	A.win = []
	for key in ("paint", "panel"):
		m = own(hull, key, "hull")
		if m: A.win.append(_hull_look(m, True))
	for m in bpy.data.materials:
		if m.name.split('.')[0] in ("paint", "panel") and m.node_tree and not m.name.endswith("_hull"):
			_hull_look(m, False)
	# strip lights and lamps: emission, colour and level set per frame
	A.strips = []
	for m in bpy.data.materials:
		key = m.name.split('.')[0]
		if key in ("glow", "lamp") and m.node_tree:
			b = [n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'][0]
			b.inputs["Base Color"].default_value = (0.02, 0.02, 0.02, 1)
			A.strips.append((key, b))
		if key == "glass" and m.node_tree:                 # the bridge: dark glass, a low warm light inside
			b = [n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'][0]
			b.inputs["Emission Color"].default_value = (1.0, 0.74, 0.46, 1); b.inputs["Emission Strength"].default_value = 0.9
			A.bridge = b
	# ---- the dome
	glass = objs["ark_vault_glass"]
	gm = bpy.data.materials.new("dome_glass"); gm.use_nodes = True
	nt = gm.node_tree
	for n in list(nt.nodes): nt.nodes.remove(n)
	out = nt.nodes.new("ShaderNodeOutputMaterial")
	tr = nt.nodes.new("ShaderNodeBsdfTransparent"); tr.inputs[0].default_value = (0.80, 0.86, 0.82, 1)
	gl = nt.nodes.new("ShaderNodeBsdfGlossy"); gl.inputs["Roughness"].default_value = 0.06; gl.inputs["Color"].default_value = (0.9, 0.93, 0.95, 1)
	lw = nt.nodes.new("ShaderNodeLayerWeight"); lw.inputs["Blend"].default_value = 0.35
	fr = _N(nt, "ShaderNodeMapRange", i1=0.0, i2=1.0, i3=0.10, i4=0.70); nt.links.new(lw.outputs["Fresnel"], fr.inputs[0])
	mx = nt.nodes.new("ShaderNodeMixShader"); nt.links.new(fr.outputs[0], mx.inputs[0]); nt.links.new(tr.outputs[0], mx.inputs[1]); nt.links.new(gl.outputs[0], mx.inputs[2])
	# crazing (0 = clear): white cracks from a Voronoi's cell edges
	co = nt.nodes.new("ShaderNodeTexCoord").outputs["Object"]
	ve = nt.nodes.new("ShaderNodeTexVoronoi"); ve.feature = 'DISTANCE_TO_EDGE'; ve.inputs["Scale"].default_value = 1.7; nt.links.new(co, ve.inputs["Vector"])
	ck = _N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=0.004, i2=0.022, i3=1.0, i4=0.0); nt.links.new(ve.outputs["Distance"], ck.inputs[0])
	# cracks only near the hole
	sub = _N(nt, "ShaderNodeVectorMath", op='DISTANCE'); nt.links.new(co, sub.inputs[0]); sub.inputs[1].default_value = tuple(BREACH)
	near = _N(nt, "ShaderNodeMapRange", interp='SMOOTHSTEP', i1=1.6, i2=4.6, i3=1.0, i4=0.0); nt.links.new(sub.outputs["Value"], near.inputs[0])
	craze = nt.nodes.new("ShaderNodeValue"); craze.outputs[0].default_value = 0.0
	c1 = _N(nt, "ShaderNodeMath", op='MULTIPLY'); nt.links.new(ck.outputs[0], c1.inputs[0]); nt.links.new(near.outputs[0], c1.inputs[1])
	c2 = _N(nt, "ShaderNodeMath", op='MULTIPLY'); nt.links.new(c1.outputs[0], c2.inputs[0]); nt.links.new(craze.outputs[0], c2.inputs[1])
	df = nt.nodes.new("ShaderNodeBsdfDiffuse"); df.inputs[0].default_value = (0.85, 0.88, 0.9, 1)
	em = nt.nodes.new("ShaderNodeEmission"); em.inputs[0].default_value = (0.9, 0.93, 1.0, 1); em.inputs[1].default_value = 0.6
	ad = nt.nodes.new("ShaderNodeAddShader"); nt.links.new(df.outputs[0], ad.inputs[0]); nt.links.new(em.outputs[0], ad.inputs[1])
	mx2 = nt.nodes.new("ShaderNodeMixShader"); nt.links.new(c2.outputs[0], mx2.inputs[0]); nt.links.new(mx.outputs[0], mx2.inputs[1]); nt.links.new(ad.outputs[0], mx2.inputs[2])
	nt.links.new(mx2.outputs[0], out.inputs[0])
	A.craze = craze.outputs[0]
	glass.data.materials.clear(); glass.data.materials.append(gm)
	glass.visible_shadow = False
	# the same dome with the panes nearest the breach knocked out
	bpy.context.view_layer.update()
	me2 = glass.data.copy()
	bm = bmesh.new(); bm.from_mesh(me2)
	cen = [(f, (f.calc_center_median() - BREACH).length) for f in bm.faces]
	cen.sort(key=lambda x: x[1])
	A.hole_faces = [tuple(v.co.copy() for v in f.verts) for f, d in cen[:3]]
	bmesh.ops.delete(bm, geom=[f for f, d in cen[:3]], context='FACES')
	bm.to_mesh(me2); bm.free()
	broken = bpy.data.objects.new("ark_vault_glass_broken", me2); sc.collection.objects.link(broken); broken.parent = root
	broken.matrix_parent_inverse = glass.matrix_parent_inverse.copy(); broken.visible_shadow = False
	A.glass, A.glass_broken = glass, broken
	A.garden_lamp = None
	if garden:
		# the garden: a dark soil floor, beds of moss-green mounds, a few trees, grow lamps
		import random
		rnd = random.Random(7)
		gz = DOME_C.z - 1.15
		soil = bpy.data.materials.new("garden_soil"); soil.use_nodes = True
		soil.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.05, 0.04, 0.03, 1)
		leafs = []
		for i, c in enumerate(((0.045, 0.10, 0.03), (0.09, 0.16, 0.05), (0.16, 0.21, 0.07))):
			lm = bpy.data.materials.new("garden_leaf%d" % i); lm.use_nodes = True
			b = lm.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = c + (1,); b.inputs["Roughness"].default_value = 0.6
			leafs.append(lm)
		bm = bmesh.new()
		bmesh.ops.create_circle(bm, cap_ends=True, radius=DOME_R * 0.93, segments=40, matrix=Matrix.Translation((DOME_C.x, DOME_C.y, gz)))
		me = bpy.data.meshes.new("garden_floor"); bm.to_mesh(me); bm.free(); me.materials.append(soil)
		o = bpy.data.objects.new("garden_floor", me); sc.collection.objects.link(o); o.parent = root
		bm = bmesh.new()
		for i in range(70):
			a = rnd.uniform(0, 2 * math.pi); r = DOME_R * 0.86 * math.sqrt(rnd.uniform(0.02, 1))
			tree = rnd.random() < 0.22 and r < 2.4
			s = rnd.uniform(0.45, 0.9) * (1.25 if tree else 1.0)
			h = rnd.uniform(1.0, 1.7) if tree else rnd.uniform(0.1, 0.35)
			mat = Matrix.Translation((DOME_C.x + r * math.cos(a), DOME_C.y + r * math.sin(a), gz + h)) @ Matrix.Diagonal((s, s, s * rnd.uniform(0.5, 0.8), 1))
			r_ = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0, matrix=mat)
			mi = rnd.randrange(3)
			for v in r_["verts"]:
				for f in v.link_faces: f.material_index = mi
			if tree:
				bmesh.ops.create_cone(bm, cap_ends=False, segments=6, radius1=0.09, radius2=0.06, depth=h, matrix=Matrix.Translation((DOME_C.x + r * math.cos(a), DOME_C.y + r * math.sin(a), gz + h / 2)))
		me = bpy.data.meshes.new("garden_plants"); bm.to_mesh(me); bm.free()
		for lm in leafs: me.materials.append(lm)
		for p in me.polygons: p.use_smooth = True
		o = bpy.data.objects.new("garden_plants", me); sc.collection.objects.link(o); o.parent = root
		ld = bpy.data.lights.new("garden_lamp", 'POINT'); ld.energy = 1100.0; ld.color = (1.0, 0.86, 0.62); ld.shadow_soft_size = 1.2
		lo = bpy.data.objects.new("garden_lamp", ld); sc.collection.objects.link(lo); lo.parent = root; lo.location = DOME_C + Vector((0, 0, 1.75))
		A.garden_lamp = ld
		# a ring of small grow lamps that can be seen through the glass
		gl_m, gl_e = _emit_mat("grow_lamp", (1.0, 0.86, 0.62), 9.0)
		bm = bmesh.new()
		for i in range(10):
			a = 2 * math.pi * i / 10 + 0.2
			bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.09, matrix=Matrix.Translation((DOME_C.x + 2.5 * math.cos(a), DOME_C.y + 2.5 * math.sin(a), DOME_C.z + 1.35)))
		me = bpy.data.meshes.new("grow_lamps"); bm.to_mesh(me); bm.free(); me.materials.append(gl_m)
		o = bpy.data.objects.new("grow_lamps", me); sc.collection.objects.link(o); o.parent = root
		A.grow = gl_e
	# ---- engines: a hot disc in each nozzle, a short soft plume
	A.noz_e = []
	nm, ne = _emit_mat("nozzle_hot", PALE, 30.0)
	A.noz_e.append(ne)
	bm = bmesh.new()
	for p, r in NOZZLES:
		bmesh.ops.create_circle(bm, cap_ends=True, radius=r * 0.80, segments=24, matrix=Matrix.Translation(p + Vector((0, 0.35, 0))) @ Matrix.Rotation(math.radians(90), 4, 'X'))
	me = bpy.data.meshes.new("nozzle_hot"); bm.to_mesh(me); bm.free(); me.materials.append(nm)
	A.noz = bpy.data.objects.new("nozzle_hot", me); sc.collection.objects.link(A.noz); A.noz.parent = root
	A.plume = None
	if plumes:
		pm = bpy.data.materials.new("plume"); pm.use_nodes = True
		nt = pm.node_tree
		for n in list(nt.nodes): nt.nodes.remove(n)
		out = nt.nodes.new("ShaderNodeOutputMaterial")
		uv = nt.nodes.new("ShaderNodeTexCoord").outputs["UV"]
		su = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(uv, su.inputs[0])
		fall = _N(nt, "ShaderNodeMapRange", interp='SMOOTHERSTEP', i1=0.0, i2=1.0, i3=1.0, i4=0.0); nt.links.new(su.outputs["X"], fall.inputs[0])
		f2 = _N(nt, "ShaderNodeMath", op='POWER', i1=2.6); nt.links.new(fall.outputs[0], f2.inputs[0])
		lw = nt.nodes.new("ShaderNodeLayerWeight"); lw.inputs["Blend"].default_value = 0.5
		fi = _N(nt, "ShaderNodeMath", op='SUBTRACT', i0=1.0); nt.links.new(lw.outputs["Facing"], fi.inputs[1])
		fc = _N(nt, "ShaderNodeMath", op='POWER', i1=1.6); nt.links.new(fi.outputs[0], fc.inputs[0])
		a1 = _N(nt, "ShaderNodeMath", op='MULTIPLY'); nt.links.new(f2.outputs[0], a1.inputs[0]); nt.links.new(fc.outputs[0], a1.inputs[1])
		st = _N(nt, "ShaderNodeMath", op='MULTIPLY', i1=0.55); nt.links.new(a1.outputs[0], st.inputs[0])
		em = nt.nodes.new("ShaderNodeEmission"); em.inputs[0].default_value = PALE + (1,); nt.links.new(st.outputs[0], em.inputs[1])
		tr = nt.nodes.new("ShaderNodeBsdfTransparent")
		ad = nt.nodes.new("ShaderNodeAddShader"); nt.links.new(tr.outputs[0], ad.inputs[0]); nt.links.new(em.outputs[0], ad.inputs[1])
		nt.links.new(ad.outputs[0], out.inputs[0])
		A.plume_s = st.inputs[1]
		bm = bmesh.new(); uvl = bm.loops.layers.uv.new("uv")
		SEG, ST = 20, 10
		for p, r in NOZZLES:
			rings = []
			for i in range(ST + 1):
				u = i / ST
				rr = r * 0.78 * (1 - u) ** 0.7 + 0.02; y = p.y + 0.3 - u * r * 4.5
				rings.append([bm.verts.new((p.x + rr * math.cos(2 * math.pi * j / SEG), y, p.z + rr * math.sin(2 * math.pi * j / SEG))) for j in range(SEG)])
			for i in range(ST):
				for j in range(SEG):
					f = bm.faces.new((rings[i][j], rings[i][(j + 1) % SEG], rings[i + 1][(j + 1) % SEG], rings[i + 1][j]))
					for l, uu in zip(f.loops, (i / ST, i / ST, (i + 1) / ST, (i + 1) / ST)): l[uvl].uv = (uu, 0.5)
		me = bpy.data.meshes.new("plume"); bm.to_mesh(me); bm.free(); me.materials.append(pm)
		for p_ in me.polygons: p_.use_smooth = True
		A.plume = bpy.data.objects.new("plume", me); sc.collection.objects.link(A.plume); A.plume.parent = root
		A.plume.visible_shadow = False; A.plume.visible_diffuse = False; A.plume.visible_glossy = False
	def lamp(name, pos, col, soft):
		ld = bpy.data.lights.new(name, 'POINT'); ld.energy = 0.0; ld.color = col; ld.shadow_soft_size = soft
		lo = bpy.data.objects.new(name, ld); sc.collection.objects.link(lo); lo.parent = root; lo.location = pos
		return lo
	A.engine_lamp = lamp("engine_lamp", ENGINE + Vector((0, -2.5, 0)), PALE, 1.0)
	A.fire_lamp = lamp("fire_lamp", ENGINE + Vector((0, -1.5, 0.5)), (1.0, 0.36, 0.09), 1.5)
	A.flash_lamp = lamp("flash_lamp", (0, 0, 30), (1.0, 0.85, 0.7), 0.6)
	A.alarm_lamps = [lamp("alarm%d" % i, p, RED, 0.4) for i, p in enumerate(((9.5, 3.0, 4.2), (-9.5, 3.0, 4.2), (7.5, -9.0, 5.2), (-7.5, -9.0, 5.2), (4.0, 15.0, 4.6), (-4.0, 15.0, 4.6), (0.0, -3.0, -6.4), (0.0, 6.0, -6.4)))]
	set_state(A)
	return A


def alarm_pulse(t, t_on=0.0):
	"""The alarm's level at time t (seconds): two quick beats and a rest, 1.1 s a cycle; 0 before t_on."""
	if t < t_on: return 0.0
	x = ((t - t_on) % 1.1) / 1.1
	def beat(c): return math.exp(-((x - c) / 0.075) ** 2)
	return min(1.0, 0.12 + beat(0.10) + 0.8 * beat(0.36))


def set_state(A, power=1.0, alarm=0.0, thrust=1.0, breach=False, craze=0.0, fire=0.0, flash=None, garden=1.0, calm=1.0, fire_at=None):
	"""power: windows 0..1 (they go out one by one). alarm: the red level now (0..1). thrust: engines 0..1.
	breach: the dome's panes are out. fire: the engine fire's light 0..1+. flash: (position in the ark's frame, watts,
	colour) or None. garden: the dome's light. calm: the strip lights' warm level."""
	for s in A.win:
		if s:
			s[0].default_value = power
	for key, b in A.strips:
		warm = 2.2 * calm * (1.0 - min(1.0, alarm * 3.0)) * (0.3 + 0.7 * power)
		red = (40.0 if key == "lamp" else 9.0) * alarm
		c = [WARM[i] * warm + RED[i] * red for i in range(3)]
		s = max(c); s = s if s > 1e-6 else 1.0
		b.inputs["Emission Color"].default_value = (c[0] / s, c[1] / s, c[2] / s, 1)
		b.inputs["Emission Strength"].default_value = max(c) if max(c) > 1e-6 else 0.0
	if hasattr(A, "bridge"):
		A.bridge.inputs["Emission Strength"].default_value = 0.9 * power
	for l in A.alarm_lamps: l.data.energy = 260.0 * alarm
	A.noz_e[0].inputs[1].default_value = 30.0 * thrust
	if A.plume:
		A.plume_s.default_value = 0.55 * thrust; A.plume.hide_render = thrust < 0.01
	A.engine_lamp.data.energy = 9000.0 * thrust
	A.fire_lamp.data.energy = 7000.0 * fire
	if fire_at is not None: A.fire_lamp.location = fire_at
	if flash:
		A.flash_lamp.location = flash[0]; A.flash_lamp.data.energy = flash[1]; A.flash_lamp.data.color = flash[2] if len(flash) > 2 else (1.0, 0.85, 0.7)
	else:
		A.flash_lamp.data.energy = 0.0
	A.glass.hide_render = bool(breach); A.glass_broken.hide_render = not breach
	A.craze.default_value = craze
	if A.garden_lamp:
		A.garden_lamp.energy = 1100.0 * garden
		A.grow.inputs[1].default_value = 9.0 * garden
