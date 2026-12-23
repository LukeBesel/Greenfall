extends RefCounted
## What goes into the Mess Hall's soup, and the soup in its bowls (soup.gd). Small meshes with their colours
## in the vertices, one material for all of them: matte skins with darker creases, no two alike.


## Puts coloured primitives (KitMesh's) into one mesh.
class Dish extends RefCounted:
	static var _skin: StandardMaterial3D
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()
	var rng := RandomNumberGenerator.new()

	func _init(seed_: int = 5) -> void:
		rng.seed = seed_

	## low and high: the colours at the bottom and the top of the part, in its own space. mottle: how uneven.
	func add(prim: Array, xf: Transform3D, low: Color, high: Color, mottle: float = 0.08) -> void:
		var pv: PackedVector3Array = prim[0]
		var pn: PackedVector3Array = prim[1]
		var y0: float = INF
		var y1: float = -INF
		for p: Vector3 in pv:
			y0 = minf(y0, p.y)
			y1 = maxf(y1, p.y)
		var base: int = v.size()
		var turn: Basis = xf.basis.inverse().transposed()
		var tone: float = rng.randf_range(-0.05, 0.05)
		for k: int in pv.size():
			var p: Vector3 = pv[k]
			v.append(xf * p)
			n.append((turn * pn[k]).normalized())
			var spot: float = sin(p.x * 91.0 + p.z * 57.0 + tone * 400.0) * sin(p.y * 73.0 + p.x * 31.0)
			var col: Color = low.lerp(high, clampf((p.y - y0) / maxf(y1 - y0, 0.001), 0.0, 1.0))
			c.append(col.lightened(maxf(spot * mottle + tone, 0.0)).darkened(maxf(-spot * mottle - tone, 0.0)))
		for k: int in prim[4]:
			i.append(base + k)

	func mesh() -> ArrayMesh:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, skin())
		return m

	static func skin() -> StandardMaterial3D:
		if _skin == null:
			_skin = StandardMaterial3D.new()
			_skin.vertex_color_use_as_albedo = true
			_skin.vertex_color_is_srgb = true
			_skin.roughness = 0.68
			_skin.metallic_specular = 0.35
			_skin.cull_mode = BaseMaterial3D.CULL_DISABLED
		return _skin


## The mesh called id, made once.
static func of(id: String) -> Mesh:
	return KitMesh.cached("soup:" + id, func() -> Resource:
		var d := Dish.new(id.hash() % 1000)
		match id:
			"carrot": _carrot(d, Transform3D.IDENTITY)
			"carrots": _carrots(d)
			"onions": _onions(d)
			"potatoes": _potatoes(d)
			"herring": _herring(d)
			"log": _log(d, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.45, 0.12, 0)))
			"logs": _logs(d)
			"in_carrots": _in_carrots(d)
			"in_onions": _in_onions(d, false)
			"in_golden": _in_onions(d, true)
			"in_potatoes": _in_potatoes(d)
			"in_herring": _in_herring(d)
			"in_jar": _in_dill(d)
			"bowl": _bowl(d)
			"loaf": _loaf(d)
			"tuber": _tuber(d, Transform3D.IDENTITY)
		return d.mesh()) as Mesh


