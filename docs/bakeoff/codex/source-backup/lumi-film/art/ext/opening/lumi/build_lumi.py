"""Lumi (Aurora) for the opening film: the game's own hero mesh, assembled and shaded for Cycles.

    python3 art/ext/opening/lumi/build_lumi.py [--views turn|hero|alpha|all] [--samples N]
                                               [--scale PCT] [--out DIR] [--blend PATH]

Needs the Blender Python module (pip install bpy, 5.x) and Pillow. Headless, CPU only.

What it does
  1. Imports art/models/aurora/aurora.glb (written by art/models/aurora/build_aurora.py), so the
     film's Lumi has exactly the shapes of the Lumi you play.
  2. Puts the parts together the way player/patch_model.gd does (head group, arms from the
     shoulder at ARM_SCALE, three claws per wrist at CLAW_SCALE).
  3. Builds Cycles materials from the palette of docs/ART_DIRECTION.md and the concept sheet:
     worn shell paint, graphite, steel, rubber, visor glass with her two cyan eyes.
  4. Renders a turnaround, a hero frame and cut-outs with alpha, and can save a .blend.

Axes after import: +Y is her front, +X her right, +Z up. One unit is one metre in the game.
"""
import argparse
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
GLB = os.path.join(REPO, "art", "models", "aurora", "aurora.glb")
MASKS = os.path.join(REPO, "art", "models", "aurora", "aurora_masks.png")

# ---------------------------------------------------------------------------------- palette
# sRGB values. Shell, graphite and the one orange band are the Settlers' livery (ART_DIRECTION 2);
# cyan is Lumi's own colour (section 4); the rest is sampled from art/concept/lumi_concept.png.


def srgb(hexstr):
	h = hexstr.lstrip("#")
	c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
	return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


SHELL = srgb("#d9d2c4")
PLATE = srgb("#cfc8bb")
TRIM = srgb("#5d6066")
GRAPHITE = srgb("#2b2d30")
STEEL = srgb("#8d8f92")
CLAW = srgb("#8f8a84")
RUBBER = srgb("#141516")
ORANGE = srgb("#d9772b")
AMBER = srgb("#f8af09")
PADDLE = srgb("#e6a23a")
FIN = srgb("#3b4347")
CYAN = srgb("#3fd6e6")
PRIMER = srgb("#2a2623")
RUST = srgb("#8a4a2a")
GRIME = srgb("#4a3c30")

# Game constants (player/patch_model.gd).
ARM_SCALE = 0.85
CLAW_SCALE = 1.15
# The concept's helmet is a wider, lower pill than the game mesh (0.70 wide, 0.66 tall). For the
# film the head group is pressed a little in height; eyes and ear discs are kept round.
HEAD_SQUASH = 0.90
EYE_HALF_W = 0.30
EYE_HALF_H = 0.19
EYE_SPACING = 0.71 * EYE_HALF_H
EYE_R = 0.53 * EYE_HALF_H

# Poses: shoulder (x, y, z) and elbow x in the game's own radians, right arm then left.
POSES = {
	# The game's idle: arms out and a little up.
	"rest": {"r": ((-0.2, 0.0, 0.55), -0.75), "l": ((-0.2, 0.0, -0.55), -0.75), "head": (0.0, 0.0, 0.0)},
	# Turnaround sheet: arms low and open like the concept's turnaround row.
	"sheet": {"r": ((0.05, 0.0, 0.5), -0.55), "l": ((0.05, 0.0, -0.5), -0.55), "head": (0.0, 0.0, 0.0)},
	# The concept's portrait: her left arm reaching out, head tipped toward it.
	"reach": {"r": ((-0.25, 0.0, 0.6), -0.8), "l": ((0.4, 0.55, -0.45), 0.15), "head": (0.05, -0.1, -0.06)},
}


# ---------------------------------------------------------------------------------- assembly
def godot_rot(x, y, z):
	"""A Godot YXZ Euler rotation (radians), as a matrix in the imported axes."""
	return (Matrix.Rotation(y, 4, 'Z') @ Matrix.Rotation(x, 4, 'X') @ Matrix.Rotation(-z, 4, 'Y'))


