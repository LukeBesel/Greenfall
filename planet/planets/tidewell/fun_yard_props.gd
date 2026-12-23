extends RefCounted
## What lies about in the salt yard at Saltpan Landing (fun_yard.gd). y = 0 is the ground, +Z the
## front. Things that the yard's recovery changes come in both looks; things that move are nodes with
## a name.

const PLANK := "wood:#8f6a47"
const PLANK_DARK := "wood:#664a33"
const PALE := "wood:#a58b68"
const ROPE := "paint:#a08a60"
const CREAM := "paint:#f1e8d2"
const RED := "paint:#c8402f"
const BLUE := "paint:#2f6f8f"
const YELLOW := "paint:#f2b233"
const SALT := "pad:#eee8dc"
const OLD_SALT := "pad:#c9bfae"
const SHELL := "coral:#cf5a34"
const SHELL_PALE := "coral:#e3a06f"
const SEEN_M: float = 150.0
const Net := preload("res://planet/planets/tidewell/fun_yard_net.gdshader")


static func board() -> Array:
	return [[rack(0, false), "rack"], [rack(1, true), "rack kept"], [boat(false), "boat"], [boat(true), "boat up"], [barrow(false), "barrow"],
		[barrow(true), "barrow kept"], [nets(false), "nets"], [nets(true), "nets mended"], [line(false), "line"], [line(true), "washing"],
		[gauge(), "gauge"], [radio(), "radio"], [hammock(), "hammock"], [hut(), "hut"], [crab_barrel(), "crab barrel"],
		[crust(3, Vector2(3.0, 2.2)), "crust"], [boot(), "boot"], [clutter(), "clutter"], [pillow(), "pillow"]]


# --- Shared pieces --------------------------------------------------------------------------------

static func _b(seed_: int, state: String = "repaired") -> KitMesh.Builder:
	return KitMesh.Builder.new(6700 + seed_, {}, state)


static func _part(root: Node3D, name_: String, b: KitMesh.Builder, at: Transform3D = Transform3D.IDENTITY) -> Node3D:
	var n: MeshInstance3D = KitMesh.instance(b, b.state, true)
	n.name = name_
	n.transform = at
	n.visibility_range_end = SEEN_M
	root.add_child(n)
	return n


static func _ground(b: KitMesh.Builder, root: Node3D) -> Node3D:
	_part(root, "Body", b)
	return root


## A solid box Lumi and the robots go round.
static func solid(root: Node3D, size: Vector3, at: Vector3, yaw: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	body.rotation.y = yaw
	root.add_child(body)


## A skin of points (rows of equal length), seen from both sides when `both`.
static func _sheet(rows: Array, both: bool = true, flip: bool = false) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var wide: int = (rows[0] as PackedVector3Array).size()
	var sides: Array[float] = [-1.0 if flip and not both else 1.0]
	if both:
		sides.append(-1.0)
	for side: float in sides:
		var base: int = v.size()
		var down: float = 0.0
		for r: int in rows.size():
			var row: PackedVector3Array = rows[r]
			if r > 0:
				down += row[wide / 2].distance_to((rows[r - 1] as PackedVector3Array)[wide / 2])
			var along: float = 0.0
			for k: int in wide:
				if k > 0:
					along += row[k].distance_to(row[k - 1])
				var across: Vector3 = row[mini(k + 1, wide - 1)] - row[maxi(k - 1, 0)]
				var downward: Vector3 = (rows[mini(r + 1, rows.size() - 1)] as PackedVector3Array)[k] - (rows[maxi(r - 1, 0)] as PackedVector3Array)[k]
				var out: Vector3 = across.cross(downward).normalized() * side
				v.append(row[k] + out * 0.004)
				n.append(out)
				c.append(Color(0.0, 1.0, 0.5, 1.0))
				uv.append(Vector2(along, down))
		for r: int in rows.size() - 1:
			for k: int in wide - 1:
				var a: int = base + r * wide + k
				for t: Array in [[a, a + 1, a + wide + 1], [a, a + wide + 1, a + wide]]:
					KitMesh._emit_tri(idx, t[0], t[1], t[2], v[t[0]], v[t[1]], v[t[2]], n[t[0]] + n[t[1]] + n[t[2]])
	return [v, n, c, uv, idx]


## A heap of salt as it slides off a shovel: not round, not smooth, its foot spread out.
static func _heap(b: KitMesh.Builder, key: String, at: Transform3D, r: float, h: float, seed_: int) -> void:
	var rows: Array = []
	var bumps := FastNoiseLite.new()
	bumps.seed = seed_
	bumps.frequency = 1.3
	for ring: int in 7:
		var t: float = ring / 6.0
		var row := PackedVector3Array()
		for k: int in 19:
			var a: float = TAU * (k % 18) / 18.0
			var way := Vector3(cos(a), 0, sin(a))
			var wob: float = 1.0 + 0.32 * bumps.get_noise_3d(way.x * 1.4, t * 1.2, way.z * 1.4)
			var y: float = h * (1.0 - pow(t, 0.8) * (1.18 - 0.18 * t))
			row.append(at * (way * r * t * wob + Vector3(0, maxf(y, 0.0) * (1.0 + 0.14 * bumps.get_noise_2d(way.x * 3.0 + t * 5.0, way.z * 3.0)), 0)))
		rows.append(row)
	b.add(key, _sheet(rows, false, true), Transform3D.IDENTITY, -1.0, 0.0)


static func _cloth(size: Vector2, sway: float, seed_: float = 0.0) -> Array:
	var rows: Array = []
	for r: int in 6:
		var row := PackedVector3Array()
		for k: int in 9:
			var t: float = k / 8.0
			var d: float = r / 5.0
			row.append(Vector3((t - 0.5) * size.x, -d * size.y - 0.02 * sin(t * PI), sway * d * (0.6 * sin(t * 7.0 + seed_) + 0.4 * sin(d * 4.0 + t * 3.0))))
		rows.append(row)
	return rows


static func _rake(b: KitMesh.Builder, foot: Vector3, top: Vector3, wide: float = 0.75) -> void:
	b.rod(PALE, foot, top, 0.024, 6)
	var pole: Vector3 = (top - foot).normalized()
	var side: Vector3 = pole.cross(Vector3.UP).normalized()
	if side.length() < 0.1:
		side = Vector3.RIGHT
	var face: Vector3 = side.cross(pole).normalized()
	b.box(PLANK, Vector3(wide, 0.055, 0.05), Transform3D(Basis(side, pole, face), foot), 0.01)
	for k: int in 9:
		var at: Vector3 = foot + side * (k / 8.0 - 0.5) * wide * 0.92
		b.rod(PALE, at, at - face * 0.12 - pole * 0.02, 0.011, 5)
	for s: float in [-1.0, 1.0]:  # stays
		b.rod(PALE, foot + side * s * wide * 0.3, foot + pole * 0.32, 0.011, 5)


# --- The racks of salt -----------------------------------------------------------------------------

## A slatted drying table with three heaps on it and the rake against its end.
static func rack(k: int, kept: bool) -> Node3D:
	var root := Node3D.new()
	var b := _b(k, "repaired" if kept else "broken")
	var salt: String = SALT if kept else OLD_SALT
	for x: float in [-1.5, 0.0, 1.5]:
		for z: float in [-0.52, 0.52]:
			b.rod(PLANK_DARK, Vector3(x * 1.05, -0.15, z * 1.15), Vector3(x, 0.72, z), 0.055, 7)
		b.box(PLANK_DARK, Vector3(0.08, 0.1, 1.3), KitMesh.xf(Vector3(x, 0.7, 0)), 0.012)
		b.rod(PLANK_DARK, Vector3(x, 0.2, -0.56), Vector3(x, 0.6, 0.54), 0.026, 6)
	var gap: int = 3 if not kept else -1
	for j: int in 9:
		if j == gap:
			continue
		b.box(PLANK if j % 3 else PALE, Vector3(3.45 + 0.12 * sin(j * 2.3), 0.035, 0.125), KitMesh.xf(Vector3(0.05 * sin(j * 1.7), 0.77, -0.6 + j * 0.15), Vector3(0, 0.5 * sin(j * 3.1), 0)), 0.008)
	if gap >= 0:  # the slat that came down
		b.box(PLANK, Vector3(2.9, 0.035, 0.125), KitMesh.xf(Vector3(0.35, 0.3, 0.5), Vector3(8, 9, -11)), 0.008)
	for z: float in [-0.68, 0.68]:
		b.box(PLANK_DARK, Vector3(3.6, 0.13, 0.04), KitMesh.xf(Vector3(0, 0.79, z)), 0.01)
	var sizes: Array = [[-1.05, 0.52, 0.56], [0.02, 0.56, 0.64], [1.1, 0.5, 0.5]]
	for j: int in 3:
		var s: Array = sizes[(j + k) % 3]
		var low: float = 1.0 if kept else [0.9, 0.45, 0.75][(j + k) % 3]
		_heap(b, salt, KitMesh.xf(Vector3([-1.05, 0.02, 1.1][j], 0.785, 0)), s[1], float(s[2]) * low, 20 + k * 5 + j)
	for j: int in 4:  # what fell through
		_heap(b, OLD_SALT, KitMesh.xf(Vector3(-1.2 + j * 0.8, 0.0, 0.1 * sin(j * 2.0))), 0.42 + 0.1 * sin(j * 1.9), 0.09, 40 + j)
	if kept:  # a slate with the count
		b.box("paint:#2e3438", Vector3(0.36, 0.26, 0.025), KitMesh.xf(Vector3(0.75, 0.62, 0.72), Vector3(6, 0, -3)), 0.006)
		for j: int in 4:
			b.box(CREAM, Vector3(0.014, 0.15, 0.006), KitMesh.xf(Vector3(0.66 + j * 0.05, 0.62, 0.737), Vector3(6, 0, -6)), 0.001)
		b.box(CREAM, Vector3(0.014, 0.25, 0.006), KitMesh.xf(Vector3(0.735, 0.62, 0.74), Vector3(6, 0, 62)), 0.001)
	_rake(b, Vector3(2.25, 0.03, 0.5), Vector3(1.62, 1.75, 0.1))
	if not kept and k == 0:
		_rake(b, Vector3(-0.9, 0.05, 1.35), Vector3(0.9, 0.05, 1.7))
	elif kept:
		_rake(b, Vector3(2.2, 0.03, -0.35), Vector3(1.62, 1.7, -0.25))
	solid(root, Vector3(3.6, 1.2, 1.4), Vector3(0, 0.6, 0))
	return _ground(b, root)


## The salt crust on the ground: many-sided plates with cracks between them, as a pan dries.
static func crust(seed_: int, half: Vector2) -> Node3D:
	var root := Node3D.new()
	var b := _b(100 + seed_)
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + seed_
	var edge := FastNoiseLite.new()
	edge.seed = seed_
	edge.frequency = 0.35
	const CELL: float = 0.62
	var seeds: Dictionary = {}
	var nx: int = ceili(half.x / CELL) + 1
	var nz: int = ceili(half.y / CELL) + 1
	for i: int in range(-nx - 1, nx + 2):
		for j: int in range(-nz - 1, nz + 2):
			seeds[Vector2i(i, j)] = Vector2(i + 0.5 * (j & 1), j) * CELL + Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2))
	for i: int in range(-nx, nx + 1):
		for j: int in range(-nz, nz + 1):
			var at: Vector2 = seeds[Vector2i(i, j)]
			var out: float = Vector2(at.x / half.x, at.y / half.y).length() + 0.5 * edge.get_noise_2dv(at * 2.0)
			if out > 0.95:
				continue
			# The plate is what is nearer to this seed than to its neighbours.
			var cell := PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
			for di: int in range(-2, 3):
				for dj: int in range(-2, 3):
					if (di != 0 or dj != 0) and seeds.has(Vector2i(i + di, j + dj)):
						cell = _cut(cell, ((seeds[Vector2i(i + di, j + dj)] as Vector2) - at) * 0.5)
			if cell.size() < 3:
				continue
			var small: float = lerpf(0.94, 0.62, clampf((out - 0.45) / 0.5, 0.0, 1.0))
			var lift: float = rng.randf_range(0.02, 0.034) * small
			var mid := PackedVector3Array()
			var rim_ := PackedVector3Array()
			var foot_ := PackedVector3Array()
			for k: int in cell.size() + 1:
				var c: Vector2 = cell[k % cell.size()]
				mid.append(Vector3(at.x, lift * 0.7, at.y))
				var rim: Vector2 = at + c * (small - 0.1)
				rim_.append(Vector3(rim.x, lift, rim.y))
				var foot: Vector2 = at + c * small
				foot_.append(Vector3(foot.x, -0.05, foot.y))
			b.add(SALT if rng.randf() < 0.35 and out < 0.6 else OLD_SALT, _sheet([mid, rim_, foot_], false, true), Transform3D.IDENTITY, -1.0, 0.0)
	return _ground(b, root)


