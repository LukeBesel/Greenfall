extends RefCounted
## What drifts past in fun_drift.gd, one function per kind (its id in fun_drift.json). y = 0 is the
## sea, +Z the front (or the bow). Parts that move are nodes with a name; fun_drift_acts.gd moves them.

const OAK := "wood:#7a4f31"
const OAK_DARK := "wood:#54341f"
const PLANK := "wood:#94724e"
const PLANK_DARK := "wood:#6f5238"
const ROPE := "paint:#a08a60"
const CREAM := "paint:#f1e8d2"
const RED := "paint:#c8402f"
const NAVY := "paint:#27435c"
const YELLOW := "paint:#f2b233"
const BRASS := "paint:#c4933a"
const BLACK := "paint:#23211f"
const SEEN_M: float = 420.0
const REST_USEC: int = 2500  # a frame's share of building one
const LEFTS: Array[String] = ["paint:#e2574c", "paint:#3f8fb8", "paint:#f2b233", "paint:#5da56b", "paint:#e98bab", "paint:#f1e8d2"]


static var _slow: bool = false
static var _since: int = 0


## Any kind by its id, over several frames when `slow` (10 to 25 ms of work). Await it.
static func build(kind: String, slow: bool = false) -> Node3D:
	_slow = slow
	_since = Time.get_ticks_usec()
	var made: Node3D = await (load("res://planet/planets/tidewell/fun_drift_props.gd") as GDScript).call(kind)
	_slow = false
	return made


static func _rest() -> void:
	if _slow and Time.get_ticks_usec() - _since > REST_USEC:
		await (Engine.get_main_loop() as SceneTree).process_frame
		_since = Time.get_ticks_usec()


static func board() -> Array:
	var out: Array = []
	for kind: String in ["ducks", "piano", "vending", "door", "deckchairs", "submarine", "clock", "lefts", "bath", "lights", "can"]:
		out.append([(load("res://planet/planets/tidewell/fun_drift_props.gd") as GDScript).call(kind), kind])
	return out


# --- Shared pieces --------------------------------------------------------------------------------

static func _b(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(6100 + seed_, {}, "restored")


## Puts what `b` holds under a node of its own at `at` and returns that node.
static func _part(root: Node3D, name_: String, b: KitMesh.Builder, at: Transform3D = Transform3D.IDENTITY) -> Node3D:
	var n := Node3D.new()
	n.name = name_
	n.transform = at
	root.add_child(n)
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = SEEN_M
	n.add_child(mesh)
	return n


## Cloth, paper or canvas: a net of points, seen from both sides.
static func _sheet(rows: Array) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for side: float in [1.0, -1.0]:
		var base: int = v.size()
		var wide: int = (rows[0] as PackedVector3Array).size()
		for r: int in rows.size():
			var row: PackedVector3Array = rows[r]
			for k: int in wide:
				var across: Vector3 = row[mini(k + 1, wide - 1)] - row[maxi(k - 1, 0)]
				var down: Vector3 = (rows[mini(r + 1, rows.size() - 1)] as PackedVector3Array)[k] - (rows[maxi(r - 1, 0)] as PackedVector3Array)[k]
				var out: Vector3 = across.cross(down).normalized() * side
				v.append(row[k] + out * 0.004)
				n.append(out)
				c.append(Color(0, 1, 0.5))
				uv.append(Vector2(float(k), float(r)) * 0.2)
		for r: int in rows.size() - 1:
			for k: int in wide - 1:
				var a: int = base + r * wide + k
				for t: Array in [[a, a + 1, a + wide + 1], [a, a + wide + 1, a + wide]]:
					KitMesh._emit_tri(idx, t[0], t[1], t[2], v[t[0]], v[t[1]], v[t[2]], n[a])
	return [v, n, c, uv, idx]


## A deck of planks on two barrels, its top at y = 0.34. Ends of the planks do not line up.
static func _raft(b: KitMesh.Builder, wide: float, deep: float) -> void:
	for x: float in [-wide * 0.33, wide * 0.33]:
		b.cyl("paint:#3d6d86", 0.27, deep * 0.98, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 0.0, -deep * 0.49)), 0.05, 14)
		for z: float in [-0.3, 0.3]:
			b.cyl("dark_steel", 0.28, 0.05, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 0.0, z * deep)), 0.01, 14)
	for z: float in [-0.36, 0.36]:
		b.box(PLANK_DARK, Vector3(wide * 0.96, 0.08, 0.12), KitMesh.xf(Vector3(0, 0.25, z * deep)), 0.01)
	var n: int = ceili(deep / 0.2)
	for k: int in n:
		var off: float = 0.05 * sin(k * 2.7)
		b.box(PLANK if k % 3 != 1 else PLANK_DARK, Vector3(wide + 0.08 * sin(k * 1.9), 0.05, deep / n - 0.018), KitMesh.xf(Vector3(off, 0.315, -deep * 0.5 + (k + 0.5) * deep / n), Vector3(0, 0.7 * sin(k * 3.1), 0)), 0.01)


static func _rope(b: KitMesh.Builder, from: Vector3, to: Vector3, sag: float = 0.0, r: float = 0.018) -> void:
	var pts := PackedVector3Array()
	for k: int in 9:
		pts.append(from.lerp(to, k / 8.0) - Vector3(0, sag * sin(PI * k / 8.0), 0))
	b.tube(ROPE, pts, r, 6, 0.0)


static func _model(root: Node3D, id: String, tris: int, at: Transform3D, name_: String = "") -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = AssetLib.model_mesh_lite(id, tris)
	m.transform = at
	m.visibility_range_end = SEEN_M
	if name_ != "":
		m.name = name_
	root.add_child(m)
	return m


static func _words(root: Node3D, text: String, px: int, color: Color, at: Transform3D) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = px
	l.pixel_size = 0.0022
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.transform = at
	l.visibility_range_end = 60.0
	root.add_child(l)


static func _light(at: Vector3, color: Color, energy: float, range_m: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = range_m
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 90.0
	l.distance_fade_length = 30.0
	return l


# --- The kinds ------------------------------------------------------------------------------------

## One admiral and twelve in his wake, in a V: "Duck0" the big one.
static func ducks() -> Node3D:
	var root := Node3D.new()
	for k: int in 13:
		await _rest()
		var n := Node3D.new()
		n.name = "Duck%d" % k
		var size: float = 9.0 if k == 0 else 3.1 + 0.35 * sin(k * 2.3)
		@warning_ignore("integer_division")
		var row: int = (k + 1) / 2
		if k > 0:
			n.position = Vector3((0.75 + row * 0.62) * (1.0 if k % 2 == 0 else -1.0), 0, -0.9 - row * 1.05)
		root.add_child(n)
		_model(n, "rubber_duck_toy", 4000 if k == 0 else 320, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(0, -0.022 * size, 0)))
	return root


