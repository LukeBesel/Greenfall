"""Anvil's wild goat: a feral billy or nanny (id "anvil_goat", 68 cm at the shoulder, shaggy, dark in
front and pale behind, scimitar horns, a beard) and a kid ("anvil_goat_kid", built at the grown size: the game
draws it smaller). It uses the rig, gaits and exporter of build_quad.py, which is left as it is.

Run: blender -b --python art/models/fauna/build_anvil_goat.py -- [--only=anvil_goat,anvil_goat_kid] [--preview=DIR] [--shots=Idle,Walk]
Writes art/models/fauna/<id>.glb and the goat's lines in gaits.json.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.append(HERE)
_src = open(os.path.join(HERE, "build_quad.py")).read().split("\nSPECS = {")[0]
# A goat's neck is short: it lets its forehand down to crop the grass.
_src = _src.replace('rot = {"chest": (-10, 0, 0), "neck": (-88 + 3 * crop, 0, 6 * math.sin(t * math.tau)), "head": (-20 - 5 * crop, 0, 0), "hips": (-2, 0, 0)}',
	'rot = {"hips": (-9, 0, 0), "chest": (-16, 0, 0), "neck": (-70 + 3 * crop, 0, 6 * math.sin(t * math.tau)), "head": (4 - 5 * crop, 0, 0)}')
exec(compile(_src, os.path.join(HERE, "build_quad.py"), "exec"))
ONLY = opt.get("only", "anvil_goat,anvil_goat_kid").split(",")


def horn_bm(pts, radii, segs=9, sub=5):
	"""A tapering tube through pts (Catmull-Rom) with the growth rings of a horn."""
	P = [pts[0] * 2 - pts[1]] + list(pts) + [pts[-1] * 2 - pts[-2]]
	line = []
	for i in range(1, len(P) - 2):
		for k in range(sub):
			t = k / sub
			a, b, c, d = P[i - 1], P[i], P[i + 1], P[i + 2]
			line.append((0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3),
				radii[i - 1] + (radii[i] - radii[i - 1]) * t))
	line.append((pts[-1], radii[-1]))
	bm = bmesh.new()
	rings = []
	for i, (c, r) in enumerate(line):
		d = (line[min(i + 1, len(line) - 1)][0] - line[max(i - 1, 0)][0]).normalized()
		u = d.cross(V(1, 0, 0)).normalized()
		w = d.cross(u)
		rr = r * (1.07 if i % 2 == 0 and i < len(line) * 0.75 else 0.94)
		rings.append([bm.verts.new(c + (u * math.cos(math.tau * k / segs) * 1.25 + w * math.sin(math.tau * k / segs) * 0.85) * rr) for k in range(segs)])
	for a, b in zip(rings, rings[1:]):
		for k in range(segs):
			bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
	bm.faces.new(rings[-1])
	bm.faces.new(list(reversed(rings[0])))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	return bm


def spec_goat(kid):
	s = {"id": "anvil_goat_kid" if kid else "anvil_goat", "mat": "FurBaked", "voxel": 0.0105, "tris": 3600}
	s["F"] = [V(0.09, 0.27, 0.5), V(0.092, 0.205, 0.39), V(0.088, 0.232, 0.205), V(0.088, 0.228, 0.056), V(0.088, 0.256, 0.004)]
	s["H"] = [V(0.085, -0.27, 0.545), V(0.095, -0.19, 0.4), V(0.086, -0.335, 0.262), V(0.086, -0.314, 0.06), V(0.086, -0.285, 0.004)]
	k = 1.12 if kid else 1.0   # a kid is all knees
	s["Fr"] = [(0.058, 0.05), (0.048, 0.031), (0.0235 * k, 0.0205 * k), (0.0225 * k, 0.027)]
	s["Hr"] = [(0.078, 0.062), (0.056, 0.031), (0.0245 * k, 0.021 * k), (0.0225 * k, 0.027)]
	s["spine"] = [V(0, -0.28, 0.585), V(0, -0.05, 0.59), V(0, 0.17, 0.58), V(0, 0.27, 0.595), V(0, 0.4, 0.74), V(0, 0.59, 0.71)]
	s["tail"] = [V(0, -0.385, 0.605), V(0, -0.418, 0.635), V(0, -0.428, 0.668)]
	s["tail_r"] = [0.03, 0.031, 0.016]
	HEAD = V(0, 0.44, 0.785)
	s["HEAD"] = HEAD
	b = 0.86 if kid else 1.0
	P = []
	P.append(fb.ellipsoid((0, 0.17, 0.475), (0.118 * b, 0.18, 0.155 * b)))                    # ribcage
	P.append(fb.capsule((0, -0.19, 0.5), (0, 0.13, 0.49), 0.118 * b, 0.125 * b))
	P.append(fb.ellipsoid((0, -0.05, 0.452), (0.132 * b, 0.2, 0.125 * b)))                    # a goat's round belly
	P.append(fb.ellipsoid((0, -0.29, 0.54), (0.1, 0.115, 0.105)))                             # croup
	P.append(fb.ellipsoid((0, 0.235, 0.605), (0.05, 0.1, 0.05)))                              # withers
	P.append(fb.capsule((0, 0.27, 0.555), (0, 0.345, 0.655), 0.1, 0.082))                     # neck
	P.append(fb.capsule((0, 0.345, 0.655), (0, 0.415, 0.755), 0.082, 0.06))
	P.append(fb.ellipsoid(HEAD, (0.054, 0.07, 0.057)))                                        # skull
	mz = 0.115 if kid else 0.15
	P.append(fb.capsule(HEAD + V(0, 0.035, -0.012), HEAD + V(0, mz, -0.075), 0.047, 0.032))   # long straight face
	P.append(fb.ellipsoid(HEAD + V(0, 0.07, -0.062), (0.026, 0.06, 0.022)))                   # jaw
	if not kid:  # the winter coat: a mane down the throat, a fringe under the ribs and over the thighs
		P.append(fb.capsule((0, 0.35, 0.6), (0, 0.3, 0.4), 0.055, 0.06))
		P.append(fb.capsule((0, 0.2, 0.335), (0, -0.16, 0.345), 0.075, 0.066))
		for x in (-1, 1):
			P.append(fb.ellipsoid(V(0.075 * x, -0.255, 0.4), (0.05, 0.085, 0.12), rot=(-14, 0, 0)))   # breeches
			P.append(fb.ellipsoid(V(0.08 * x, 0.235, 0.4), (0.042, 0.062, 0.1), rot=(8, 0, 0)))
	for x in (-1, 1):
		P.append(fb.ellipsoid(HEAD + V(0.031 * x, 0.015, -0.022), (0.02, 0.04, 0.03)))
		P.append(fb.ellipsoid(HEAD + V(0.032 * x, 0.034, 0.018), (0.016, 0.022, 0.012)))
		P.append(fb.ellipsoid(V(0.09 * x, 0.25, 0.485), (0.044, 0.08, 0.125), rot=(20, 0, 0)))
		P.append(fb.ellipsoid(V(0.082 * x, -0.25, 0.465), (0.055, 0.105, 0.14), rot=(-24, 0, 0)))
		P.append(fb.ellipsoid(V(0.086 * x, -0.335, 0.262), (0.022, 0.03, 0.03)))
		P.append(fb.ellipsoid(V(0.088 * x, 0.232, 0.205), (0.024, 0.024, 0.028)))
	s["solids"] = P
	s["paw"] = None

	def face(parts):
		for x in (-1, 1):
			ec = HEAD + V(0.0375 * x, 0.04, 0.008)
			e = fb.mesh_obj("Eye%d" % x, fb.ellipsoid(ec, (0.0085, 0.0115, 0.0095), segs=12, rings=8), fb.material("Gloss"))
			fb.colors(e, lambda co, n: asis((0.16, 0.11, 0.05)) + (1,))
			fb.bind_rigid(e, "head")
			parts.append(e)
			# Ears: 11 cm, held out sideways and a little down.
			eb = HEAD + V(0.036 * x, -0.03, 0.012)
			tip = eb + V(0.095 * x, 0.0, -0.012)
			bm = fb.ellipsoid((eb + tip) * 0.5, (0.058, 0.022, 0.024), rot=(0, 7 * x, 0), segs=14, rings=8)
			bmesh.ops.scale(bm, vec=(1.0, 0.4, 1.0), space=Matrix.Translation(-eb), verts=bm.verts)
			ear = fb.mesh_obj("Ear%d" % x, bm, fb.material("FurBaked"))
			fb.colors(ear, lambda co, n: asis(mixc((0.3, 0.24, 0.2), (0.62, 0.52, 0.44), sstep(0.2, 0.7, n.y))) + (1,))
			fb.bind_rigid(ear, "ear.L" if x > 0 else "ear.R")
			activate_smooth(ear)
			parts.append(ear)
			a0 = HEAD + V(0.019 * x, -0.006, 0.036)
			if kid:
				hb = horn_bm([a0, a0 + V(0.004 * x, -0.012, 0.03), a0 + V(0.007 * x, -0.03, 0.052)], [0.0105, 0.008, 0.003], sub=2)
			else:
				# Scimitars: up from the brow, back over the neck and a little apart, 40 cm round the curve.
				hb = horn_bm([a0, a0 + V(0.014 * x, -0.018, 0.09), a0 + V(0.034 * x, -0.082, 0.165), a0 + V(0.062 * x, -0.178, 0.178), a0 + V(0.09 * x, -0.258, 0.132)],
					[0.0215, 0.0195, 0.0155, 0.0105, 0.0035])
			h = fb.mesh_obj("Horn%d" % x, hb, fb.material("FurBaked"))
			fb.colors(h, lambda co, n, z0=a0: asis(mixc((0.24, 0.205, 0.175), (0.46, 0.41, 0.34), sstep(0.02, 0.24, (co - z0).length)) if not kid else (0.34, 0.29, 0.24)) + (1,))
			fb.bind_rigid(h, "head")
			activate_smooth(h)
			parts.append(h)
		if not kid:
			bt = HEAD + V(0, 0.105, -0.088)
			bm = fb.capsule(bt + V(0, 0, 0.01), bt + V(0, -0.02, -0.12), 0.024, 0.005, segs=9)
			fb.merge_bm(bm, fb.capsule(bt + V(0, -0.028, 0.01), bt + V(0, -0.036, -0.075), 0.02, 0.006, segs=8))
			bd = fb.mesh_obj("Beard", bm, fb.material("FurBaked"))
			fb.colors(bd, lambda co, n: asis((0.27, 0.225, 0.19)) + (1,))
			fb.bind_rigid(bd, "head")
			activate_smooth(bd)
			parts.append(bd)
		nose = fb.mesh_obj("Nose", fb.ellipsoid(HEAD + V(0, mz + 0.022, -0.074), (0.016, 0.007, 0.011), segs=12, rings=8), fb.material("Gloss"))
		fb.colors(nose, lambda co, n: asis((0.09, 0.075, 0.07)) + (1,))
		fb.bind_rigid(nose, "head")
		parts.append(nose)
		return []
	s["face"] = face
	H = s["H"]

	def coat(co, n):
		x, y, z = co.x, co.y, co.z
		dark, pale = (0.27, 0.19, 0.135), (0.7, 0.61, 0.47)
		if kid:
			dark, pale = (0.42, 0.28, 0.18), (0.62, 0.48, 0.33)
		edge = 0.04 + 0.09 * fbm(co, 7.0) - 0.12 * (z - 0.5)
		c = mixc(pale, dark, sstep(edge - 0.05, edge + 0.05, y))                              # dark fore, pale behind
		c = mixc(c, dark, sstep(0.022, 0.01, abs(x)) * sstep(0.5, 0.56, z) * sstep(0.3, 0.8, n.z))  # the eel stripe
		c = mixc(c, (0.5, 0.45, 0.38), sstep(-0.35, -0.8, n.z) * sstep(0.3, 0.4, z) * sstep(0.3, 0.15, y) * 0.6)
		if z < 0.36:                                                                          # legs: dark in front, pale behind and at the hock
			c = mixc(c, mixc((0.62, 0.56, 0.47), (0.17, 0.14, 0.12), sstep(-0.35, 0.45, n.y)), sstep(0.36, 0.26, z))
		rel = co - HEAD
		if y > 0.4 and z > 0.66:
			c = mixc(c, (0.6, 0.54, 0.45), sstep(0.012, 0.006, abs(abs(x) - 0.026)) * sstep(-0.02, 0.0, rel.z + 0.055 * sstep(0.03, 0.12, rel.y)) * sstep(0.02, 0.05, rel.y) * 0.8)  # a pale line past each eye
			c = mixc(c, (0.63, 0.57, 0.49), sstep(mz - 0.035, mz + 0.005, rel.y) * 0.9)       # pale muzzle
		if z < 0.045:
			c = mixc(c, (0.1, 0.085, 0.08), sstep(0.045, 0.03, z))
		# Long hair: broken streaks running down the flank.
		streak = noise.noise(V(x * 30.0, y * 75.0, z * 11.0))
		c = tuple(q * (0.95 + (0.0 if kid else 0.17) * streak + 0.06 * fbm(co, 14.0)) for q in c)
		occ = 0.78 + 0.22 * max(0.0, min(1.0, n.z * 0.7 + 0.6))
		return asis(tuple(max(0.0, q * occ) for q in c)) + (1,)
	s["color"] = coat
	s["gaits"] = {
		"Walk": {"kind": "walk", "T": 0.94, "S": 0.54, "duty": 0.62, "lift": 0.06, "bob": 0.01, "sway": 0.008, "flexF": 65, "flexH": 40, "nod": 4},
		"Gallop": {"kind": "bound", "T": 0.44, "S": 1.9, "duty": 0.3, "lift": 0.13, "bob": 0.09, "flexF": 105, "flexH": 60},
	}
	s["extra"] = ["Idle", "Eating"]
	return s


gaits_path = os.path.join(HERE, "gaits.json")
all_speeds = json.load(open(gaits_path))
for sid in ONLY:
	fb.reset()
	bpy.context.scene.render.fps = int(FPS)
	all_speeds[sid] = build(spec_goat(sid.endswith("kid")))
json.dump(all_speeds, open(gaits_path, "w"), indent=1, sort_keys=True)
print("[goat] gaits", all_speeds)