## A polygon round the origin without what lies past the line square to `to` at its tip.
static func _cut(poly: PackedVector2Array, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var way: Vector2 = to.normalized()
	var far: float = to.length()
	for k: int in poly.size():
		var a: Vector2 = poly[k]
		var c: Vector2 = poly[(k + 1) % poly.size()]
		var da: float = a.dot(way) - far
		var dc: float = c.dot(way) - far
		if da <= 0.0:
			out.append(a)
		if (da < 0.0) != (dc < 0.0) and absf(da - dc) > 0.00001:
			out.append(a.lerp(c, da / (da - dc)))
	return out


# --- The boat ------------------------------------------------------------------------------------------

const BOAT_L: float = 4.3
const STRAKES: int = 6
const BOAT_H: float = 0.72


## A point of the hull: t from stern to bow, u from keel (0) to gunwale (1), on the +x side.
static func _hull(t: float, u: float) -> Vector3:
	var full: float = pow(sin(clampf(0.3 + t * 0.7, 0.0, 1.0) * PI), 0.62) if t > 0.29 else 0.965 - (0.29 - t) * 0.55
	var half_w: float = 0.86 * full * (1.0 - 0.02 * t) + 0.012
	var keel: float = 0.05 + 0.42 * pow(maxf(t - 0.62, 0.0) / 0.38, 2.2)
	var top: float = BOAT_H + 0.3 * pow(t, 2.4) + 0.05 * pow(1.0 - t, 2.0)
	var a: float = u * PI * 0.5
	var y: float = lerpf(keel, top, 1.0 - cos(a * 0.97) * 1.0)
	return Vector3(half_w * pow(sin(a), 0.72), y, (t - 0.5) * BOAT_L + 0.16 * u * smoothstep(0.7, 1.0, t))


## The clinker hull, plank over plank, inside and out. With a hole just big enough for a cat in the
## planks by the gunwale, or patched and painted.
static func _hull_into(b: KitMesh.Builder, whole: bool, at: Transform3D) -> void:
	const N: int = 22
	for side: float in [1.0, -1.0]:
		for s: int in STRAKES:
			var u0: float = pow(float(s) / STRAKES, 0.9)
			var u1: float = pow(float(s + 1) / STRAKES, 0.9)
			var holed: bool = not whole and side > 0.0 and s >= STRAKES - 2
			var runs: Array = [[0, N]] if not holed else [[0, 9], [12, N]]
			var key: String = "wood:#7c6a55"
			if whole:
				key = "paint:#f1e8d2" if s < STRAKES - 1 else BLUE
				if s < 2:
					key = "paint:#9c3d2c"
			for run: Array in runs:
				var low := PackedVector3Array()
				var high := PackedVector3Array()
				var in_low := PackedVector3Array()
				var in_high := PackedVector3Array()
				for k: int in range(int(run[0]), int(run[1]) + 1):
					var t: float = float(k) / N
					if holed and (k == 9 or k == 12):  # broken ends, no two alike
						t += (0.018 if k == 9 else -0.02) * (1.0 if s % 2 == 0 else -0.7)
					var p0: Vector3 = _hull(t, u0)
					var p1: Vector3 = _hull(t, u1)
					var out: Vector3 = Vector3(p1.y - p0.y, p0.x - p1.x, 0).normalized()
					var lap: Vector3 = out * (0.028 * minf(1.0, p1.x * 6.0))
					low.append(at * ((p0 + lap) * Vector3(side, 1, 1)))
					high.append(at * ((p1 + lap * 0.25) * Vector3(side, 1, 1)))
					in_low.append(at * ((p0 - out * 0.012) * Vector3(side, 1, 1)))
					in_high.append(at * ((p1 - out * 0.012) * Vector3(side, 1, 1)))
				b.add(key, _sheet([in_low, low, high]), Transform3D.IDENTITY, -1.0, 0.0)
				b.add(PLANK_DARK if not whole else "wood:#a07d57", _sheet([in_low, in_high]), Transform3D.IDENTITY, -1.0, 0.0)
	# Transom, keel, stem, gunwales, ribs, thwarts.
	var stern := PackedVector3Array()
	var stern_top := PackedVector3Array()
	for k: int in 13:
		var u: float = absf(k / 6.0 - 1.0)
		var p: Vector3 = _hull(0.0, u)
		stern.append(at * Vector3(p.x * signf(k - 6.0), p.y, p.z))
		stern_top.append(at * Vector3(p.x * signf(k - 6.0), _hull(0.0, 1.0).y + 0.02, p.z))
	b.add("wood:#7c6a55" if not whole else BLUE, _sheet([stern_top, stern]), Transform3D.IDENTITY, -1.0, 0.0)
	var keel := PackedVector3Array()
	for k: int in 15:
		keel.append(at * (_hull(k / 14.0, 0.0) * Vector3(0, 1, 1) + Vector3(0, -0.03, 0)))
	keel.append(at * (_hull(1.0, 1.0) * Vector3(0, 1, 1) + Vector3(0, 0.07, 0.03)))
	b.tube(PLANK_DARK if not whole else "paint:#9c3d2c", keel, 0.04, 6)
	for side: float in [1.0, -1.0]:
		var rail := PackedVector3Array()
		for k: int in 19:
			rail.append(at * ((_hull(k / 18.0, 1.0) + Vector3(0.015, 0, 0)) * Vector3(side, 1, 1)))
		if whole or side < 0.0:
			b.tube(PLANK, rail, 0.033, 6)
		else:
			b.tube(PLANK, rail.slice(0, 8), 0.033, 6)
			b.tube(PLANK, rail.slice(11), 0.033, 6)
		for r: int in 7:
			var t: float = 0.09 + r * 0.125
			if not whole and side > 0.0 and r == 3:
				continue
			var rib := PackedVector3Array()
			for k: int in 7:
				var p: Vector3 = _hull(t, 0.06 + 0.92 * k / 6.0)
				rib.append(at * Vector3((p.x - 0.03) * side, p.y + 0.02, p.z))
			b.tube(PLANK_DARK, rib, 0.018, 5)
	for t: float in [0.2, 0.47, 0.72]:
		var p: Vector3 = _hull(t, 0.72)
		b.box(PLANK, Vector3(p.x * 2.0 - 0.03, 0.035, 0.24), at * KitMesh.xf(Vector3(0, p.y, p.z)), 0.01)


## Keel up with a hole in it; or right way up on two chocks, painted, with oars and a name.
static func boat(up: bool) -> Node3D:
	var root := Node3D.new()
	var b := _b(120, "restored" if up else "repaired")
	if not up:
		# It lies on one gunwale and a stone, so there is a dark gap under the other side.
		var at: Transform3D = KitMesh.xf(Vector3(0, 0.93, 0), Vector3(-3.5, 0, 173))
		_hull_into(b, false, at)
		b.add("concrete", KitMesh.pebble(1), Transform3D(Basis(Vector3.UP, 0.6).scaled(Vector3(0.24, 0.2, 0.2)), Vector3(0.72, 0.0, 1.35)))
		_heap(b, OLD_SALT, KitMesh.xf(Vector3(0.85, 0, -1.3), Vector3(0, 20, 0)), 0.75, 0.24, 61)
		_heap(b, OLD_SALT, KitMesh.xf(Vector3(-0.95, 0, 0.4)), 0.95, 0.3, 62)
		b.rod(PALE, Vector3(-1.15, 0.05, -1.7), Vector3(-0.75, 0.42, 1.1), 0.028, 6)  # an oar left against it
		b.box(PALE, Vector3(0.17, 0.03, 0.62), KitMesh.look_y(Vector3(-1.18, 0.05, -1.95), Vector3(0.4, 0.37, 2.8)) * KitMesh.xf(Vector3(0, 0.1, 0), Vector3(90, 0, 0)), 0.01)
		solid(root, Vector3(1.7, 1.0, 4.2), Vector3(0, 0.45, 0))
	else:
		_hull_into(b, true, KitMesh.xf(Vector3(0, 0.26, 0)))
		for z: float in [-1.15, 1.0]:
			b.box(PLANK_DARK, Vector3(1.5, 0.16, 0.18), KitMesh.xf(Vector3(0, 0.08, z)), 0.015)
			for s: float in [-1.0, 1.0]:
				b.box(PLANK, Vector3(0.12, 0.5, 0.16), KitMesh.xf(Vector3(s * 0.55, 0.32, z), Vector3(0, 0, -s * 24.0)), 0.015)
		# The tin lid over the old hole, nailed all round.
		var hole: Vector3 = _hull(0.48, 0.86)
		var lid := Transform3D(Basis(Vector3.UP, 0.0) * Basis(Vector3.BACK, 0.12), Vector3(hole.x + 0.05, hole.y + 0.26, hole.z))
		b.box("paint:#8fa3a6", Vector3(0.012, 0.36, 0.62), lid, 0.004)
		for k: int in 10:
			var a: float = TAU * k / 10.0
			b.add("dark_steel", KitMesh.bolt(0.014, 0.012), lid * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.007, clampf(sin(a) * 0.3, -0.15, 0.15), clampf(cos(a) * 0.5, -0.28, 0.28))))
		for s: float in [-1.0, 1.0]:
			b.rod(PALE, Vector3(s * 0.2, 0.86, -1.5), Vector3(s * 0.26, 0.92, 1.35), 0.024, 6)
			b.box(PALE, Vector3(0.15, 0.025, 0.55), KitMesh.xf(Vector3(s * 0.27, 0.925, 1.55), Vector3(-1, s * 1.5, 0)), 0.01)
		# A coil of rope on the stern thwart.
		for k: int in 3:
			var coil := PackedVector3Array()
			for j: int in 15:
				coil.append(Vector3(cos(TAU * j / 14.0) * (0.19 - k * 0.015), 0.82 + k * 0.04, -1.32 + sin(TAU * j / 14.0) * (0.19 - k * 0.015)))
			b.tube(ROPE, coil, 0.022, 5)
		for s: float in [-1.0, 1.0]:
			var text := Label3D.new()
			text.name = "Name%d" % int(s)
			text.text = "STILL HERE"
			text.font = UITheme.face("bold", 1)
			text.font_size = 64
			text.pixel_size = 0.0022
			text.outline_size = 0
			text.modulate = Color(0.95, 0.91, 0.82)
			text.double_sided = false
			text.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
			var at_bow: Vector3 = _hull(0.7, 0.93)
			var ahead: Vector3 = (_hull(0.76, 0.93) - _hull(0.64, 0.93)) * Vector3(s, 1, 1)
			var x_way: Vector3 = ahead.normalized() * -s
			var out: Vector3 = x_way.cross(Vector3.UP).normalized()
			text.transform = Transform3D(Basis(x_way, out.cross(x_way).normalized(), out), at_bow * Vector3(s, 1, 1) + Vector3(0, 0.26, 0) + out * 0.05)
			text.visibility_range_end = 40.0
			root.add_child(text)
		solid(root, Vector3(1.7, 1.2, 4.2), Vector3(0, 0.6, 0))
	return _ground(b, root)