## "Key" is the one that goes down; its x says which.
static func piano() -> Node3D:
	var root := Node3D.new()
	var b := _b(1)
	_raft(b, 2.5, 1.9)
	await _rest()
	var y: float = 0.34
	b.box(OAK, Vector3(1.52, 1.22, 0.36), KitMesh.xf(Vector3(0, y + 0.65, -0.42)), 0.02)
	b.box(OAK_DARK, Vector3(1.62, 0.05, 0.46), KitMesh.xf(Vector3(0, y + 1.28, -0.4)), 0.015)
	b.box(OAK_DARK, Vector3(1.56, 0.12, 0.4), KitMesh.xf(Vector3(0, y + 0.07, -0.41)), 0.015)
	for x: float in [-0.37, 0.37]:  # panels above and below the keys
		await _rest()
		b.box(OAK_DARK, Vector3(0.64, 0.4, 0.03), KitMesh.xf(Vector3(x, y + 0.36, -0.235)), 0.012)
		b.box(OAK, Vector3(0.54, 0.3, 0.03), KitMesh.xf(Vector3(x, y + 0.36, -0.222)), 0.012)
	b.box(OAK_DARK, Vector3(1.38, 0.32, 0.03), KitMesh.xf(Vector3(0, y + 1.04, -0.235)), 0.012)
	b.box(OAK, Vector3(1.28, 0.24, 0.03), KitMesh.xf(Vector3(0, y + 1.04, -0.222)), 0.012)
	b.box(OAK, Vector3(1.52, 0.09, 0.4), KitMesh.xf(Vector3(0, y + 0.65, -0.08)), 0.02)
	for x: float in [-0.73, 0.73]:  # cheeks and turned legs
		await _rest()
		b.box(OAK_DARK, Vector3(0.08, 0.17, 0.4), KitMesh.xf(Vector3(x, y + 0.73, -0.08)), 0.025)
		b.add(OAK_DARK, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.045, 0, 0), Vector3(0.055, 0.05, 0), Vector3(0.03, 0.1, 0), Vector3(0.055, 0.3, 0), Vector3(0.035, 0.5, 0), Vector3(0.055, 0.56, 0), Vector3(0.055, 0.62, 0), Vector3(0, 0.62, 0)]), 12), KitMesh.xf(Vector3(x * 0.96, y, 0.06)))
	for k: int in 28:
		await _rest()
		if k != 13:
			b.box(CREAM, Vector3(0.0455, 0.03, 0.2), KitMesh.xf(Vector3(-0.648 + k * 0.048, y + 0.71, 0.005)), 0.004)
		if k % 7 in [0, 1, 3, 4, 5] and k < 27:
			b.box(BLACK, Vector3(0.024, 0.03, 0.125), KitMesh.xf(Vector3(-0.624 + k * 0.048, y + 0.735, -0.035)), 0.004)
	b.box(RED, Vector3(1.36, 0.012, 0.02), KitMesh.xf(Vector3(0, y + 0.73, -0.103)), 0.002)
	b.box(OAK_DARK, Vector3(1.38, 0.17, 0.025), KitMesh.xf(Vector3(0, y + 0.84, -0.17), Vector3(-14, 0, 0)), 0.008)  # the fallboard
	b.box(OAK_DARK, Vector3(0.62, 0.025, 0.07), KitMesh.xf(Vector3(0, y + 0.96, -0.18)), 0.006)
	for s: float in [-1.0, 1.0]:  # a score, open, and two candles
		await _rest()
		b.add(CREAM, _sheet([PackedVector3Array([Vector3(0, 0.3, 0), Vector3(s * 0.11, 0.31, 0.035), Vector3(s * 0.22, 0.29, 0.02)]), PackedVector3Array([Vector3(0, 0, 0.03), Vector3(s * 0.11, 0.01, 0.065), Vector3(s * 0.22, 0, 0.05)])]), KitMesh.xf(Vector3(0, y + 0.975, -0.19)))
		for k: int in 4:
			b.box(BLACK, Vector3(0.15, 0.006, 0.004), KitMesh.xf(Vector3(s * 0.115, y + 1.045 + k * 0.055, -0.135 - k * 0.0055), Vector3(-6, 0, 0)), 0.001)
		b.rod(BRASS, Vector3(s * 0.6, y + 1.06, -0.22), Vector3(s * 0.6, y + 1.06, -0.1), 0.012, 6)
		b.cyl(BRASS, 0.045, 0.02, KitMesh.xf(Vector3(s * 0.6, y + 1.06, -0.1)), 0.005, 12)
		b.cyl(CREAM, 0.017, 0.1 + 0.03 * s, KitMesh.xf(Vector3(s * 0.6, y + 1.08, -0.1)), 0.004, 8)
	for x: float in [-0.08, 0.0, 0.08]:
		await _rest()
		b.box(BRASS, Vector3(0.035, 0.018, 0.11), KitMesh.xf(Vector3(x, y + 0.06, -0.17)), 0.006)
	# The stool, and the ropes somebody trusted.
	b.cyl(OAK_DARK, 0.19, 0.05, KitMesh.xf(Vector3(0.12, y + 0.44, 0.5)), 0.012, 18)
	b.add("pad:#7d2f35", KitMesh.lathe(PackedVector3Array([Vector3(0.185, 0, 0), Vector3(0.19, 0.03, 0), Vector3(0.14, 0.055, 0), Vector3(0, 0.06, 0)]), 18), KitMesh.xf(Vector3(0.12, y + 0.49, 0.5)))
	b.rod("steel", Vector3(0.12, y + 0.2, 0.5), Vector3(0.12, y + 0.45, 0.5), 0.022, 8)
	for k: int in 3:
		await _rest()
		var a: float = TAU * k / 3.0 + 0.4
		b.rod(OAK_DARK, Vector3(0.12, y + 0.24, 0.5), Vector3(0.12 + cos(a) * 0.2, y + 0.01, 0.5 + sin(a) * 0.2), 0.02, 6)
	for s: float in [-1.0, 1.0]:
		await _rest()
		_rope(b, Vector3(s * 0.79, y + 1.31, -0.42), Vector3(s * 1.16, y, -0.8), 0.0)
		_rope(b, Vector3(s * 0.79, y + 1.31, -0.4), Vector3(s * 1.16, y, 0.3), 0.0)
		b.cyl("dark_steel", 0.04, 0.03, KitMesh.xf(Vector3(s * 1.16, y, -0.8)), 0.008, 10)
		b.cyl("dark_steel", 0.04, 0.03, KitMesh.xf(Vector3(s * 1.16, y, 0.3)), 0.008, 10)
	b.tube(ROPE, PackedVector3Array([Vector3(-0.79, y + 1.315, -0.42), Vector3(0.79, y + 1.315, -0.42)]), 0.018, 6)
	await _rest()
	_part(root, "Body", b)
	var key := _b(2)
	key.box(CREAM, Vector3(0.0455, 0.03, 0.2), Transform3D.IDENTITY, 0.004)
	await _rest()
	_part(root, "Key", key, KitMesh.xf(Vector3(-0.024, y + 0.71, 0.005)))
	return root


