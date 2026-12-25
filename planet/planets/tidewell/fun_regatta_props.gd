extends RefCounted
## What belongs to the Tidewell Regatta (fun_regatta.gd): five boats made of trash, the painted
## board, the pennants on the shore, the paper hat. y = 0 is the water, or the ground on land. Boats
## and robots look along -Z.

const TIMBER := "wood:#8f6a47"
const TIMBER_DARK := "wood:#5f4531"
const ROPE := "paint:#a08a60"
const CREAM := "paint:#f1e8d2"
const BRASS := "paint:#c4933a"
const NEWSPRINT := "pad:#e4dfd0"
const INK := "pad:#4b4a46"
## Each boat's colour: its pennant on the shore, on its mast and on the board.
const COLORS: Array[String] = ["#3a86c4", "#cf4a35", "#e7a92c", "#3f9a63", "#8a5aa3"]
## Where its robot stands, and which it is: [type, look, place, turn in degrees].
const CREW: Array = [
	["scoopie", "restored", Vector3(0, 0.02, 0.25), 0.0],
	["drip", "restored", Vector3(0, 0.45, 0.55), 0.0],
	["seedling", "modern", Vector3(0, 0.6, 0.35), 0.0],
	["scoopie", "modern", Vector3(0, 0.27, 0.0), 0.0],
	["haulbug", "restored", Vector3(0, -0.05, 0.2), 0.0],
]
const HATTED: int = 0
const BOARD_W: float = 3.3
const ROW_Y: float = 2.12
const ROW_M: float = 0.27
const HOIST_LOW: float = 1.2
const HOIST_HIGH: float = 4.15
const FLAG_LOW: float = 1.35
const FLAG_HIGH: float = 2.35


static func _done(root: Node3D, b: KitMesh.Builder, far_m: float = 260.0) -> Node3D:
	if b.surface_count() > 0:
		var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
		mesh.visibility_range_end = far_m
		root.add_child(mesh)
	return root


static func pennant_key(k: int) -> String:
	return "pad:" + COLORS[k]


# --- Shapes the kit has not -----------------------------------------------------------------------

## A place on a hanging cloth: u across, v down (0 to 1).
static func _cloth_at(u: float, v: float, w: float, h: float, belly: float, taper: float) -> Vector3:
	var across: float = 1.0 - 0.45 * pow(2.0 * u - 1.0, 2.0)
	return Vector3((u - 0.5) * w * lerpf(1.0, taper, v), -v * h, belly * sin(PI * clampf(v * 0.92 + 0.04, 0.0, 1.0)) * across)


## A cloth hung from its top edge, in upright stripes of the keys, filled toward +Z.
static func _cloth(b: KitMesh.Builder, keys: Array, t: Transform3D, w: float, h: float, belly: float, taper: float = 1.0) -> void:
	const DOWN: int = 8
	var n: int = keys.size()
	for s: int in n:
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var c := PackedColorArray()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for side: float in [1.0, -1.0]:
			var base: int = v.size()
			for j: int in DOWN + 1:
				for i: int in 3:
					var u: float = (s + i * 0.5) / n
					var d: float = float(j) / DOWN
					var p: Vector3 = _cloth_at(u, d, w, h, belly, taper)
					var du: Vector3 = _cloth_at(u + 0.01, d, w, h, belly, taper) - _cloth_at(u - 0.01, d, w, h, belly, taper)
					var dv: Vector3 = _cloth_at(u, d + 0.01, w, h, belly, taper) - _cloth_at(u, d - 0.01, w, h, belly, taper)
					var out: Vector3 = dv.cross(du).normalized() * side
					v.append(p + out * 0.006)
					nn.append(out)
					c.append(Color(0, 1, 0.5))
					uv.append(Vector2(p.x, p.y))
			for j: int in DOWN:
				for i: int in 2:
					var a: int = base + j * 3 + i
					KitMesh._emit_tri(idx, a, a + 1, a + 4, v[a], v[a + 1], v[a + 4], nn[a])
					KitMesh._emit_tri(idx, a, a + 4, a + 3, v[a], v[a + 4], v[a + 3], nn[a])
		b.add(keys[s], [v, nn, c, uv, idx], t, 0.5, 0.0)


## Flat triangles seen from both sides: paper.
static func _paper(b: KitMesh.Builder, key: String, tris: Array, t: Transform3D) -> void:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for tri: Array in tris:
		var out: Vector3 = ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3)).normalized()
		for side: float in [1.0, -1.0]:
			var base: int = v.size()
			for p: Vector3 in tri:
				v.append(p + out * side * 0.0015)
				nn.append(out * side)
				c.append(Color(0, 1, 0.5))
				uv.append(Vector2(p.x, p.y))
			KitMesh._emit_tri(idx, base, base + 1, base + 2, v[base], v[base + 1], v[base + 2], out * side)
	b.add(key, [v, nn, c, uv, idx], t, 0.5, 0.0)


## A board cut to an outline in the XZ plane, `thick` metres high from y = 0.
static func _slab(b: KitMesh.Builder, key: String, outline: PackedVector2Array, thick: float, t: Transform3D) -> void:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var fill: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	for side: float in [1.0, -1.0]:
		var base: int = v.size()
		for p: Vector2 in outline:
			v.append(Vector3(p.x, thick if side > 0.0 else 0.0, p.y))
			nn.append(Vector3.UP * side)
			c.append(Color(0, 1, 0.5))
			uv.append(p)
		for k: int in range(0, fill.size(), 3):
			KitMesh._emit_tri(idx, base + fill[k], base + fill[k + 1], base + fill[k + 2], v[base + fill[k]], v[base + fill[k + 1]], v[base + fill[k + 2]], Vector3.UP * side)
	var mid := Vector2.ZERO
	for p: Vector2 in outline:
		mid += p / outline.size()
	for k: int in outline.size():
		var p: Vector2 = outline[k]
		var q: Vector2 = outline[(k + 1) % outline.size()]
		var out2: Vector2 = (q - p).orthogonal().normalized()
		if out2.dot((p + q) * 0.5 - mid) < 0.0:
			out2 = -out2
		var out := Vector3(out2.x, 0, out2.y)
		var base: int = v.size()
		for e: Array in [[p, 0.0], [q, 0.0], [q, thick], [p, thick]]:
			v.append(Vector3((e[0] as Vector2).x, e[1], (e[0] as Vector2).y))
			nn.append(out)
			c.append(Color(0.6, 0.85, 0.5))
			uv.append(Vector2(k, e[1]))
		KitMesh._emit_tri(idx, base, base + 1, base + 2, v[base], v[base + 1], v[base + 2], out)
		KitMesh._emit_tri(idx, base, base + 2, base + 3, v[base], v[base + 2], v[base + 3], out)
	b.add(key, [v, nn, c, uv, idx], t)