# --- Barrow, nets, washing -----------------------------------------------------------------------------

static func _barrow_into(b: KitMesh.Builder, at: Transform3D, kept: bool) -> void:
	var paint: String = BLUE if kept else "paint:#6b7a74"
	# A tray of four flared boards.
	for s: float in [-1.0, 1.0]:
		b.box(paint, Vector3(0.035, 0.34, 1.0), at * KitMesh.xf(Vector3(s * 0.34, 0.56, 0), Vector3(0, 0, -s * 17.0)), 0.01)
		b.rod(PLANK, at * Vector3(s * 0.2, 0.34, -0.72), at * Vector3(s * 0.33, 0.5, 1.12), 0.03, 7)
		b.rod(PLANK, at * Vector3(s * 0.33, 0.5, 1.12), at * Vector3(s * 0.34, 0.51, 1.3), 0.036, 7)
		b.rod(PLANK_DARK, at * Vector3(s * 0.27, 0.42, 0.38), at * Vector3(s * 0.31, 0.0, 0.5), 0.028, 6)
	b.box(paint, Vector3(0.6, 0.3, 0.035), at * KitMesh.xf(Vector3(0, 0.57, -0.5), Vector3(-22, 0, 0)), 0.01)
	b.box(paint, Vector3(0.6, 0.26, 0.035), at * KitMesh.xf(Vector3(0, 0.55, 0.48), Vector3(16, 0, 0)), 0.01)
	b.box(PLANK, Vector3(0.6, 0.03, 1.0), at * KitMesh.xf(Vector3(0, 0.42, 0)), 0.008)
	# The wheel: rim, hub, spokes.
	var axle := Vector3(0, 0.24, -0.74)
	var rim := PackedVector3Array()
	for k: int in 17:
		rim.append(at * (axle + Vector3(0, cos(TAU * k / 16.0), sin(TAU * k / 16.0)) * 0.22))
	b.tube("dark_steel" if kept else "rusty", rim, 0.026, 6)
	for k: int in 6:
		b.rod(PALE, at * axle, at * (axle + Vector3(0, cos(TAU * k / 6.0), sin(TAU * k / 6.0)) * 0.21), 0.016, 5)
	b.rod("dark_steel", at * (axle + Vector3(-0.24, 0, 0)), at * (axle + Vector3(0.24, 0, 0)), 0.02, 6)


## Sunk to the axle in its last load; or emptied, painted and planted.
static func barrow(kept: bool) -> Node3D:
	var root := Node3D.new()
	var b := _b(130, "restored" if kept else "broken")
	if kept:
		_barrow_into(b, Transform3D.IDENTITY, true)
		b.box("dirt", Vector3(0.62, 0.1, 0.92), KitMesh.xf(Vector3(0, 0.64, 0)), 0.03)
		for k: int in 5:
			KitProps.bush(b, KitMesh.xf(Vector3(-0.16 + 0.32 * (k % 2), 0.68, -0.34 + k * 0.17)), 0.17 + 0.03 * sin(k * 2.0))
		for k: int in 7:  # sea pinks
			var at := Vector3(0.24 * sin(k * 2.4), 0.68, -0.38 + k * 0.125)
			b.rod("paint:#5d7d42", at, at + Vector3(0.02, 0.3, 0.01), 0.008, 4)
			b.add("paint:#e58aa5", KitMesh.pebble(k % 4), Transform3D(Basis().scaled(Vector3.ONE * 0.05), at + Vector3(0.02, 0.29, 0.01)))
		solid(root, Vector3(0.8, 0.9, 1.7), Vector3(0, 0.45, 0))
	else:
		_barrow_into(b, KitMesh.xf(Vector3(0, -0.24, 0.05), Vector3(-9, 0, 15)), false)
		_heap(b, SALT, KitMesh.xf(Vector3(-0.12, -0.02, -0.4)), 1.05, 0.46, 71)
		_heap(b, OLD_SALT, KitMesh.xf(Vector3(0.45, -0.02, 0.3)), 0.95, 0.24, 72)
		b.rod(PALE, Vector3(-0.75, 0.1, -0.5), Vector3(-0.5, 1.35, -0.62), 0.025, 6)  # its shovel, standing in the salt
		b.box("rusty", Vector3(0.24, 0.3, 0.02), KitMesh.xf(Vector3(-0.77, 0.06, -0.49), Vector3(-6, 0, -10)), 0.008)
		b.rod(PALE, Vector3(-0.6, 1.35, -0.62), Vector3(-0.4, 1.35, -0.62), 0.022, 6)
		solid(root, Vector3(1.2, 0.8, 1.7), Vector3(0, 0.4, 0))
	return _ground(b, root)


