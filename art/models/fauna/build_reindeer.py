"""Rime's reindeer: a small, stocky, thick-coated island reindeer (about 88 cm at the shoulder), on the
rig, gaits and feet of the roe deer (build_quad.py, whose code it runs), with its own body, coat and antlers and two
actions of its own: "Eating" scrapes the snow away with a forehoof before it feeds, "Lie" folds the legs under it.

Run: blender -b --python art/models/fauna/build_reindeer.py -- [--preview=DIR] [--shots=Idle,Lie]
"""
import bpy
import os
import sys
import json
import math

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.append(HERE)
_path = os.path.join(HERE, "build_quad.py")
# Everything in build_quad but its last lines (they build the four animals of Verdance).
exec(compile(open(_path).read().split("\nSPECS = {")[0], _path, "exec"), globals())
_animate = animate


def spec_reindeer():
	s = {"id": "reindeer", "mat": "FurBaked", "voxel": 0.013, "tris": 5200}
	s["F"] = [V(0.112, 0.40, 0.61), V(0.108, 0.325, 0.48), V(0.100, 0.355, 0.27), V(0.100, 0.352, 0.072), V(0.100, 0.392, 0.006)]
	s["H"] = [V(0.108, -0.335, 0.67), V(0.118, -0.235, 0.50), V(0.104, -0.410, 0.325), V(0.104, -0.382, 0.076), V(0.104, -0.345, 0.006)]
	s["Fr"] = [(0.078, 0.058), (0.050, 0.031), (0.025, 0.023), (0.027, 0.031)]
	s["Hr"] = [(0.105, 0.066), (0.058, 0.031), (0.027, 0.024), (0.027, 0.031)]
	s["spine"] = [V(0, -0.345, 0.74), V(0, -0.05, 0.725), V(0, 0.24, 0.715), V(0, 0.44, 0.725), V(0, 0.68, 0.875), V(0, 0.95, 0.84)]
	s["tail"] = [V(0, -0.485, 0.725), V(0, -0.53, 0.695), V(0, -0.55, 0.655)]
	s["tail_r"] = [0.036, 0.038, 0.022]
	HEAD = V(0, 0.725, 0.925)
	s["HEAD"] = HEAD
	P = [
		fb.ellipsoid((0, 0.26, 0.600), (0.185, 0.27, 0.235)),                     # ribcage, deep and round
		fb.capsule((0, -0.20, 0.625), (0, 0.18, 0.615), 0.186, 0.198),             # barrel under a winter coat
		fb.ellipsoid((0, -0.02, 0.540), (0.168, 0.30, 0.165)),                     # belly
		fb.ellipsoid((0, -0.335, 0.665), (0.165, 0.175, 0.170)),                   # croup, sloping off
		fb.ellipsoid((0, 0.35, 0.765), (0.098, 0.17, 0.085)),                      # the hump of the withers
		fb.capsule((0, 0.38, 0.665), (0, 0.565, 0.790), 0.160, 0.130),             # neck, very thick
		fb.capsule((0, 0.565, 0.790), (0, 0.69, 0.885), 0.130, 0.090),
		fb.ellipsoid((0, 0.505, 0.625), (0.078, 0.125, 0.165), rot=(30, 0, 0)),    # the mane, hanging
		fb.ellipsoid((0, 0.605, 0.730), (0.062, 0.095, 0.110), rot=(38, 0, 0)),
		fb.ellipsoid(HEAD, (0.078, 0.098, 0.082)),
		fb.capsule(HEAD + V(0, 0.05, -0.022), HEAD + V(0, 0.165, -0.072), 0.069, 0.056),
		fb.ellipsoid(HEAD + V(0, 0.182, -0.082), (0.056, 0.045, 0.050)),           # blunt, furred muzzle
		fb.ellipsoid(HEAD + V(0, 0.08, -0.068), (0.042, 0.09, 0.036)),
	]
	for x in (-1, 1):
		P.append(fb.ellipsoid(HEAD + V(0.040 * x, 0.02, -0.028), (0.030, 0.058, 0.042)))
		P.append(fb.ellipsoid(HEAD + V(0.043 * x, 0.045, 0.028), (0.020, 0.028, 0.015)))
		P.append(fb.ellipsoid(V(0.112 * x, 0.375, 0.60), (0.070, 0.115, 0.165), rot=(22, 0, 0)))
		P.append(fb.ellipsoid(V(0.108 * x, -0.295, 0.585), (0.085, 0.150, 0.185), rot=(-25, 0, 0)))
		P.append(fb.ellipsoid(V(0.104 * x, -0.410, 0.325), (0.029, 0.042, 0.042)))
		P.append(fb.ellipsoid(V(0.100 * x, 0.355, 0.27), (0.031, 0.032, 0.038)))
		for y in (0.392, -0.345):  # broad hooves, snowshoes
			P.append(fb.ellipsoid(V(0.102 * x, y - 0.004, 0.022), (0.036, 0.050, 0.024)))
	s["solids"] = P
	s["paw"] = None

	def face(parts):
		for x in (-1, 1):
			ec = HEAD + V(0.0640 * x, 0.052, 0.006)
			e = fb.mesh_obj("Eye%d" % x, fb.ellipsoid(ec, (0.0105, 0.0140, 0.0125), segs=12, rings=8), fb.material("Gloss"))
			fb.colors(e, lambda co, n: asis((0.05, 0.035, 0.025)) + (1,))
			fb.bind_rigid(e, "head")
			parts.append(e)
			eb = HEAD + V(0.052 * x, -0.045, 0.030)  # short rounded ears, carried out to the side
			ear = fb.mesh_obj("Ear%d" % x, ear_bm(eb, eb + V(0.075 * x, -0.035, 0.070), 0.058, 0.26), fb.material("FurBaked"))
			bmesh_turn(ear, eb, -35 * x)

			def earc(co, n, x=x):
				inner = sstep(0.1, 0.6, n.y * 0.77 + n.x * x * 0.64)
				return asis(mixc((0.44, 0.40, 0.36), (0.78, 0.75, 0.70), inner)) + (1,)
			fb.colors(ear, earc)
			fb.bind_rigid(ear, "ear.L" if x > 0 else "ear.R")
			parts.append(ear)
			# Antlers: one long beam sweeping back and out, then up and forward; a brow tine over the
			# face, a second above it, one behind, three fingers at the top. Joined into one bone.
			o = HEAD + V(0, 0, 0)
			k = 1.0 if x > 0 else 0.94  # never two the same
			beam = [(0.034, -0.040, 0.055), (0.072, -0.105, 0.150), (0.135, -0.175, 0.285), (0.178, -0.165, 0.410), (0.182, -0.085, 0.520), (0.160, 0.000, 0.590)]
			rad = [0.0175, 0.0150, 0.0135, 0.0120, 0.0100, 0.0060]
			B = [o + V(p[0] * x, p[1], p[2] * k) for p in beam]
			seg = [(B[i], B[i + 1], rad[i], rad[i + 1]) for i in range(5)]
			seg.append((B[0].lerp(B[1], 0.35), o + V(0.040 * x, 0.060, 0.135), 0.0120, 0.0095))
			seg.append((o + V(0.040 * x, 0.060, 0.135), o + V(0.030 * x, 0.120, 0.205), 0.0095, 0.0050))
			seg.append((o + V(0.040 * x, 0.060, 0.135), o + V(0.046 * x, 0.135, 0.140), 0.0085, 0.0045))
			seg.append((B[1].lerp(B[2], 0.35), o + V(0.120 * x, 0.000, 0.285 * k), 0.0115, 0.0085))
			seg.append((o + V(0.120 * x, 0.000, 0.285 * k), o + V(0.112 * x, 0.062, 0.375 * k), 0.0085, 0.0045))
			seg.append((B[3], o + V(0.200 * x, -0.255, 0.465 * k), 0.0095, 0.0045))
			seg.append((B[4], o + V(0.200 * x, -0.125, 0.640 * k), 0.0085, 0.0045))
			seg.append((B[4].lerp(B[5], 0.55), o + V(0.180 * x, -0.055, 0.675 * k), 0.0080, 0.0042))
			an = fb.skin("Antler%d" % x, [fb.capsule(a, b, ra * 1.12, rb * 1.12, segs=9) for a, b, ra, rb in seg], voxel=0.0055, smooth_repeat=2, ratio=1.0, mat=fb.material("FurBaked"))
			t = sum(len(p.vertices) - 2 for p in an.data.polygons)
			d = an.modifiers.new("dec", 'DECIMATE')
			d.ratio = min(1.0, 620.0 / t)
			bpy.ops.object.modifier_apply(modifier="dec")
			fb.colors(an, lambda co, n: asis(mixc((0.36, 0.30, 0.25), (0.66, 0.61, 0.53), sstep(0.10, 0.62, co.z - HEAD.z))) + (1,))
			fb.bind_rigid(an, "head")
			parts.append(an)
		nose = fb.mesh_obj("Nose", fb.ellipsoid(HEAD + V(0, 0.2215, -0.076), (0.026, 0.010, 0.016), segs=12, rings=8), fb.material("Gloss"))
		fb.colors(nose, lambda co, n: asis((0.12, 0.105, 0.10)) + (1,))
		fb.bind_rigid(nose, "head")
		parts.append(nose)
		return []
	s["face"] = face

	def coat(co, n):
		x, y, z = co.x, co.y, co.z
		brown, dark, cream = (0.365, 0.300, 0.245), (0.245, 0.20, 0.165), (0.80, 0.77, 0.71)
		c = mixc(brown, (0.45, 0.41, 0.365), sstep(0.3, 0.95, n.z) * 0.7)             # frosted along the back
		c = mixc(c, dark, sstep(0.62, 0.52, z) * sstep(0.40, 0.48, z) * 0.45)       # the darker line low on the flank
		c = mixc(c, cream, sstep(0.50, 0.43, z) * sstep(-0.1, -0.7, n.z) * sstep(0.42, 0.3, abs(y)))  # belly
		nk = sstep(0.36, 0.52, y + (0.72 - z) * 0.35)
		c = mixc(c, cream, nk * (0.95 if y < 0.66 else 0.8))                         # cream neck and mane
		rump = sstep(0.21, 0.10, (V(0, y, z) - V(0, -0.52, 0.65)).length)
		c = mixc(c, cream, rump)
		rel = co - HEAD
		if y > 0.62 and z > 0.76:
			f = sstep(-0.03, 0.05, rel.y)
			c = mixc(c, (0.40, 0.35, 0.30), f * 0.9)                                  # grey-brown face
			c = mixc(c, (0.80, 0.77, 0.72), sstep(0.040, 0.022, (V(abs(rel.x), rel.y, rel.z) - V(0.064, 0.052, 0.006)).length) * 0.75)  # eye rings
			c = mixc(c, (0.82, 0.80, 0.76), sstep(0.155, 0.195, rel.y))               # frosted muzzle
		leg = sstep(0.42, 0.32, z)
		c = mixc(c, dark, leg * 0.75)
		c = mixc(c, (0.76, 0.73, 0.68), sstep(0.125, 0.10, z) * sstep(0.045, 0.06, z) * 0.85)  # pale band over the hoof
		c = mixc(c, (0.11, 0.10, 0.095), sstep(0.046, 0.034, z))
		c = tuple(k * (0.93 + 0.14 * fbm(co, 12.0)) for k in c)
		occ = 0.8 + 0.2 * max(0.0, min(1.0, n.z * 0.7 + 0.6))
		return asis(tuple(k * occ for k in c)) + (1,)
	s["color"] = coat
	s["gaits"] = {
		"Walk": {"kind": "walk", "T": 1.12, "S": 0.72, "duty": 0.63, "lift": 0.085, "bob": 0.013, "sway": 0.010, "flexF": 68, "flexH": 40, "nod": 5},
		"Gallop": {"kind": "bound", "T": 0.5, "S": 2.3, "duty": 0.31, "lift": 0.15, "bob": 0.07, "flexF": 105, "flexH": 60},
	}
	s["extra"] = ["Idle"]
	return s