def empty(name, loc, parent=None):
	e = bpy.data.objects.new(name, None)
	e.empty_display_size = 0.05
	bpy.context.scene.collection.objects.link(e)
	e.location = loc
	if parent is not None:
		bpy.context.view_layer.update()
		e.parent = parent
		e.matrix_parent_inverse = parent.matrix_world.inverted()
	return e


def adopt(child, parent):
	bpy.context.view_layer.update()
	child.parent = parent
	child.matrix_parent_inverse = parent.matrix_world.inverted()


def assemble(pose_name):
	global _masks_img
	bpy.ops.wm.read_factory_settings(use_empty=True)
	_masks_img = None
	bpy.ops.import_scene.gltf(filepath=GLB)
	ob = {o.name: o for o in bpy.data.objects if o.type == 'MESH'}
	for o in ob.values():
		o.select_set(False)
		for p in o.data.polygons:
			p.use_smooth = True
	pose = POSES[pose_name]
	root = empty("lumi", (0, 0, 0))
	for n in ("body", "thruster", "hatch", "icon_recycle"):
		adopt(ob[n], root)
	head = empty("head_pivot", ob["head"].location.copy(), root)
	for n in ("head", "ears", "visor", "antenna"):
		adopt(ob[n], head)
	# Ear discs stay round when the head is pressed: stretch them back about their own centre.
	ears = ob["ears"]
	zs = [v.co.z for v in ears.data.vertices]
	zc = (min(zs) + max(zs)) * 0.5
	for v in ears.data.vertices:
		v.co.z = zc + (v.co.z - zc) / HEAD_SQUASH
	rig = {"root": root, "head": head}
	for side in ("r", "l"):
		sh = empty("shoulder_" + side, ob["arm_shoulder_" + side].location.copy(), root)
		el = empty("elbow_" + side, ob["arm_elbow_" + side].location.copy(), sh)
		wr = empty("wrist_" + side, ob["arm_wrist_" + side].location.copy(), el)
		adopt(ob["arm_shoulder_" + side], sh)
		adopt(ob["arm_elbow_" + side], el)
		adopt(ob["arm_wrist_" + side], wr)
		for k in range(3):
			a = math.tau * k / 3.0 + math.pi * 0.5
			f = ob["finger"].copy()
			f.name = "finger_%s%d" % (side, k)
			bpy.context.scene.collection.objects.link(f)
			f.parent = wr
			f.matrix_parent_inverse = Matrix.Identity(4)
			f.matrix_basis = (Matrix.Translation((math.cos(a) * 0.036, 0.058, math.sin(a) * 0.036))
				@ Matrix.Rotation(-(a - math.pi * 0.5), 4, 'Y') @ Matrix.Scale(CLAW_SCALE, 4))
			t = ob["finger_tip"].copy()
			t.name = "finger_tip_%s%d" % (side, k)
			bpy.context.scene.collection.objects.link(t)
			t.parent = f
			t.matrix_parent_inverse = Matrix.Identity(4)
			t.matrix_basis = Matrix.Translation((0, 0.05, 0)) @ Matrix.Rotation(-0.35, 4, 'X')
		rig["shoulder_" + side], rig["elbow_" + side], rig["wrist_" + side] = sh, el, wr
	for n in ("finger", "finger_tip"):
		bpy.data.objects.remove(ob[n])
	set_pose(rig, pose)
	return rig


def set_pose(rig, pose):
	for side in ("r", "l"):
		(sx, sy, sz), ex = pose[side]
		sh, el = rig["shoulder_" + side], rig["elbow_" + side]
		sh.rotation_euler = godot_rot(sx, sy, sz).to_euler()
		sh.scale = (ARM_SCALE,) * 3
		el.rotation_euler = godot_rot(ex, 0, 0).to_euler()
	hx, hy, hz = pose["head"]
	rig["head"].rotation_euler = godot_rot(hx, hy, hz).to_euler()
	rig["head"].scale = (1.0, 1.0, HEAD_SQUASH)
	bpy.context.view_layer.update()