## Two bays of net on poles. Torn and half down, or mended, with floats along the foot.
static func nets(mended: bool) -> Node3D:
	var root := Node3D.new()
	var b := _b(140, "repaired" if mended else "broken")
	var posts: Array[float] = [-2.9, 0.0, 2.9]
	for k: int in 3:
		var lean: float = 0.0 if mended else [0.05, -0.03, 0.2][k]
		var top := Vector3(posts[k] + lean * 1.4, 2.35, lean)
		b.rod(PLANK_DARK, Vector3(posts[k], -0.3, 0), top, 0.065, 8)
		b.rod(PLANK_DARK, Vector3(posts[k], -0.1, -0.75), top.lerp(Vector3(posts[k], 0, 0), 0.35), 0.038, 6)
		b.cyl(ROPE, 0.085, 0.13, KitMesh.xf(top - Vector3(0, 0.22, 0)), 0.03, 8)
		solid(root, Vector3(0.3, 2.2, 0.3), Vector3(posts[k], 1.1, 0))
	var bar_l := Vector3(-3.15, 2.2, 0.0)
	b.rod(PLANK, bar_l, Vector3(0.15, 2.2, 0.03), 0.045, 7)
	if mended:
		b.rod(PLANK, Vector3(-0.15, 2.24, 0.03), Vector3(3.15, 2.2, 0), 0.045, 7)
	else:  # one end has come down
		b.rod(PLANK, Vector3(-0.1, 2.24, 0.05), Vector3(2.95, 0.62, 0.35), 0.045, 7)
	for bay: int in 2:
		var rows: Array = []
		for r: int in 9:
			var d: float = r / 8.0
			var row := PackedVector3Array()
			for k: int in 17:
				var t: float = k / 16.0
				var x: float = -2.85 + bay * 2.95 + t * 2.75
				var top: Vector3 = Vector3(x, 2.18, 0.03)
				var drop: float = 1.65
				if bay == 1 and not mended:
					top = Vector3(x, lerpf(2.2, 0.66, t), lerpf(0.05, 0.34, t))
					drop = lerpf(1.65, 0.6, t)
				var scallop: float = 0.1 * absf(sin(t * PI * 4.0)) * (1.0 - d)
				row.append(top + Vector3(0.05 * sin(d * 5.0 + t * 3.0), -scallop - d * drop, 0.13 * d * sin(t * 9.0 + bay * 2.0) + 0.16 * d * d))
			rows.append(row)
		var net := MeshInstance3D.new()
		net.name = "Net%d" % bay
		net.mesh = _bare_mesh(_sheet(rows, false))
		net.material_override = net_mat(0.0 if mended else 1.0)
		net.visibility_range_end = SEEN_M
		net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(net)
		var foot: PackedVector3Array = rows[8]
		for k: int in 5:
			if not mended and k % 2 == bay % 2:
				continue
			b.cyl(["paint:#e06a2c", CREAM, BLUE][(k + bay) % 3], 0.07, 0.16, Transform3D(Basis(Vector3.BACK, PI * 0.5), foot[1 + k * 3] + Vector3(0.08, 0, 0)), 0.03, 9)
	if not mended:
		for k: int in 3:  # floats that rolled off
			b.cyl(["paint:#e06a2c", CREAM, BLUE][k], 0.09, 0.2, KitMesh.xf(Vector3(1.5 + k * 0.5, 0.09, 0.9 + 0.3 * sin(k * 2.1)), Vector3(90, k * 50.0, 0)), 0.035, 9)
	else:  # the mender's stool, twine and wooden needle
		b.cyl(PLANK, 0.19, 0.05, KitMesh.xf(Vector3(-1.4, 0.4, 0.95)), 0.015, 12)
		for k: int in 3:
			b.rod(PLANK_DARK, Vector3(-1.4 + cos(k * 2.09) * 0.17, 0, 0.95 + sin(k * 2.09) * 0.17), Vector3(-1.4 + cos(k * 2.09) * 0.1, 0.4, 0.95 + sin(k * 2.09) * 0.1), 0.02, 6)
		b.cyl(RED, 0.075, 0.13, KitMesh.xf(Vector3(-1.4, 0.45, 0.95)), 0.03, 10)
		b.box(PALE, Vector3(0.03, 0.012, 0.22), KitMesh.xf(Vector3(-1.29, 0.46, 0.97), Vector3(0, 30, 0)), 0.004)
	return _ground(b, root)


static func _bare_mesh(prim: Array) -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = prim[0]
	a[Mesh.ARRAY_NORMAL] = prim[1]
	a[Mesh.ARRAY_TEX_UV] = prim[3]
	a[Mesh.ARRAY_INDEX] = prim[4]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func net_mat(torn: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Net
	m.set_shader_parameter("torn", torn)
	return m


## A clothes line. For years one grey sock; later what a crab wears.
static func line(washing: bool) -> Node3D:
	var root := Node3D.new()
	var b := _b(150, "repaired")
	for s: float in [-1.0, 1.0]:
		var lean: float = 0.0 if washing else s * -0.1
		b.rod(PLANK_DARK, Vector3(s * 2.5, -0.3, 0), Vector3(s * (2.5 + lean), 2.0, 0), 0.055, 7)
		b.box(PLANK, Vector3(0.07, 0.07, 0.8), KitMesh.xf(Vector3(s * (2.5 + lean), 1.93, 0)), 0.012)
		solid(root, Vector3(0.26, 2.0, 0.26), Vector3(s * 2.5, 1.0, 0))
	var sag: float = 0.14 if washing else 0.4
	for z: float in [-0.32, 0.32]:
		var rope := PackedVector3Array()
		for k: int in 13:
			rope.append(_on_line(k / 12.0, sag, z))
		b.tube(ROPE, rope, 0.012, 5)
	if not washing:
		_sock(b, _on_line(0.62, sag, 0.32), "pad:#8f8d86", "pad:#77756f", 1.5, 0.2)
		for k: int in 5:
			_peg(b, _on_line(0.12 + k * 0.17, sag, 0.32 if k % 2 else -0.32))
		return _ground(b, root)
	# Eight socks, a jumper with ten sleeves, a tea towel.
	for k: int in 8:
		_sock(b, _on_line(0.07 + k * 0.062, sag, 0.32), "pad:#c8483a" if k % 2 == 0 else "pad:#e9dfc8", "pad:#e9dfc8" if k % 2 == 0 else "pad:#c8483a", 1.0, 0.12 * sin(k * 1.3))
	var at: Vector3 = _on_line(0.77, sag, 0.32)
	var knit: String = "pad:#d9a53c"
	b.add(knit, _sheet(_cloth(Vector2(0.62, 0.62), 0.05, 1.0)), KitMesh.xf(at), -1.0, 0.0)
	b.add(knit, _sheet(_cloth(Vector2(0.62, 0.62), 0.05, 2.0)), KitMesh.xf(at + Vector3(0, 0, -0.05)), -1.0, 0.0)
	b.box("pad:#a8412f", Vector3(0.6, 0.06, 0.075), KitMesh.xf(at + Vector3(0, -0.6, -0.02)), 0.012)
	for s: float in [-1.0, 1.0]:
		for k: int in 5:
			var arm := at + Vector3(s * 0.3, -0.06 - k * 0.115, -0.02)
			b.tube(knit, PackedVector3Array([arm, arm + Vector3(s * 0.12, -0.03, 0.01), arm + Vector3(s * 0.2, -0.1 - 0.012 * k, 0.02)]), 0.037, 7)
			b.rod("pad:#a8412f", arm + Vector3(s * 0.2, -0.1 - 0.012 * k, 0.02), arm + Vector3(s * 0.215, -0.135 - 0.012 * k, 0.02), 0.04, 7)
	for x: float in [-0.24, 0.24]:
		_peg(b, at + Vector3(x, 0, 0))
	for k: int in 2:
		var towel: Vector3 = _on_line(0.3 + k * 0.38, sag, -0.32)
		b.add(["pad:#7fa6b5", "pad:#e9dfc8"][k], _sheet(_cloth(Vector2(1.15, 0.85), 0.09, k * 2.0)), KitMesh.xf(towel), -1.0, 0.0)
		for j: int in 3:
			b.box(["pad:#e9dfc8", "pad:#7fa6b5"][k], Vector3(1.13, 0.035, 0.016), KitMesh.xf(towel + Vector3(0, -0.66 + j * 0.07, 0.02)), 0.003)
		for x: float in [-0.5, 0.5]:
			_peg(b, towel + Vector3(x, 0, 0))
	return _ground(b, root)


static func _on_line(t: float, sag: float, z: float) -> Vector3:
	return Vector3(lerpf(-2.45, 2.45, t), 1.96 - sag * 4.0 * t * (1.0 - t), z)


static func _peg(b: KitMesh.Builder, at: Vector3) -> void:
	b.box(PALE, Vector3(0.022, 0.1, 0.028), KitMesh.xf(at + Vector3(0, -0.01, 0), Vector3(0, 0, 4)), 0.005)


static func _sock(b: KitMesh.Builder, at: Vector3, color: String, band: String, size: float, turn: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at)
	b.tube(color, PackedVector3Array([t * Vector3(0, 0, 0), t * Vector3(0.004, -0.14, 0), t * Vector3(0.012, -0.21, 0), t * Vector3(0.05, -0.245, 0), t * Vector3(0.12, -0.25, 0)]), 0.036 * size, 8)
	b.add(band, KitMesh.pebble(2), t * Transform3D(Basis(Vector3.BACK, -PI * 0.5).scaled(Vector3(0.036, 0.04, 0.036)), Vector3(0.115, -0.25, 0)))
	for y: float in [-0.035, -0.1]:
		b.rod(band, t * Vector3(0, y, 0), t * Vector3(0.001, y - 0.026, 0), 0.038 * size, 8)
	_peg(b, at)


# --- The tide gauge ---------------------------------------------------------------------------------------

## Where Lumi's own mark goes: the board's face at his height.
const LUMI_MARK := Vector3(0, 1.3, 0.075)


## A tall board in the ground that measured the sea and, in between, the children.
static func gauge() -> Node3D:
	var root := Node3D.new()
	var b := _b(160, "repaired")
	b.box(PLANK_DARK, Vector3(0.2, 4.0, 0.16), KitMesh.xf(Vector3(0, 1.7, -0.09)), 0.02)
	b.box(CREAM, Vector3(0.46, 3.3, 0.06), KitMesh.xf(Vector3(0, 1.9, 0.02)), 0.012)
	for k: int in 32:
		var y: float = 0.32 + k * 0.1
		var wide: float = 0.2 if k % 5 == 0 else 0.09
		b.box("paint:#23282c" if k % 10 < 5 else RED, Vector3(wide, 0.028, 0.012), KitMesh.xf(Vector3(0.22 - wide * 0.5, y, 0.052)), 0.002)
	for k: int in 7:
		_ink(root, str(k), Vector3(0.0, 0.37 + k * 0.5, 0.056), 0.0021, Color(0.14, 0.16, 0.17), true)
	b.box(PLANK, Vector3(0.62, 0.06, 0.3), KitMesh.xf(Vector3(0, 3.6, -0.02), Vector3(8, 0, 0)), 0.015)
	for s: float in [-1.0, 1.0]:
		b.rod(PLANK_DARK, Vector3(s * 0.5, -0.1, -0.35), Vector3(s * 0.06, 1.1, -0.12), 0.04, 6)
	for k: int in 5:
		b.add("concrete", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.4).scaled(Vector3(0.24, 0.2, 0.2)), Vector3(cos(k * 1.26) * 0.36, -0.03, sin(k * 1.26) * 0.3)))
	# The salt line: how high the sea has stood.
	b.box("pad:#ddd6c8", Vector3(0.475, 0.16, 0.066), KitMesh.xf(Vector3(0, 0.3, 0.02)), 0.02)
	for m: Array in [["THE BIG ONE", 3.36, -1.5], ["NOT SO BIG", 2.87, 2.0], ["PIM, 7", 1.62, -2.0], ["PIM, 6", 1.45, 1.5], ["PIM, 4", 1.02, -2.5], ["CAT, ON TIPTOE", 0.66, 1.0], ["CAT", 0.44, -1.0]]:
		_scratch(b, root, str(m[0]), float(m[1]), float(m[2]))
	solid(root, Vector3(0.6, 3.4, 0.5), Vector3(0, 1.7, -0.1))
	return _ground(b, root)