_skin = fb.skin


def shaggy(name, *a, **k):
	o = _skin(name, *a, **k)
	if name == "Body":  # a long winter coat: soft clumps on the trunk and most of all the mane, none on the legs and face
		o.data.update()
		for v in o.data.vertices:
			w = sstep(0.42, 0.52, v.co.z) * sstep(0.68, 0.60, v.co.y)
			mane = sstep(0.36, 0.46, v.co.y) * sstep(0.80, 0.70, v.co.z) * w
			q = Vector((v.co.x * 26, v.co.y * 26, v.co.z * 9))
			v.co += v.normal * (0.006 * w + 0.012 * mane) * noise.noise(q)
	return o


fb.skin = shaggy


def animate(rig, s):
	speeds = _animate(rig, s)
	# Eating (8 s): it scrapes the snow back with a forehoof, three strokes, then feeds in the hole.
	n = 240
	rig.action("Eating", n)
	for f in range(1, n + 2, 2):
		t = (f - 1) / float(n)
		dig = sstep(0.03, 0.10, t) * (1 - sstep(0.34, 0.42, t))
		eat = sstep(0.40, 0.52, t) * (1 - sstep(0.93, 1.0, t)) + sstep(0.93, 1.0, t) * 0.0
		low = max(0.72 * dig, eat, 0.55 * (1 - sstep(0.0, 0.05, t)) + 0.55 * sstep(0.95, 1.0, t))
		crop = math.sin(t * math.tau * 9) * eat
		u = ((t - 0.10) / 0.24 * 3.0) % 1.0 if 0.10 < t < 0.34 else 0.0
		lift = math.sin(math.pi * min(1.0, u / 0.45)) if 0.0 < u < 0.45 else 0.0
		reach = 0.15 * math.cos(math.pi * (u - 0.45) / 0.55) if u >= 0.45 else (-0.15 + 0.30 * ease(u / 0.45) if u > 0 else 0.0)
		reach = (reach if 0.10 < t < 0.34 else 0.0) * dig + 0.03
		feet = planted(rig, {"fL": (V(0, reach, 0.11 * lift * dig), -55.0 * lift * dig, -45.0 * lift * dig), "fR": (V(0, 0.05, 0), 0.0, 0.0)})
		rot = {"hips": (-3 * low, 0, 0), "chest": (-19 * low, 0, 0), "neck": ((-92 + 2.5 * crop) * low, 0, 5 * math.sin(t * math.tau) * eat),
			"head": ((44 - 4 * crop) * low, 0, 0), "ear.L": (0, 0, 16 * dig), "tail0": (14 * dig * math.sin(t * math.tau * 12), 0, 0)}
		rig.key(f, {"rot": rot, "hips": V(0.012 * dig, 0.0, -0.045 * low), "feet": feet})
	rig.done()
	# Lie (6 s, breathing): legs folded under, the head brought round toward the flank.
	n = 180
	rig.action("Lie", n)
	for f in range(1, n + 2, 6):
		br = math.sin((f - 1) / float(n) * math.tau * 2)
		rot = {"hips": (1, 3, 4), "spine": (0, 0, -5), "chest": (0.7 * br, 0, -9), "neck": (-31 + 0.8 * br, 0, -34), "head": (-3, 0, -30), "ear.L": (0, 0, 10), "ear.R": (0, 0, -10)}
		feet = planted(rig, {"fL": (V(-0.01, -0.16, 0.004), -80.0, -80.0), "fR": (V(0.01, -0.135, 0.004), -80.0, -80.0),
			"hL": (V(0.03, 0.17, 0.004), 0.0, 76.0), "hR": (V(0.0, 0.20, 0.004), 0.0, 76.0)})
		rig.key(f, {"rot": rot, "hips": V(0, 0, -0.375 + 0.003 * br), "feet": feet})
	rig.done()
	return speeds


fb.reset()
bpy.context.scene.render.fps = int(FPS)
made = build(spec_reindeer())
if not opt.get("nojson"):
	gaits_path = os.path.join(HERE, "gaits.json")
	all_speeds = json.load(open(gaits_path))
	all_speeds["reindeer"] = made
	json.dump(all_speeds, open(gaits_path, "w"), indent=1, sort_keys=True)