## A three-cornered flag flying from a pole at x = 0 toward +X.
static func _flag(b: KitMesh.Builder, key: String, t: Transform3D, length: float, high: float) -> void:
	const N: int = 6
	var tris: Array = []
	var at := func(k: int, low: bool) -> Vector3:
		var u: float = float(k) / N
		var half: float = high * 0.5 * (1.0 - u)
		return Vector3(u * length, (-half if low else half) - 0.05 * u * high, sin(u * 5.0) * 0.06 * length)
	for k: int in N:
		tris.append([at.call(k, false), at.call(k + 1, false), at.call(k, true)])
		if k < N - 1:
			tris.append([at.call(k + 1, false), at.call(k + 1, true), at.call(k, true)])
	_paper(b, key, tris, t)


static func _drum(b: KitMesh.Builder, key: String, at: Vector3, r: float, length: float) -> void:
	var t := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at - Vector3(0, 0, length * 0.5))
	b.cyl(key, r, length, t, 0.05, 16)
	for z: float in [0.33, 0.66]:
		b.cyl(key, r + 0.02, 0.05, t * KitMesh.xf(Vector3(0, length * z, 0)), 0.02, 16)


## Every boat's mast flag, and its rudder with the stick the robot steers with.
static func _fittings(b: KitMesh.Builder, k: int, mast: Vector3, top: float, stern_z: float, deck: float) -> void:
	b.rod(TIMBER, mast, Vector3(mast.x, top, mast.z), 0.032, 7)
	_flag(b, pennant_key(k), KitMesh.xf(Vector3(mast.x, top - 0.16, mast.z), Vector3(0, -70, 0)), 0.75, 0.32)
	b.box(TIMBER_DARK, Vector3(0.05, 0.62, 0.34), KitMesh.xf(Vector3(0, 0.02, stern_z + 0.16)), 0.015)
	b.rod(TIMBER, Vector3(0, deck + 0.42, stern_z + 0.12), Vector3(0.1, deck + 0.5, stern_z - 0.75), 0.022, 6)
	b.rod(TIMBER_DARK, Vector3(0, 0.2, stern_z + 0.12), Vector3(0, deck + 0.44, stern_z + 0.12), 0.028, 6)


# --- The boats ------------------------------------------------------------------------------------

## A builder that only notes what it is asked for; step() then makes it, a few parts a frame.
class Later:
	extends KitMesh.Builder
	var jobs: Array[Array] = []
	var live: bool = false

	func add(key: String, prim: Array, t: Transform3D = Transform3D.IDENTITY, seed_: float = -1.0, ao_bottom: float = 1.0) -> void:
		if live:
			super(key, prim, t, seed_, ao_bottom)
		else:
			jobs.append([add, key, prim, t, seed_, ao_bottom])

	func box(key: String, size: Vector3, t: Transform3D = Transform3D.IDENTITY, bevel: float = -1.0, seg: int = 1) -> void:
		if live:
			super(key, size, t, bevel, seg)
		else:
			jobs.append([box, key, size, t, bevel, seg])

	func cyl(key: String, radius: float, height: float, t: Transform3D = Transform3D.IDENTITY, bevel: float = -1.0, sides: int = 16) -> void:
		if live:
			super(key, radius, height, t, bevel, sides)
		else:
			jobs.append([cyl, key, radius, height, t, bevel, sides])

	func rod(key: String, a: Vector3, b: Vector3, radius: float, sides: int = 8) -> void:
		if live:
			super(key, a, b, radius, sides)
		else:
			jobs.append([rod, key, a, b, radius, sides])

	func tube(key: String, pts: PackedVector3Array, radius: float, sides: int = 8, bend: float = 0.0) -> void:
		if live:
			super(key, pts, radius, sides, bend)
		else:
			jobs.append([tube, key, pts, radius, sides, bend])

	## False once everything is made.
	func step(budget_us: int) -> bool:
		live = true
		var t0: int = Time.get_ticks_usec()
		var n: int = 0
		while n < jobs.size() and Time.get_ticks_usec() - t0 < budget_us:
			(jobs[n][0] as Callable).callv(jobs[n].slice(1))
			n += 1
		live = false
		jobs = jobs.slice(n)
		return not jobs.is_empty()


## [the boat, its builder with everything still to do]: step() it, then finish() it.
static func boat_plan(k: int) -> Array:
	var root := Node3D.new()
	var b := Later.new(5700 + k * 13, {}, "restored")
	match k:
		0: _tub(root, b)
		1: _fridge(b)
		2: _piano(root, b)
		3: _tyre(b)
		4: _wardrobe(root, b)
	return [root, b]


static func finish(made: Array) -> Node3D:
	return _done(made[0], made[1])


static func boat(k: int) -> Node3D:
	var made: Array = boat_plan(k)
	(made[1] as Later).step(1 << 40)
	return finish(made)