## A line cut into the board's left half with a name to it.
static func _scratch(b: KitMesh.Builder, root: Node3D, text: String, y: float, tilt: float) -> void:
	b.box("paint:#5b4632", Vector3(0.24, 0.012, 0.006), KitMesh.xf(Vector3(-0.1, y, 0.052), Vector3(0, 0, tilt)), 0.001)
	_ink(root, text, Vector3(-0.1, y + 0.036, 0.057), minf(0.00125, 0.0165 / maxf(text.length(), 6)), Color(0.36, 0.26, 0.17), false)


static func _ink(root: Node3D, text: String, at: Vector3, px: float, color: Color, bold: bool) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.face("bold" if bold else "regular", 1)
	l.font_size = 40
	l.pixel_size = px
	l.outline_size = 0
	l.modulate = color
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.position = at
	l.visibility_range_end = 22.0
	root.add_child(l)
	return l


## The mark Lumi's visit leaves.
static func lumi_mark() -> Node3D:
	var root := Node3D.new()
	var b := _b(161, "restored")
	_scratch(b, root, "LUMI", LUMI_MARK.y, 1.0)
	return _ground(b, root)


# --- The forecast set ------------------------------------------------------------------------------------

## A harbour loudspeaker on a post with its receiver under a little roof. "Needle" turns.
static func radio() -> Node3D:
	var root := Node3D.new()
	var b := _b(170, "repaired")
	b.box(PLANK_DARK, Vector3(0.15, 2.5, 0.15), KitMesh.xf(Vector3(0, 1.1, -0.2)), 0.02)
	b.box(PLANK, Vector3(0.95, 0.05, 0.5), KitMesh.xf(Vector3(0, 0.86, 0.0)), 0.012)
	b.rod(PLANK_DARK, Vector3(0, 0.45, -0.15), Vector3(0, 0.84, 0.18), 0.03, 6)
	# The set: a round-shouldered wooden case.
	b.box("wood:#7a4a2b", Vector3(0.68, 0.44, 0.28), KitMesh.xf(Vector3(0, 1.12, -0.0)), 0.06, 3)
	b.box("paint:#d8c79a", Vector3(0.3, 0.3, 0.02), KitMesh.xf(Vector3(-0.15, 1.12, 0.14)), 0.02, 2)
	for k: int in 6:
		b.box("wood:#5b3620", Vector3(0.018, 0.28, 0.014), KitMesh.xf(Vector3(-0.27 + k * 0.048, 1.12, 0.153)), 0.004)
	var face := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.18, 1.17, 0.13))
	b.cyl("paint:#b98d3d", 0.115, 0.022, face, 0.006, 20)
	b.cyl(CREAM, 0.1, 0.028, face, 0.004, 20)
	for k: int in 9:
		var a: float = PI * (0.1 + 0.8 * k / 8.0)
		b.box("paint:#23282c", Vector3(0.006, 0.02, 0.004), Transform3D(Basis(Vector3.BACK, a - PI * 0.5), Vector3(0.18 + cos(a) * 0.08, 1.17 + sin(a) * 0.08, 0.159)), 0.001)
	for s: float in [-1.0, 1.0]:
		b.cyl("paint:#2c2622", 0.032, 0.04, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.18 + s * 0.075, 0.985, 0.135)), 0.008, 12)
	# Roof of two boards, the grey horn on the post's top, a wire down.
	b.box(PALE, Vector3(1.1, 0.035, 0.42), KitMesh.xf(Vector3(0, 1.53, 0.14), Vector3(17, 0, 0)), 0.01)
	b.box(PLANK, Vector3(1.1, 0.035, 0.42), KitMesh.xf(Vector3(0, 1.53, -0.22), Vector3(-17, 0, 0)), 0.01)
	for s: float in [-1.0, 1.0]:
		b.rod(PLANK_DARK, Vector3(s * 0.43, 0.86, 0.17), Vector3(s * 0.43, 1.5, 0.2), 0.022, 6)
	var horn := PackedVector3Array([Vector3(0.0, 0, 0), Vector3(0.06, 0, 0), Vector3(0.07, 0.12, 0), Vector3(0.09, 0.22, 0), Vector3(0.15, 0.34, 0), Vector3(0.27, 0.44, 0.7), Vector3(0.28, 0.45, 1), Vector3(0.25, 0.435, 0), Vector3(0.12, 0.32, 0), Vector3(0.05, 0.2, 0), Vector3(0, 0.18, 0)])
	b.add("paint:#7f8f8d", KitMesh.lathe(horn, 18), KitMesh.look_y(Vector3(0, 2.3, -0.32), Vector3(0, 0.12, 1)))
	b.tube("paint:#2c2622", PackedVector3Array([Vector3(0.05, 2.28, -0.28), Vector3(0.11, 2.0, -0.29), Vector3(0.1, 1.6, -0.3), Vector3(0.14, 1.2, -0.25)]), 0.01, 5)
	_part(root, "Body", b)
	var n := _b(171, "restored")
	n.box(RED, Vector3(0.008, 0.075, 0.005), KitMesh.xf(Vector3(0, 0.034, 0)), 0.001)
	_part(root, "Needle", n, KitMesh.xf(Vector3(0.18, 1.17, 0.162), Vector3(0, 0, 50)))
	solid(root, Vector3(0.95, 2.4, 0.5), Vector3(0, 1.2, -0.05))
	return root


# --- The hammock ------------------------------------------------------------------------------------------

const HAMMOCK_Y: float = 1.35


## Two posts and a striped hammock. "Swing" turns round the line between its ends.
static func hammock() -> Node3D:
	var root := Node3D.new()
	var b := _b(180, "repaired")
	for s: float in [-1.0, 1.0]:
		b.rod(PLANK_DARK, Vector3(s * 1.72, -0.3, 0), Vector3(s * 1.86, 1.75, 0), 0.075, 8)
		b.rod(PLANK_DARK, Vector3(s * 2.5, -0.1, 0), Vector3(s * 1.83, 1.3, 0), 0.045, 6)
		b.cyl(ROPE, 0.1, 0.12, KitMesh.xf(Vector3(s * 1.835, HAMMOCK_Y - 0.06, 0), Vector3(0, 0, -s * 4.0)), 0.03, 8)
		solid(root, Vector3(0.35, 1.7, 0.35), Vector3(s * 1.85, 0.85, 0))
	_part(root, "Body", b)
	var c := _b(181, "restored")
	const N: int = 24
	for stripe: int in 7:
		var rows: Array = []
		for e: int in 3:
			var row := PackedVector3Array()
			var w: float = ((stripe + e * 0.5) / 7.0 - 0.5) * 2.0
			for k: int in N + 1:
				var t: float = k / float(N)
				var x: float = lerpf(-1.3, 1.3, t)
				var belly: float = 4.0 * t * (1.0 - t)
				row.append(Vector3(x, -0.18 - 0.5 * belly + 0.24 * w * w * (0.45 + 0.55 * belly), w * (0.34 + 0.12 * belly)))
			rows.append(row)
		c.add(["pad:#cf4c38", "pad:#efe6d2", "pad:#3f7f96"][[0, 1, 2, 1, 0, 1, 2][stripe]], _sheet(rows), Transform3D.IDENTITY, -1.0, 0.0)
	for s: float in [-1.0, 1.0]:
		c.rod(PALE, Vector3(s * 1.31, -0.0, -0.38), Vector3(s * 1.31, -0.0, 0.38), 0.022, 6)
		for k: int in 7:
			var z: float = -0.33 + k * 0.11
			c.rod(ROPE, Vector3(s * 1.31, 0.0, z), Vector3(s * 1.8, 0.0, 0), 0.007, 4)
	_part(root, "Swing", c, KitMesh.xf(Vector3(0, HAMMOCK_Y, 0)))
	return root


