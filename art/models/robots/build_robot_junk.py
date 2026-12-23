# The old-garbage parts a robot wears at its first upgrade level (Mk I, "salvage").
#   blender -b --python art/models/robots/build_robot_junk.py
# Reads the art team's parts in assets/helpers/*.glb, dents them, takes covers off and adds scrap
# picked up off the street, and writes them under `<part>_salvage` to assets/helpers/worker_junk.glb
# and worker_junk_mid.glb (the lighter bodies). RobotVisual uses a part of that name by itself.
# The pieces keep the crew's one texture set and "Forge" material: a tint in the vertex colour turns
# a texture cell into rust, wood or another machine's old paint, so scrap costs no extra draw.
# Blender axes: X right, +Y is the robot's front, Z up. A part's origin is its pivot in the game.
import json
import math
import os
import random
import struct

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
HELPERS = os.path.join(ROOT, "assets", "helpers")

# Cells of crew_color.png (column, row from the top).
STEEL, GREY, SLATE, RUBBER, WHITE, PLATE, VENT, LACQUER = (0, 0), (1, 0), (3, 0), (0, 1), (2, 2), (1, 3), (2, 3), (0, 3)
CREAM = (3, 1)
HAZARD = (2, 1)
# Tints, multiplied with the cell (linear).
RUST = (0.23, 0.105, 0.05)
RUST_DARK = (0.12, 0.045, 0.02)
WOOD = (0.36, 0.25, 0.15)
WOOD_GREY = (0.33, 0.29, 0.24)
FRIDGE = (0.62, 0.6, 0.5)
TEAL = (0.12, 0.33, 0.33)
RED = (0.42, 0.06, 0.04)
BARE = (0.75, 0.72, 0.68)
BLACK = (0.02, 0.018, 0.016)
ROPE = (0.5, 0.41, 0.27)
RAG = (0.32, 0.15, 0.12)
CANVAS = (0.4, 0.36, 0.26)
TIN = (0.36, 0.28, 0.225) # rusty sheet: on the matt CREAM cell, bare steel reads black in the shade
PLAIN = (1.0, 1.0, 1.0)