## The bathtub: a roll-top bath with taps, its shower curtain for a sail. "Plug" hangs on its chain.
static func _tub(root: Node3D, b: KitMesh.Builder) -> void:
	var fit := Transform3D(Basis(Vector3(0.8, 0, 0), Vector3(0, 1, 0), Vector3(0, -0.07, 1.5)), Vector3.ZERO)
	b.add("paint:#3a86c4", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.46, 0), Vector3(0.5, -0.44, 0), Vector3(0.74, -0.3, 0), Vector3(0.87, 0.0, 0), Vector3(0.95, 0.33, 0), Vector3(1.0, 0.5, 0)]), 32), fit)
	b.add("pad:#f2f1ea", KitMesh.lathe(PackedVector3Array([Vector3(0.99, 0.48, 0), Vector3(1.07, 0.52, 0), Vector3(1.1, 0.59, 0), Vector3(1.05, 0.66, 0), Vector3(0.97, 0.64, 0), Vector3(0.92, 0.55, 0), Vector3(0.86, 0.3, 0), Vector3(0.74, 0.02, 0), Vector3(0.5, -0.05, 0), Vector3(0, -0.06, 0)]), 32), fit)
	for z: float in [-0.55, -0.28, 0.0, 0.27, 0.54, 0.8]:  # duckboard
		b.box(TIMBER, Vector3(0.96, 0.05, 0.2), KitMesh.xf(Vector3(0, -0.02, z)), 0.012)
	# Taps at the bow, over the rim.
	for s: float in [-1.0, 1.0]:
		var x: float = s * 0.2
		b.tube(BRASS, PackedVector3Array([Vector3(x, 0.55, -1.62), Vector3(x, 0.98, -1.6), Vector3(x, 0.98, -1.3), Vector3(x, 0.86, -1.26)]), 0.045, 9, 0.12)
		b.cyl(BRASS, 0.05, 0.12, KitMesh.xf(Vector3(x, 0.98, -1.56)), 0.015, 9)
		for a: float in [0.0, 90.0]:
			b.box("pad:#f2f1ea", Vector3(0.2, 0.035, 0.04), KitMesh.xf(Vector3(x, 1.12, -1.56), Vector3(0, a + 20.0, 0)), 0.015)
		b.cyl("paint:#cf4a35" if s < 0.0 else "paint:#3a86c4", 0.032, 0.03, KitMesh.xf(Vector3(x, 1.13, -1.56)), 0.008, 8)
	# The shower: its pipe is the mast, its rail the yard.
	b.tube("steel", PackedVector3Array([Vector3(0, 0.1, -0.72), Vector3(0, 2.55, -0.72), Vector3(0, 2.6, -1.25)]), 0.035, 8, 0.22)
	b.cyl("steel", 0.17, 0.05, KitMesh.xf(Vector3(0, 2.5, -1.27), Vector3(-14, 0, 0)), 0.02, 14)
	b.rod("steel", Vector3(-0.98, 2.28, -0.78), Vector3(0.98, 2.28, -0.78), 0.024, 6)
	_cloth(b, ["pad:#f4efe0", "pad:#63b0c9", "pad:#f4efe0", "pad:#63b0c9", "pad:#f4efe0", "pad:#63b0c9", "pad:#f4efe0"], KitMesh.xf(Vector3(0, 2.2, -0.8), Vector3(0, 180, 0)), 1.86, 1.32, 0.42, 0.92)
	for i: int in 8:  # curtain rings
		b.cyl(BRASS, 0.04, 0.02, KitMesh.xf(Vector3(-0.9 + i * 0.257, 2.255, -0.79), Vector3(0, 0, 90)), 0.006, 8)
	# A long brush and a cake of soap: everything a sailor needs.
	b.rod(TIMBER, Vector3(-0.72, 0.66, 0.2), Vector3(-0.62, 0.72, 1.0), 0.022, 6)
	b.box("pad:#e9dcc0", Vector3(0.1, 0.09, 0.24), KitMesh.xf(Vector3(-0.735, 0.69, 0.12), Vector3(0, -7, 0)), 0.02)
	b.box("pad:#e58fa4", Vector3(0.14, 0.07, 0.2), KitMesh.xf(Vector3(0.75, 0.7, 0.35), Vector3(0, 12, 0)), 0.03, 2)
	_fittings(b, 0, Vector3(0, 0.45, 1.5), 2.0, 1.62, 0.55)
	var plug := Node3D.new()
	plug.name = "Plug"
	plug.position = Vector3(0.52, 0.72, -1.12)
	root.add_child(plug)
	var p := KitMesh.Builder.new(5790, {}, "restored")
	for i: int in 9:
		p.add("steel", KitMesh.bevel_cylinder(0.018, 0.03, 0.006, 6), KitMesh.xf(Vector3(0.012 * sin(i * 2.0), -0.045 * i, 0)))
	p.cyl("rubber", 0.075, 0.07, KitMesh.xf(Vector3(0, -0.47, 0)), 0.02, 12)
	_done(plug, p)