## The can lies in the flap at "Flap" until it is let go.
static func vending() -> Node3D:
	var root := Node3D.new()
	var b := _b(3)
	var y: float = 0.1
	for s: float in [-1.0, 1.0]:  # two drums lashed to its sides keep it up
		await _rest()
		b.cyl("paint:#3d6d86", 0.27, 0.95, KitMesh.xf(Vector3(s * 0.77, -0.45, 0)), 0.05, 16)
		for k: int in 2:
			b.cyl("dark_steel", 0.28, 0.05, KitMesh.xf(Vector3(s * 0.77, -0.2 + k * 0.4, 0)), 0.012, 16)
	b.tube(ROPE, PackedVector3Array([Vector3(-1.05, 0.26, 0.0), Vector3(-0.77, 0.26, 0.29), Vector3(-0.52, 0.26, 0.45), Vector3(0.52, 0.26, 0.45), Vector3(0.77, 0.26, 0.29), Vector3(1.05, 0.26, 0.0)]), 0.026, 6)
	# Case: back, sides, top and a front with a window in it.
	b.box(RED, Vector3(1.04, 1.96, 0.5), KitMesh.xf(Vector3(0, y + 0.8, -0.16)), 0.04)
	for s: float in [-1.0, 1.0]:
		await _rest()
		b.box(RED, Vector3(0.08, 1.96, 0.42), KitMesh.xf(Vector3(s * 0.48, y + 0.8, 0.2)), 0.03)
	b.box(RED, Vector3(1.04, 0.34, 0.42), KitMesh.xf(Vector3(0, y + 1.61, 0.2)), 0.04)
	b.box(RED, Vector3(1.04, 0.62, 0.42), KitMesh.xf(Vector3(0, y + 0.13, 0.2)), 0.04)
	b.box(RED, Vector3(0.3, 1.0, 0.42), KitMesh.xf(Vector3(0.33, y + 0.94, 0.2)), 0.02)
	b.box("trim:warm", Vector3(0.62, 0.98, 0.02), KitMesh.xf(Vector3(-0.13, y + 0.94, 0.1)), 0.004)
	var colors: Array[String] = ["paint:#c8402f", "paint:#2f6fa8", "paint:#f2b233", "paint:#4d9a5c"]
	for row: int in 4:
		await _rest()
		var top: float = y + 0.5 + row * 0.235
		b.box("steel", Vector3(0.62, 0.02, 0.24), KitMesh.xf(Vector3(-0.13, top, 0.23)), 0.004)
		for k: int in 5:
			if (k * 3 + row * 5) % 7 == 0:
				continue  # sold
			var at := Vector3(-0.37 + k * 0.12, top + 0.01, 0.27)
			b.cyl(colors[row], 0.041, 0.13, KitMesh.xf(at), 0.012, 12)
			b.cyl(CREAM, 0.042, 0.03, KitMesh.xf(at + Vector3(0, 0.05, 0)), 0.002, 12)
	b.box("trim:white", Vector3(0.92, 0.24, 0.02), KitMesh.xf(Vector3(0, y + 1.61, 0.415)), 0.006)
	b.box("dark_steel", Vector3(0.2, 0.62, 0.02), KitMesh.xf(Vector3(0.335, y + 1.05, 0.414)), 0.006)
	for k: int in 4:
		await _rest()
		b.box(colors[k], Vector3(0.12, 0.05, 0.025), KitMesh.xf(Vector3(0.335, y + 0.94 + k * 0.08, 0.425)), 0.01)
	b.box("steel", Vector3(0.012, 0.06, 0.02), KitMesh.xf(Vector3(0.335, y + 1.29, 0.424)), 0.003)
	b.box("steel", Vector3(0.1, 0.09, 0.012), KitMesh.xf(Vector3(0.335, y + 0.8, 0.424)), 0.004)
	b.box("dark_steel", Vector3(0.62, 0.2, 0.03), KitMesh.xf(Vector3(-0.12, y + 0.27, 0.405)), 0.01)
	for k: int in 6:
		await _rest()
		b.box("dark_steel", Vector3(0.5, 0.012, 0.012), KitMesh.xf(Vector3(0, y - 0.03 + k * 0.03, 0.413)), 0.002)
	b.box(CREAM, Vector3(1.045, 0.05, 0.86), KitMesh.xf(Vector3(0, y + 0.4, -0.0)), 0.008)
	b.tube(BLACK, PackedVector3Array([Vector3(0.3, 0.3, -0.41), Vector3(0.34, 0.2, -0.6), Vector3(0.2, 0.02, -0.8), Vector3(-0.1, -0.1, -1.1)]), 0.016, 6)  # the plug trails behind it
	await _rest()
	_part(root, "Body", b)
	var flap := _b(4)
	flap.box("steel", Vector3(0.52, 0.13, 0.015), KitMesh.xf(Vector3(0, -0.065, 0)), 0.005)
	await _rest()
	_part(root, "Flap", flap, KitMesh.xf(Vector3(-0.12, y + 0.335, 0.427)))
	_words(root, TranslationServer.translate("FIZZ"), 96, Color(0.72, 0.14, 0.1), KitMesh.xf(Vector3(0, y + 1.61, 0.43)))
	root.add_child(_light(Vector3(-0.1, y + 1.0, 0.95), Color(1.0, 0.86, 0.66), 1.1, 5.0))
	return root


## A can on its side, half out of the water.
static func can() -> Node3D:
	var root := Node3D.new()
	var b := _b(5)
	var t := Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.13, 0.03, 0))
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.01, 0), Vector3(0.06, 0, 0), Vector3(0.082, 0.025, 0), Vector3(0.082, 0.235, 0), Vector3(0.062, 0.26, 0), Vector3(0.055, 0.25, 0), Vector3(0, 0.25, 0)]), 18), t)
	b.cyl(RED, 0.084, 0.2, t * KitMesh.xf(Vector3(0, 0.03, 0)), 0.004, 18)
	b.cyl(CREAM, 0.0855, 0.06, t * KitMesh.xf(Vector3(0, 0.1, 0)), 0.002, 18)
	_part(root, "Body", b)
	return root