# ---------------------------------------------------------------------------------- materials
class Graph:
	"""A thin helper over a material's node tree."""

	def __init__(self, material):
		material.use_nodes = True
		self.t = material.node_tree
		self.bsdf = self.t.nodes["Principled BSDF"]
		# The glTF import wires the mesh's mask colours into Base Color: start from a bare shader.
		for l in list(self.t.links):
			if l.to_node == self.bsdf:
				self.t.links.remove(l)

	def node(self, kind, **props):
		n = self.t.nodes.new(kind)
		for k, v in props.items():
			setattr(n, k, v)
		return n

	def link(self, a, b):
		self.t.links.new(a, b)

	def value(self, v):
		n = self.node("ShaderNodeValue")
		n.outputs[0].default_value = v
		return n.outputs[0]

	def math(self, op, a, b=None, clamp=False):
		n = self.node("ShaderNodeMath", operation=op, use_clamp=clamp)
		for i, v in enumerate((a, b)):
			if v is None:
				continue
			if isinstance(v, (int, float)):
				n.inputs[i].default_value = v
			else:
				self.link(v, n.inputs[i])
		return n.outputs[0]

	def mix(self, fac, a, b, blend='MIX'):
		n = self.node("ShaderNodeMix", data_type='RGBA', blend_type=blend)
		for sock, v in ((n.inputs[0], fac), (n.inputs[6], a), (n.inputs[7], b)):
			if isinstance(v, (int, float)):
				sock.default_value = v
			elif isinstance(v, tuple):
				sock.default_value = (*v, 1.0)
			else:
				self.link(v, sock)
		return n.outputs[2]

	def ramp(self, fac, lo, hi):
		n = self.node("ShaderNodeMapRange", clamp=True)
		self.link(fac, n.inputs[0])
		n.inputs[1].default_value = lo
		n.inputs[2].default_value = hi
		return n.outputs[0]

	def noise(self, coords, scale, detail=3.0, rough=0.55):
		n = self.node("ShaderNodeTexNoise")
		self.link(coords, n.inputs["Vector"])
		n.inputs["Scale"].default_value = scale
		n.inputs["Detail"].default_value = detail
		n.inputs["Roughness"].default_value = rough
		return n.outputs["Fac"]

	def set(self, name, v):
		s = self.bsdf.inputs[name]
		if isinstance(v, (int, float)):
			s.default_value = v
		elif isinstance(v, tuple):
			s.default_value = (*v, 1.0) if len(v) == 3 else v
		else:
			self.link(v, s)


_masks_img = None


def masks(g):
	"""The game's baked atlas: R = ambient occlusion, G = bevel edge, B = cavity."""
	global _masks_img
	if _masks_img is None:
		_masks_img = bpy.data.images.load(MASKS)
		_masks_img.colorspace_settings.name = 'Non-Color'
	tex = g.node("ShaderNodeTexImage", image=_masks_img)
	sep = g.node("ShaderNodeSeparateColor")
	g.link(tex.outputs["Color"], sep.inputs[0])
	return sep.outputs[0], sep.outputs[1], sep.outputs[2]