## The fridge door, lying on two drums with its shelves up and the breakfast still in them.
static func _fridge(b: KitMesh.Builder) -> void:
	for x: float in [-0.56, 0.56]:
		_drum(b, "paint:#2f6f9c", Vector3(x, -0.02, 0.0), 0.27, 2.7)
	for z: float in [-0.95, 0.95]:
		b.box(ROPE, Vector3(1.86, 0.03, 0.09), KitMesh.xf(Vector3(0, 0.445, z)), 0.01)
		for x: float in [-0.92, 0.92]:
			b.box(ROPE, Vector3(0.03, 0.5, 0.09), KitMesh.xf(Vector3(x, 0.2, z), Vector3(0, 0, x * -14.0)), 0.01)
	b.box("paint:#d9584a", Vector3(1.8, 0.2, 3.1), KitMesh.xf(Vector3(0, 0.29, 0)), 0.09, 3)
	b.box("rubber", Vector3(1.66, 0.05, 2.96), KitMesh.xf(Vector3(0, 0.39, 0)), 0.02)
	b.box("pad:#eef0ea", Vector3(1.5, 0.07, 2.8), KitMesh.xf(Vector3(0, 0.41, 0)), 0.025)
	b.tube("steel", PackedVector3Array([Vector3(0.9, 0.29, -0.2), Vector3(1.02, 0.29, -0.2), Vector3(1.02, 0.29, -1.0), Vector3(0.9, 0.29, -1.0)]), 0.032, 8, 0.05)
	# The shelves: a white lip, a wire, and what stood behind it.
	for z: float in [-0.5, -1.0, 1.28]:
		b.box("pad:#dfe6e4", Vector3(1.4, 0.2, 0.05), KitMesh.xf(Vector3(0, 0.53, z)), 0.015)
		for x: float in [-0.69, 0.69]:
			b.box("pad:#dfe6e4", Vector3(0.04, 0.2, 0.36), KitMesh.xf(Vector3(x, 0.53, z - 0.18)), 0.012)
		b.rod("steel", Vector3(-0.68, 0.7, z), Vector3(0.68, 0.7, z), 0.012, 5)
	for i: int in 3:  # jam
		var x: float = -0.5 + i * 0.24
		b.cyl(["pad:#8f2f3c", "pad:#c97a1f", "pad:#5b3a6e"][i], 0.085, 0.17, KitMesh.xf(Vector3(x, 0.44, -0.67)), 0.025, 12)
		b.cyl(CREAM, 0.088, 0.045, KitMesh.xf(Vector3(x, 0.61, -0.67)), 0.012, 12)
	b.add("pad:#f5f3ea", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.09, 0, 0), Vector3(0.1, 0.03, 0), Vector3(0.1, 0.26, 0), Vector3(0.045, 0.38, 0), Vector3(0.05, 0.45, 0), Vector3(0, 0.45, 0)]), 12), KitMesh.xf(Vector3(0.45, 0.44, -0.68)))
	b.cyl("paint:#3f9a63", 0.055, 0.03, KitMesh.xf(Vector3(0.45, 0.89, -0.68)), 0.008, 10)
	for i: int in 5:  # eggs
		b.add("pad:#e6c7a3" if i % 2 else "pad:#f3ead9", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, 0.02, 0), Vector3(0.07, 0.07, 0), Vector3(0.055, 0.13, 0), Vector3(0.025, 0.165, 0), Vector3(0, 0.17, 0)]), 10), KitMesh.xf(Vector3(-0.44 + i * 0.22, 0.47, -1.18)))
	b.box("pad:#f0c95a", Vector3(0.36, 0.18, 0.2), KitMesh.xf(Vector3(-0.35, 0.53, 1.1), Vector3(0, 8, 0)), 0.02)
	# Magnets and a drawing on the painted side.
	for i: int in 5:
		b.box(["paint:#e7a92c", "paint:#3f9a63", "paint:#3a86c4", CREAM, "paint:#8a5aa3"][i], Vector3(0.03, 0.09, 0.09), KitMesh.xf(Vector3(-0.905, 0.3 + 0.03 * sin(i * 2.3), -0.75 + i * 0.27), Vector3(i * 23.0, 0, 0)), 0.01)
	# A tablecloth on a broom.
	b.rod(TIMBER, Vector3(0, 0.4, -0.25), Vector3(0, 2.55, -0.25), 0.034, 8)
	b.box(TIMBER_DARK, Vector3(0.44, 0.08, 0.12), KitMesh.xf(Vector3(0, 2.57, -0.25)), 0.02)
	for i: int in 7:
		b.box("pad:#d9b765", Vector3(0.055, 0.2, 0.09), KitMesh.xf(Vector3(-0.18 + i * 0.06, 2.7, -0.25), Vector3(0, 0, (3 - i) * 4.0)), 0.012)
	b.rod(TIMBER_DARK, Vector3(-0.88, 2.35, -0.29), Vector3(0.88, 2.35, -0.29), 0.024, 6)
	_cloth(b, ["pad:#cf4a35", "pad:#f4efe0", "pad:#cf4a35", "pad:#f4efe0", "pad:#cf4a35", "pad:#f4efe0", "pad:#cf4a35"], KitMesh.xf(Vector3(0, 2.32, -0.31), Vector3(0, 180, 0)), 1.66, 1.3, 0.4, 1.0)
	for v: float in [0.3, 0.7]:
		for i: int in 14:
			var u: float = (i + 0.5) / 14.0
			var at: Vector3 = _cloth_at(u, v, 1.66, 1.3, 0.4, 1.0)
			b.box("pad:#e8b9ae" if int(i / 2.0) % 2 else "pad:#f4efe0", Vector3(0.121, 0.15, 0.03), KitMesh.xf(Vector3(0, 2.32, -0.31), Vector3(0, 180, 0)) * KitMesh.xf(at, Vector3(0, (0.5 - u) * -50.0, 0)), 0.004)
	_fittings(b, 1, Vector3(0.62, 0.42, 1.42), 1.95, 1.55, 0.42)