static func node(id: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = of(id)
	return mi


static func _p(list: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for q: Array in list:
		out.append(Vector3(q[0], q[1], 0))
	return out


static func at(p: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(scl), p)


# --- Whole ------------------------------------------------------------------------------------------

## Root down, its shoulder at y = 0, a tuft of green on top.
static func _carrot(d: Dish, xf: Transform3D, fat: float = 1.0) -> void:
	var r: float = 0.062 * fat
	d.add(KitMesh.lathe(_p([[0, -0.4], [r * 0.16, -0.36], [r * 0.42, -0.26], [r * 0.6, -0.2], [r * 0.63, -0.185], [r * 0.86, -0.1], [r * 0.88, -0.08], [r, -0.03], [r * 0.82, 0.0], [r * 0.3, 0.004], [0, 0.0]]), 9), xf, Color("#c05414"), Color("#e06f1e"), 0.14)
	for k: int in 6:
		var a: float = TAU * k / 6.0 + d.rng.randf()
		var lean: float = d.rng.randf_range(0.12, 0.5)
		var ln: float = d.rng.randf_range(0.17, 0.26)
		var stalk: Transform3D = xf * at(Vector3.ZERO, Vector3(0, a, 0)) * at(Vector3.ZERO, Vector3(lean, 0, 0))
		d.add(KitMesh.lathe(_p([[0.007, 0], [0.004, ln]]), 4), stalk, Color("#7f9a44"), Color("#4f7a33"))
		for j: int in 4:  # feathery: little leaves up both sides
			var y: float = ln * (0.45 + 0.18 * j)
			for sd: float in [-1.0, 1.0]:
				d.add(KitMesh.lathe(_p([[0, 0], [0.013, 0.025], [0, 0.07]]), 4), stalk * at(Vector3(0, y, 0), Vector3(0.3, 0, sd * 0.9), Vector3(1, 1, 0.35)), Color("#3f6e2e"), Color("#6d9c42"))


static func _carrots(d: Dish) -> void:
	for k: int in 5:
		_carrot(d, at(Vector3((k - 2) * 0.085, 0.09 + 0.05 * (k % 2), 0.06), Vector3(PI * 0.5 - 0.12, (k - 2) * 0.09, 0)), 0.9 + 0.12 * (k % 3))
	d.add(KitMesh.sweep(PackedVector3Array([Vector3(-0.24, 0.1, 0.02), Vector3(0, 0.21, 0.02), Vector3(0.24, 0.1, 0.02), Vector3(0, 0.02, 0.02), Vector3(-0.24, 0.1, 0.02)]), 0.012, 5), Transform3D.IDENTITY, Color("#b79a63"), Color("#b79a63"))


static func _onion(d: Dish, xf: Transform3D, r: float) -> void:
	d.add(KitMesh.lathe(_p([[0, -0.9 * r], [0.35 * r, -0.84 * r], [0.82 * r, -0.5 * r], [r, 0.0], [0.86 * r, 0.42 * r], [0.45 * r, 0.76 * r], [0.17 * r, 1.05 * r], [0.12 * r, 1.45 * r], [0, 1.5 * r]]), 11), xf, Color("#b5652c"), Color("#e2a75c"), 0.12)
	for k: int in 5:  # the papery ribs
		var a: float = TAU * k / 5.0
		var pts := PackedVector3Array()
		for q: Array in [[0.84, -0.5], [1.02, 0.0], [0.88, 0.42], [0.47, 0.77]]:
			pts.append(Vector3(cos(a) * float(q[0]), float(q[1]), sin(a) * float(q[0])) * r)
		d.add(KitMesh.sweep(pts, r * 0.03, 3), xf, Color("#8a4a22"), Color("#b9793a"))


## A plait of ten, hanging down from y = 0.
static func _onions(d: Dish) -> void:
	for sd: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for k: int in 12:
			pts.append(Vector3(sin(k * 1.5) * 0.025 * sd, -k * 0.08, cos(k * 1.5) * 0.025 * sd))
		d.add(KitMesh.sweep(pts, 0.02, 5), Transform3D.IDENTITY, Color("#a98c55"), Color("#cdb47c"), 0.2)
	for k: int in 10:
		var a: float = k * 2.35
		var y: float = -0.2 - k * 0.077
		_onion(d, at(Vector3(cos(a) * 0.11, y, sin(a) * 0.11), Vector3(sin(a) * -0.5, 0, cos(a) * 0.5)), d.rng.randf_range(0.085, 0.108))


static func _tuber(d: Dish, xf: Transform3D) -> void:
	var fat: float = d.rng.randf_range(0.85, 1.12)
	d.add(KitMesh.lathe(_p([[0, -0.085], [0.045, -0.078], [0.08, -0.045], [0.092, 0.0], [0.078, 0.048], [0.042, 0.08], [0, 0.086]]), 9), xf * at(Vector3.ZERO, Vector3(0, 0, 1.3), Vector3(1.0, 1.35, 0.86) * fat), Color("#a5814f"), Color("#d0ad74"), 0.17)
	for k: int in 3:  # eyes
		var dir := Vector3(d.rng.randf_range(-1, 1), d.rng.randf_range(0.1, 1), d.rng.randf_range(-1, 1)).normalized()
		d.add(KitMesh.lathe(_p([[0.012, 0], [0.008, 0.006], [0, 0.004]]), 5), xf * at(dir * Vector3(0.108, 0.074, 0.075) * fat), Color("#6d4d2b"), Color("#6d4d2b"))


## A wooden dish heaped with potatoes.
static func _potatoes(d: Dish) -> void:
	d.add(KitMesh.lathe(_p([[0, 0], [0.2, 0], [0.3, 0.07], [0.35, 0.16], [0.33, 0.17], [0.27, 0.09], [0, 0.03]]), 14), Transform3D.IDENTITY, Color("#5f4128"), Color("#8d673f"), 0.12)
	for k: int in 9:
		var a: float = k * 2.4
		var r: float = 0.2 if k < 6 else 0.07
		_tuber(d, at(Vector3(cos(a) * r, 0.14 + (0.0 if k < 6 else 0.11), sin(a) * r), Vector3(0, a * 1.7, 0.2)))


## One smoked herring, head up at y = 0, belly toward +x.
static func _fish(d: Dish, xf: Transform3D) -> void:
	var flat := Vector3(1.0, 1.0, 0.45)
	var gold := Color("#b07a2c")
	d.add(KitMesh.lathe(_p([[0, -0.46], [0.014, -0.44], [0.035, -0.36], [0.066, -0.24], [0.076, -0.15], [0.068, -0.08], [0.045, -0.03], [0.018, 0.0], [0, 0.004]]), 10), xf * at(Vector3.ZERO, Vector3.ZERO, flat), Color("#8f5f22"), gold, 0.2)
	for sd: float in [-1.0, 1.0]:
		d.add(KitMesh.lathe(_p([[0, 0], [0.028, 0.05], [0.036, 0.1], [0, 0.12]]), 4), xf * at(Vector3(0, -0.43, 0), Vector3(0, 0, PI + sd * 0.4), Vector3(1, 1, 0.12)), Color("#7c5320"), Color("#5c3c18"))
		d.add(KitMesh.lathe(_p([[0.011, 0], [0.007, 0.006], [0, 0.007]]), 6), xf * at(Vector3(0.012, -0.045, sd * 0.021), Vector3(sd * PI * 0.5, 0, 0)), Color("#e9ddb8"), Color("#231a12"))
		d.add(KitMesh.sweep(PackedVector3Array([Vector3(-0.035, -0.075, sd * 0.024), Vector3(-0.005, -0.09, sd * 0.032), Vector3(0.035, -0.078, sd * 0.026)]), 0.004, 3), xf, Color("#6a4419"), Color("#6a4419"))
	d.add(KitMesh.lathe(_p([[0, 0], [0.03, 0.02], [0, 0.075]]), 4), xf * at(Vector3(-0.055, -0.2, 0), Vector3(0, 0, 1.0), Vector3(1, 1, 0.12)), Color("#7c5320"), Color("#5c3c18"))


## Five on a stick, the stick at y = 0 along x.
static func _herring(d: Dish) -> void:
	d.add(KitMesh.lathe(_p([[0.014, -0.46], [0.014, 0.46]]), 6), at(Vector3.ZERO, Vector3(0, 0, PI * 0.5)), Color("#7b5a38"), Color("#94704a"))
	for k: int in 5:
		_fish(d, at(Vector3((k - 2) * 0.17, 0.0, 0), Vector3(0, PI * 0.5 + d.rng.randf_range(-0.3, 0.3), d.rng.randf_range(-0.05, 0.05))))


## A split log standing on its end: bark round the back, pale wood on the split faces.
static func _log(d: Dish, xf: Transform3D, ln: float = 0.9) -> void:
	var r: float = d.rng.randf_range(0.11, 0.14)
	d.add(KitMesh.lathe(_p([[r * 0.96, 0], [r, ln * 0.3], [r * 0.95, ln * 0.7], [r, ln]]), 9, 200.0), xf, Color("#584534"), Color("#6e5843"), 0.24)
	var a1: float = deg_to_rad(200.0)
	var pale := Color("#c99f68")
	for end: Array in [[Vector3(r, 0, 0), Vector3(0, 0, 0)], [Vector3(0, 0, 0), Vector3(cos(a1), 0, sin(a1)) * r]]:
		var a: Vector3 = end[0]
		var b: Vector3 = end[1]
		var nrm: Vector3 = (b - a).cross(Vector3.UP).normalized()
		if nrm.z > 0.0:
			nrm = -nrm
		var face := [PackedVector3Array([a, b, b + Vector3(0, ln, 0), a + Vector3(0, ln, 0)]), PackedVector3Array([nrm, nrm, nrm, nrm]), null, null, PackedInt32Array([0, 1, 2, 0, 2, 3])]
		d.add(face, xf, pale.darkened(0.08), pale, 0.12)
	for y: float in [0.0, ln]:  # the sawn ends
		var pts := PackedVector3Array([Vector3(0, y, 0)])
		var up := PackedVector3Array([Vector3(0, signf(y - 0.1), 0)])
		var idx := PackedInt32Array()
		for k: int in 8:
			var a: float = a1 * k / 7.0
			pts.append(Vector3(cos(a) * r, y, sin(a) * r))
			up.append(up[0])
			if k > 0:
				idx.append_array([0, k, k + 1])
		d.add([pts, up, null, null, idx], xf, Color("#dcb880"), Color("#dcb880"), 0.1)


## The firewood in its rack: 1.7 m wide, 0.95 deep, five rows.
static func _logs(d: Dish) -> void:
	for row: int in 5:
		for k: int in 7 - (row % 2):
			var x: float = -0.78 + k * 0.26 + (row % 2) * 0.13
			_log(d, at(Vector3(x, 0.2 + row * 0.2, 0.45 + d.rng.randf_range(-0.05, 0.05)), Vector3(-PI * 0.5, 0, 0)) * at(Vector3.ZERO, Vector3(0, d.rng.randf() * TAU, 0)))


# --- In the pot: scattered over a disc of radius 0.62, floating at y = 0 --------------------------------

static func _scatter(d: Dish, k: int, of_n: int, r: float = 0.62) -> Vector3:
	var a: float = k * 2.39996 + d.rng.randf_range(-0.3, 0.3)
	return Vector3(cos(a), 0, sin(a)) * r * sqrt((k + 0.5) / of_n)


static func _in_carrots(d: Dish) -> void:
	for k: int in 26:
		var r: float = d.rng.randf_range(0.045, 0.068)
		var xf: Transform3D = at(_scatter(d, k, 26) + Vector3(0, d.rng.randf_range(-0.01, 0.012), 0), Vector3(d.rng.randf_range(-0.35, 0.35), k, d.rng.randf_range(-0.35, 0.35)))
		d.add(KitMesh.lathe(_p([[r, -0.013], [r, 0.013], [r * 0.45, 0.015], [r * 0.42, 0.014], [0, 0.014]]), 10), xf, Color("#b8440f"), Color("#dd661a"), 0.12)


static func _in_onions(d: Dish, golden: bool) -> void:
	for k: int in 20:
		var r: float = d.rng.randf_range(0.05, 0.095)
		var turn: float = d.rng.randf_range(2.4, 5.6)
		var pts := PackedVector3Array()
		for j: int in 9:
			pts.append(Vector3(cos(turn * j / 8.0) * r, 0, sin(turn * j / 8.0) * r))
		var c := Color("#bd8230") if golden else Color("#d6ccaa")
		d.add(KitMesh.sweep(pts, 0.011, 4), at(_scatter(d, k, 20) + Vector3(0, 0.014, 0), Vector3(d.rng.randf_range(-0.2, 0.2), k * 1.3, d.rng.randf_range(-0.2, 0.2))), c.darkened(0.14), c, 0.1)


static func _in_potatoes(d: Dish) -> void:
	for k: int in 15:
		var sz := Vector3(d.rng.randf_range(0.1, 0.15), 0.09, d.rng.randf_range(0.09, 0.13))
		d.add(KitMesh.bevel_box(Vector3(0.12, 0.09, 0.11), 0.03, 2), at(_scatter(d, k, 15) + Vector3(0, -0.008, 0), Vector3(d.rng.randf_range(-0.5, 0.5), k * 1.7, d.rng.randf_range(-0.5, 0.5)), sz / Vector3(0.12, 0.09, 0.11)), Color("#a07a34"), Color("#c9a65a"), 0.1)


static func _in_herring(d: Dish) -> void:
	for k: int in 11:
		var xf: Transform3D = at(_scatter(d, k, 11, 0.58) + Vector3(0, 0.0, 0), Vector3(d.rng.randf_range(-0.2, 0.2), k * 2.1, d.rng.randf_range(-0.25, 0.25)))
		d.add(KitMesh.bevel_box(Vector3(0.17, 0.045, 0.085), 0.02, 2), xf, Color("#b28a5e"), Color("#8a5418"), 0.16)
		for j: int in 3:
			d.add(KitMesh.sweep(PackedVector3Array([Vector3(-0.05 + j * 0.045, 0.024, -0.035), Vector3(-0.03 + j * 0.045, 0.026, 0), Vector3(-0.05 + j * 0.045, 0.024, 0.035)]), 0.0035, 3), xf, Color("#6b431a"), Color("#6b431a"))


static func _in_dill(d: Dish) -> void:
	for k: int in 34:
		var xf: Transform3D = at(_scatter(d, k, 34, 0.66) + Vector3(0, 0.02, 0), Vector3(0, k * 1.9, 0))
		for j: int in 5:
			d.add(KitMesh.lathe(_p([[0.0035, 0], [0.001, 0.05]]), 3), xf * at(Vector3(0, 0, j * 0.012), Vector3(0, (j - 2) * 0.7, 0)) * at(Vector3.ZERO, Vector3(1.45, 0, 0)), Color("#3d6a2a"), Color("#74a043"))


# --- On the table --------------------------------------------------------------------------------------

## A thrown bowl with a glazed rim, full: broth, a potato, carrots, a piece of fish, dill.
static func _bowl(d: Dish) -> void:
	d.add(KitMesh.lathe(_p([[0, 0], [0.075, 0], [0.08, 0.018], [0.13, 0.05], [0.165, 0.1], [0.172, 0.125]]), 18), Transform3D.IDENTITY, Color("#7b5236"), Color("#c9b190"), 0.08)
	d.add(KitMesh.lathe(_p([[0.172, 0.125], [0.166, 0.131], [0.158, 0.124], [0.15, 0.1]]), 18), Transform3D.IDENTITY, Color("#e6d8bc"), Color("#4f7480"), 0.05)
	d.add(KitMesh.lathe(_p([[0.154, 0.108], [0.09, 0.111], [0, 0.112]]), 18), Transform3D.IDENTITY, Color("#a06a1e"), Color("#b57c2a"), 0.12)
	for q: Array in [[-0.05, 0.03, 0.4], [0.055, 0.05, 1.3], [0.01, -0.07, 2.2]]:
		d.add(KitMesh.bevel_box(Vector3(0.07, 0.05, 0.06), 0.018, 2), at(Vector3(q[0], 0.112, q[1]), Vector3(0.3, q[2], 0.2)), Color("#a07a34"), Color("#cda95c"))
	for q: Array in [[0.08, -0.03], [-0.02, 0.095], [-0.09, -0.04], [0.03, 0.005]]:
		d.add(KitMesh.lathe(_p([[0.027, 0], [0.027, 0.011], [0, 0.012]]), 9), at(Vector3(q[0], 0.112, q[1]), Vector3(0.2, 0, 0.15)), Color("#b8440f"), Color("#dd661a"))
	d.add(KitMesh.bevel_box(Vector3(0.09, 0.03, 0.045), 0.012, 2), at(Vector3(-0.03, 0.124, -0.025), Vector3(0.1, 0.6, 0.12)), Color("#b28a5e"), Color("#8a5418"), 0.15)
	for k: int in 9:
		d.add(KitMesh.lathe(_p([[0.003, 0], [0.001, 0.035]]), 3), at(Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * 0.03 * sqrt(k) + Vector3(0, 0.137 - k * 0.002, 0), Vector3(1.4, k * 1.9, 0)), Color("#3d6a2a"), Color("#74a043"))


## A round loaf, cut into, with flour in the slashes.
static func _loaf(d: Dish) -> void:
	d.add(KitMesh.bevel_box(Vector3(0.62, 0.03, 0.34), 0.012), at(Vector3(0, 0.015, 0)), Color("#73512f"), Color("#94704a"))
	d.add(KitMesh.lathe(_p([[0, 0], [0.13, 0.0], [0.155, 0.03], [0.145, 0.08], [0.1, 0.125], [0.04, 0.145], [0, 0.147]]), 16), at(Vector3(-0.1, 0.03, 0), Vector3.ZERO, Vector3(1.15, 1, 0.95)), Color("#8a4f22"), Color("#bf8241"), 0.16)
	for k: int in 3:
		d.add(KitMesh.sweep(PackedVector3Array([Vector3(-0.2 + k * 0.08, 0.135, -0.07), Vector3(-0.17 + k * 0.08, 0.172, 0), Vector3(-0.2 + k * 0.08, 0.135, 0.07)]), 0.011, 5), Transform3D.IDENTITY, Color("#e8d2a4"), Color("#f1e3c4"))
	for k: int in 3:  # slices, leaning
		d.add(KitMesh.lathe(_p([[0.105, 0], [0.108, 0.012], [0.105, 0.024], [0.095, 0.026], [0, 0.026]]), 14), at(Vector3(0.14 + k * 0.055, 0.115 - k * 0.022, 0.01 * k), Vector3(0, 0, -1.2 - k * 0.12), Vector3(0.75, 1, 1)), Color("#9a5c2a"), Color("#ecd6a6"), 0.08)