class Part:
	"""One output mesh: an art team part (or nothing) plus scrap."""

	def __init__(self, name, source=None, low=False):
		self.name, self.low = name, low
		self.rng = random.Random(name.replace("_mid", ""))
		self.bm = bmesh.new()
		self.mats = []
		self.xf = Matrix.Identity(4)  # where the next pieces of scrap go
		if source is not None:
			self.bm.from_mesh(source.data)
			self.mats = [m.name for m in source.data.materials]
			bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
		self.uv = self.bm.loops.layers.uv.verify()
		self.col = self.bm.loops.layers.color.get("Col") or self.bm.loops.layers.color.new("Col")
		if "Forge" not in self.mats:
			self.mats.append("Forge")
		self.forge = self.mats.index("Forge")
		self.bvh = BVHTree.FromBMesh(self.bm) if source is not None else None

	# --- the part as it was ---

	def islands(self):
		seen = set()
		for first in list(self.bm.faces):
			if first in seen:
				continue
			stack, faces = [first], []
			seen.add(first)
			while stack:
				f = stack.pop()
				faces.append(f)
				for e in f.edges:
					for g in e.link_faces:
						if g not in seen:
							seen.add(g)
							stack.append(g)
			verts = list({v for f in faces for v in f.verts})
			lo = Vector([min(v.co[i] for v in verts) for i in range(3)])
			hi = Vector([max(v.co[i] for v in verts) for i in range(3)])
			yield faces, verts, lo, hi

	def inside(self, lo, hi, mat=None):
		"""The loose pieces that lie wholly in a box."""
		out = []
		for faces, verts, a, b in self.islands():
			if all(a[i] >= lo[i] and b[i] <= hi[i] for i in range(3)) and (mat is None or self.mats[faces[0].material_index] == mat):
				out.append((faces, verts))
		return out

	def drop(self, lo, hi, mat=None):
		for faces, verts in self.inside(lo, hi, mat):
			bmesh.ops.delete(self.bm, geom=verts, context='VERTS')

	def knock(self, lo, hi, about, angles, by=(0, 0, 0), mat=None):
		"""Loose pieces hang crooked: turned by `angles` (degrees) about a point, then shifted."""
		r = Matrix.Rotation(math.radians(angles[2]), 3, 'Z') @ Matrix.Rotation(math.radians(angles[1]), 3, 'Y') @ Matrix.Rotation(math.radians(angles[0]), 3, 'X')
		for faces, verts in self.inside(lo, hi, mat):
			for v in verts:
				v.co = Vector(about) + r @ (v.co - Vector(about)) + Vector(by)

	def dent(self, at, radius, push, fine=0.06):
		"""A blow: everything near `at` moves by `push`, most in the middle."""
		at, push = Vector(at), Vector(push)
		if not self.low:
			for _ in range(2):
				es = [e for e in self.bm.edges if e.calc_length() > fine and (e.verts[0].co.lerp(e.verts[1].co, 0.5) - at).length < radius * 1.15
					and self.mats[e.link_faces[0].material_index] != "Forge"] if self.bm.edges else []
				if es:
					bmesh.ops.subdivide_edges(self.bm, edges=es, cuts=1, use_grid_fill=False)
		for v in self.bm.verts:
			d = (v.co - at).length / radius
			if d < 1.0:
				v.co += push * (1.0 - d * d) ** 2

	def warp(self, fn):
		for v in self.bm.verts:
			v.co = Vector(fn(v.co))

	# --- scrap ---

	def add(self, verts, faces, cell, tint, rust=0.35, scale=2.2, smooth=False, vary=0.12):
		"""Faces with box-projected texture in one cell. `rust` browns the low and outer corners."""
		vs = [self.bm.verts.new(self.xf @ Vector(v)) for v in verts]
		ox, oy = self.rng.uniform(0.05, 0.5), self.rng.uniform(0.05, 0.5)
		shade = 1.0 + self.rng.uniform(-vary, vary)
		lo = Vector([min(v.co[i] for v in vs) for i in range(3)])
		stain = [min(1.0, max(0.0, rust * self.rng.uniform(0.2, 1.8))) for _ in vs]
		index = {v: i for i, v in enumerate(vs)}
		out = []
		for f in faces:
			try:
				face = self.bm.faces.new([vs[i] for i in f])
			except ValueError:
				continue
			face.material_index = self.forge
			face.smooth = smooth
			face.normal_update()
			n = face.normal
			ax = max(range(3), key=lambda i: abs(n[i]))
			u_ax, v_ax = [(1, 2), (0, 2), (0, 1)][ax]
			for loop in face.loops:
				p = loop.vert.co - lo
				u = 0.04 + (ox + p[u_ax] * scale) % 0.92 if max(p) * scale > 0.45 else 0.04 + ox + p[u_ax] * scale
				v = 0.04 + (oy + p[v_ax] * scale) % 0.92 if max(p) * scale > 0.45 else 0.04 + oy + p[v_ax] * scale
				loop[self.uv].uv = ((cell[0] + min(u, 0.96)) / 4.0, 1.0 - (cell[1] + min(v, 0.96)) / 4.0)
				s = stain[index[loop.vert]]
				c = [(tint[k] * (1 - s) + RUST[k] * s) * shade for k in range(3)]
				loop[self.col] = (*[max(0.0, min(1.0, x)) ** (1 / 2.2) for x in c], 1.0)
			out.append(face)
		bmesh.ops.recalc_face_normals(self.bm, faces=out)
		return vs

	def box(self, size, frame, cell, tint, rust=0.35, twist=0.0, chamfer=0.0):
		"""A board or plate. `frame` places it; `twist` warps one end."""
		x, y, z = size[0] / 2, size[1] / 2, size[2] / 2
		vs = []
		for sz in (-1, 1):
			c = chamfer if not self.low else 0.0
			ring = [(-x + c, -y), (x - c, -y), (x, -y + c), (x, y - c), (x - c, y), (-x + c, y), (-x, y - c), (-x, -y + c)] if c > 0 else [(-x, -y), (x, -y), (x, y), (-x, y)]
			for (a, b) in ring:
				vs.append(frame @ Vector((a, b, sz * z + twist * a * b / max(x * y, 1e-6))))
		n = len(vs) // 2
		faces = [list(range(n))[::-1], list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
		return self.add(vs, faces, cell, tint, rust)

	def tube(self, points, radius, cell, tint, rust=0.35, sides=8, caps=True):
		"""A pipe, hose or wire through `points`; `radius` may be one per point."""
		if self.low:
			sides = max(3, sides // 2)
		pts = [Vector(p) for p in points]
		rs = radius if isinstance(radius, (list, tuple)) else [radius] * len(pts)
		vs, up = [], None
		for i, p in enumerate(pts):
			t = ((pts[min(i + 1, len(pts) - 1)] - p).normalized() + (p - pts[max(i - 1, 0)]).normalized()).normalized()
			if up is None:
				up = t.orthogonal().normalized()
			up = (up - t * up.dot(t)).normalized()
			side = t.cross(up)
			for k in range(sides):
				a = 2 * math.pi * k / sides
				vs.append(p + (up * math.cos(a) + side * math.sin(a)) * rs[i])
		faces = [[i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k]
			for i in range(len(pts) - 1) for k in range(sides)]
		if caps:
			faces += [list(range(sides))[::-1], list(range((len(pts) - 1) * sides, len(pts) * sides))]
		return self.add(vs, faces, cell, tint, rust, smooth=True)

	def can(self, a, b, radius, wall, cell, tint, rust=0.4, sides=12):
		"""An open tin or pipe end from a to b, seen from inside too."""
		if self.low:
			sides = 7
		a, b = Vector(a), Vector(b)
		t = (b - a).normalized()
		u = t.orthogonal().normalized()
		w = t.cross(u)
		vs = [c + (u * math.cos(2 * math.pi * k / sides) + w * math.sin(2 * math.pi * k / sides)) * r
			for (c, r) in ((a, radius), (b, radius), (b, radius - wall), (a, radius - wall)) for k in range(sides)]
		self.add(vs, [[g * sides + k, g * sides + (k + 1) % sides, (g + 1) % 4 * sides + (k + 1) % sides, (g + 1) % 4 * sides + k] for g in range(4) for k in range(sides)], cell, tint, rust, smooth=True)

	def wrap(self, a, b, radius, turns, wire, cell, tint):
		"""Wire or rope wound round the line a-b."""
		a, b = Vector(a), Vector(b)
		if self.low:  # a plain band
			self.tube([a, b], radius + wire, cell, tint, 0.2, sides=12, caps=False)
			return
		t = (b - a).normalized()
		u = t.orthogonal().normalized()
		w = t.cross(u)
		steps = 8 * turns
		pts = [a.lerp(b, i / steps) + (u * math.cos(2 * math.pi * i * turns / steps) + w * math.sin(2 * math.pi * i * turns / steps)) * radius for i in range(steps + 1)]
		self.tube(pts, wire, cell, tint, 0.2, sides=4)

	def rivet(self, at, normal, r=0.009, tint=BARE):
		if self.low:
			return
		n = Vector(normal).normalized()
		q = n.to_track_quat('Z', 'Y').to_matrix()
		ring = [(math.cos(a) * r, math.sin(a) * r) for a in [k * math.pi / 2 for k in range(4)]]
		vs = [Vector(at) + q @ Vector((x, y, -0.002)) for x, y in ring] + [Vector(at) + q @ Vector((x * 0.6, y * 0.6, r * 0.6)) for x, y in ring]
		self.add(vs, [list(range(4, 8))] + [[k, (k + 1) % 4, 4 + (k + 1) % 4, 4 + k] for k in range(4)], GREY, tint, 0.45)

	def hit(self, origin, direction):
		p, n, _i, _d = self.bvh.ray_cast(Vector(origin), Vector(direction).normalized())
		return (p, n) if p is not None else (Vector(origin), -Vector(direction).normalized())

	def patch(self, at, normal, size, turn, cell, tint, rust=0.35, lift=0.004, thick=0.007, rivets=4, twist=0.004):
		"""A sheet riveted flat onto the shell."""
		n = Vector(normal).normalized()
		up = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((0, 1, 0))
		x = up.cross(n).normalized()
		y = n.cross(x)
		c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
		x, y = x * c + y * s, y * c - x * s
		f = Matrix((x, y, n)).transposed().to_4x4()
		f.translation = Vector(at) + n * (lift + thick / 2)
		self.box((size[0], size[1], thick), f, cell, tint, rust, twist, chamfer=0.012)
		k = [(-1, -1), (1, -1), (1, 1), (-1, 1), (0, -1), (0, 1)][:rivets]
		for (a, b) in k:
			self.rivet(f @ Vector((a * (size[0] / 2 - 0.016), b * (size[1] / 2 - 0.016), thick / 2)), n)
		return f

	def weld(self, a, b, normal, width=0.008):
		"""A lumpy bead of weld."""
		if self.low:
			return
		a, b, n = Vector(a), Vector(b), Vector(normal).normalized()
		count = max(3, int((b - a).length / 0.022))
		pts = [a.lerp(b, i / count) + n * 0.001 + (b - a).normalized().cross(n) * self.rng.uniform(-0.003, 0.003) for i in range(count + 1)]
		self.tube(pts, [width * self.rng.uniform(0.6, 1.1) for _ in pts], GREY, (0.3, 0.26, 0.24), 0.3, sides=5)

	def mesh(self, collection):
		me = bpy.data.meshes.new(self.name)
		bmesh.ops.triangulate(self.bm, faces=self.bm.faces)
		bmesh.ops.dissolve_degenerate(self.bm, edges=self.bm.edges, dist=1e-6)
		for f in self.bm.faces:
			if f.material_index != self.forge:
				f.smooth = True
		self.bm.to_mesh(me)
		me.color_attributes.active_color_index = me.color_attributes.find("Col")
		me.color_attributes.render_color_index = me.color_attributes.active_color_index
		for m in self.mats:
			me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
		if hasattr(me, "use_auto_smooth"):  # before Blender 4.1
			me.use_auto_smooth = True
			me.auto_smooth_angle = math.radians(38)
		else:
			me.set_sharp_from_angle(angle=math.radians(38))
		ob = bpy.data.objects.new(self.name, me)
		collection.objects.link(ob)
		return ob


def frame(at, angles=(0, 0, 0)):
	r = [math.radians(a) for a in angles]
	return Matrix.Translation(Vector(at)) @ Matrix.Rotation(r[2], 4, 'Z') @ Matrix.Rotation(r[1], 4, 'Y') @ Matrix.Rotation(r[0], 4, 'X')


def stovepipe(p, foot, out, top, lean=0.02):
	"""A kinked exhaust with a rain hat, from `foot` on the shell out by `out` and up to `top`."""
	f, o = Vector(foot), Vector(foot) + Vector(out)
	h = top - o.z
	p.tube([f, o, o + Vector((-0.005, -0.005, h * 0.42)), o + Vector((lean, 0, h * 0.66)), o + Vector((lean, -0.01, h))],
		[0.036, 0.038, 0.037, 0.034, 0.04], CREAM, TIN, 0.5, sides=10)
	c = o + Vector((lean, -0.01, h + 0.025))
	p.tube([c, c + Vector((0.012, 0.002, 0.02)), c + Vector((0.022, 0.004, 0.043))], [0.062, 0.05, 0.004], CREAM, RUST, 0.4, sides=10)
	if not p.low:
		for s in (-0.036, 0.034):
			p.tube([c + Vector((s, 0, -0.035)), c + Vector((s + 0.004, 0.002, 0.012))], 0.004, GREY, BARE, 0.3, sides=4)
	p.wrap(o + Vector((-0.003, -0.003, h * 0.2)), o + Vector((-0.003, -0.003, h * 0.27)), 0.041, 2, 0.005, GREY, BARE)


def boards(p, half, front, back, z, sides=True, high=True):
	"""Pallet wood wired round the top of a hopper so it holds more."""
	mid, long = (front + back) / 2, front - back
	if sides:
		p.box((0.016, long, 0.085), frame((-half, mid, z), (1.5, -5, 1)), CREAM, WOOD, 0.15, 0.003)
		p.box((0.016, long * 0.87, 0.08), frame((half, mid - long * 0.04, z - 0.004), (-3, 6, -1)), CREAM, WOOD_GREY, 0.15, 0.004)
	p.box((half * 2.06, 0.016, 0.09), frame((0, back - 0.004, z + 0.004), (4, 3, 0)), CREAM, WOOD_GREY, 0.15, 0.003)
	if high:
		p.box((half * 1.65, 0.014, 0.06), frame((half * 0.12, back - 0.012, z + 0.086), (6, -4, 0)), CREAM, WOOD, 0.15, 0.003)
	for s in (-1, 1):
		p.box((0.03, 0.03, 0.17), frame((s * (half - 0.018), back + 0.005, z + 0.02), (3, -2, 6)), CREAM, WOOD, 0.2)


def bumper(p, at, width, height=0.085):
	"""A scaffold board roped on, not quite level."""
	x, y, z = at
	p.box((width, 0.028, height), frame((x + 0.015, y, z), (0, 4.5, 1)), CREAM, WOOD_GREY, 0.12, 0.003)
	for bx in (-width * 0.3, width * 0.3):
		p.wrap((x + bx - 0.02, y, z), (x + bx + 0.02, y, z - bx * 0.08), height * 0.6, 3, 0.007, CREAM, ROPE)


# ---------------------------------------------------------------------------------------- Scoopie's crew

def sc_body(p, kit=""):
	"""Scoopie's shell and the same one with a job's fittings on it."""
	# Gone: the right back mudguard, the left cheek vent, the engine cover's bars on one side.
	p.drop((0.28, -0.5, 0.2), (0.44, -0.12, 0.4))
	p.drop((-0.31, 0.12, 0.45), (-0.27, 0.25, 0.61))
	# Hanging loose: the other mudguard, the left front louvre and a headlight ring.
	p.knock((-0.43, -0.5, 0.2), (-0.28, -0.12, 0.4), (-0.3, -0.2, 0.36), (7, -13, 5))
	p.knock((-0.2, 0.27, 0.44), (-0.09, 0.33, 0.57), (-0.19, 0.3, 0.55), (0, 16, 0), (0, 0.004, -0.006))
	# Blows: the front corner, the cheek, the brow and the back. (Drip carries the most fittings: coarser.)
	fine = 0.1 if kit == "drip" else 0.06
	p.dent((0.29, 0.27, 0.6), 0.2, (-0.06, -0.055, -0.02), fine)
	p.dent((-0.31, 0.02, 0.4), 0.17, (0.045, 0, 0), fine)
	p.dent((-0.12, 0.3, 0.36), 0.13, (0, -0.04, 0), fine)
	p.dent((0.24, -0.4, 0.62), 0.17, (-0.04, 0.05, -0.02), fine)
	p.dent((-0.23, -0.2, 0.7), 0.12, (0.03, 0, -0.02), fine)
	# Where the cheek vent was: a torn black hole with wires.
	at, n = Vector((-0.292, 0.185, 0.53)), Vector((-1, 0, 0))
	p.patch(at, n, (0.105, 0.13), 4, LACQUER, BLACK, 0.05, lift=-0.002, thick=0.006, rivets=0, twist=0)
	for (y, z, a) in ((0.135, 0.55, -20), (0.225, 0.5, 14), (0.18, 0.6, 80)):
		p.box((0.012, 0.03, 0.05), frame((-0.303, y, z), (0, 35 if a < 50 else -25, 0)), GREY, RUST, 0.6)
	if not p.low:
		for k, tint in enumerate((RED, TEAL, (0.5, 0.35, 0.05))):
			y = 0.16 + k * 0.022
			p.tube([(-0.29, y, 0.55), (-0.33, y + 0.004, 0.535 - k * 0.01), (-0.332, y + 0.01, 0.48 - k * 0.02), (-0.318, y + 0.018, 0.455 - k * 0.018)], 0.0045, WHITE, tint, 0.05, sides=5)
	# A fridge door's corner over the right side, a road sign on the other.
	p.patch((0.297, -0.2, 0.585), (1, 0, 0.03), (0.23, 0.15), -8, CREAM, FRIDGE, 0.3, rivets=6)
	p.patch((-0.295, -0.2, 0.61), (-1, 0, 0.03), (0.17, 0.1), 11, HAZARD, (0.75, 0.7, 0.6), 0.25)
	# A tin can wired on as a headlight hood.
	p.can((0.2, 0.285, 0.34), (0.204, 0.375, 0.33), 0.054, 0.005, CREAM, (0.5, 0.44, 0.38), 0.45)
	if kit in ("", "finder", "drip"):
		stovepipe(p, (-0.215, -0.35, 0.47), (-0.04, -0.13, 0.08), 0.9)
	boards(p, 0.243, 0.11 if kit != "multibot" else 0.02, -0.348, 0.735, kit != "multibot", kit in ("", "finder"))
	bumper(p, (0, -0.515, 0.235), 0.68)
	if kit in ("seedling", "finder", "multibot"):
		# The job's neat brackets and gauges are not on it yet: string and kitchen things hold it.
		p.drop((-0.33, -0.52, 0.665), (0.33, -0.14, 1.4), "Forge")
		KITS[kit](p)


def seedling_kit(p):
	x, y = -0.07, -0.34
	for z in (0.7, 0.745, 0.785):  # a milk crate under the bucket
		for s in (-1, 1):
			p.box((0.25, 0.012, 0.026), frame((x, y + s * 0.12, z), (0, s, 0)), WHITE, TEAL, 0.15)
			p.box((0.012, 0.25, 0.026), frame((x + s * 0.12, y, z), (s, 0, 0)), WHITE, TEAL, 0.15)
	p.box((0.15, 0.005, 0.075), frame((x, y - 0.128, 0.93), (-4, 3, 0)), CREAM, (0.55, 0.42, 0.26), 0.1)  # cardboard label
	if not p.low:
		arc = [(x - 0.125, y, 1.0), (x - 0.15, y - 0.05, 0.94), (x - 0.12, y - 0.13, 0.86), (x, y - 0.155, 0.825), (x + 0.12, y - 0.13, 0.86), (x + 0.15, y - 0.05, 0.94), (x + 0.125, y, 1.0)]
		p.tube(arc, 0.004, GREY, BARE, 0.4, sides=5)
	for a, h in ((-2.2, 0.09), (-1.75, 0.045), (-0.9, 0.12), (0.4, 0.07), (2.4, 0.1)):  # what was in it ran down
		p.box((0.03, 0.005, h), frame((x + math.cos(a) * 0.128, y + math.sin(a) * 0.128, 1.055 - h / 2), (0, 0, math.degrees(a) + 90)), WHITE, (0.55, 0.12, 0.05), 0.0, 0, 0.01)


def finder_kit(p):
	y = -0.32
	p.can((0, y, 0.68), (0.004, y, 0.8), 0.075, 0.006, CREAM, (0.42, 0.36, 0.3), 0.4)
	p.wrap((0, y, 0.86), (0.002, y, 0.9), 0.042, 3, 0.006, WHITE, (0.1, 0.1, 0.1))
	for (a, b) in ((-0.21, -0.32), (0.21, -0.32), (-0.2, -0.05), (0.2, -0.07)):  # guy strings
		p.tube([(a * 0.32, y + (b - y) * 0.2, 1.05), (a, b, 0.76)], 0.0035, CREAM, ROPE, 0.0, sides=4)
	p.box((0.17, 0.055, 0.1), frame((0.03, -0.385, 0.83), (0, 5, 4)), WHITE, RED, 0.2, 0, 0.012)  # a transistor radio
	p.box((0.075, 0.006, 0.075), frame((-0.008, -0.415, 0.833), (0, 5, 4)), VENT, PLAIN, 0.1)
	p.tube([(0.075, -0.413, 0.84), (0.076, -0.424, 0.84)], 0.02, STEEL, BARE, 0.2, sides=10)
	p.tube([(0.1, -0.385, 0.87), (0.17, -0.40, 1.02)], 0.003, STEEL, BARE, 0.2, sides=4)


def multibot_kit(p):
	y = -0.36
	for x in (-0.13, 0.13):
		p.wrap((x, y, 0.75), (x, y, 0.79), 0.024, 3, 0.007, CREAM, ROPE)
		p.box((0.07, 0.07, 0.02), frame((x, y, 0.705), (0, 0, 12)), CREAM, WOOD, 0.2)
	p.tube([(-0.13, y, 0.72), (0.13, y, 0.87)], 0.008, CREAM, TIN, 0.4, sides=6)
	# A price tag from the shop, still on, and an old teddy's bandage of tape round the bottle.
	p.box((0.17, 0.005, 0.06), frame((0.0, y - 0.112, 0.855), (3, -5, 0)), CREAM, (0.55, 0.42, 0.26), 0.1)
	p.wrap((-0.03, y, 0.965), (0.0, y, 0.965), 0.054, 2, 0.006, WHITE, (0.35, 0.34, 0.3))


KITS = {"seedling": seedling_kit, "finder": finder_kit, "multibot": multibot_kit}


def paint_bucket(p):
	"""Instead of the seed drum."""
	seg = 10 if p.low else 18
	prof = [(0.098, -0.14), (0.108, -0.06), (0.112, -0.055), (0.112, -0.045), (0.11, -0.04), (0.121, 0.09), (0.131, 0.1), (0.131, 0.12), (0.126, 0.136)]
	if p.low:
		prof = [(0.098, -0.14), (0.121, 0.09), (0.13, 0.136)]
	vs = []
	for (r, z) in prof:
		for i in range(seg):
			a = 2 * math.pi * i / seg
			d = 0.02 * max(0.0, math.cos(a - 5.2)) ** 4 * max(0.0, 1 - abs(z) / 0.12)
			vs.append(((r - d) * math.cos(a), (r - d) * math.sin(a), z))
	n = len(prof)
	p.add(vs, [[k * seg + i, k * seg + (i + 1) % seg, (k + 1) * seg + (i + 1) % seg, (k + 1) * seg + i] for k in range(n - 1) for i in range(seg)] + [list(range(seg))[::-1], list(range((n - 1) * seg, n * seg))],
		WHITE, PLAIN, 0.0, smooth=True)


def colander(p):
	"""Instead of the finder's dish: a kitchen strainer, bent, with both its handles."""
	seg = 12 if p.low else 24
	prof = [(0.02, -0.05), (0.075, -0.042), (0.12, -0.012), (0.148, 0.03), (0.168, 0.034), (0.168, 0.041), (0.146, 0.038), (0.115, 0.0), (0.07, -0.03), (0.02, -0.036)]
	if p.low:
		prof = [(0.03, -0.05), (0.12, -0.012), (0.165, 0.038), (0.115, 0.0), (0.03, -0.034)]
	vs = []
	for (r, z) in prof:
		for i in range(seg):
			a = 2 * math.pi * i / seg
			vs.append((r * math.cos(a) * (1 - 0.06 * max(0, math.cos(a - 0.8)) ** 3), r * math.sin(a), z + 0.018 * (r / 0.165) ** 2 * math.cos(2 * a + 0.6)))
	n = len(prof)
	p.add(vs, [[k * seg + i, k * seg + (i + 1) % seg, (k + 1) % n * seg + (i + 1) % seg, (k + 1) % n * seg + i] for k in range(n) for i in range(seg)], STEEL, PLAIN, 0.0, smooth=True)
	for s in (-1, 1):
		p.tube([(s * 0.16, -0.045, 0.035), (s * 0.205, -0.03, 0.03), (s * 0.205, 0.03, 0.03), (s * 0.16, 0.045, 0.035)], 0.007, STEEL, PLAIN, 0.0, sides=6)


def broom_mast(p):
	p.tube([(0, 0, -0.175), (0.004, 0, -0.02), (-0.006, 0.004, 0.03), (0, 0, 0.175)], [0.022, 0.022, 0.02, 0.02], STEEL, PLAIN, 0.0, sides=8)


def basket(p):
	"""Instead of the tool tray: a wire shopping basket."""
	t = 0.007
	bar = lambda a, b: p.tube([a, b], t * 0.6, STEEL, PLAIN, 0.0, sides=4 if not p.low else 6, caps=False)
	low, high = (0.28, 0.09, -0.012), (0.305, 0.112, 0.085)
	for (x, y, z) in ((low, high) if p.low else (low, (0.292, 0.1, 0.035), high)):
		for s in (-1, 1):
			bar((-x, s * y, z), (x, s * y, z))
			bar((s * x, -y, z), (s * x, y, z))
	n = 4 if p.low else 9
	for i in range(n + 1):
		u = -1 + 2 * i / n
		for s in (-1, 1):
			bar((u * low[0], s * low[1], low[2]), (u * high[0], s * high[1], high[2]))
		bar((u * low[0], -low[1], low[2]), (u * low[0], low[1], low[2]))
	for s in (-1, 1):
		for v in (-0.5, 0.0, 0.5):
			bar((s * low[0], v * low[1] * 1.4, low[2]), (s * high[0], v * high[1] * 1.4, high[2]))


def sc_boom(p):
	# The right arm broke once: a length of angle iron wired along it. The left lost its bolt cap.
	p.drop((-0.39, 0.27, -0.14), (-0.35, 0.33, -0.08), "Forge")
	p.dent((-0.33, 0.42, -0.2), 0.12, (0.02, 0, 0.03))
	a, b = Vector((0.358, 0.05, 0.045)), Vector((0.353, 0.315, -0.045))
	d = (b - a).normalized()
	ang = math.degrees(math.asin(d.z))
	mid = a.lerp(b, 0.5)
	p.box((0.05, 0.3, 0.008), frame(mid, (ang, 0, 1)), CREAM, TIN, 0.5)
	p.box((0.008, 0.3, 0.045), frame(mid + Vector((0.024, 0, -0.02)), (ang, 0, 1)), CREAM, TIN, 0.5)
	for t in (0.16, 0.5, 0.84):
		c = a.lerp(b, t) - Vector((0, 0, 0.032))
		p.wrap(c - d * 0.016, c + d * 0.016, 0.047, 2, 0.0055, GREY, BARE)
	# A rag tied round the left elbow.
	p.wrap((-0.352, 0.265, -0.09), (-0.35, 0.335, -0.128), 0.036, 2, 0.02, CREAM, RAG)
	p.box((0.035, 0.005, 0.075), frame((-0.392, 0.31, -0.15), (14, 24, 20)), CREAM, RAG, 0.1, 0.012)


def sc_bucket(p):
	# Two teeth gone, one bent, and the edge folded up at a corner where it met a kerb.
	for (x0, x1) in ((-0.14, -0.08), (0.19, 0.25)):
		p.drop((x0, 0.255, -0.18), (x1, 0.35, -0.13), "bucket")
	p.drop((0.24, 0.23, -0.16), (0.33, 0.3, -0.13), "Forge")
	p.knock((-0.03, 0.26, -0.18), (0.03, 0.35, -0.13), (0, 0.27, -0.155), (18, 0, 22), mat="bucket")
	p.dent((0.31, 0.29, -0.16), 0.17, (-0.02, -0.03, 0.085), 0.05)
	p.dent((-0.14, 0.0, 0.0), 0.15, (0, -0.035, 0), 0.06)
	p.dent((-0.3, 0.2, -0.05), 0.12, (0.03, 0, 0), 0.05)
	# The floor rusted through: another machine's plate welded over it, and a crack welded shut.
	f = p.patch((-0.13, 0.155, -0.137), (0.0, 0.02, 1), (0.21, 0.13), 7, WHITE, TEAL, 0.35, lift=0.006, rivets=0)
	k = [f @ Vector((sx * 0.105, sy * 0.065, 0.004)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
	for i in range(4):
		p.weld(k[i], k[(i + 1) % 4], (0, 0, 1))
	p.weld((0.1, 0.235, -0.135), (0.145, 0.12, -0.134), (0, 0, 1), 0.01)
	# A bolted steel strap holds the top lip.
	p.box((0.05, 0.012, 0.13), frame((0.14, -0.052, 0.045), (4, 6, 0)), STEEL, (0.5, 0.38, 0.3), 0.6)


def wheel(p, r, half, plain=False):
	"""A bald tyre with a glued patch on a plain steel rim that lost two of its five nuts."""
	plain = plain or p.low  # a fender, or the lighter version
	seg = 9 if p.low else 12 if plain else 14
	outline = [(half * 0.55, r * 0.62), (half * 0.95, r * 0.7), (half, r * 0.88), (half * 0.62, r * 0.99), (0, r)] if not plain else [(half * 0.8, r * 0.6), (half * 0.8, r)]
	outline = outline + [(-x, y) for (x, y) in outline[::-1] if x > 0]
	n = len(outline)
	vs, faces = [], []
	for i in range(seg):
		a = 2 * math.pi * i / seg
		flat = 1.0 - 0.035 * max(0.0, math.cos(a - 2.1)) ** 6
		for (x, y) in outline:
			vs.append((x, math.cos(a) * y * flat, math.sin(a) * y * flat))
	for i in range(seg):
		for k in range(n - 1):
			j = (i + 1) % seg
			faces.append([i * n + k, i * n + k + 1, j * n + k + 1, j * n + k])
	p.add(vs, faces, RUBBER, (1.7, 1.55, 1.4), 0.06, smooth=True)
	for side in (-1, 1):
		disc = [(half * 0.6, r * 0.64), (half * 0.78, r * 0.6), (half * 0.45, r * 0.5), (half * 0.62, r * 0.2), (half * 0.62, 0.0)]
		if plain:
			disc = [(half * 0.75, r * 0.62), (half * 0.5, 0.0)]
		vs, faces = [], []
		for i in range(seg):
			a = 2 * math.pi * i / seg
			for (x, y) in disc:
				vs.append((side * x, math.cos(a) * y, math.sin(a) * y))
		m = len(disc)
		for i in range(seg):
			for k in range(m - 1):
				j = (i + 1) % seg
				faces.append([i * m + k, i * m + k + 1, j * m + k + 1, j * m + k])
		p.add(vs, faces, CREAM, TIN, 0.55, smooth=True)
		for k in (0, 1, 3) if not plain else ():
			a = 2 * math.pi * k / 5 + 0.4
			p.rivet((side * half * 0.6, math.cos(a) * r * 0.33, math.sin(a) * r * 0.33), (side, 0, 0), r * 0.075)
		p.rivet((side * half * 0.62, 0, 0), (side, 0, 0), r * 0.14, RUST)
		if plain:
			continue
		a = 0.9
		p.box((0.005, 0.045, 0.034), frame((side * half * 0.98, math.cos(a) * r * 0.79, math.sin(a) * r * 0.79), (math.degrees(a) + 90, 0, 0)), WHITE, RAG, 0.1)


def reel(p, r, half):
	"""The odd wheel: the end of a wooden cable drum with an iron band."""
	seg = 10 if p.low else 18
	ring = lambda rr, x: [(x, math.cos(2 * math.pi * i / seg) * rr, math.sin(2 * math.pi * i / seg) * rr) for i in range(seg)]
	w = half * 0.62
	vs = ring(r, -w) + ring(r, w) + ring(r * 0.93, w) + ring(r * 0.93, -w)
	faces = []
	for i in range(seg):
		j = (i + 1) % seg
		for (a, b) in ((0, 1), (1, 2), (3, 0)):
			faces.append([a * seg + i, a * seg + j, b * seg + j, b * seg + i])
	p.add(vs, faces, CREAM, TIN, 0.6)
	planks = 3 if p.low else 5
	edges = [-0.93 + 1.86 * k / planks for k in range(planks + 1)]
	for k in range(planks):
		y0, y1 = (edges[k] + 0.012) * r, (edges[k + 1] - 0.012) * r
		z0, z1 = (math.sqrt(max(0.0, (0.94 * r) ** 2 - y * y)) for y in (y0, y1))
		x = w * (0.72 + 0.1 * (k % 2))
		mid = math.sqrt((0.94 * r) ** 2 - ((y0 + y1) / 2) ** 2)
		out = [(y0, -z0), ((y0 + y1) / 2, -mid), (y1, -z1), (y1, z1), ((y0 + y1) / 2, mid), (y0, z0)]
		vs = [(-x, *q) for q in out] + [(x, *q) for q in out]
		p.add(vs, [list(range(6))[::-1], list(range(6, 12))] + [[i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i] for i in range(6)],
			CREAM, WOOD if k % 2 else WOOD_GREY, 0.12)
	for side in (-1, 1):
		p.box((0.012, r * 1.62, r * 0.24), frame((side * w * 0.92, 0, 0), (28, 0, 0)), CREAM, WOOD, 0.2)
		p.tube([(side * w * 0.8, 0, 0), (side * w * 1.35, 0, 0)], r * 0.2, STEEL, (0.4, 0.3, 0.24), 0.6, sides=8)
		for s in (-1, 1):
			p.rivet((side * (w * 0.92 + 0.006), math.cos(0.49) * s * r * 0.62, math.sin(0.49) * s * r * 0.62), (side, 0, 0), r * 0.08)


def sc_antenna(p):
	# Coat-hanger wire, bent more than once, with tape at the root. The beacon sits at its tip.
	p.tube([(0, 0, -0.005), (0, 0, 0.02)], [0.016, 0.011], WHITE, (0.35, 0.3, 0.26), 0.3, sides=8)
	p.tube([(0, 0, 0.01), (0.012, -0.004, 0.045), (-0.012, -0.008, 0.062), (-0.004, -0.02, 0.098), (0.016, -0.022, 0.112), (0.01, -0.03, 0.135)], 0.0038, STEEL, (0.62, 0.55, 0.5), 0.45, sides=6)


def head_scrap(p, width, squash, at):
	"""Scrap on the round head: a riveted plate, a sticking-plaster strip and a pan lid for an ear."""
	rx, ry, rz = width / 2, width * 0.43, width / 2 * squash
	c = Vector(at)

	def sheet(lon, lat, w, h, turn, cell, tint, rust):
		nx, ny = (2, 2) if p.low else (4, 3)
		vs = []
		for lift in (0.01, -0.006):
			for j in range(ny + 1):
				for i in range(nx + 1):
					u, v = (i / nx - 0.5) * w, (j / ny - 0.5) * h
					t = math.radians(turn)
					a, b = lon + u * math.cos(t) - v * math.sin(t), lat + u * math.sin(t) + v * math.cos(t)
					n = Vector((math.sin(a) * math.cos(b), math.cos(a) * math.cos(b), math.sin(b)))
					vs.append(c + Vector((n.x * rx, n.y * ry, n.z * rz)) + n * lift)
		m = nx + 1
		k = m * (ny + 1)
		faces = [[j * m + i, j * m + i + 1, (j + 1) * m + i + 1, (j + 1) * m + i] for j in range(ny) for i in range(nx)]
		rim = [i for i in range(nx)] + [j * m + nx for j in range(ny)] + [ny * m + i for i in range(nx, 0, -1)] + [j * m for j in range(ny, 0, -1)]
		faces += [[rim[i], rim[(i + 1) % len(rim)], rim[(i + 1) % len(rim)] + k, rim[i] + k] for i in range(len(rim))]
		p.add(vs, faces, cell, tint, rust, smooth=True)
		for (i, j) in ((0, 0), (nx, 0), (0, ny), (nx, ny)):
			q = c.lerp(Vector(vs[j * m + i]), 1.0).lerp(Vector(vs[(ny // 2) * m + nx // 2]), 0.13)
			p.rivet(q, q - c, 0.009)

	# lon 0 is the front, +90 deg the right
	sheet(math.radians(-62), math.radians(48), 0.72, 0.5, 14, CREAM, FRIDGE, 0.3)
	sheet(math.radians(150), math.radians(28), 0.7, 0.42, -12, WHITE, TEAL, 0.35)
	# The lid sits over the right ear, a little askew.
	x = rx + 0.012
	seg = 9 if p.low else 12
	rings = [(0.094, 0.0), (0.09, 0.012), (0.055, 0.026), (0.018, 0.031)]
	vs = []
	tilt = Matrix.Rotation(math.radians(9), 3, 'Y') @ Matrix.Rotation(math.radians(-7), 3, 'Z')
	for (r, h) in rings:
		for i in range(seg):
			a = 2 * math.pi * i / seg
			vs.append(c + Vector((x + 0.02, 0, 0.0)) + tilt @ Vector((h, math.cos(a) * r, math.sin(a) * r)))
	faces = [[k * seg + i, k * seg + (i + 1) % seg, (k + 1) * seg + (i + 1) % seg, (k + 1) * seg + i] for k in range(3) for i in range(seg)] + [list(range(3 * seg, 4 * seg))]
	p.add(vs, faces, CREAM, (0.52, 0.48, 0.43), 0.3, smooth=True)
	p.tube([c + Vector((x + 0.048, 0, 0)), c + Vector((x + 0.066, 0, 0))], [0.012, 0.018], GREY, BLACK, 0.1, sides=8)


def sc_guard(p):
	# One roof strap sprung loose, the back vent gone.
	p.drop((-0.09, -0.24, 0.11), (0.09, -0.18, 0.22), "Forge")
	p.knock((0.13, -0.19, 0.11), (0.18, 0.14, 0.36), (0.15, 0.12, 0.2), (7, 0, -8), (0.004, 0, 0.004))
	head_scrap(p, 0.52, 0.8, (0, 0.01, 0.175))


# ---------------------------------------------------------------------------------------- Haul Bug

def hb_body(p):
	# Gone: the left front mudguard, a corner lamp bar. Loose: the grille.
	p.drop((-0.47, 0.17, 0.22), (-0.33, 0.56, 0.36), "paint")
	p.knock((-0.16, 0.57, 0.33), (0.16, 0.61, 0.43), (-0.14, 0.58, 0.4), (0, 7, 0), (0, 0.004, -0.004))
	p.dent((0.27, 0.52, 0.46), 0.19, (-0.045, -0.05, -0.02))
	p.dent((-0.3, 0.3, 0.42), 0.14, (0.04, 0, 0))
	p.dent((0.05, 0.56, 0.5), 0.12, (0, -0.03, -0.015))
	p.dent((0.3, 0.03, 0.62), 0.16, (-0.02, 0.035, -0.045))
	p.dent((-0.44, -0.55, 0.36), 0.14, (0.03, 0.035, 0))
	# A bed of pallet boards; one is short and one has slipped.
	xs = [-0.34, -0.2, -0.065, 0.075, 0.21, 0.345]
	for i, x in enumerate(xs):
		long = 0.40 if i == 1 else 0.56
		y = -0.31 + (0.08 if i == 1 else -0.03 if i == 4 else 0.0)
		p.box((0.118, long, 0.014), frame((x, y, 0.352), (0, 0, (-1.5, 2, 0.5, -1, 2.5, 0)[i])), CREAM, WOOD if i % 2 else WOOD_GREY, 0.12, 0.002)
		if not p.low:
			for s in (-1, 1):
				p.rivet((x, y + s * (long / 2 - 0.03), 0.36), (0, 0, 1), 0.007, RUST)
	# The headboard is built up with a road sign and a board.
	p.box((0.8, 0.018, 0.085), frame((-0.01, 0.0, 0.70), (3, 2.5, 0)), CREAM, WOOD, 0.15, 0.003)
	p.patch((-0.16, -0.012, 0.52), (0, -1, 0), (0.26, 0.16), 6, HAZARD, (0.75, 0.7, 0.6), 0.25)
	p.patch((0.19, -0.012, 0.47), (0, -1, 0), (0.2, 0.2), -5, CREAM, FRIDGE, 0.3)
	# The cab: a donor sheet on the side and a tin hood on a lamp.
	at, n = p.hit((0.6, 0.38, 0.43), (-1, 0, 0))
	p.patch(at, n, (0.16, 0.11), 9, WHITE, TEAL, 0.35, rivets=6)
	at, n = p.hit((-0.6, 0.2, 0.46), (1, 0, 0))
	p.patch(at, n, (0.12, 0.12), -7, CREAM, FRIDGE, 0.3)
	p.can((0.24, 0.55, 0.40), (0.245, 0.655, 0.388), 0.053, 0.005, CREAM, (0.5, 0.44, 0.38), 0.45)
	stovepipe(p, (-0.36, 0.05, 0.42), (-0.075, 0.03, 0.06), 0.92)
	bumper(p, (0, -0.745, 0.2), 0.74)


def hb_guard(p):
	p.drop((-0.09, -0.26, 0.11), (0.09, -0.19, 0.21), "Forge")
	p.knock((-0.19, -0.19, 0.12), (-0.15, 0.15, 0.33), (-0.17, 0.13, 0.2), (7, 0, 8), (-0.004, 0, 0.004))
	head_scrap(p, 0.56, 0.64, (0, 0.02, 0.17))


def hb_fork(p):
	# One tine bent sideways, the other splinted with a length of pipe.
	p.knock((0.09, 0.045, -0.11), (0.17, 0.32, -0.07), (0.13, 0.05, -0.09), (3, 0, -9))
	p.tube([(-0.13, 0.08, -0.072), (-0.13, 0.25, -0.074)], 0.013, CREAM, TIN, 0.5, sides=8)
	for y in (0.1, 0.225):
		p.wrap((-0.13, y, -0.08), (-0.13, y + 0.02, -0.08), 0.036, 2, 0.005, GREY, BARE)
	p.box((0.2, 0.012, 0.06), frame((0.0, 0.05, 0.005), (0, 6, 0)), STEEL, (0.5, 0.38, 0.3), 0.6)


def hb_clamp(p, s):
	p.dent((s * 0.05, 0.13, 0.31), 0.14, (-s * 0.03, -0.02, -0.02))
	if s < 0:
		p.patch((-0.076, 0.0, 0.225), (-1, 0, 0.0), (0.3, 0.13), 3, HAZARD, (0.75, 0.7, 0.6), 0.25)
	else:
		for z in (0.17, 0.25):
			p.box((0.014, 0.36, 0.06), frame((0.078, 0, z), (2 if z < 0.2 else -3, 0, 0)), CREAM, WOOD if z < 0.2 else WOOD_GREY, 0.15, 0.002)


def hb_feeler(p):
	p.tube([(0, 0, -0.005), (0, 0, 0.02)], [0.014, 0.01], WHITE, (0.35, 0.3, 0.26), 0.3, sides=8)
	p.tube([(0, 0, 0.01), (0.004, 0.006, 0.055), (0.03, 0.012, 0.075), (0.026, 0.045, 0.115), (0.055, 0.06, 0.13), (0.07, 0.1, 0.168)], 0.0038, STEEL, (0.62, 0.55, 0.5), 0.45, sides=6)


# ---------------------------------------------------------------------------------------- the later planets
# These robots are built in code (robots/kinds), so their scrap is one extra piece on the body and
# one on the head, in the body's and the head's own space.

def frost_scrap(p):
	# An old ski for the mudguard it lost.
	run = [(-0.5, 0.315), (0.2, 0.315), (0.34, 0.33), (0.44, 0.365), (0.5, 0.42)]
	for a, b in zip(run, run[1:]):
		d = math.hypot(b[0] - a[0], b[1] - a[1])
		p.box((0.095, d + 0.006, 0.014), frame((0.4, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2), (math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])), 0, 0)), CREAM, WOOD, 0.08)
	p.box((0.1, 0.06, 0.03), frame((0.4, -0.05, 0.333)), GREY, TIN, 0.4)
	for y in (-0.3, 0.12):
		p.box((0.13, 0.03, 0.012), frame((0.335, y, 0.303)), STEEL, (0.5, 0.38, 0.3), 0.6)
	boards(p, 0.3, -0.14, -0.495, 0.72)
	stovepipe(p, (-0.2, -0.46, 0.38), (0, -0.09, 0.05), 0.98)
	p.patch((0.292, 0.14, 0.37), (1, 0, 0), (0.24, 0.15), -7, CREAM, FRIDGE, 0.3, rivets=6)
	p.patch((-0.292, 0.16, 0.4), (-1, 0, 0), (0.2, 0.1), 5, HAZARD, (0.75, 0.7, 0.6), 0.25)
	p.can((0.2, 0.4, 0.42), (0.21, 0.5, 0.41), 0.05, 0.005, CREAM, (0.5, 0.44, 0.38), 0.45)
	p.wrap((0.0, 0.33, 0.488), (0.0, 0.33, 0.52), 0.07, 3, 0.011, CREAM, ROPE)
	bumper(p, (0, -0.535, 0.2), 0.52)


def sand_scrap(p):
	# A cloth tied over the drum against the sun.
	n, r = (4 if p.low else 8), 0.272
	cols = [(-0.52, 0.012), (-0.36, -0.004), (-0.2, 0.008), (-0.1, 0.0)]
	vs = []
	for lift in (0.0, -0.006):
		for (y, sag) in cols:
			for i in range(n + 1):
				a = math.radians(25 + 105 * i / n)
				rr = r + lift + sag * math.sin(i * 1.7)
				vs.append((math.cos(a) * rr, y + 0.02 * math.sin(i * 2.1), 0.49 + math.sin(a) * rr))
	m, k = n + 1, (n + 1) * len(cols)
	faces = [[j * m + i, j * m + i + 1, (j + 1) * m + i + 1, (j + 1) * m + i] for j in range(len(cols) - 1) for i in range(n)]
	faces += [[f[3] + k, f[2] + k, f[1] + k, f[0] + k] for f in faces]
	p.add(vs, faces, CREAM, CANVAS, 0.12, smooth=True)
	# A jerrycan and a plank to stand on.
	p.box((0.09, 0.2, 0.23), frame((0.385, 0.02, 0.37), (2, 0, 3)), WHITE, RED, 0.3, 0, 0.02)
	p.tube([(0.385, 0.07, 0.48), (0.385, 0.095, 0.515)], 0.02, STEEL, BARE, 0.3, sides=8)
	p.tube([(0.385, -0.05, 0.482), (0.385, -0.035, 0.51), (0.385, 0.02, 0.51), (0.385, 0.035, 0.484)], 0.008, WHITE, RED, 0.2, sides=5)
	p.wrap((0.385, 0.0, 0.36), (0.385, 0.03, 0.36), 0.13, 2, 0.006, CREAM, ROPE)
	for s in (-1, 1):
		p.box((0.13, 0.42, 0.018), frame((s * 0.385, 0.02, 0.245), (0, 0, s * 2)), CREAM, WOOD_GREY, 0.12)
	stovepipe(p, (-0.27, 0.1, 0.42), (-0.08, 0.0, 0.06), 0.98, 0.0)
	p.patch((-0.3, 0.32, 0.45), (-0.6, 0, 0.8), (0.14, 0.13), 8, CREAM, FRIDGE, 0.3)
	p.box((0.3, 0.012, 0.09), frame((0.02, 0.655, 0.3), (0, -7, 0)), HAZARD, (0.75, 0.7, 0.6), 0.25)


def dredger_scrap(p):
	# Old tyres for fenders, on ropes.
	for (x, y, a) in ((0.545, 0.2, 4), (0.545, -0.4, -6), (-0.55, -0.15, 5)):
		p.xf = frame((x, y, 0.13), (0, a, 0))
		wheel(p, 0.115, 0.04, True)
		p.xf = Matrix.Identity(4)
		p.tube([(x - math.copysign(0.05, x), y, 0.325), (x, y, 0.29), (x, y + 0.01, 0.215)], 0.007, CREAM, ROPE, 0.0, sides=5)
	# Boards round the hold, a plank to walk on, and the stove's pipe.
	for (x, sx, sy, z, a) in ((-0.285, 0.016, 0.4, 0.5, 3), (0.285, 0.016, 0.44, 0.505, -3)):
		p.box((sx, sy, 0.1), frame((x, 0.14, z), (a, 0, 0)), CREAM, WOOD if x > 0 else WOOD_GREY, 0.15, 0.003)
	p.box((0.58, 0.016, 0.1), frame((0, -0.085, 0.51), (0, 2.5, 0)), CREAM, WOOD, 0.15, 0.003)
	p.box((0.13, 0.66, 0.02), frame((0.385, 0.18, 0.355), (0, 0, 6)), CREAM, WOOD_GREY, 0.12, 0.003)
	stovepipe(p, (0.24, -0.6, 0.45), (0.1, -0.08, 0.06), 1.05)
	p.patch((-0.292, -0.44, 0.43), (-1, 0, 0), (0.2, 0.11), 5, HAZARD, (0.75, 0.7, 0.6), 0.25)
	p.patch((0.292, -0.42, 0.43), (1, 0, 0), (0.22, 0.11), -4, CREAM, FRIDGE, 0.3)
	p.can((-0.38, -0.32, 0.34), (-0.38, -0.32, 0.47), 0.065, 0.006, WHITE, TEAL, 0.35)
	p.wrap((0.4, -0.35, 0.35), (0.4, -0.35, 0.38), 0.075, 2, 0.013, CREAM, ROPE)


def cutter_scrap(p):
	# The bin is built up with boards; a tyre and a board take the knocks.
	boards(p, 0.51, -0.06, -0.735, 1.04)
	stovepipe(p, (-0.43, -0.7, 0.6), (-0.08, -0.12, 0.08), 1.3)
	p.xf = frame((0.2, -0.83, 0.6), (4, 0, 90))
	wheel(p, 0.15, 0.05, True)
	p.xf = Matrix.Identity(4)
	p.tube([(0.2, -0.76, 0.98), (0.2, -0.835, 0.9), (0.2, -0.83, 0.72)], 0.009, CREAM, ROPE, 0.0, sides=5)
	bumper(p, (0, 0.8, 0.4), 0.98, 0.1)
	p.patch((0.562, 0.15, 0.61), (1, 0, 0), (0.34, 0.17), -5, CREAM, FRIDGE, 0.3, rivets=6)
	p.patch((-0.562, -0.05, 0.61), (-1, 0, 0), (0.3, 0.14), 4, HAZARD, (0.75, 0.7, 0.6), 0.25, rivets=6)
	p.can((-0.4, 0.72, 0.52), (-0.4, 0.83, 0.51), 0.06, 0.006, CREAM, (0.5, 0.44, 0.38), 0.45)


PARTS = {
	"sc_body": sc_body,
	"sc_guard": sc_guard,
	"sc_boom": sc_boom,
	"sc_bucket": sc_bucket,
	"sc_antenna": sc_antenna,
	"sc_tyre": lambda p: wheel(p, 0.148, 0.056),
	"sc_tyre_odd": lambda p: reel(p, 0.148, 0.056),
	"sc_headpatch": lambda p: head_scrap(p, 0.52, 0.8, (0, 0.01, 0.175)),
	"sc_body_seedling": lambda p: sc_body(p, "seedling"),
	"sc_body_finder": lambda p: sc_body(p, "finder"),
	"sc_body_multibot": lambda p: sc_body(p, "multibot"),
	"sc_body_drip": lambda p: sc_body(p, "drip"),
	"seedling_drum": paint_bucket,
	"finder_dish": colander,
	"finder_mast": broom_mast,
	"multibot_tray": basket,
	"hb_body": hb_body,
	"hb_guard": hb_guard,
	"hb_fork": hb_fork,
	"hb_clamp_l": lambda p: hb_clamp(p, -1.0),
	"hb_clamp_r": lambda p: hb_clamp(p, 1.0),
	"hb_feeler": hb_feeler,
	"hb_tyre": lambda p: wheel(p, 0.128, 0.05),
	"hb_tyre_odd": lambda p: reel(p, 0.128, 0.05),
	"frost_plow_scrap": frost_scrap,
	"sand_sifter_scrap": sand_scrap,
	"dredger_scrap": dredger_scrap,
	"scrap_cutter_scrap": cutter_scrap,
	"frost_plow_headpatch": lambda p: head_scrap(p, 0.54, 0.78, (0, 0, 0)),
	"sand_sifter_headpatch": lambda p: head_scrap(p, 0.54, 0.78, (0, 0, 0)),
	"dredger_headpatch": lambda p: head_scrap(p, 0.58, 0.78, (0, 0, 0)),
	"scrap_cutter_headpatch": lambda p: head_scrap(p, 0.58, 0.78, (0, 0, 0)),
}
# Made from nothing; the rest starts from the art team's own part.
NEW = [n for n in PARTS if n.split("_", 1)[-1] in ("antenna", "feeler", "tyre", "tyre_odd", "headpatch", "drum", "dish", "mast", "tray")
	or n.endswith("_scrap") or n.endswith("_headpatch")]
SOURCES = ["haulbug", "scoopie", "seedling", "finder", "multibot", "drip"]


def out_name(part):
	return "sc_body_drip_salvage" if part == "sc_body_drip" else part + "_salvage"


def build(low):
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for f in SOURCES:
		bpy.ops.import_scene.gltf(filepath=os.path.join(HELPERS, f + ("_mid" if low else "") + ".glb"))
	source = {o.name: o for o in bpy.data.objects if o.type == 'MESH'}
	for m in list(bpy.data.materials):  # "Forge.001" from the second file is the same slot
		m.name = m.name
	names = {}
	for o in source.values():
		for i, m in enumerate(o.data.materials):
			base = m.name.split(".")[0]
			names.setdefault(base, m)
			o.data.materials[i] = names[base]
	for base, m in names.items():
		m.name = base
	made = bpy.data.collections.new("junk")
	bpy.context.scene.collection.children.link(made)
	for part, make in PARTS.items():
		src = None if part in NEW else source["sc_body_drip_salvage" if part == "sc_body_drip" else part]
		p = Part(out_name(part), src, low)
		if src is not None and src.name == p.name:
			src.name += "_was"
		make(p)
		ob = p.mesh(made)
		print("junk %-26s %5d tris (was %d)" % (ob.name, len(ob.data.polygons), len(src.data.polygons) if src else 0))
	path = os.path.join(HELPERS, "worker_junk%s.glb" % ("_mid" if low else ""))
	bpy.ops.object.select_all(action='DESELECT')
	for o in made.objects:
		o.select_set(True)
	bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_image_format='NONE', export_tangents=True, export_animations=False)
	share_textures(path)


def share_textures(path):
	"""Points the file at the crew's texture files instead of carrying its own."""
	crew = read_glb(os.path.join(HELPERS, "scoopie.glb"))[0]
	doc, blob = read_glb(path)
	doc["asset"]["generator"] = "Greenfall / build_robot_junk.py"
	doc["images"], doc["textures"] = crew["images"], crew["textures"]
	doc.pop("samplers", None)
	look = {m["name"]: m for m in crew["materials"]}
	doc["materials"] = [look[m["name"]] for m in doc["materials"]]
	text = json.dumps(doc, separators=(",", ":")).encode()
	text += b" " * (-len(text) % 4)
	with open(path, "wb") as f:
		f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)))
		f.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
		f.write(struct.pack("<II", len(blob), 0x004E4942) + blob)


def read_glb(path):
	b = open(path, "rb").read()
	n = struct.unpack("<I", b[12:16])[0]
	return json.loads(b[20:20 + n]), b[28 + n:28 + n + struct.unpack("<I", b[20 + n:24 + n])[0]]


build(False)
build(True)