## The lid of a grand piano on three oil drums, a page of music for a sail. "Arm" is the metronome's.
static func _piano(root: Node3D, b: KitMesh.Builder) -> void:
	for x: float in [-0.55, 0.45]:
		_drum(b, "paint:#7b4632", Vector3(x, -0.02, 0.75), 0.27, 1.5)
	_drum(b, "paint:#55686b", Vector3(-0.3, -0.02, -0.85), 0.27, 1.45)
	var line := PackedVector2Array([Vector2(-0.95, 1.62), Vector2(0.98, 1.62), Vector2(0.98, 0.62), Vector2(0.93, 0.3), Vector2(0.78, 0.02), Vector2(0.58, -0.25), Vector2(0.45, -0.55), Vector2(0.37, -0.95), Vector2(0.22, -1.32), Vector2(-0.02, -1.6), Vector2(-0.34, -1.74), Vector2(-0.64, -1.68), Vector2(-0.86, -1.46), Vector2(-0.95, -1.15)])
	_slab(b, "paint:#1b1c20", line, 0.13, KitMesh.xf(Vector3(0, 0.25, 0)))
	var inner := PackedVector2Array()
	for p: Vector2 in line:
		inner.append(p * 0.9 + Vector2(0.0, -0.005))
	_slab(b, "wood:#8c4f2b", inner, 0.02, KitMesh.xf(Vector3(0, 0.375, 0)))
	for z: float in [-0.9, 0.0, 0.9]:  # hinges
		b.rod(BRASS, Vector3(-0.965, 0.38, z - 0.16), Vector3(-0.965, 0.38, z + 0.16), 0.028, 7)
	# The keys came along.
	b.box("paint:#1b1c20", Vector3(1.86, 0.12, 0.44), KitMesh.xf(Vector3(0.015, 0.43, 1.38)), 0.02)
	for i: int in 17:
		b.box("pad:#f3efe2", Vector3(0.098, 0.05, 0.36), KitMesh.xf(Vector3(-0.815 + i * 0.104, 0.51 - (0.02 if i == 5 else 0.0), 1.38)), 0.008)
		if i % 7 in [0, 1, 3, 4, 5] and i < 16:
			b.box("paint:#1b1c20", Vector3(0.055, 0.05, 0.22), KitMesh.xf(Vector3(-0.763 + i * 0.104, 0.55, 1.31)), 0.01)
	# A stool to steer from.
	b.cyl(TIMBER_DARK, 0.1, 0.12, KitMesh.xf(Vector3(0, 0.39, 0.35)), 0.02, 10)
	b.cyl("pad:#7d2f34", 0.44, 0.1, KitMesh.xf(Vector3(0, 0.49, 0.35)), 0.04, 20)
	# The lid's own prop is the mast.
	b.rod(TIMBER_DARK, Vector3(0, 0.36, -0.45), Vector3(0, 2.62, -0.45), 0.036, 8)
	b.cyl(BRASS, 0.055, 0.08, KitMesh.xf(Vector3(0, 2.6, -0.45)), 0.02, 9)
	b.rod(TIMBER_DARK, Vector3(-0.78, 2.45, -0.49), Vector3(0.78, 2.45, -0.49), 0.024, 6)
	b.rod(TIMBER_DARK, Vector3(-0.78, 0.98, -0.49), Vector3(0.78, 0.98, -0.49), 0.02, 6)
	var hung: Transform3D = KitMesh.xf(Vector3(0, 2.42, -0.51), Vector3(0, 180, 0))
	_cloth(b, ["pad:#f3ecd6", "pad:#f3ecd6", "pad:#f3ecd6"], hung, 1.44, 1.42, 0.36)
	for side: float in [0.014, -0.014]:
		for stave: int in 2:
			for i: int in 5:
				var pts := PackedVector3Array()
				for m: int in 9:
					pts.append(hung * (_cloth_at(0.07 + 0.86 * m / 8.0, 0.16 + stave * 0.4 + i * 0.05, 1.44, 1.42, 0.36, 1.0) + Vector3(0, 0, side)))
				b.tube("pad:#4a4640", pts, 0.006, 4)
			for i: int in 6:
				var v: float = 0.19 + stave * 0.4 + 0.05 * [2.0, 1.0, 3.0, 0.0, 2.0, 1.5][(i + stave * 2) % 6]
				var at: Vector3 = _cloth_at(0.16 + i * 0.135, v, 1.44, 1.42, 0.36, 1.0) + Vector3(0, 0, side)
				b.add("pad:#2b2a2c", KitMesh.pebble(1), hung * Transform3D(Basis(Vector3.BACK, 0.4).scaled(Vector3(0.05, 0.037, 0.016)), at))
				b.box("pad:#2b2a2c", Vector3(0.012, 0.2, 0.012), hung * KitMesh.xf(at + Vector3(0.042, 0.1, 0)), 0.002)
	# The metronome at the bow.
	var mt: Transform3D = KitMesh.xf(Vector3(-0.32, 0.39, -1.22), Vector3(0, 0, 0))
	b.add("wood:#7a4426", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.24, 0, 0), Vector3(0.24, 0.05, 0), Vector3(0.2, 0.07, 0), Vector3(0.09, 0.52, 0), Vector3(0, 0.55, 0)]), 4), mt * KitMesh.xf(Vector3.ZERO, Vector3(0, 45, 0)))
	b.box(CREAM, Vector3(0.1, 0.34, 0.01), mt * KitMesh.xf(Vector3(0, 0.27, 0.127), Vector3(-14, 0, 0)), 0.003)
	_fittings(b, 2, Vector3(-0.8, 0.38, 1.0), 1.95, 1.66, 0.4)
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.transform = mt * KitMesh.xf(Vector3(0, 0.1, 0.19), Vector3(-14, 0, 0))
	root.add_child(arm)
	var a := KitMesh.Builder.new(5791, {}, "restored")
	a.rod("steel", Vector3.ZERO, Vector3(0, 0.5, 0), 0.009, 5)
	a.box(BRASS, Vector3(0.07, 0.06, 0.03), KitMesh.xf(Vector3(0, 0.36, 0)), 0.01)
	_done(arm, a)


## A tractor tyre with a floor of planks and a beach umbrella.
static func _tyre(b: KitMesh.Builder) -> void:
	var ring := PackedVector3Array()
	for i: int in 17:
		var a: float = TAU * i / 16.0 - PI * 0.5
		ring.append(Vector3(1.16 + cos(a) * 0.4 * (1.0 if cos(a) > 0.0 else 0.85), 0.12 + sin(a) * 0.46, 0))
	b.add("rubber", KitMesh.lathe(ring, 36), Transform3D.IDENTITY)
	for i: int in 24:  # the lugs, two rows in a herringbone
		for s: float in [-1.0, 1.0]:
			var a: float = TAU * (i + (0.25 if s > 0.0 else -0.25)) / 24.0
			b.box("rubber", Vector3(0.09, 0.36, 0.15), Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * 1.555 + Vector3(0, 0.12 + s * 0.2, 0)) * KitMesh.xf(Vector3.ZERO, Vector3(s * 34.0, 0, s * 13.0)), 0.025)
	b.cyl("paint:#e7a92c", 0.84, 0.16, KitMesh.xf(Vector3(0, 0.06, 0)), 0.03, 28)
	for i: int in 7:
		var x: float = -0.66 + i * 0.22
		b.box(TIMBER if i % 3 else TIMBER_DARK, Vector3(0.2, 0.06, 2.0 * sqrt(0.72 - x * x)), KitMesh.xf(Vector3(x, 0.24, 0)), 0.012)
	for i: int in 4:  # rope round it
		var a: float = TAU * (i + 0.5) / 4.0
		var loop := PackedVector3Array()
		for m: int in 13:
			var c: float = TAU * m / 12.0
			loop.append(Vector3(cos(a), 0, sin(a)) * (1.16 + cos(c) * 0.44) + Vector3(0, 0.12 + sin(c) * 0.5, 0))
		b.tube(ROPE, loop, 0.03, 6)
	var foot := Vector3(0, 0.2, 0.62)
	b.rod(CREAM, foot, foot + Vector3(0, 2.15, -0.18), 0.036, 8)
	var top: Transform3D = KitMesh.xf(foot + Vector3(0, 1.82, -0.16), Vector3(-7, 0, 0))
	for i: int in 10:
		var profile := PackedVector3Array([Vector3(1.3, -0.12, 0), Vector3(1.31, 0.0, 0), Vector3(1.0, 0.2, 0), Vector3(0.6, 0.36, 0), Vector3(0.2, 0.44, 0), Vector3(0.03, 0.46, 0), Vector3(0.03, 0.43, 0), Vector3(0.2, 0.41, 0), Vector3(0.6, 0.33, 0), Vector3(1.0, 0.17, 0), Vector3(1.29, -0.03, 0), Vector3(1.28, -0.12, 0), Vector3(1.3, -0.12, 0)])
		b.add("pad:#3f9a63" if i % 2 else "pad:#f4efe0", KitMesh.lathe(profile, 4, 36.0), top * KitMesh.xf(Vector3.ZERO, Vector3(0, i * 36.0, 0)), 0.5, 0.0)
		var rib: float = deg_to_rad(i * 36.0)
		b.rod("steel", top * Vector3(0, 0.12, 0), top * Vector3(cos(rib) * 0.72, 0.29, sin(rib) * 0.72), 0.009, 4)
	b.cyl("paint:#3f9a63", 0.05, 0.12, top * KitMesh.xf(Vector3(0, 0.44, 0)), 0.02, 8)
	# A bucket and a deck chair's cushion, for the holiday.
	b.add("paint:#cf4a35", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.11, 0, 0), Vector3(0.15, 0.25, 0), Vector3(0.165, 0.26, 0), Vector3(0.14, 0.25, 0), Vector3(0.1, 0.03, 0), Vector3(0, 0.03, 0)]), 14), KitMesh.xf(Vector3(1.12, 0.57, -0.42)))
	_fittings(b, 3, Vector3(-1.08, 0.5, 0.75), 2.05, 1.55, 0.5)