def worn_paint(name, colour, seed=0.0, rough=0.5, coat=0.35, wear=1.0, metal=0.0):
	"""Painted metal: chips at edges down to primer, a little rust in the chips, grime in the seams."""
	m = bpy.data.materials[name]
	g = Graph(m)
	tc = g.node("ShaderNodeTexCoord")
	mp = g.node("ShaderNodeMapping")
	mp.inputs["Location"].default_value = (seed * 1.7, seed * 0.9, seed * 2.3)
	g.link(tc.outputs["Object"], mp.inputs["Vector"])
	co = mp.outputs[0]
	ao, edge, cav = masks(g)
	edge_w = g.ramp(edge, 0.35, 0.9)
	# Chips: a broad noise gated by a finer one, pushed over the threshold on bevels.
	broad = g.noise(co, 9.0, 2.0)
	fine = g.noise(co, 75.0, 4.0, 0.6)
	speck = g.noise(co, 210.0, 2.0)
	chip_f = g.math('ADD', g.math('MULTIPLY', fine, 0.62), g.math('MULTIPLY', broad, 0.38))
	chip_f = g.math('ADD', chip_f, g.math('MULTIPLY', edge_w, 0.085 * wear))
	chip = g.ramp(chip_f, 0.625 - 0.012 * wear, 0.632 - 0.012 * wear)
	speck_m = g.math('MULTIPLY', g.ramp(speck, 0.70, 0.715), g.ramp(broad, 0.42, 0.6))
	chip = g.math('MAXIMUM', chip, g.math('MULTIPLY', speck_m, min(wear, 1.0)))
	near = g.ramp(chip_f, 0.585 - 0.012 * wear, 0.632 - 0.012 * wear)
	# Grime sits in seams and under overhangs; a slow noise breaks it up.
	occl = g.math('SUBTRACT', 1.0, g.ramp(ao, 0.25, 0.85))
	grime = g.math('MULTIPLY', g.math('ADD', occl, g.math('MULTIPLY', g.ramp(cav, 0.3, 0.9), 0.5)), g.ramp(broad, 0.2, 0.75), clamp=True)
	grime = g.math('MULTIPLY', grime, 0.6)
	tone = g.mix(g.ramp(g.noise(co, 3.2, 2.0), 0.3, 0.7), tuple(c * 0.93 for c in colour), colour)
	col = g.mix(g.math('MULTIPLY', near, 0.18), tone, RUST)
	col = g.mix(grime, col, GRIME)
	rust_in = g.ramp(g.noise(co, 40.0, 2.0), 0.5, 0.62)
	col = g.mix(chip, col, g.mix(rust_in, PRIMER, RUST))
	g.set("Base Color", col)
	g.set("Metallic", metal)
	g.set("Roughness", g.math('ADD', rough, g.math('ADD', g.math('MULTIPLY', chip, 0.25), g.math('MULTIPLY', grime, 0.3)), clamp=True))
	g.set("Coat Weight", g.math('MULTIPLY', g.math('SUBTRACT', 1.0, g.math('MAXIMUM', chip, grime)), coat))
	g.set("Coat Roughness", 0.18)
	bump = g.node("ShaderNodeBump")
	bump.inputs["Strength"].default_value = 0.35
	bump.inputs["Distance"].default_value = 0.002
	g.link(g.math('SUBTRACT', 1.0, chip), bump.inputs["Height"])
	g.set("Normal", bump.outputs[0])
	return m


def plain(name, colour, rough=0.5, metal=0.0, coat=0.0, grime_amt=0.35):
	m = bpy.data.materials[name]
	g = Graph(m)
	ao, _edge, _cav = masks(g)
	occl = g.math('MULTIPLY', g.math('SUBTRACT', 1.0, g.ramp(ao, 0.2, 0.85)), grime_amt)
	g.set("Base Color", g.mix(occl, colour, tuple(c * 0.25 for c in GRIME)))
	g.set("Roughness", g.math('ADD', rough, g.math('MULTIPLY', occl, 0.3), clamp=True))
	g.set("Metallic", metal)
	g.set("Coat Weight", coat)
	return m


def lamp(name, colour, strength, base=0.6):
	m = bpy.data.materials[name]
	g = Graph(m)
	g.set("Base Color", tuple(c * base for c in colour))
	g.set("Roughness", 0.3)
	g.set("Emission Color", colour)
	g.set("Emission Strength", strength)
	return m


def glass(name):
	m = bpy.data.materials[name]
	g = Graph(m)
	g.set("Base Color", (0.004, 0.005, 0.007))
	g.set("Roughness", 0.06)
	g.set("Coat Weight", 0.6)
	g.set("Coat Roughness", 0.03)
	return m