static func boot() -> Node3D:
	var root := Node3D.new()
	var b := _b(185, "restored")
	var rubber: String = "paint:#3d6b4c"
	b.tube(rubber, PackedVector3Array([Vector3(0, 0.44, 0), Vector3(0.002, 0.25, 0), Vector3(0, 0.12, 0.01)]), 0.075, 12)
	b.add(rubber, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.8, 0, 0), Vector3(1, 0.25, 0), Vector3(0.92, 0.7, 0), Vector3(0.55, 1.0, 0), Vector3(0, 1.08, 0)]), 14), Transform3D(Basis().scaled(Vector3(0.085, 0.12, 0.17)), Vector3(0.008, 0.02, 0.085)))
	b.box("paint:#d9cfae", Vector3(0.17, 0.025, 0.34), KitMesh.xf(Vector3(0.006, 0.014, 0.075)), 0.012, 2)
	b.cyl("paint:#2b4c36", 0.082, 0.04, KitMesh.xf(Vector3(0, 0.42, 0)), 0.012, 14)
	b.cyl("paint:#14110f", 0.062, 0.006, KitMesh.xf(Vector3(0, 0.458, 0)), 0.001, 12)
	return _ground(b, root)


## What the hammock had been keeping: a pillow, stitched "NOT YOURS".
static func pillow() -> Node3D:
	var root := Node3D.new()
	var b := _b(186, "restored")
	var rows: Array = []
	for r: int in 9:
		var row := PackedVector3Array()
		for k: int in 13:
			var x: float = k / 6.0 - 1.0
			var z: float = r / 4.0 - 1.0
			var puff: float = pow(maxf((1.0 - x * x * x * x) * (1.0 - z * z * z * z), 0.0), 0.5)
			row.append(Vector3(x * 0.3 * (1.0 - 0.07 * (1.0 - z * z)), 0.075 + 0.075 * puff, z * 0.2 * (1.0 - 0.1 * (1.0 - x * x))))
		rows.append(row)
	b.add("pad:#e9dfc8", _sheet(rows, false, true), Transform3D.IDENTITY, -1.0, 0.0)
	b.add("pad:#d3c7ab", _sheet(rows, false, true), Transform3D(Basis.from_scale(Vector3(1, -1, -1)), Vector3(0, 0.15, 0)), -1.0, 0.0)
	var l: Label3D = _ink(root, "NOT YOURS", Vector3(0, 0.166, 0.0), 0.0022, Color(0.66, 0.22, 0.16), true)
	l.rotation.x = -PI * 0.5
	return _ground(b, root)


# --- The salter's hut ---------------------------------------------------------------------------------------

const HUT := Vector3(2.7, 2.25, 2.1)
const DOOR_W: float = 0.98


## A small hut with a room in it. "Door" turns on its hinge; "Lamp" is lit once it has opened.
static func hut() -> Node3D:
	var root := Node3D.new()
	var b := _b(190, "repaired")
	var hx: float = HUT.x * 0.5
	var hz: float = HUT.z * 0.5
	b.box(PLANK_DARK, Vector3(HUT.x + 0.1, 0.12, HUT.z + 0.1), KitMesh.xf(Vector3(0, 0.03, 0)), 0.015)
	# Upright boards all round, with a gap for the door in the front; the inside is lined pale.
	var door_x0: float = -0.05
	var walls: Array = [[Vector3(-hx, 0, -hz), Vector3(1, 0, 0), HUT.x, Vector3(0, 0, -1)], [Vector3(-hx, 0, -hz), Vector3(0, 0, 1), HUT.z, Vector3(-1, 0, 0)],
		[Vector3(hx, 0, -hz), Vector3(0, 0, 1), HUT.z, Vector3(1, 0, 0)], [Vector3(-hx, 0, hz), Vector3(1, 0, 0), HUT.x, Vector3(0, 0, 1)]]
	for wi: int in 4:
		var from: Vector3 = walls[wi][0]
		var way: Vector3 = walls[wi][1]
		var out: Vector3 = walls[wi][3]
		var n: int = roundi(float(walls[wi][2]) / 0.225)
		var step: float = float(walls[wi][2]) / n
		for k: int in n:
			var at: Vector3 = from + way * (k + 0.5) * step
			if wi == 3 and at.x > door_x0 and at.x < door_x0 + DOOR_W + 0.12:
				continue
			var turn := Basis(way, Vector3.UP, way.cross(Vector3.UP))
			var gable: float = 0.0 if wi == 0 or wi == 3 else (hz - absf(at.z)) * 0.5
			b.box("paint:#5f94a8" if (k * 7 + wi) % 5 else "paint:#6fa0b0", Vector3(step - 0.012, HUT.y + gable, 0.04), Transform3D(turn, at + Vector3(0, (HUT.y + gable) * 0.5 + 0.05, 0)), 0.006)
			b.box("wood:#b79a72", Vector3(step + 0.01, HUT.y + gable, 0.012), Transform3D(turn, at - out * 0.035 + Vector3(0, (HUT.y + gable) * 0.5 + 0.05, 0)), 0.002)
	for x: float in [-hx, hx]:
		for z: float in [-hz, hz]:
			b.box(CREAM, Vector3(0.13, HUT.y + 0.08, 0.13), KitMesh.xf(Vector3(x, HUT.y * 0.5 + 0.06, z)), 0.012)
	# Door frame, step, floor.
	var dx: float = door_x0 + 0.06
	for x: float in [dx - 0.04, dx + DOOR_W + 0.04]:
		b.box(CREAM, Vector3(0.1, 2.0, 0.12), KitMesh.xf(Vector3(x, 1.05, hz + 0.01)), 0.012)
	b.box(CREAM, Vector3(DOOR_W + 0.3, 0.12, 0.14), KitMesh.xf(Vector3(dx + DOOR_W * 0.5, 2.08, hz + 0.01)), 0.012)
	b.box("paint:#5f94a8", Vector3(DOOR_W + 0.16, 0.2, 0.04), KitMesh.xf(Vector3(dx + DOOR_W * 0.5, 2.22, hz)), 0.006)
	b.box(PLANK, Vector3(1.2, 0.08, 0.34), KitMesh.xf(Vector3(dx + DOOR_W * 0.5, 0.04, hz + 0.22)), 0.012)
	for k: int in 8:
		b.box(PALE, Vector3(HUT.x - 0.1, 0.02, 0.24), KitMesh.xf(Vector3(0, 0.1, -hz + 0.17 + k * 0.255)), 0.004)
	# Tin roof in two slopes, ridge, stove pipe.
	for s: float in [-1.0, 1.0]:
		for k: int in 9:
			b.box("paint:#a8503c" if k % 4 else "paint:#8f4a3b", Vector3(0.35, 0.03, 1.38), KitMesh.xf(Vector3(-1.4 + k * 0.35, HUT.y + 0.32, s * 0.6), Vector3(s * 26.5, 0, 0)), 0.008)
			b.rod("paint:#8f4a3b", Vector3(-1.4 + k * 0.35 - 0.17, HUT.y + 0.64, s * 0.02), Vector3(-1.4 + k * 0.35 - 0.17, HUT.y + 0.03, s * 1.22), 0.02, 5)
	b.rod("paint:#8f4a3b", Vector3(-1.6, HUT.y + 0.645, 0), Vector3(1.6, HUT.y + 0.645, 0), 0.05, 8)
	b.rod("dark_steel", Vector3(-0.95, HUT.y + 0.3, -0.5), Vector3(-0.95, HUT.y + 1.15, -0.5), 0.07, 10)
	b.cyl("dark_steel", 0.14, 0.05, KitMesh.xf(Vector3(-0.95, HUT.y + 1.2, -0.5)), 0.015, 10)
	# A window left of the door, its sill with a shell on it.
	b.box(CREAM, Vector3(0.74, 0.66, 0.06), KitMesh.xf(Vector3(-0.72, 1.42, hz + 0.02)), 0.012)
	b.box("paint:#2b3a40", Vector3(0.6, 0.52, 0.02), KitMesh.xf(Vector3(-0.72, 1.42, hz + 0.05)), 0.004)
	b.box(CREAM, Vector3(0.03, 0.54, 0.03), KitMesh.xf(Vector3(-0.72, 1.42, hz + 0.062)), 0.005)
	b.box(CREAM, Vector3(0.62, 0.03, 0.03), KitMesh.xf(Vector3(-0.72, 1.42, hz + 0.062)), 0.005)
	b.box(CREAM, Vector3(0.84, 0.05, 0.18), KitMesh.xf(Vector3(-0.72, 1.07, hz + 0.09)), 0.01)
	b.add("coral:#e8c9a8", KitMesh.pebble(3), Transform3D(Basis().scaled(Vector3(0.07, 0.07, 0.05)), Vector3(-0.95, 1.1, hz + 0.1)))
	_breakfast(b)
	_part(root, "Body", b)
	# The door: boards, two battens, a brace, a latch; its hinge is on the frame's left.
	var d := _b(191, "repaired")
	for k: int in 5:
		d.box(RED if k != 2 else "paint:#b83a2b", Vector3(DOOR_W / 5.0 - 0.01, 1.9, 0.035), KitMesh.xf(Vector3((k + 0.5) * DOOR_W / 5.0, 0.95, 0)), 0.006)
	for y: float in [0.35, 1.55]:
		for z: float in [-0.028, 0.028]:
			d.box("paint:#a93527", Vector3(DOOR_W - 0.1, 0.12, 0.024), KitMesh.xf(Vector3(DOOR_W * 0.5, y, z)), 0.006)
		d.box("dark_steel", Vector3(0.34, 0.045, 0.012), KitMesh.xf(Vector3(0.18, y, 0.044)), 0.004)
	d.box("paint:#a93527", Vector3(0.1, 1.32, 0.022), KitMesh.xf(Vector3(DOOR_W * 0.5, 0.95, -0.03), Vector3(0, 0, 33)), 0.006)
	for z: float in [-0.06, 0.06]:
		d.rod("dark_steel", Vector3(DOOR_W - 0.1, 0.9, z), Vector3(DOOR_W - 0.1, 1.06, z), 0.014, 6)
	_part(root, "Door", d, KitMesh.xf(Vector3(dx, 0.1, hz + 0.02)))
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.position = Vector3(0.35, 1.75, 0.0)
	lamp.light_color = Color(1.0, 0.8, 0.52)
	lamp.light_energy = 1.5
	lamp.omni_range = 3.4
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 50.0
	lamp.distance_fade_length = 15.0
	lamp.visible = false
	root.add_child(lamp)
	solid(root, Vector3(HUT.x, 2.4, 0.12), Vector3(0, 1.2, -hz))
	solid(root, Vector3(0.12, 2.4, HUT.z), Vector3(-hx, 1.2, 0))
	solid(root, Vector3(0.12, 2.4, HUT.z), Vector3(hx, 1.2, 0))
	solid(root, Vector3(1.35, 2.4, 0.12), Vector3(-0.68, 1.2, hz))
	solid(root, Vector3(0.24, 2.4, 0.12), Vector3(1.23, 1.2, hz))
	solid(root, Vector3(1.6, 1.0, 1.1), Vector3(0.25, 0.5, -0.45))  # the table: Lumi reads from the door
	return root