## A wardrobe on its back. Its doors ("DoorL", "DoorR") are hinged on its long sides.
static func _wardrobe(root: Node3D, b: KitMesh.Builder) -> void:
	const WOOD := "wood:#93603a"
	const DARK := "wood:#5d3a24"
	b.box(DARK, Vector3(1.66, 0.08, 3.1), KitMesh.xf(Vector3(0, -0.36, 0)), 0.02)
	b.box(TIMBER, Vector3(1.5, 0.05, 2.9), KitMesh.xf(Vector3(0, -0.1, 0)), 0.01)
	for s: float in [-1.0, 1.0]:
		b.box(WOOD, Vector3(0.09, 0.82, 3.1), KitMesh.xf(Vector3(s * 0.84, 0.04, 0)), 0.02)
		b.box(DARK, Vector3(0.05, 0.07, 3.0), KitMesh.xf(Vector3(s * 0.895, -0.02, 0)), 0.012)
		b.box(DARK, Vector3(1.78, 0.09, 0.05), KitMesh.xf(Vector3(0, 0.4, s * 1.545)), 0.012)
		b.box(WOOD, Vector3(1.68, 0.82, 0.09), KitMesh.xf(Vector3(0, 0.04, s * 1.52)), 0.02)
		b.add(DARK, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.09, 0, 0), Vector3(0.11, 0.05, 0), Vector3(0.06, 0.1, 0), Vector3(0.09, 0.17, 0), Vector3(0.05, 0.24, 0), Vector3(0, 0.25, 0)]), 12), KitMesh.xf(Vector3(s * 0.66, 0.2, 1.55), Vector3(90, 0, 0)))
	# The crown moulding makes the bow.
	b.box(DARK, Vector3(1.96, 0.94, 0.12), KitMesh.xf(Vector3(0, 0.05, -1.6)), 0.04)
	b.box(WOOD, Vector3(1.84, 0.84, 0.12), KitMesh.xf(Vector3(0, 0.05, -1.7)), 0.05)
	var crest := PackedVector2Array()
	for i: int in 13:
		var x: float = -0.75 + i * 0.125
		crest.append(Vector2(x, -0.06 - 0.34 * pow(cos(x * 1.9), 2.0)))
	crest.append(Vector2(0.75, 0.0))
	crest.append(Vector2(-0.75, 0.0))
	_slab(b, WOOD, crest, 0.14, KitMesh.xf(Vector3(0, 0.12, -1.74)))
	b.add(DARK, KitMesh.pebble(2), Transform3D(Basis().scaled(Vector3(0.13, 0.05, 0.11)), Vector3(0, 0.27, -1.93)))
	# The coat rail stands up on two posts, the washing still on it.
	for z: float in [-1.35, 1.3]:
		b.rod(DARK, Vector3(0, -0.1, z), Vector3(0, 2.02, z), 0.04, 8)
	b.rod(BRASS, Vector3(0, 1.98, -1.42), Vector3(0, 1.98, 1.36), 0.026, 7)
	var wash: Array = [["pad:#8a5aa3", 0.66, 0.6], ["pad:#f4efe0", 0.72, 0.52], ["pad:#e7a92c", 0.6, 0.62]]
	for i: int in wash.size():
		var z: float = [-0.95, -0.42, 0.98][i]
		var t: Transform3D = KitMesh.xf(Vector3(0, 1.84, z), Vector3(0, 90 + 8 * (i - 1), 0))
		var key: String = wash[i][0]
		b.tube("steel", PackedVector3Array([Vector3(0, 1.98, z), Vector3(0, 1.88, z)]), 0.009, 4)
		_cloth(b, [key, key], t, 0.4, wash[i][1], 0.05, 1.12)
		for s: float in [-1.0, 1.0]:  # sleeves
			_cloth(b, [key], t * KitMesh.xf(Vector3(s * 0.2, -0.02, 0.0), Vector3(0, 0, s * 32.0)), 0.13, 0.4, 0.03, 0.85)
	_fittings(b, 4, Vector3(0.7, 0.3, 1.45), 2.35, 1.6, 0.35)
	for s: float in [-1.0, 1.0]:
		var door := Node3D.new()
		door.name = "DoorL" if s < 0.0 else "DoorR"
		door.position = Vector3(s * 0.88, 0.45, 0)
		root.add_child(door)
		var d := KitMesh.Builder.new(5792, {}, "restored")
		d.box(WOOD, Vector3(0.8, 0.06, 2.95), KitMesh.xf(Vector3(s * 0.42, 0, 0)), 0.018)
		for z: float in [-0.72, 0.72]:
			d.box(DARK, Vector3(0.6, 0.03, 1.24), KitMesh.xf(Vector3(s * 0.42, -0.035, z)), 0.01)
			d.box(WOOD, Vector3(0.48, 0.03, 1.12), KitMesh.xf(Vector3(s * 0.42, -0.05, z)), 0.012)
		if s > 0.0:
			d.box("glass", Vector3(0.5, 0.02, 2.2), KitMesh.xf(Vector3(0.42, 0.036, 0)), 0.006)
		else:
			for i: int in 3:  # ties on the inside
				d.box(["pad:#cf4a35", "pad:#3a86c4", "pad:#3f9a63"][i], Vector3(0.5, 0.02, 0.09), KitMesh.xf(Vector3(-0.42, 0.04, -0.5 + i * 0.3), Vector3(0, i * 5.0 - 4.0, 0)), 0.006)
		d.add(BRASS, KitMesh.pebble(0), Transform3D(Basis().scaled(Vector3(0.05, 0.05, 0.05)), Vector3(s * 0.74, -0.07, 0.05)))
		_done(door, d)