## "Leaf" turns on its hinges.
static func door() -> Node3D:
	var root := Node3D.new()
	var b := _b(6)
	b.box("paint:#8f8a7e", Vector3(1.7, 0.3, 1.1), KitMesh.xf(Vector3(0, 0.06, 0.12)), 0.05)  # the doorstep came along
	b.box("paint:#a39d8f", Vector3(1.5, 0.12, 0.55), KitMesh.xf(Vector3(0, 0.25, 0.25)), 0.03)
	for x: float in [-0.7, 0.7]:
		await _rest()
		b.cyl("paint:#e06a2c", 0.2, 1.0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x * 1.25, 0.0, -0.4)), 0.07, 12)
	var y: float = 0.31
	for s: float in [-1.0, 1.0]:
		await _rest()
		b.box(CREAM, Vector3(0.13, 2.14, 0.2), KitMesh.xf(Vector3(s * 0.545, y + 1.07, 0)), 0.02)
		b.box(CREAM, Vector3(0.05, 2.1, 0.24), KitMesh.xf(Vector3(s * 0.6, y + 1.05, 0)), 0.015)
		b.box(CREAM, Vector3(0.17, 0.16, 0.26), KitMesh.xf(Vector3(s * 0.55, y + 0.08, 0)), 0.02)
	b.box(CREAM, Vector3(1.22, 0.14, 0.2), KitMesh.xf(Vector3(0, y + 2.12, 0)), 0.02)
	b.box(CREAM, Vector3(1.4, 0.07, 0.34), KitMesh.xf(Vector3(0, y + 2.23, 0.03)), 0.02)
	b.box(OAK_DARK, Vector3(0.96, 0.03, 0.2), KitMesh.xf(Vector3(0, y + 0.015, 0)), 0.008)
	b.box("pad:#6e5a3c", Vector3(0.78, 0.03, 0.42), KitMesh.xf(Vector3(0, y + 0.015, 0.33)), 0.01)
	b.box("dark_steel", Vector3(0.08, 0.14, 0.03), KitMesh.xf(Vector3(0.72, y + 1.75, 0.08)), 0.01)  # a porch lamp
	b.rod("dark_steel", Vector3(0.72, y + 1.8, 0.08), Vector3(0.72, y + 1.86, 0.24), 0.014, 6)
	b.cyl("trim:warm", 0.05, 0.13, KitMesh.xf(Vector3(0.72, y + 1.69, 0.24)), 0.015, 10)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.1, 0, 0), Vector3(0.06, 0.06, 0), Vector3(0.012, 0.09, 0), Vector3(0, 0.09, 0)]), 12), KitMesh.xf(Vector3(0.72, y + 1.81, 0.24)))
	await _rest()
	_part(root, "Body", b)
	var d := _b(7)  # its hinge at x = 0
	var green := "paint:#2e6e62"
	d.box(green, Vector3(0.94, 2.0, 0.055), KitMesh.xf(Vector3(0.47, 1.0, 0)), 0.012)
	for face: float in [1.0, -1.0]:
		await _rest()
		for x: float in [0.26, 0.68]:
			for p: Vector2 in [Vector2(0.52, 0.62), Vector2(1.5, 0.7)]:
				d.box("paint:#255a50", Vector3(0.34, p.y, 0.02), KitMesh.xf(Vector3(x, p.x, face * 0.024)), 0.006)
				d.box(green, Vector3(0.26, p.y - 0.09, 0.03), KitMesh.xf(Vector3(x, p.x, face * 0.026)), 0.012)
		d.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0.035, 0, 0), Vector3(0.035, 0.01, 0), Vector3(0.014, 0.018, 0), Vector3(0.014, 0.04, 0), Vector3(0.036, 0.055, 0), Vector3(0.036, 0.075, 0), Vector3(0, 0.09, 0)]), 14), Transform3D(Basis(Vector3.RIGHT, face * PI * 0.5), Vector3(0.87, 0.99, face * 0.026)))
	d.box(BRASS, Vector3(0.26, 0.06, 0.012), KitMesh.xf(Vector3(0.47, 0.99, 0.034)), 0.004)
	d.box(BLACK, Vector3(0.2, 0.014, 0.008), KitMesh.xf(Vector3(0.47, 0.99, 0.041)), 0.002)
	await _rest()
	_part(root, "Leaf", d, KitMesh.xf(Vector3(-0.47, y + 0.04, 0)))
	_words(root.get_node("Leaf"), "12B", 60, Color(0.86, 0.68, 0.32), KitMesh.xf(Vector3(0.47, 1.28, 0.045)))
	root.add_child(_light(Vector3(0.72, y + 1.75, 0.45), Color(1.0, 0.8, 0.5), 0.9, 4.0))
	return root


## Four chairs and an umbrella: "Up" shows it open, "Down" folded; both under "Umbrella".
static func deckchairs() -> Node3D:
	var root := Node3D.new()
	var b := _b(8)
	_raft(b, 5.4, 1.9)
	await _rest()
	var stripes: Array = [[RED, CREAM], [NAVY, CREAM], ["paint:#4d9a7c", CREAM], [YELLOW, CREAM]]
	for k: int in 4:
		await _rest()
		var x: float = [-2.05, -1.05, 1.05, 2.05][k]
		_chair(b, KitMesh.xf(Vector3(x, 0.34, 0.0), Vector3(0, 6.0 * sin(k * 2.2), 0)), stripes[k])
	b.cyl("paint:#8f8a7e", 0.28, 0.12, KitMesh.xf(Vector3(0, 0.34, -0.1)), 0.03, 18)
	b.rod(PLANK, Vector3(0, 0.4, -0.1), Vector3(0, 2.75, -0.1), 0.035, 10)
	b.cyl(PLANK, 0.24, 0.035, KitMesh.xf(Vector3(0, 0.88, -0.1)), 0.01, 18)  # a table round the pole
	b.cyl("glass", 0.04, 0.13, KitMesh.xf(Vector3(0.13, 0.915, 0.0)), 0.006, 12)
	b.rod(RED, Vector3(0.12, 0.93, 0.0), Vector3(0.16, 1.12, 0.01), 0.006, 5)
	b.box(NAVY, Vector3(0.14, 0.025, 0.1), KitMesh.xf(Vector3(-0.12, 0.93, -0.04), Vector3(0, 24, 0)), 0.004)
	await _rest()
	_part(root, "Body", b)
	var top := Node3D.new()
	top.name = "Umbrella"
	top.position = Vector3(0, 2.72, -0.1)
	root.add_child(top)
	for open: bool in [true, false]:
		await _rest()
		var u := _b(9)
		for g: int in 8:
			var rows: Array = []
			for r: int in 7:
				var t: float = r / 6.0
				var row := PackedVector3Array()
				for k: int in 5:
					var a: float = TAU * (g + k / 4.0) / 8.0
					var belly: float = sin(PI * k / 4.0)
					if open:
						var out: float = 1.5 * sin(t * PI * 0.5) * (1.0 - 0.045 * belly * t)
						row.append(Vector3(cos(a) * out, -0.62 * (1.0 - cos(t * PI * 0.5)) - 0.03 * belly * t, sin(a) * out))
					else:
						var out: float = (0.03 + 0.1 * sin(PI * minf(t * 1.1, 1.0)) + 0.03 * t) * (1.0 - 0.45 * belly)
						row.append(Vector3(cos(a) * out, -1.35 * t, sin(a) * out))
				rows.append(row)
			u.add(RED if g % 2 == 0 else CREAM, _sheet(rows))
			if open:
				var a: float = TAU * g / 8.0
				u.rod(PLANK_DARK, Vector3(0, -0.5, 0), Vector3(cos(a) * 0.95, -0.2, sin(a) * 0.95), 0.01, 5)
		u.add(PLANK, KitMesh.lathe(PackedVector3Array([Vector3(0.03, -0.02, 0), Vector3(0.045, 0.03, 0), Vector3(0.02, 0.07, 0), Vector3(0.03, 0.11, 0), Vector3(0, 0.15, 0)]), 10))
		if not open:
			u.cyl(ROPE, 0.105, 0.05, KitMesh.xf(Vector3(0, -0.85, 0)), 0.01, 10)
		_part(top, "Up" if open else "Down", u).visible = open
	return root