def eye_image(path=None, w=1200):
	"""Both eyes as data: R = lit crescent (with its shading), G = soft halo, B = glint.
	A cyan disc with a dark pupil set a little up and to her left, as on the concept's portrait."""
	h = int(w * EYE_HALF_H / EYE_HALF_W)
	x = (np.arange(w) + 0.5) / w * 2 * EYE_HALF_W - EYE_HALF_W
	z = (np.arange(h) + 0.5) / h * 2 * EYE_HALF_H - EYE_HALF_H
	X, Z = np.meshgrid(x, z)
	px = np.zeros((h, w, 4), np.float32)
	px[..., 3] = 1.0
	aa = 2.0 * EYE_HALF_W / w * 1.5
	for cx in (-EYE_SPACING, EYE_SPACING):
		cz = 0.02 * EYE_HALF_H
		Zs = cz + (Z - cz) * HEAD_SQUASH  # undo the head's squash so the eyes are true circles
		r = np.hypot(X - cx, Zs - cz)
		pup_c = (cx - 0.20 * EYE_R, cz + 0.13 * EYE_R)
		pup_r = 0.60 * EYE_R
		rp = np.hypot(X - pup_c[0], Zs - pup_c[1])
		disc = np.clip((EYE_R - r) / aa + 0.5, 0, 1)
		hole = np.clip((pup_r - rp) / aa + 0.5, 0, 1)
		core = disc * (1 - hole)
		# Brighter toward the middle of the stroke, softer at both rims.
		shade = np.clip(1.0 - np.abs(r - 0.80 * EYE_R) / (0.55 * EYE_R), 0, 1)
		d_out = np.maximum(r - EYE_R, 0) / EYE_R
		d_in = np.maximum(pup_r - rp, 0) / EYE_R
		halo = (np.exp(-d_out ** 2 * 60) * 0.5 + np.exp(-d_out ** 2 * 6) * 0.05) * (1 - disc) + np.exp(-d_in ** 2 * 80) * 0.25 * hole
		gl = np.hypot(X - (pup_c[0] - 0.30 * pup_r), Zs - (pup_c[1] + 0.34 * pup_r))
		glint = np.clip((0.085 * EYE_R - gl) / aa + 0.5, 0, 1)
		px[..., 0] = np.maximum(px[..., 0], core * (0.72 + 0.28 * shade ** 1.5))
		px[..., 1] = np.maximum(px[..., 1], halo)
		px[..., 2] = np.maximum(px[..., 2], glint)
	img = bpy.data.images.new("lumi_eyes", w, h, alpha=False, float_buffer=False, is_data=True)
	img.pixels.foreach_set(px.ravel())
	img.pack()
	if path:
		img.filepath_raw = path
		img.file_format = 'PNG'
		img.save()
		img.pack()
	return img


def face(name, visor_obj, energy=1.0):
	"""Dark visor glass that shows the sky; the eyes are light behind it."""
	m = bpy.data.materials[name]
	g = Graph(m)
	tc = g.node("ShaderNodeTexCoord", object=visor_obj)
	sep = g.node("ShaderNodeSeparateXYZ")
	g.link(tc.outputs["Object"], sep.inputs[0])
	u = g.math('ADD', g.math('DIVIDE', sep.outputs[0], 2 * EYE_HALF_W), 0.5)
	v = g.math('ADD', g.math('DIVIDE', sep.outputs[2], 2 * EYE_HALF_H), 0.5)
	uv = g.node("ShaderNodeCombineXYZ")
	g.link(u, uv.inputs[0])
	g.link(v, uv.inputs[1])
	tex = g.node("ShaderNodeTexImage", image=eye_image(), extension='CLIP', interpolation='Cubic')
	g.link(uv.outputs[0], tex.inputs["Vector"])
	ch = g.node("ShaderNodeSeparateColor")
	g.link(tex.outputs["Color"], ch.inputs[0])
	core, halo, glint = ch.outputs[0], ch.outputs[1], ch.outputs[2]
	bright = tuple(min(c + 0.03, 1.0) for c in CYAN)
	e = g.mix(core, (0, 0, 0), bright)
	e = g.mix(g.math('MULTIPLY', halo, 0.16), e, CYAN, 'ADD')
	e = g.mix(g.math('MULTIPLY', glint, 0.8), e, (0.75, 0.95, 1.0))
	g.set("Base Color", g.mix(core, (0.004, 0.005, 0.007), tuple(c * 0.1 for c in CYAN)))
	g.set("Roughness", 0.06)
	g.set("Coat Weight", 0.6)
	g.set("Coat Roughness", 0.03)
	g.set("Emission Color", e)
	g.set("Emission Strength", 1.25 * energy)
	return m