## A captain's hat folded from a newspaper. Its opening is at y = 0; about half a metre across.
static func paper_hat() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5780, {}, "restored")
	var tip := Vector3(0, 0.34, 0)
	for s: float in [-1.0, 1.0]:
		var l := Vector3(-0.3, 0.0, 0)
		var r := Vector3(0.3, 0.0, 0)
		var m := Vector3(0, -0.01, s * 0.2)
		_paper(b, NEWSPRINT, [[tip, l, m], [tip, m, r]], Transform3D.IDENTITY)
		# The brim, folded up, a little proud of the crown.
		var up := Vector3(0, 0.12, s * 0.015)
		var out := Vector3(0, 0, s * 0.018)
		var lo := Vector3(-0.34, -0.005, 0)
		var ro := Vector3(0.34, -0.005, 0)
		_paper(b, "pad:#d6d0be", [[lo, m + out, m + out + up], [lo, m + out + up, lo + Vector3(0.05, 0.12, s * 0.01)], [m + out, ro, ro + Vector3(-0.05, 0.12, s * 0.01)], [m + out, ro + Vector3(-0.05, 0.12, s * 0.01), m + out + up]], Transform3D.IDENTITY)
		for half: float in [-1.0, 1.0]:  # yesterday's news
			var side: Vector3 = l if half < 0.0 else r
			for i: int in 5:
				var y: float = 0.36 + 0.1 * i
				var a: Vector3 = m.lerp(tip, y)
				var c: Vector3 = side.lerp(tip, y)
				var n: Vector3 = (tip - m).cross(side - m).normalized()
				n = n if n.z * s > 0.0 else -n
				b.rod(INK, a.lerp(c, 0.1) + n * 0.004, a.lerp(c, 0.78 if i % 2 else 0.62) + n * 0.004, 0.0045 if i > 0 else 0.008, 4)
	return _done(root, b)


# --- On the shore ---------------------------------------------------------------------------------

static func words(text: String, at: Vector3, high: float, widest: float, color: Color, tilt: float = 0.0) -> Label3D:
	var l := Label3D.new()
	l.font = UITheme.face("bold", 1)
	l.font_size = 72
	l.outline_size = 0
	l.modulate = color
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.position = at
	l.rotation.z = tilt
	l.visibility_range_end = 70.0
	set_words(l, text, high, widest)
	return l


static func set_words(l: Label3D, text: String, high: float, widest: float) -> void:
	l.text = text
	var size: Vector2 = l.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size)
	l.pixel_size = minf(high / maxf(size.y, 1.0), widest / maxf(size.x, 1.0))


## The board: title, a row for each boat with its wins, today's weather on a plank over it, and a pole
## where the winner's pennant goes up. Its front looks along +Z. Named: "Tally", "Weather", "Hoist".
static func board(names: Array, title: String) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5750, {}, "restored")
	var w: float = BOARD_W
	for x: float in [-w * 0.5 - 0.06, w * 0.5 + 0.06]:
		b.rod(TIMBER_DARK, Vector3(x, -0.5, -0.03), Vector3(x, 2.95, -0.03), 0.085, 9)
		for y: float in [0.72, 0.79, 0.86]:
			b.cyl(ROPE, 0.105, 0.07, KitMesh.xf(Vector3(x, y, -0.03)), 0.03, 10)
	for i: int in 7:  # planks of several fences
		b.box([TIMBER, "wood:#a27a55", "wood:#7f6350"][(i * 2) % 3], Vector3(w + 0.1 - 0.06 * ((i * 3) % 4), 0.245, 0.06), KitMesh.xf(Vector3(0.015 * ((i * 5) % 3 - 1), 0.96 + i * 0.255, 0), Vector3(0, 0, 0.35 * ((i * 7) % 3 - 1))), 0.014)
	b.box("paint:#24506b", Vector3(w - 0.16, 0.44, 0.03), KitMesh.xf(Vector3(0, 2.49, 0.045)), 0.008)
	b.box("pad:#efe6cf", Vector3(w - 0.3, ROW_M * 5.0 + 0.1, 0.025), KitMesh.xf(Vector3(0, ROW_Y - ROW_M * 2.0, 0.042)), 0.006)
	for k: int in 5:
		var y: float = ROW_Y - ROW_M * k
		_flag(b, pennant_key(k), KitMesh.xf(Vector3(-w * 0.5 + 0.27, y, 0.085)) * Transform3D(Basis.from_scale(Vector3(1, 1, 0.25)), Vector3.ZERO), 0.32, 0.19)
		if k > 0:
			b.box("pad:#b9a98a", Vector3(w - 0.44, 0.009, 0.006), KitMesh.xf(Vector3(0, y + ROW_M * 0.5, 0.056)), 0.002)
	for s: float in [-1.0, 1.0]:  # a small roof
		b.box(TIMBER_DARK, Vector3(w + 0.5, 0.05, 0.34), KitMesh.xf(Vector3(0, 2.96, s * 0.15), Vector3(s * 24.0, 0, 0)), 0.012)
		b.rod(TIMBER_DARK, Vector3(s * 0.9, 2.9, 0.0), Vector3(s * 0.9, 3.42, 0.0), 0.035, 7)
	b.box("wood:#a27a55", Vector3(2.5, 0.27, 0.05), KitMesh.xf(Vector3(0, 3.26, 0.05), Vector3(0, 0, -0.8)), 0.014)
	# A tin of paint and the brush, left where the painter stopped.
	b.cyl("steel", 0.12, 0.2, KitMesh.xf(Vector3(-1.2, -0.01, 0.32)), 0.015, 12)
	b.cyl("pad:#24506b", 0.105, 0.012, KitMesh.xf(Vector3(-1.2, 0.185, 0.32)), 0.003, 12)
	b.rod(TIMBER, Vector3(-1.16, 0.17, 0.32), Vector3(-0.98, 0.42, 0.28), 0.016, 5)
	# The pole.
	var px: float = w * 0.5 + 0.55
	b.rod(CREAM, Vector3(px, -0.5, -0.03), Vector3(px, 4.55, -0.03), 0.055, 9)
	b.add(BRASS, KitMesh.pebble(0), Transform3D(Basis().scaled(Vector3(0.09, 0.09, 0.09)), Vector3(px, 4.6, -0.03)))
	b.rod(ROPE, Vector3(px + 0.075, 0.8, -0.03), Vector3(px + 0.06, 4.42, -0.03), 0.01, 4)
	b.box("steel", Vector3(0.05, 0.16, 0.03), KitMesh.xf(Vector3(px + 0.06, 0.85, -0.03)), 0.01)
	_done(root, b)
	root.add_child(words(title, Vector3(0, 2.49, 0.066), 0.4, w - 0.5, Color("#f6ead0"), 0.006))
	for k: int in 5:
		var l: Label3D = words(str(names[k]), Vector3(-w * 0.5 + 0.68, ROW_Y - ROW_M * k, 0.062), 0.24, 1.2, Color("#33424c"), 0.012 * sin(k * 2.4))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		root.add_child(l)
	var sky: Label3D = words("", Vector3(0, 3.26, 0.082), 0.21, 2.3, Color("#3b2f26"), -0.014)
	sky.name = "Weather"
	root.add_child(sky)
	var tally := Node3D.new()
	tally.name = "Tally"
	root.add_child(tally)
	var hoist := Node3D.new()
	hoist.name = "Hoist"
	hoist.position = Vector3(px, HOIST_LOW, -0.03)
	root.add_child(hoist)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w + 0.3, 2.9, 0.2)
	shape.shape = box
	shape.position = Vector3(0, 1.45, 0)
	body.add_child(shape)
	root.add_child(body)
	return root