static func _chair(b: KitMesh.Builder, at: Transform3D, colors: Array) -> void:
	for s: float in [-0.3, 0.3]:
		b.rod(PLANK, at * Vector3(s, 0.0, 0.5), at * Vector3(s, 0.98, -0.42), 0.022, 7)
		b.rod(PLANK_DARK, at * Vector3(s * 0.88, 0.0, -0.45), at * Vector3(s * 0.88, 0.46, 0.46), 0.022, 7)
		b.rod(PLANK_DARK, at * Vector3(s * 1.1, 0.33, -0.55), at * Vector3(s * 1.1, 0.62, -0.08), 0.014, 6)
	for r: Vector3 in [Vector3(0, 0.98, -0.42), Vector3(0, 0.46, 0.46), Vector3(0, 0.02, 0.5), Vector3(0, 0.02, -0.45)]:
		b.rod(PLANK, at * (r - Vector3(0.32, 0, 0)), at * (r + Vector3(0.32, 0, 0)), 0.02, 7)
	for k: int in 5:  # the canvas hangs between the two top bars, a stripe at a time
		var rows: Array = []
		for r: int in 9:
			var t: float = r / 8.0
			var p: Vector3 = Vector3(0, 0.98, -0.42).lerp(Vector3(0, 0.46, 0.46), t) - Vector3(0, 0.36 * sin(PI * pow(t, 0.8)), 0.06 * sin(PI * t))
			rows.append(PackedVector3Array([at * (p + Vector3(-0.25 + k * 0.1, 0, 0)), at * (p + Vector3(-0.15 + k * 0.1, 0, 0))]))
		b.add(colors[k % 2], _sheet(rows))


## A clockwork toy, bow at +Z. "Scope" looks round, "Screw" and "Winder" turn, "Letter" is on deck.
static func submarine() -> Node3D:
	var root := Node3D.new()
	var b := _b(10)
	var lie := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -1.0))
	var hull := PackedVector3Array()
	for k: int in 17:
		await _rest()
		var t: float = k / 16.0
		hull.append(Vector3(0.36 * pow(sin(PI * clampf(t * 0.93 + 0.035, 0.0, 1.0)), 0.55), 2.0 * t, 0))
	b.add(YELLOW, KitMesh.lathe(hull, 24), lie)
	for z: float in [0.42, 1.52]:  # two red bands
		await _rest()
		var r: float = 0.36 * pow(sin(PI * clampf(z * 0.5 * 0.93 + 0.035, 0.0, 1.0)), 0.55)
		b.cyl(RED, r + 0.012, 0.09, lie * KitMesh.xf(Vector3(0, z, 0)), 0.01, 24)
	b.box(RED, Vector3(0.03, 0.03, 1.5), KitMesh.xf(Vector3(0, -0.35, 0)), 0.01)
	for s: float in [-1.0, 1.0]:
		await _rest()
		for k: int in 3:
			var at := Transform3D(Basis(Vector3.FORWARD, -s * PI * 0.5), Vector3(s * 0.335, 0.08, -0.34 + k * 0.38))
			b.cyl(BRASS, 0.085, 0.045, at, 0.015, 16)
			b.cyl("trim:warm", 0.06, 0.05, at, 0.012, 14)
		b.box(RED, Vector3(0.3, 0.03, 0.2), KitMesh.xf(Vector3(s * 0.3, -0.02, -0.82), Vector3(0, s * 14.0, 0)), 0.012)
	b.box(RED, Vector3(0.03, 0.42, 0.2), KitMesh.xf(Vector3(0, 0.08, -0.84)), 0.012)
	# Tower, hatch, a rail and a painted smile.
	var fin := Transform3D(Basis.from_scale(Vector3(0.62, 1.0, 1.15)), Vector3(0, 0.27, 0.12))
	b.add(YELLOW, KitMesh.lathe(PackedVector3Array([Vector3(0.3, 0, 0), Vector3(0.25, 0.3, 0), Vector3(0.26, 0.33, 1), Vector3(0.2, 0.36, 0), Vector3(0, 0.36, 0)]), 20), fin)
	b.add(RED, KitMesh.lathe(PackedVector3Array([Vector3(0.262, 0.24, 0), Vector3(0.272, 0.25, 0), Vector3(0.268, 0.29, 0), Vector3(0.254, 0.3, 0)]), 20), fin)
	b.cyl(BRASS, 0.09, 0.035, KitMesh.xf(Vector3(0, 0.62, 0.0)), 0.012, 14)
	for s: float in [-1.0, 1.0]:
		await _rest()
		b.tube("steel", PackedVector3Array([Vector3(s * 0.12, 0.3, -0.7), Vector3(s * 0.12, 0.46, -0.66), Vector3(s * 0.13, 0.48, -0.24), Vector3(s * 0.13, 0.34, -0.2)]), 0.011, 6)
	var smile := PackedVector3Array()
	for k: int in 9:
		await _rest()
		var a: float = lerpf(-0.9, 0.9, k / 8.0)
		smile.append(Vector3(sin(a) * 0.245, -0.03 + 0.07 * a * a, 0.885 - 0.03 * a * a))
	b.tube(RED, smile, 0.013, 6)
	await _rest()
	_part(root, "Body", b)
	var scope := _b(11)
	scope.rod("steel", Vector3.ZERO, Vector3(0, 0.52, 0), 0.028, 10)
	scope.cyl(BRASS, 0.045, 0.05, KitMesh.xf(Vector3(0, 0.02, 0)), 0.012, 12)
	scope.box(YELLOW, Vector3(0.11, 0.11, 0.2), KitMesh.xf(Vector3(0, 0.55, 0.05)), 0.035)
	scope.cyl(BLACK, 0.045, 0.03, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.55, 0.14)), 0.008, 14)
	scope.cyl("paint:#8fc4d8", 0.032, 0.034, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.55, 0.14)), 0.006, 12)
	await _rest()
	_part(root, "Scope", scope, KitMesh.xf(Vector3(0, 0.62, 0.22)))
	var screw := _b(12)
	screw.cyl(BRASS, 0.05, 0.1, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.05)), 0.015, 12)
	for k: int in 3:
		await _rest()
		screw.box(BRASS, Vector3(0.09, 0.2, 0.016), Transform3D(Basis(Vector3.BACK, TAU * k / 3.0), Vector3.ZERO) * KitMesh.xf(Vector3(0, 0.12, 0), Vector3(0, 32, 0)), 0.006)
	await _rest()
	_part(root, "Screw", screw, KitMesh.xf(Vector3(0, 0, -1.03)))
	var winder := _b(13)
	winder.rod("steel", Vector3.ZERO, Vector3(0, 0.16, 0), 0.02, 8)
	for s: float in [-1.0, 1.0]:
		await _rest()
		var ring := PackedVector3Array()
		for k: int in 13:
			ring.append(Vector3(s * 0.075 + cos(TAU * k / 12.0) * 0.06, 0.22 + sin(TAU * k / 12.0) * 0.06, 0))
		winder.tube("steel", ring, 0.016, 6)
	await _rest()
	_part(root, "Winder", winder, KitMesh.xf(Vector3(0, 0.3, -0.45)))
	var letter := _b(14)
	letter.cyl(CREAM, 0.05, 0.34, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.17, 0, 0)), 0.006, 12)
	letter.cyl(RED, 0.054, 0.03, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.015, 0, 0)), 0.004, 12)
	await _rest()
	_part(root, "Letter", letter, KitMesh.xf(Vector3(0, 0.38, 0.62), Vector3(0, 8, 0)))
	return root