const NOTE_AT := Vector3(0.5, 0.86, 0.02)


## Laid for two: cloth, eggs, toast in its rack, cups, a sprig in a glass, two stools, and the note.
static func _breakfast(b: KitMesh.Builder) -> void:
	var c := Vector3(0.4, 0.8, -0.35)
	b.box(PLANK, Vector3(1.35, 0.05, 0.86), KitMesh.xf(c - Vector3(0, 0.03, 0)), 0.012)
	for x: float in [-0.58, 0.58]:
		for z: float in [-0.34, 0.34]:
			b.rod(PLANK_DARK, c + Vector3(x, -0.05, z), c + Vector3(x * 1.05, -0.7, z * 1.05), 0.035, 7)
	b.box("pad:#efe7d6", Vector3(1.28, 0.012, 0.8), KitMesh.xf(c), 0.004)
	b.box("pad:#efe7d6", Vector3(1.28, 0.2, 0.012), KitMesh.xf(c + Vector3(0, -0.095, 0.402)), 0.004)
	for k: int in 6:  # red checks
		b.box("pad:#c8483a", Vector3(0.05, 0.004, 0.8), KitMesh.xf(c + Vector3(-0.52 + k * 0.208, 0.007, 0)), 0.001)
		b.box("pad:#c8483a", Vector3(0.05, 0.2, 0.004), KitMesh.xf(c + Vector3(-0.52 + k * 0.208, -0.095, 0.409)), 0.001)
	for k: int in 3:
		b.box("pad:#c8483a", Vector3(1.28, 0.004, 0.05), KitMesh.xf(c + Vector3(0, 0.0085, -0.26 + k * 0.26)), 0.001)
	var plate := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.09, 0, 0), Vector3(0.155, 0.02, 1), Vector3(0.15, 0.027, 0), Vector3(0.09, 0.01, 0), Vector3(0, 0.01, 0)])
	for s: float in [-1.0, 1.0]:
		var p: Vector3 = c + Vector3(s * 0.4, 0.012, 0.1)
		b.add("pad:#dfe8ea", KitMesh.lathe(plate, 20), KitMesh.xf(p))
		# A fried egg each, sunny side up, and a mug.
		b.add("pad:#fbf7ee", KitMesh.pebble(1 if s > 0.0 else 2), Transform3D(Basis(Vector3.UP, s).scaled(Vector3(0.082, 0.014, 0.075)), p + Vector3(0, 0.012, 0)))
		b.add("pad:#f0a52a", KitMesh.lathe(PackedVector3Array([Vector3(0.034, 0, 0), Vector3(0.03, 0.013, 0), Vector3(0.016, 0.021, 0), Vector3(0, 0.023, 0)]), 14), KitMesh.xf(p + Vector3(0.008, 0.02, 0.005)))
		b.box("steel", Vector3(0.014, 0.006, 0.18), KitMesh.xf(p + Vector3(0.2, 0.0, 0)), 0.002)
		b.box("steel", Vector3(0.016, 0.006, 0.17), KitMesh.xf(p + Vector3(-0.2, 0.0, 0)), 0.002)
		var mug: Vector3 = p + Vector3(0.15, 0.0, -0.21)
		var paint: String = "pad:#c8483a" if s > 0.0 else "pad:#3f7f96"
		b.add(paint, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.042, 0, 0), Vector3(0.045, 0.09, 1), Vector3(0.039, 0.09, 0), Vector3(0.038, 0.065, 0), Vector3(0, 0.065, 0)]), 16), KitMesh.xf(mug))
		b.cyl("pad:#7a4a26", 0.038, 0.003, KitMesh.xf(mug + Vector3(0, 0.068, 0)), 0.001, 14)
		b.tube(paint, PackedVector3Array([mug + Vector3(0.042, 0.075, 0), mug + Vector3(0.075, 0.066, 0), mug + Vector3(0.075, 0.032, 0), mug + Vector3(0.042, 0.022, 0)]), 0.008, 6)
	# Toast in a rack, a glass with a green sprig.
	var r: Vector3 = c + Vector3(0.02, 0.02, -0.16)
	for k: int in 4:
		b.box("pad:#b87b3e", Vector3(0.11, 0.1, 0.016), KitMesh.xf(r + Vector3(0, 0.055, -0.06 + k * 0.036), Vector3(-7, 0, 0)), 0.012, 2)
		b.box("pad:#e2bd82", Vector3(0.09, 0.08, 0.018), KitMesh.xf(r + Vector3(0, 0.055, -0.06 + k * 0.036), Vector3(-7, 0, 0)), 0.008)
	for s: float in [-1.0, 1.0]:
		b.rod("steel", r + Vector3(s * 0.062, 0.005, -0.085), r + Vector3(s * 0.062, 0.005, 0.075), 0.006, 5)
	var v: Vector3 = c + Vector3(0.05, 0.01, 0.08)
	b.cyl("pad:#9fc3c0", 0.034, 0.1, KitMesh.xf(v), 0.006, 12)
	for k: int in 6:
		var tip: Vector3 = v + Vector3(0.08 * cos(k * 1.9), 0.17 + 0.03 * k, 0.07 * sin(k * 1.9))
		b.rod("paint:#5d7d42", v + Vector3(0, 0.09, 0), tip, 0.004, 4)
		b.add("paint:#6f9a48", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, -k * 1.9).scaled(Vector3(0.045, 0.012, 0.024)), tip))
	# One stool of the usual size, and one that is not.
	for s: float in [-1.0, 1.0]:
		var big: float = 1.0 if s < 0.0 else 0.62
		var q := Vector3(c.x + s * 0.86, 0.1, c.z + 0.05)
		b.cyl(PALE, 0.16 * big, 0.04, KitMesh.xf(q + Vector3(0, 0.44 * big, 0)), 0.012, 12)
		for k: int in 3:
			b.rod(PLANK_DARK, q + Vector3(cos(k * 2.09) * 0.15, 0, sin(k * 2.09) * 0.15) * Vector3(big, 1, big), q + Vector3(cos(k * 2.09) * 0.09, 0.44, sin(k * 2.09) * 0.09) * big, 0.018, 6)
	b.box("pad:#f7f1df", Vector3(0.16, 0.004, 0.12), KitMesh.xf(Vector3(NOTE_AT.x - 0.04, 0.822, -0.02), Vector3(0, 14, 0)), 0.001)
	for k: int in 4:
		b.box("pad:#5a6a78", Vector3(0.11 - 0.02 * (k % 3), 0.002, 0.005), KitMesh.xf(Vector3(NOTE_AT.x - 0.04, 0.825, -0.055 + k * 0.022), Vector3(0, 14, 0)), 0.0005)
	# Behind it a shelf with jars, a calendar that stopped, a coat on its hook.
	b.box(PLANK_DARK, Vector3(1.5, 0.035, 0.2), KitMesh.xf(Vector3(0.3, 1.5, -0.92)), 0.008)
	for k: int in 6:
		var j := Vector3(-0.3 + k * 0.23, 1.52, -0.92)
		b.cyl(["pad:#c8483a", "pad:#efe7d6", "pad:#9fb7a0", "pad:#e0b04c"][k % 4], 0.055 + 0.01 * sin(k * 2.0), 0.13 + 0.03 * sin(k * 1.3), KitMesh.xf(j), 0.015, 12)
		b.cyl("paint:#b98d3d", 0.05, 0.02, KitMesh.xf(j + Vector3(0, 0.13 + 0.03 * sin(k * 1.3), 0)), 0.005, 12)
	b.box("pad:#f7f1df", Vector3(0.26, 0.32, 0.012), KitMesh.xf(Vector3(-0.85, 1.45, -0.98)), 0.003)
	b.box("pad:#c8483a", Vector3(0.26, 0.08, 0.016), KitMesh.xf(Vector3(-0.85, 1.58, -0.978)), 0.003)