def materials(rig, glow=1.0):
	worn_paint("paint", SHELL, 0.0, rough=0.5, coat=0.35, wear=1.0)
	worn_paint("plate", PLATE, 3.0, rough=0.52, coat=0.25, wear=0.8)
	worn_paint("trim", TRIM, 7.0, rough=0.5, coat=0.15, wear=0.7, metal=0.3)
	worn_paint("accent", ORANGE, 11.0, rough=0.5, coat=0.3, wear=0.8)
	worn_paint("claw", CLAW, 5.0, rough=0.42, coat=0.0, wear=1.2, metal=0.6)
	plain("dark", GRAPHITE, rough=0.36, metal=0.85, grime_amt=0.5)
	plain("steel", STEEL, rough=0.34, metal=1.0, grime_amt=0.5)
	plain("cable", RUBBER, rough=0.9, grime_amt=0.2)
	plain("fin", FIN, rough=0.4, metal=0.8)
	plain("paddle", PADDLE, rough=0.42, coat=0.3, grime_amt=0.2)
	glass("screen")
	face("face", bpy.data.objects["visor"], glow)
	# Lit things, kept few and thin: her eyes, ear rings, chest seam and hover ring are cyan.
	lamp("glow", CYAN, 2.2 * glow)
	lamp("glow_soft", CYAN, 1.8 * glow)
	lamp("thruster", CYAN, 2.8 * glow)
	lamp("thruster_core", CYAN, 1.2 * glow, base=0.3)
	lamp("lamp_accent", AMBER, 1.8 * glow)
	lamp("latch", ORANGE, 1.2 * glow)
	lamp("paddle_edge", tuple(min(c * 1.15 + 0.1, 1.0) for c in PADDLE), 1.6 * glow)
	# The ear modules are graphite, not shell-grey trim (patch_model.gd SIDE_REMAP).
	ears = bpy.data.objects["ears"]
	for slot in ears.material_slots:
		if slot.material.name == "trim":
			slot.material = bpy.data.materials["dark"]
		elif slot.material.name == "steel":
			# The lens fins: a dull gunmetal, so the dish does not mirror the amber cheek lamp as a red dot.
			gm = bpy.data.materials.new("ear_fins")
			gg = Graph(gm)
			gg.set("Base Color", tuple(c * 0.55 for c in STEEL))
			gg.set("Metallic", 0.9)
			gg.set("Roughness", 0.6)
			slot.material = gm


# ---------------------------------------------------------------------------------- stage
def area(name, loc, target, size, power, colour, parent=None):
	d = bpy.data.lights.new(name, 'AREA')
	d.shape = 'DISK'
	d.size = size
	d.energy = power
	d.color = colour
	d.spread = math.radians(75)
	o = bpy.data.objects.new(name, d)
	bpy.context.scene.collection.objects.link(o)
	o.location = loc
	o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
	return o


def cyc(material, depth=5.0, radius=3.0, height=9.0, half_width=14.0):
	"""A seamless floor that curves up into a back wall behind her (-Y)."""
	pts = [(8.0, 0.0), (-depth, 0.0)]
	for i in range(1, 13):
		a = math.pi * 0.5 * i / 12
		pts.append((-depth - math.sin(a) * radius, radius - math.cos(a) * radius))
	pts.append((-depth - radius, height))
	verts, faces = [], []
	for y, z in pts:
		verts += [(-half_width, y, z), (half_width, y, z)]
	for i in range(len(pts) - 1):
		faces.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2))
	me = bpy.data.meshes.new("cyc")
	me.from_pydata(verts, [], faces)
	for p in me.polygons:
		p.use_smooth = True
	me.materials.append(material)
	o = bpy.data.objects.new("cyc", me)
	bpy.context.scene.collection.objects.link(o)
	return o