## "Hour" and "Minute" turn on the face, "Pendulum" swings in the open case.
static func clock() -> Node3D:
	var root := Node3D.new()
	var b := _b(15)
	_raft(b, 1.7, 1.5)
	await _rest()
	var y: float = 0.34
	b.box(OAK_DARK, Vector3(0.66, 0.1, 0.42), KitMesh.xf(Vector3(0, y + 0.05, 0)), 0.02)
	b.box(OAK, Vector3(0.58, 0.44, 0.36), KitMesh.xf(Vector3(0, y + 0.3, 0)), 0.015)
	b.box(OAK_DARK, Vector3(0.42, 0.28, 0.02), KitMesh.xf(Vector3(0, y + 0.3, 0.18)), 0.01)
	b.box(OAK_DARK, Vector3(0.62, 0.05, 0.4), KitMesh.xf(Vector3(0, y + 0.54, 0)), 0.015)
	b.box(OAK, Vector3(0.44, 0.98, 0.04), KitMesh.xf(Vector3(0, y + 1.05, -0.13)), 0.01)  # the waist, open in front
	b.box(BLACK, Vector3(0.36, 0.94, 0.01), KitMesh.xf(Vector3(0, y + 1.05, -0.105)), 0.002)
	for s: float in [-1.0, 1.0]:
		await _rest()
		b.box(OAK, Vector3(0.07, 0.98, 0.3), KitMesh.xf(Vector3(s * 0.205, y + 1.05, 0)), 0.012)
		b.cyl(OAK_DARK, 0.026, 0.94, KitMesh.xf(Vector3(s * 0.21, y + 0.57, 0.15)), 0.008, 10)
		b.rod("steel", Vector3(s * 0.1, y + 1.0 - 0.12 * s, -0.05), Vector3(s * 0.1, y + 1.52, -0.05), 0.004, 5)
		b.cyl(BRASS, 0.034, 0.2, KitMesh.xf(Vector3(s * 0.1, y + 0.8 - 0.12 * s, -0.05)), 0.01, 12)
	b.box(OAK_DARK, Vector3(0.56, 0.05, 0.4), KitMesh.xf(Vector3(0, y + 1.56, 0)), 0.015)
	b.box(OAK, Vector3(0.56, 0.6, 0.34), KitMesh.xf(Vector3(0, y + 1.88, 0)), 0.015)
	for s: float in [-1.0, 1.0]:
		await _rest()
		b.cyl(OAK_DARK, 0.028, 0.56, KitMesh.xf(Vector3(s * 0.255, y + 1.59, 0.18)), 0.008, 10)
		# The broken arch on top, a scroll each side.
		var curl := PackedVector3Array()
		for k: int in 12:
			var t: float = k / 11.0
			curl.append(Vector3(s * (0.3 - 0.23 * t), y + 2.2 + 0.17 * smoothstep(0.0, 1.0, t), 0.1))
		b.tube(OAK_DARK, curl, 0.035, 8)
		b.cyl(BRASS, 0.05, 0.03, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * 0.07, y + 2.37, 0.12)), 0.01, 12)
	b.box(OAK_DARK, Vector3(0.64, 0.06, 0.42), KitMesh.xf(Vector3(0, y + 2.18, 0)), 0.018)
	b.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0.03, 0, 0), Vector3(0.045, 0.05, 0), Vector3(0.02, 0.09, 0), Vector3(0.012, 0.16, 0), Vector3(0, 0.19, 0)]), 12), KitMesh.xf(Vector3(0, y + 2.21, 0.08)))
	var face := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y + 1.88, 0.165))
	b.cyl(BRASS, 0.235, 0.02, face, 0.006, 32)
	b.cyl(CREAM, 0.212, 0.026, face, 0.004, 32)
	for k: int in 12:
		await _rest()
		var a: float = TAU * k / 12.0
		var long: float = 0.05 if k % 3 == 0 else 0.03
		b.box(BLACK, Vector3(0.014 if k % 3 == 0 else 0.009, long, 0.004), Transform3D(Basis(Vector3.BACK, -a), Vector3(sin(a) * 0.178, y + 1.88 + cos(a) * 0.178, 0.194)), 0.001)
	for s: float in [-1.0, 1.0]:
		await _rest()
		_rope(b, Vector3(s * 0.3, y + 1.5, 0.0), Vector3(s * 0.78, y, 0.55), 0.0)
		_rope(b, Vector3(s * 0.3, y + 1.5, -0.1), Vector3(s * 0.78, y, -0.6), 0.0)
	await _rest()
	_part(root, "Body", b)
	for hand: Array in [["Hour", 0.115, 0.022, 0.198], ["Minute", 0.17, 0.014, 0.204]]:
		await _rest()
		var h := _b(16)
		h.box(BLACK, Vector3(hand[2], float(hand[1]) + 0.03, 0.005), KitMesh.xf(Vector3(0, float(hand[1]) * 0.5 - 0.015, 0)), 0.002)
		h.cyl(BLACK, 0.018, 0.006, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.003)), 0.002, 12)
		_part(root, hand[0], h, KitMesh.xf(Vector3(0, y + 1.88, hand[3])))
	var p := _b(17)
	p.rod(BRASS, Vector3.ZERO, Vector3(0, -0.66, 0), 0.008, 6)
	p.cyl(BRASS, 0.082, 0.025, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.7, -0.012)), 0.01, 20)
	await _rest()
	_part(root, "Pendulum", p, KitMesh.xf(Vector3(0, y + 1.5, 0.05)))
	return root


## The outline of a left sole, toes at +Z.
static func _sole() -> PackedVector2Array:
	return PackedVector2Array([Vector2(0.0, -0.15), Vector2(0.035, -0.14), Vector2(0.05, -0.105), Vector2(0.047, -0.05), Vector2(0.045, 0.0), Vector2(0.058, 0.06), Vector2(0.06, 0.11),
		Vector2(0.045, 0.148), Vector2(0.018, 0.158), Vector2(-0.018, 0.145), Vector2(-0.045, 0.112), Vector2(-0.056, 0.065), Vector2(-0.05, 0.01), Vector2(-0.044, -0.05), Vector2(-0.048, -0.105), Vector2(-0.034, -0.14)])


static func _slab(b: KitMesh.Builder, key: String, y0: float, y1: float, grow: float) -> void:
	var line: PackedVector2Array = _sole()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var count: int = line.size()
	for face: float in [1.0, -1.0]:
		var base: int = v.size()
		v.append(Vector3(0, y1 if face > 0.0 else y0, 0))
		for p: Vector2 in line:
			v.append(Vector3(p.x * grow, y1 if face > 0.0 else y0, p.y * grow))
		for k: int in count + 1:
			n.append(Vector3(0, face, 0))
		for k: int in count:
			KitMesh._emit_tri(idx, base, base + 1 + k, base + 1 + (k + 1) % count, v[base], v[base + 1 + k], v[base + 1 + (k + 1) % count], Vector3(0, face, 0))
	for k: int in count:
		var p: Vector2 = line[k] * grow
		var q: Vector2 = line[(k + 1) % count] * grow
		var out := Vector3(q.y - p.y, 0, p.x - q.x).normalized()
		var base: int = v.size()
		v.append_array([Vector3(p.x, y0, p.y), Vector3(q.x, y0, q.y), Vector3(q.x, y1, q.y), Vector3(p.x, y1, p.y)])
		n.append_array([out, out, out, out])
		KitMesh._emit_tri(idx, base, base + 1, base + 2, v[base], v[base + 1], v[base + 2], out)
		KitMesh._emit_tri(idx, base, base + 2, base + 3, v[base], v[base + 2], v[base + 3], out)
	c.resize(v.size())
	c.fill(Color(0, 1, 0.5))
	uv.resize(v.size())
	b.add(key, [v, n, c, uv, idx])