## The strokes behind each name, in fives; a number once they no longer fit.
static func set_tally(root: Node3D, wins: Array) -> void:
	var tally: Node3D = root.get_node("Tally")
	for c: Node in tally.get_children():
		c.queue_free()
	var b := KitMesh.Builder.new(5760, {}, "restored")
	for k: int in 5:
		var y: float = ROW_Y - ROW_M * k
		var n: int = int(wins[k])
		if n > 15:
			tally.add_child(words(str(n), Vector3(1.0, y, 0.062), 0.25, 0.7, Color("#33424c")))
			continue
		for i: int in n:
			var x: float = 0.45 + int(i / 5.0) * 0.36
			if i % 5 == 4:
				b.box("pad:#33424c", Vector3(0.3, 0.032, 0.008), KitMesh.xf(Vector3(x + 0.09, y, 0.064), Vector3(0, 0, 24)), 0.003)
			else:
				b.box("pad:#33424c", Vector3(0.03, 0.19, 0.008), KitMesh.xf(Vector3(x + (i % 5) * 0.06, y + 0.008 * sin(i * 3.0), 0.06), Vector3(0, 0, 4.0 * sin(i * 1.9 + k))), 0.003)
	_done(tally, b, 70.0)


## The winner's pennant on the board's pole (-1: none).
static func set_hoist(root: Node3D, k: int) -> void:
	var hoist: Node3D = root.get_node("Hoist")
	for c: Node in hoist.get_children():
		c.queue_free()
	if k < 0:
		return
	var b := KitMesh.Builder.new(5761, {}, "restored")
	_flag(b, pennant_key(k), KitMesh.xf(Vector3(0.05, 0, 0)), 1.25, 0.6)
	_done(hoist, b)


## A pole with a boat's pennant and its name; "Flag" slides up when Lumi cheers for it. Front: +Z.
static func pennant(k: int, name_: String) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5770 + k, {}, "restored")
	b.rod(TIMBER, Vector3(0, -0.4, 0), Vector3(0, 2.6, 0), 0.045, 8)
	b.cyl(CREAM, 0.06, 0.07, KitMesh.xf(Vector3(0, 2.6, 0)), 0.025, 9)
	for i: int in 5:  # stones at its foot
		var a: float = TAU * i / 5.0 + k
		b.add("paint:#8f8a7e", KitMesh.pebble((i + k) % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.15, 0.1, 0.13)), Vector3(cos(a) * 0.15, 0.03, sin(a) * 0.15)))
	b.box("wood:#a27a55", Vector3(1.24, 0.26, 0.04), KitMesh.xf(Vector3(0, 0.92, 0.06), Vector3(0, 0, 1.6 * sin(k * 2.1))), 0.012)
	for x: float in [-0.05, 0.05]:
		b.cyl("steel", 0.013, 0.012, KitMesh.xf(Vector3(x, 1.0, 0.08), Vector3(90, 0, 0)), 0.003, 6)
	_done(root, b)
	root.add_child(words(name_, Vector3(0, 0.915, 0.083), 0.23, 1.12, Color("#3b2f26"), 0.028 * sin(k * 2.1)))
	var flag := Node3D.new()
	flag.name = "Flag"
	flag.position.y = FLAG_LOW
	root.add_child(flag)
	var f := KitMesh.Builder.new(5777, {}, "restored")
	_flag(f, pennant_key(k), KitMesh.xf(Vector3(0.045, 0, 0)), 0.85, 0.44)
	_done(flag, f)
	return root


## The line between two tangled boats, one metre long along -Z; it is stretched to fit.
static func washing_line() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5781, {}, "restored")
	var pts := PackedVector3Array()
	for i: int in 9:
		pts.append(Vector3(0, -0.25 * sin(PI * i / 8.0), -i / 8.0))
	b.tube(ROPE, pts, 0.018, 5)
	for i: int in 3:
		_cloth(b, ["pad:#f4efe0" if i != 1 else "pad:#63b0c9"], KitMesh.xf(Vector3(0, -0.2, -0.28 - i * 0.22), Vector3(0, 90, 0)), 0.12, 0.3, 0.02, 0.8)
	return _done(root, b)


## A mallard for the open sea: big enough to be seen from the shore.
static func duck(size: float) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = FaunaModels.mesh("duck")
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.8
	n.material_override = m
	n.scale = Vector3.ONE * size
	n.visibility_range_end = 160.0
	return n


## For tools/tw_fun_props.gd.
static func crewed(k: int) -> Node3D:
	var root: Node3D = boat(k)
	var v := RobotVisual.new()
	v.name = "Robot"
	v.build(CREW[k][0], CREW[k][1])
	v.position = CREW[k][2]
	v.rotation_degrees.y = CREW[k][3]
	if v._ground != null:
		v._ground.visible = false
	root.add_child(v)
	if k == HATTED and v._head != null:
		var hat: Node3D = paper_hat()
		hat.position = Vector3(0, 0.2, 0.02)
		v._head.add_child(hat)
	return root