def stage(kind, hover=0.16):
	"""kind: 'studio' (dark seamless floor, the turnaround), 'dusk' (the hero frame), 'alpha' (no set)."""
	sc = bpy.context.scene
	sc.render.engine = 'CYCLES'
	sc.cycles.device = 'CPU'
	sc.cycles.use_denoising = True
	sc.cycles.max_bounces = 6
	sc.cycles.caustics_reflective = False
	sc.cycles.caustics_refractive = False
	sc.view_settings.view_transform = 'AgX'
	sc.view_settings.look = 'AgX - Medium High Contrast'
	sc.render.image_settings.file_format = 'PNG'
	w = bpy.data.worlds.new("world")
	sc.world = w
	w.use_nodes = True
	bg = w.node_tree.nodes["Background"]
	bpy.data.objects["lumi"].location.z = hover
	target = (0, 0, 0.62 + hover)
	if kind == 'studio':
		bg.inputs[0].default_value = (0.012, 0.012, 0.013, 1)
		bg.inputs[1].default_value = 1.0
		floor_mat = bpy.data.materials.new("floor")
		g = Graph(floor_mat)
		g.set("Base Color", (0.012, 0.012, 0.0125))
		g.set("Roughness", 0.9)
		g.set("Specular IOR Level", 0.0)
		cyc(floor_mat)
		area("key", (-2.2, 2.6, 3.0), target, 2.2, 95, srgb("#ffe9cf"))
		area("fill", (2.8, 1.6, 1.2), target, 3.0, 18, srgb("#a9b8d2"))
		area("rim_l", (-2.4, -2.6, 2.2), target, 1.4, 70, srgb("#cfe0ff"))
		area("rim_r", (2.2, -2.8, 2.6), target, 1.4, 55, srgb("#ffd9b0"))
	elif kind in ('dusk', 'alpha'):
		# One warm low key, a cool sky fill, warm bounce from the ground (ART_DIRECTION 5, dusk).
		nt = w.node_tree
		tc = nt.nodes.new("ShaderNodeTexCoord")
		sep = nt.nodes.new("ShaderNodeSeparateXYZ")
		nt.links.new(tc.outputs["Generated"], sep.inputs[0])
		rmp = nt.nodes.new("ShaderNodeValToRGB")
		rmp.color_ramp.elements[0].position = 0.40
		rmp.color_ramp.elements[0].color = (*tuple(c * 0.5 for c in srgb("#6b4a40")), 1)
		rmp.color_ramp.elements[1].position = 0.75
		rmp.color_ramp.elements[1].color = (*srgb("#7f8ea6"), 1)
		mid = rmp.color_ramp.elements.new(0.52)
		mid.color = (*srgb("#cda287"), 1)
		mapr = nt.nodes.new("ShaderNodeMapRange")
		mapr.inputs[1].default_value = -1.0
		mapr.inputs[2].default_value = 1.0
		nt.links.new(sep.outputs[2], mapr.inputs[0])
		nt.links.new(mapr.outputs[0], rmp.inputs[0])
		nt.links.new(rmp.outputs[0], bg.inputs[0])
		bg.inputs[1].default_value = 0.55
		sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN'))
		bpy.context.scene.collection.objects.link(sun)
		sun.data.energy = 4.2
		sun.data.angle = math.radians(3.0)
		sun.data.color = srgb("#ffb070")
		sun.rotation_euler = (Vector((0, 0, 0)) - Vector((-2.6, -1.6, 0.75))).to_track_quat('-Z', 'Y').to_euler()
		front = area("front", (1.6, 3.0, 1.6), target, 3.0, 160, srgb("#ffd7b5"))
		front.visible_glossy = False  # a soft bounce: it must not sit on her visor as a white disc
		area("sky", (2.5, -0.5, 3.0), target, 3.0, 120, srgb("#7f8ea6"))
		sc.render.film_transparent = True
	# Her hover ring lights the ground under her.
	pt = bpy.data.lights.new("hover_glow", 'POINT')
	pt.energy = 2.2
	pt.color = CYAN
	pt.shadow_soft_size = 0.12
	po = bpy.data.objects.new("hover_glow", pt)
	bpy.context.scene.collection.objects.link(po)
	po.location = (0, 0, hover * 0.45)
	if kind != 'studio':
		po.hide_render = True
	return target


def camera(target, az_deg, el_deg, dist, lens=85.0):
	"""az 0 looks at her face; positive az walks the camera round to her left side."""
	cam = bpy.data.objects.get("cam")
	if cam is None:
		cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
		bpy.context.scene.collection.objects.link(cam)
		bpy.context.scene.camera = cam
	cam.data.lens = lens
	a, e = math.radians(az_deg), math.radians(el_deg)
	t = Vector(target)
	pos = t + Vector((-math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e))) * dist
	cam.location = pos
	cam.rotation_euler = (t - pos).to_track_quat('-Z', 'Y').to_euler()
	return cam


def render(path, w, h, samples, scale=100):
	sc = bpy.context.scene
	sc.render.resolution_x = w
	sc.render.resolution_y = h
	sc.render.resolution_percentage = scale
	sc.cycles.samples = samples
	sc.render.filepath = path
	bpy.ops.render.render(write_still=True)
	print("wrote", path, flush=True)