## One flip-flop as a mesh with its materials on it, for the heap.
static func _left_mesh(k: int) -> Mesh:
	var b := _b(20 + k)
	var strap: String = LEFTS[(k + 2) % LEFTS.size()]
	_slab(b, CREAM if k != 5 else NAVY, 0.0, 0.012, 1.02)
	_slab(b, LEFTS[k], 0.012, 0.026, 1.0)
	for s: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for j: int in 6:
			var t: float = j / 5.0
			pts.append(Vector3(lerpf(-0.012, s * 0.047, t), 0.028 + 0.042 * sin(PI * minf(0.25 + t * 0.75, 1.0)), lerpf(0.095, -0.02, t)))
		b.tube(strap, pts, 0.0075, 5)
	var made: MeshInstance3D = KitMesh.instance(b, "restored", true)
	for s: int in made.mesh.get_surface_count():
		made.mesh.surface_set_material(s, made.get_active_material(s))
	var mesh: Mesh = made.mesh
	made.free()
	return mesh


## An island of them, with a pole for the one that made it to the top. "Loose" is the one Lumi takes.
static func lefts() -> Node3D:
	var root := Node3D.new()
	var b := _b(18)
	b.add("paint:#5c4d3a", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.3, 0), Vector3(1.7, -0.3, 0), Vector3(1.95, -0.05, 0), Vector3(1.6, 0.2, 0), Vector3(1.0, 0.52, 0), Vector3(0.45, 0.72, 0), Vector3(0, 0.78, 0)]), 20))
	b.rod(PLANK, Vector3(0.05, 0.5, 0), Vector3(0.0, 2.05, 0.04), 0.03, 8)
	b.rod(PLANK, Vector3(-0.3, 1.86, 0.04), Vector3(0.34, 1.9, 0.04), 0.016, 6)
	_rope(b, Vector3(-0.27, 1.86, 0.04), Vector3(-0.27, 1.62, 0.05), 0.0, 0.008)
	await _rest()
	_part(root, "Body", b)
	var heap: Array = []
	for k: int in LEFTS.size():
		await _rest()
		heap.append([])
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k: int in 150:
		await _rest()
		var out: float = sqrt((k + 0.5) / 150.0) * 2.0
		var a: float = k * 2.39996
		var high: float = 0.8 * (1.0 - pow(out / 2.05, 1.7))
		var slope: float = 0.5 * pow(out / 2.0, 0.7)
		var turn: Basis = Basis(Vector3(-sin(a), 0, cos(a)), -slope + rng.randf_range(-0.3, 0.3)) * Basis(Vector3.UP, rng.randf() * TAU)
		if rng.randf() < 0.22:
			turn = turn * Basis(Vector3.BACK, PI)  # sole up
		(heap[rng.randi() % heap.size()] as Array).append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(1.75, 2.2)), Vector3(cos(a) * out, high + 0.05 + rng.randf_range(0.0, 0.08), sin(a) * out)))
	for k: int in heap.size():
		await _rest()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _left_mesh(k)
		mm.instance_count = (heap[k] as Array).size()
		for i: int in mm.instance_count:
			mm.set_instance_transform(i, heap[k][i])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.visibility_range_end = SEEN_M
		root.add_child(n)
	for e: Array in [["Flag", 0, KitMesh.xf(Vector3(-0.27, 1.46, 0.06), Vector3(-90, 0, 8))], ["Loose", 2, KitMesh.xf(Vector3(0.7, 0.72, 1.1), Vector3(24, 140, 0))]]:
		await _rest()
		var one := MeshInstance3D.new()
		one.name = e[0]
		one.mesh = (root.get_child(1 + int(e[1])) as MultiMeshInstance3D).multimesh.mesh
		one.transform = (e[2] as Transform3D) * Transform3D(Basis.from_scale(Vector3.ONE * 2.0), Vector3.ZERO)
		one.visibility_range_end = SEEN_M
		root.add_child(one)
	return root


## A bathtub under sail, the taps at the stern. "Drip" falls from the tap, "Sail" fills.
static func bath() -> Node3D:
	var root := Node3D.new()
	var b := _b(19)
	var oval := Transform3D(Basis.from_scale(Vector3(0.44, 1.0, 0.92)), Vector3(0, -0.22, 0))
	b.add("paint:#f0ede4", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.62, 0.0, 0), Vector3(0.8, 0.1, 0), Vector3(0.92, 0.4, 0), Vector3(0.97, 0.6, 0), Vector3(1.05, 0.63, 0), Vector3(1.07, 0.66, 0), Vector3(1.04, 0.69, 0), Vector3(0.95, 0.67, 0), Vector3(0.86, 0.42, 0), Vector3(0.72, 0.16, 0), Vector3(0, 0.12, 0)]), 32), oval)
	b.add("paint:#4f93a8", KitMesh.lathe(PackedVector3Array([Vector3(0.905, 0.36, 0), Vector3(0.928, 0.38, 0), Vector3(0.945, 0.46, 0), Vector3(0.935, 0.48, 0)]), 32), oval)
	b.add("paint:#a9d2da", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.44, 0), Vector3(0.86, 0.44, 0)]), 28), oval)  # still full
	for k: int in 14:  # and still soapy
		await _rest()
		var a: float = k * 2.4
		var r: float = 0.1 + 0.05 * sin(k * 1.7)
		b.add("paint:#fbfaf6", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(r, r * 0.7, r)), Vector3(cos(a) * 0.2 * (0.4 + 0.05 * k), 0.24, 0.3 + sin(a) * 0.4)))
	# Taps, over the stern rim.
	b.tube("steel", PackedVector3Array([Vector3(0, 0.1, -1.03), Vector3(0, 0.66, -1.03), Vector3(0, 0.76, -0.94), Vector3(0, 0.74, -0.78), Vector3(0, 0.66, -0.76)]), 0.03, 10)
	b.rod("steel", Vector3(-0.17, 0.56, -1.02), Vector3(0.17, 0.56, -1.02), 0.024, 8)
	for s: float in [-1.0, 1.0]:
		await _rest()
		b.rod(BRASS, Vector3(s * 0.17, 0.56, -1.02), Vector3(s * 0.17, 0.66, -1.02), 0.02, 8)
		b.box(BRASS, Vector3(0.13, 0.022, 0.026), KitMesh.xf(Vector3(s * 0.17, 0.67, -1.02), Vector3(0, 35 * s, 0)), 0.008)
		b.box(BRASS, Vector3(0.026, 0.022, 0.13), KitMesh.xf(Vector3(s * 0.17, 0.67, -1.02), Vector3(0, 35 * s, 0)), 0.008)
	# The shower rail makes a mast and a yard.
	b.rod("steel", Vector3(0, -0.1, 0.12), Vector3(0, 2.35, 0.12), 0.028, 10)
	b.rod("steel", Vector3(-0.82, 2.18, 0.14), Vector3(0.82, 2.18, 0.14), 0.02, 8)
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.12, 0, 0), Vector3(0.1, 0.02, 0), Vector3(0.03, 0.07, 0), Vector3(0, 0.08, 0)]), 16), KitMesh.xf(Vector3(0, 2.34, 0.12)))
	for k: int in 8:
		await _rest()
		var x: float = -0.74 + k * 0.2114
		b.rod(BRASS, Vector3(x, 2.21, 0.14), Vector3(x, 2.1, 0.15), 0.009, 5)
	b.rod(PLANK, Vector3(0.12, 0.62, -0.98), Vector3(0.3, -0.05, -1.25), 0.02, 7)  # a back brush steers
	b.box(CREAM, Vector3(0.09, 0.22, 0.06), KitMesh.xf(Vector3(0.315, -0.12, -1.27), Vector3(20, 0, 14)), 0.02)
	_rope(b, Vector3(-0.72, 0.72, 0.42), Vector3(-0.4, 0.42, -0.5), 0.06, 0.012)
	_rope(b, Vector3(0.72, 0.72, 0.42), Vector3(0.4, 0.42, -0.5), 0.06, 0.012)
	await _rest()
	_part(root, "Body", b)
	var sail := _b(30)
	for k: int in 7:
		await _rest()
		var rows: Array = []
		for r: int in 9:
			var t: float = r / 8.0
			var row := PackedVector3Array()
			for j: int in 4:
				var x: float = -0.74 + (k + j / 3.0) * 0.2114
				var full: float = 0.34 * sin(PI * minf(t * 0.8 + 0.06, 1.0)) * (1.0 - pow(absf(x) / 0.95, 2.0)) + 0.024 * sin((k + j / 3.0) * TAU) * (1.0 - 0.5 * t)
				row.append(Vector3(x, -1.4 * t, full))
			rows.append(row)
		sail.add("paint:#6fb0b8" if k % 2 == 0 else CREAM, _sheet(rows))
	await _rest()
	_part(root, "Sail", sail, KitMesh.xf(Vector3(0, 2.12, 0.15)))
	var drip := _b(31)
	drip.add("paint:#a9d2da", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.018, 0.012, 0), Vector3(0.02, 0.026, 0), Vector3(0, 0.07, 0)]), 8))
	await _rest()
	_part(root, "Drip", drip, KitMesh.xf(Vector3(0, 0.6, -0.76)))
	return root