# --- The crab ---------------------------------------------------------------------------------------------

## A red barrel afloat on its side with a tenant: "Crab" sits in the open end, "ClawL" and "ClawR"
## turn at the shoulder.
static func crab_barrel() -> Node3D:
	var root := Node3D.new()
	var b := _b(200, "repaired")
	# Open at +Z: a wall inside and out.
	var wall := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.29, 0, 0), Vector3(0.31, 0.02, 1), Vector3(0.31, 0.3, 0), Vector3(0.328, 0.315, 1), Vector3(0.31, 0.33, 0),
		Vector3(0.31, 0.6, 0), Vector3(0.328, 0.615, 1), Vector3(0.31, 0.63, 0), Vector3(0.31, 0.88, 0), Vector3(0.322, 0.9, 1), Vector3(0.29, 0.9, 1), Vector3(0.285, 0.86, 0), Vector3(0.28, 0.3, 0), Vector3(0, 0.3, 0)])
	var lie := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.12, -0.45))
	b.add("paint:barrel", KitMesh.lathe(wall.slice(0, 12), 20), lie)
	b.add("paint:#4a2018", KitMesh.lathe(wall.slice(11), 20), lie)
	# A curtain rail and a scrap of curtain, tied back: he means to stay.
	b.rod(PALE, Vector3(-0.27, 0.33, 0.46), Vector3(0.27, 0.33, 0.46), 0.012, 5)
	for s: float in [-1.0, 1.0]:
		b.add("pad:#7fa6b5", _sheet(_cloth(Vector2(0.15, 0.3), 0.05, s)), KitMesh.xf(Vector3(s * 0.2, 0.33, 0.465), Vector3(0, 0, s * 12.0)), -1.0, 0.0)
	b.cyl("dark_steel", 0.045, 0.3, KitMesh.xf(Vector3(0.06, 0.38, -0.2)), 0.01, 9)
	b.cyl("dark_steel", 0.075, 0.025, KitMesh.xf(Vector3(0.06, 0.7, -0.2)), 0.008, 9)
	_part(root, "Body", b)
	var c := _b(201, "restored")
	c.add(SHELL, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.7, 0.02, 0), Vector3(1, 0.3, 0), Vector3(0.93, 0.62, 0), Vector3(0.6, 0.92, 0), Vector3(0, 1.02, 0)]), 16), Transform3D(Basis().scaled(Vector3(0.17, 0.13, 0.125)), Vector3(0, 0.03, 0)))
	for k: int in 5:
		c.add(SHELL_PALE, KitMesh.pebble(k % 4), Transform3D(Basis().scaled(Vector3.ONE * 0.014), Vector3(-0.09 + k * 0.045, 0.135 + 0.012 * sin(k * PI / 4.0), 0.05)))
	for s: float in [-1.0, 1.0]:
		c.rod(SHELL, Vector3(s * 0.05, 0.12, 0.1), Vector3(s * 0.06, 0.22, 0.125), 0.012, 6)
		c.add("pad:#f7f3ea", _ball(0.029), KitMesh.xf(Vector3(s * 0.06, 0.232, 0.127)), -1.0, 0.0)
		c.add("pad:#14110f", _ball(0.015), KitMesh.xf(Vector3(s * 0.058, 0.236, 0.147)), -1.0, 0.0)
		for k: int in 4:  # legs folded over the rim
			var hip := Vector3(s * 0.13, 0.05, 0.05 - k * 0.04)
			var knee := Vector3(s * (0.24 + 0.01 * k), 0.14 - 0.015 * k, 0.08 - k * 0.055)
			c.rod(SHELL, hip, knee, 0.018, 6)
			c.rod(SHELL_PALE, knee, knee + Vector3(s * 0.05, -0.15, 0.03), 0.011, 5)
	var crab: Node3D = _part(root, "Crab", c, KitMesh.xf(Vector3(0, -0.1, 0.36)))
	for s: float in [-1.0, 1.0]:
		var a := _b(202, "restored")
		a.rod(SHELL, Vector3.ZERO, Vector3(s * 0.08, 0.05, 0.07), 0.026, 7)
		a.rod(SHELL, Vector3(s * 0.08, 0.05, 0.07), Vector3(s * 0.05, 0.13, 0.13), 0.024, 7)
		var big: float = 1.25 if s > 0.0 else 0.95
		var hand := Transform3D(Basis(Vector3.RIGHT, 0.25).scaled(Vector3.ONE * big), Vector3(s * 0.05, 0.14, 0.14))
		a.add(SHELL, _ball(0.05), hand * Transform3D(Basis().scaled(Vector3(1.0, 1.15, 0.7)), Vector3.ZERO), -1.0, 0.0)
		for f: float in [-1.0, 1.0]:  # two fingers
			a.tube(SHELL if f < 0.0 else SHELL_PALE, PackedVector3Array([hand * Vector3(f * 0.028, 0.035, 0), hand * Vector3(f * 0.046, 0.08, 0), hand * Vector3(f * 0.02, 0.125, 0)]), 0.015 * big, 7)
		_part(crab, "ClawR" if s > 0.0 else "ClawL", a, KitMesh.xf(Vector3(s * 0.13, 0.07, 0.08)))
	return root


static func _ball(r: float) -> Array:
	var p := PackedVector3Array()
	for k: int in 9:
		var a: float = -PI * 0.5 + PI * k / 8.0
		p.append(Vector3(cos(a) * r, sin(a) * r, 0))
	return KitMesh.lathe(p, 14)


## What the boat's lodger holds out after enough knocking.
static func card() -> Node3D:
	var root := Node3D.new()
	var b := _b(203, "restored")
	b.rod(PALE, Vector3(0, 0, -0.3), Vector3(0, 0.12, 0.2), 0.012, 5)
	b.box(PALE, Vector3(0.44, 0.19, 0.016), KitMesh.xf(Vector3(0, 0.17, 0.2), Vector3(0, 0, -4)), 0.006)
	var l: Label3D = _ink(root, "TOMORROW", Vector3(0, 0.17, 0.211), 0.0019, Color(0.3, 0.16, 0.1), true)
	l.rotation.z = deg_to_rad(-4.0)
	return _ground(b, root)


# --- Small things ----------------------------------------------------------------------------------------

## Salt sacks on a pallet, a bucket, a coil of rope, baskets: for corners.
static func clutter() -> Node3D:
	var root := Node3D.new()
	var b := _b(210, "repaired")
	for z: float in [-0.45, 0.0, 0.45]:
		b.box(PLANK_DARK, Vector3(1.4, 0.09, 0.1), KitMesh.xf(Vector3(0, 0.045, z)), 0.01)
	for k: int in 6:
		b.box(PLANK, Vector3(0.17, 0.03, 1.1), KitMesh.xf(Vector3(-0.6 + k * 0.24, 0.105, 0), Vector3(0, sin(k * 2.0), 0)), 0.006)
	for k: int in 5:
		var layer: int = k / 3
		var at := Vector3([-0.4, 0.15, 0.42, -0.18, 0.3][k], 0.12 + layer * 0.2, [0.05, -0.12, 0.12, 0.0, 0.05][k])
		b.box("pad:#cbbd9f", Vector3(0.52, 0.22, 0.78), KitMesh.xf(at + Vector3(0, 0.11, 0), Vector3(0, [8, -14, 20, 60, -75][k], 0)), 0.095, 3)
		b.rod(ROPE, at + Vector3(-0.1, 0.21, 0.3), at + Vector3(0.1, 0.21, 0.3), 0.012, 5)
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.01, 0), Vector3(0.12, 0.01, 0), Vector3(0.16, 0.3, 1), Vector3(0.15, 0.3, 1), Vector3(0.115, 0.03, 0), Vector3(0, 0.03, 0)]), 16), KitMesh.xf(Vector3(1.05, 0, 0.3)))
	_heap(b, SALT, KitMesh.xf(Vector3(1.05, 0.2, 0.3)), 0.135, 0.13, 81)
	for k: int in 4:
		var coil := PackedVector3Array()
		for j: int in 15:
			coil.append(Vector3(1.0 + cos(TAU * j / 14.0) * (0.27 - k * 0.02), 0.03 + k * 0.05, -0.45 + sin(TAU * j / 14.0) * (0.27 - k * 0.02)))
		b.tube(ROPE, coil, 0.028, 6)
	solid(root, Vector3(1.5, 0.9, 1.2), Vector3(0, 0.45, 0))
	return _ground(b, root)