# ---------------------------------------------------------------------------------- jobs
TURN = (("front", 0), ("front_3q", 40), ("side", 90), ("back_3q", 140), ("back", 180), ("back_3q_r", 220), ("side_r", 270), ("front_3q_r", 320))


def job_turn(out, samples, scale, blend=None, only=""):
	"""Eight views on the dark studio floor. The camera stays; Lumi turns, so the light is the same in each."""
	rig = assemble("sheet")
	materials(rig)
	target = stage('studio')
	camera((0, 0, target[2] - 0.05), 0, 7, 4.6, 85)
	if blend:
		save_blend(blend)
	for name, az in TURN:
		if only and name not in only.split(","):
			continue
		rig["root"].rotation_euler.z = math.radians(-az)
		render(os.path.join(out, "turn_%s.png" % name), 900, 1100, samples, scale)
	rig["root"].rotation_euler.z = 0.0


def job_hero(out, samples, scale):
	"""The concept's portrait angle, in dusk light, on the studio floor and as a cut-out."""
	rig = assemble("reach")
	materials(rig)
	target = stage('studio', hover=0.2)
	rig["root"].rotation_euler = Euler((math.radians(-5), math.radians(-9), math.radians(34)))
	camera((0.05, 0, target[2] - 0.02), 0, 4, 4.9, 85)
	render(os.path.join(out, "hero_studio.png"), 1600, 1200, samples, scale)


def job_alpha(out, samples, scale):
	"""Cut-outs with alpha in the film's dusk light, for laying over a plate."""
	for pose, name, az, yaw in (("rest", "alpha_front_3q", 0, -35), ("reach", "alpha_reach", 0, 34), ("rest", "alpha_back_3q", 0, -145), ("rest", "alpha_side", 0, -90)):
		rig = assemble(pose)
		materials(rig)
		target = stage('alpha', hover=0.0)
		rig["root"].rotation_euler.z = math.radians(yaw)
		camera(target, az, 5, 5.2, 85)
		render(os.path.join(out, name + ".png"), 1200, 1200, samples, scale)


def job_sheet(out):
	"""Contact sheets from the turnaround frames: the concept's five views in a row, and all eight."""
	from PIL import Image
	frames = {n: Image.open(os.path.join(out, "turn_%s.png" % n)).convert("RGB") for n, _az in TURN}
	w, h = frames["front"].size
	crop = (int(w * 0.14), int(h * 0.04), int(w * 0.86), int(h * 0.80))
	cw, ch = crop[2] - crop[0], crop[3] - crop[1]
	for name, row in (("turnaround", ("front", "front_3q", "side", "back_3q", "back")), ("turnaround_8", tuple(n for n, _az in TURN))):
		sheet = Image.new("RGB", (cw * len(row), ch))
		for i, n in enumerate(row):
			sheet.paste(frames[n].crop(crop), (i * cw, 0))
		if sheet.width > 3200:
			sheet = sheet.resize((3200, int(ch * 3200 / sheet.width)), Image.LANCZOS)
		sheet.save(os.path.join(out, name + ".jpg"), quality=92)
		print("wrote", name + ".jpg", flush=True)


def save_blend(path):
	os.makedirs(os.path.dirname(path), exist_ok=True)
	bpy.ops.file.pack_all()
	bpy.ops.wm.save_as_mainfile(filepath=path, compress=True)
	print("saved", path, os.path.getsize(path) // 1024, "KB", flush=True)


def main():
	ap = argparse.ArgumentParser()
	ap.add_argument("--views", default="all")
	ap.add_argument("--samples", type=int, default=160)
	ap.add_argument("--scale", type=int, default=100)
	ap.add_argument("--out", default=os.path.join(HERE, "renders"))
	ap.add_argument("--blend", default="")
	ap.add_argument("--only", default="", help="turnaround views to render, comma separated")
	a = ap.parse_args(sys.argv[1:])
	os.makedirs(a.out, exist_ok=True)
	if a.views in ("turn", "all"):
		job_turn(a.out, a.samples, a.scale, a.blend or None, a.only)
		if not a.only:
			job_sheet(a.out)
	if a.views in ("hero", "all"):
		job_hero(a.out, a.samples, a.scale)
	if a.views in ("alpha", "all"):
		job_alpha(a.out, a.samples, a.scale)


if __name__ == "__main__":
	main()