## A traffic light at sea and three paper boats that wait at it. Lamps "Red" and "Green", "Boat0"...
static func lights() -> Node3D:
	var root := Node3D.new()
	var b := _b(32)
	b.add(YELLOW, KitMesh.lathe(PackedVector3Array([Vector3(0, -0.4, 0), Vector3(0.5, -0.36, 0), Vector3(0.85, -0.1, 0), Vector3(0.88, 0.1, 0), Vector3(0.74, 0.24, 0), Vector3(0.2, 0.34, 0), Vector3(0, 0.34, 0)]), 24))
	b.cyl(NAVY, 0.9, 0.11, KitMesh.xf(Vector3(0, -0.04, 0)), 0.03, 24)
	b.rod("dark_steel", Vector3(0, 0.3, 0), Vector3(0, 2.05, 0), 0.055, 12)
	b.cyl("dark_steel", 0.11, 0.12, KitMesh.xf(Vector3(0, 0.3, 0)), 0.03, 14)
	b.box(BLACK, Vector3(0.38, 0.98, 0.26), KitMesh.xf(Vector3(0, 2.4, 0)), 0.05)
	b.box(CREAM, Vector3(0.5, 1.1, 0.03), KitMesh.xf(Vector3(0, 2.4, -0.14)), 0.03)
	for k: int in 3:
		await _rest()
		var hood := PackedVector3Array([Vector3(0.135, 0, 0), Vector3(0.14, 0.17, 0), Vector3(0.128, 0.17, 0), Vector3(0.125, 0, 0)])
		b.add(BLACK, KitMesh.lathe(hood, 14, 180.0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI), Vector3(0, 2.7 - k * 0.3, 0.12)))
	b.cyl("paint:#6b5423", 0.11, 0.03, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.4, 0.115)), 0.012, 18)
	b.box(YELLOW, Vector3(0.18, 0.27, 0.12), KitMesh.xf(Vector3(0, 1.3, 0.09)), 0.03)
	b.cyl("steel", 0.045, 0.03, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.27, 0.14)), 0.01, 14)
	await _rest()
	_part(root, "Body", b)
	for e: Array in [["Red", 2.7, Color(0.95, 0.16, 0.1)], ["Green", 2.1, Color(0.2, 0.9, 0.42)]]:
		await _rest()
		var lens := MeshInstance3D.new()
		lens.name = e[0]
		var ball := SphereMesh.new()
		ball.radius = 0.112
		ball.height = 0.09
		ball.radial_segments = 20
		ball.rings = 8
		lens.mesh = ball
		lens.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, e[1], 0.125))
		var m := StandardMaterial3D.new()
		m.albedo_color = (e[2] as Color).darkened(0.62)
		m.roughness = 0.25
		m.emission = e[2]
		m.emission_energy_multiplier = 1.5
		m.emission_enabled = e[0] == "Red"
		lens.material_override = m
		lens.visibility_range_end = SEEN_M
		root.add_child(lens)
	for k: int in 3:
		await _rest()
		var boat := _b(33 + k)
		_paper_boat(boat, [CREAM, "paint:#e8b7a4", "paint:#a9c9d6"][k])
		_part(root, "Boat%d" % k, boat, KitMesh.xf(Vector3(1.5 + 0.18 * sin(k * 2.0), 0, 1.0 + k * 1.75)))
	return root


static func _paper_boat(b: KitMesh.Builder, color: String) -> void:
	# The folded kind: two sides that meet at both ends, and the peak between them.
	for s: float in [-1.0, 1.0]:
		var top := PackedVector3Array()
		var low := PackedVector3Array()
		for k: int in 9:
			var t: float = k / 8.0 * 2.0 - 1.0
			top.append(Vector3(s * 0.3 * (1.0 - t * t), 0.3 + 0.24 * t * t, t * 0.78))
			low.append(Vector3(s * 0.13 * (1.0 - t * t), -0.07, t * 0.46))
		b.add(color, _sheet([top, low]))
		var fold := PackedVector3Array()
		for k: int in 9:
			fold.append(top[k] + Vector3(s * 0.012, -0.07, 0))
		b.add("paint:#b9c4c6", _sheet([PackedVector3Array(fold), PackedVector3Array(Array(fold).map(func(p: Vector3) -> Vector3: return p - Vector3(0, 0.012, 0)))]))
		b.add(color, _sheet([PackedVector3Array([Vector3(0, 0.98, -0.02), Vector3(0, 0.98, 0.02)]), PackedVector3Array([Vector3(s * 0.17, 0.1, -0.52), Vector3(s * 0.17, 0.1, 0.52)])]))
