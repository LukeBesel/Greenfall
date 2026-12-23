extends RefCounted
## Robots at work, the memory shards, the Homeward pages, the first sighting and the Museum's sets,
## for tools/codex_pictures.gd. Papers carry drawings and scribbles, never words: the game has six
## languages.

const Nature := preload("res://tools/codex_pictures/nature.gd")
const TP := preload("res://story/treasure_props.gd")
const FieldRelics := preload("res://systems/field_relics.gd")
const CdFinds := preload("res://planet/cd_finds.gd")

const SETS: Array[String, "things"] = ["eggs", "shards", "trinkets", "visions", "ferry", "cds"]
const SKY: Array[String] = ["charter", "buried_worlds", "binary_suns", "verdance_first_orbit", "verdance_lights"]  # no floor under these
const PAPER := Color(0.86, 0.81, 0.69)
const INK := Color(0.13, 0.14, 0.18)
const RUST := Color(0.62, 0.2, 0.12)
const NIGHT := Color(0.004, 0.005, 0.008)
const ROBOT_AT: Dictionary = {"frost_plow": "rime", "sand_sifter": "ochre", "dredger": "tidewell", "scrap_cutter": "anvil", "skimmer": "tidewell"}


static func keys() -> Array:
	var out: Array = []
	for id: String in Economy.robot_order:
		out.append("robots:" + id)
	for e: Dictionary in Codex.entries():
		if str(e["cat"]) in ["shards", "homeward", "sightings"]:
			out.append(str(e["key"]))
	for x: Dictionary in Museum.exhibits():
		if str(x["kind"]) in SETS:
			out.append("exhibit:" + str(x["id"]))
	return out


static func make(key: String) -> Node3D:
	var id: String = key.get_slice(":", 1)
	var root := Node3D.new()
	match key.get_slice(":", 0):
		"robots": _robot(root, id)
		"shards":
			if not _shard(root, id):
				return null
		"homeward":
			if not _homeward(root, id):
				return null
		"sightings":
			if id != "first_light":
				return null
			_observatory(root)
		"exhibit": _exhibit(root, id)
	return Nature.settle(root) if not id in SKY else root


static func look(key: String) -> Dictionary:
	var id: String = key.get_slice(":", 1)
	match key.get_slice(":", 0):
		"robots": return {"planet": ROBOT_AT.get(id, "verdance"), "yaw": 0.0, "pitch": 15.0, "zoom": 1.6 if id in ["skimmer", "dredger"] else 1.2, "frames": 6}
		"shards":
			var at: Dictionary = {"yaw": 14.0, "pitch": 14.0, "zoom": 1.15, "planet": "verdance"}
			at.merge({"receipt": {"pitch": 24.0}, "pause_memo": {"pitch": 26.0}, "voicemail": {"yaw": 24.0, "pitch": 28.0}, "maint_log": {"yaw": 18.0}}.get(id, {}), true)
			return at
		"homeward":
			if id in ["charter", "buried_worlds", "binary_suns", "verdance_first_orbit"]:
				return {"yaw": 0.0, "pitch": 0.0, "ground": NIGHT, "frames": 10, "zoom": {"charter": 1.7, "binary_suns": 1.6, "buried_worlds": 1.5}.get(id, 1.5)}
			if id == "verdance_lights":
				return {"yaw": 0.0, "pitch": 10.0, "ground": NIGHT, "zoom": 2.0}
			if id == "homecoming":
				return {"yaw": -10.0, "pitch": 24.0, "planet": "verdance", "zoom": 1.5, "frames": 8}
			return {"yaw": 6.0, "pitch": 13.0, "planet": id.get_slice("_", 0), "zoom": 1.24, "frames": 8}
		"sightings": return {"yaw": 28.0, "pitch": 8.0, "planet": "verdance", "zoom": 1.15}
	return {"yaw": 0.0, "pitch": 17.0, "zoom": 1.25, "frames": 6}


# --- Putting things down ---------------------------------------------------------------------------

## The box of everything under `n`, in n's parent space. Works before it is in a tree.
static func box_of(n: Node3D) -> AABB:
	var out := AABB()
	var some: bool = false
	var todo: Array = [[n, n.transform]]
	while not todo.is_empty():
		var e: Array = todo.pop_back()
		var at: Transform3D = e[1]
		if e[0] is Node3D and not (e[0] as Node3D).visible:
			continue
		if e[0] is MeshInstance3D and (e[0] as MeshInstance3D).mesh != null:
			var b: AABB = at * (e[0] as MeshInstance3D).mesh.get_aabb()
			if b.size.y < 0.01 and maxf(b.size.x, b.size.z) > 0.8:
				continue  # a robot's shadow plate: the studio hides it
			out = out.merge(b) if some else b
			some = true
		for c: Node in (e[0] as Node).get_children():
			if c is Node3D:
				todo.append([c, at * (c as Node3D).transform])
	return out


## Puts a finished thing on the ground at `pos`, its longest side `size` metres (0 = as it is).
static func put(parent: Node3D, n: Node3D, pos: Vector3, yaw: float = 0.0, size: float = 0.0) -> Node3D:
	var hold := Node3D.new()
	var b: AABB = box_of(n)
	var s: float = size / b.get_longest_axis_size() if size > 0.0 else 1.0
	hold.add_child(n)
	n.position -= Vector3(b.get_center().x, b.position.y, b.get_center().z)
	hold.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * s), pos)
	parent.add_child(hold)
	return hold


static func _rbox(parent: Node3D, s: Vector3, r: float, m: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return TP._part(parent, ProcMesh.rounded_box(s, r, 3), m, pos, rot)


static func _tube(parent: Node3D, pts: Array, r: float, m: Material) -> void:
	for i: int in pts.size() - 1:
		parent.add_child(EggProps.strut(pts[i], pts[i + 1], r, m))
	for i: int in range(1, pts.size() - 1):
		TP._part(parent, ProcMesh.sphere(r, 8, 4), m, pts[i])


static func _bale(parent: Node3D, pos: Vector3, yaw: float, size: float, col: Color, seed_: float) -> void:
	for part: int in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = JunkCube.bale_mesh() if part == 0 else JunkCube.strap_mesh()
		mi.material_override = Mats.worn_paint(col, 0.5, 0.7, seed_, 0.6) if part == 0 else Mats.metal("dark_steel")
		mi.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * size), pos + Vector3.UP * size * 0.51)
		parent.add_child(mi)


## A disc of water with a soft edge, under what floats.
static func _pool(parent: Node3D, rx: float, rz: float) -> void:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.7, 0.86, 0.97])
	fade.colors = PackedColorArray([Color(0.035, 0.12, 0.14), Color(0.05, 0.17, 0.19), Color(0.09, 0.26, 0.28, 0.8), Color(0.12, 0.32, 0.33, 0.0)])
	var round_ := GradientTexture2D.new()
	round_.width = 512
	round_.height = 512
	round_.fill = GradientTexture2D.FILL_RADIAL
	round_.fill_from = Vector2(0.5, 0.5)
	round_.fill_to = Vector2(1.0, 0.5)
	round_.gradient = fade
	var nz := FastNoiseLite.new()
	nz.frequency = 0.016
	var waves := NoiseTexture2D.new()
	waves.noise = nz
	waves.as_normal_map = true
	waves.bump_strength = 5.0
	var m := StandardMaterial3D.new()
	m.albedo_texture = round_
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.normal_enabled = true
	m.normal_texture = waves
	m.normal_scale = 0.7
	m.roughness = 0.14
	m.metallic_specular = 0.7
	var st := SurfaceTool.new()  # a little higher in the middle: the framing drops what is flat
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N: int = 24
	for j: int in N + 1:
		for i: int in N + 1:
			var u := Vector2(i, j) / float(N)
			var d: float = u.distance_to(Vector2(0.5, 0.5)) * 2.0
			st.set_uv(u)
			st.add_vertex(Vector3((u.x - 0.5) * rx * 2.0, 0.045 * maxf(0.0, 1.0 - d * d), (u.y - 0.5) * rz * 2.0))
	for j: int in N:
		for i: int in N:
			var a: int = j * (N + 1) + i
			for q: int in [a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]:
				st.add_index(q)
	st.generate_normals()
	st.generate_tangents()
	var g := MeshInstance3D.new()
	g.mesh = st.commit()
	g.material_override = m
	parent.add_child(g)


# --- Robots ---------------------------------------------------------------------------------------

static func _robot(root: Node3D, id: String) -> void:
	var v := RobotVisual.new()
	v._lod_t = INF
	v.build(id, "modern")
	v.rotation_degrees.y = 180.0 - 34.0
	root.add_child(v)
	var b: AABB = box_of(v)
	var side: float = b.end.x
	var front: float = b.end.z
	var small := func(model: String, only: Array, at: Vector3, turn: Vector3, s: float) -> void:
		var n: Node3D = Nature.piece(model, only)
		n.rotation_degrees = turn
		n.scale = Vector3.ONE * s
		root.add_child(n)
		n.position = at
		n.position.y += -box_of(n).position.y + at.y
	match id:
		"scoopie":
			small.call("plastic_bottle_gallon", [], Vector3(side + 0.12, 0, front - 0.25), Vector3(0, 30, 84), 1.0)
			small.call("can_rusted", [], Vector3(side - 0.12, 0, front + 0.02), Vector3(0, 50, 0), 1.2)
			small.call("trashbag", [], Vector3(side + 0.2, 0, front - 0.72), Vector3(0, 80, 0), 0.85)
		"haulbug":
			_bale(root, Vector3(side + 0.12, 0, front - 0.3), 24.0, 0.46, Color(0.46, 0.43, 0.38), 3.0)
			_bale(root, Vector3(side + 0.3, 0, front - 0.85), -12.0, 0.46, Color(0.42, 0.45, 0.46), 9.0)
			_bale(root, Vector3(side + 0.2, 0.46, front - 0.6), 8.0, 0.46, Color(0.5, 0.4, 0.3), 5.0)
		"finder":
			small.call("circuit_board", [], Vector3(side + 0.1, 0, front - 0.18), Vector3(8, 25, 0), 0.9)
			small.call("rusted_wheel_rim_02", [], Vector3(side + 0.2, 0, front - 0.62), Vector3(-72, 20, 0), 1.0)
			small.call("oil_tin", [], Vector3(side - 0.18, 0, front + 0.04), Vector3(0, -30, 0), 1.1)
		"seedling":
			for k: int in 3:
				_sprout(root, Vector3(side + 0.06 + 0.2 * (k % 2), 0, front - 0.62 + 0.28 * k), 0.2 + 0.05 * (2 - k), k * 50.0)
			Nature.stand(root, "seeding_tray_01", Vector3(side + 0.42, 0, front - 0.9), 20.0, 1.0)
		"drip":
			var flowers: Node3D = Nature.plant("celandine")
			put(root, flowers, Vector3(side + 0.2, 0, front - 0.3), 0.0, 0.62)
			Nature.stand(root, "watering_can_metal_01", Vector3(side + 0.3, 0, front - 0.95), -30.0, 1.0)
		"multibot":
			_bale(root, Vector3(side + 0.2, 0, front - 0.68), 20.0, 0.44, Color(0.46, 0.43, 0.38), 3.0)
			_sprout(root, Vector3(side + 0.02, 0, front - 0.12), 0.24, 20.0)
			small.call("can_rusted", [], Vector3(side + 0.36, 0, front - 0.2), Vector3(0, 10, 88), 1.2)
		"skimmer", "dredger":
			var c: Vector3 = b.get_center()
			_pool(root, b.size.x * 0.78, b.size.z * 0.66)
			(root.get_child(-1) as Node3D).position = Vector3(c.x + 0.12, 0.0, c.z)
			v.position.y -= 0.02
			small.call("plastic_bottle_gallon", [], Vector3(side + 0.04, -0.02, front - 0.35), Vector3(0, 35, 80), 1.0)
			small.call("multi_cleaner_5_litre" if id == "dredger" else "bleach_bottle", [], Vector3(side - 0.16, -0.01, front - 0.02), Vector3(0, -40, 84), 1.0)
			if id == "skimmer":
				small.call("rubber_duck_toy", [], Vector3(side + 0.16, 0.0, front - 0.8), Vector3(0, -30, 0), 0.7)
		"frost_plow":
			var snow: MeshInstance3D = Nature.ground(0.62, 0.42, 0.2, "snow_02", Color(0.92, 0.96, 1.0), 6)
			snow.position = Vector3(side + 0.1, 0, front - 0.4)
			root.add_child(snow)
			for k: int in 4:
				_ice(root, Vector3(side - 0.12 + 0.2 * k, 0.03, front - 0.12 - 0.1 * (k % 2)), 0.15 - 0.02 * k, k * 40.0)
			small.call("can_rusted", [], Vector3(side + 0.06, 0.13, front - 0.36), Vector3(30, 20, 40), 1.2)
			small.call("metal_jerrycan", [], Vector3(side + 0.32, 0.02, front - 0.62), Vector3(12, -10, 14), 0.9)
		"sand_sifter":
			var sand: MeshInstance3D = Nature.ground(0.55, 0.42, 0.26, "sand_01", Color(0.95, 0.76, 0.54), 6)
			sand.position = Vector3(side + 0.12, 0, front - 0.5)
			root.add_child(sand)
			small.call("can_rusted", [], Vector3(side - 0.06, 0, front + 0.02), Vector3(0, 40, 86), 1.2)
			small.call("spray_paint_bottles", ["spray_paint_bottles_dirty"], Vector3(side + 0.3, 0, front - 0.04), Vector3(0, -20, 86), 1.2)
		"scrap_cutter":
			_bale(root, Vector3(side + 0.22, 0, front - 0.75), 16.0, 0.5, Color(0.36, 0.33, 0.31), 7.0)
			small.call("rusted_wheel_rim_01", [], Vector3(side + 0.05, 0, front - 0.2), Vector3(-78, 30, 0), 1.0)
			small.call("oil_tin", [], Vector3(side + 0.42, 0, front - 0.22), Vector3(0, 30, 88), 1.1)


static func _ice(parent: Node3D, pos: Vector3, s: float, yaw: float) -> void:
	TP._part(parent, ProcMesh.rounded_box(Vector3(s, s * 0.8, s * 0.9), s * 0.12, 2), Mats.glass(Color(0.72, 0.88, 0.98, 0.62), 0.08), pos + Vector3.UP * s * 0.3, Vector3(12, yaw, 9))


## A seedling: a curved stem and four soft leaves, on a crumb of soil.
static func _sprout(parent: Node3D, pos: Vector3, h: float, yaw: float, soil: bool = true) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw
	parent.add_child(n)
	var green := TP.mat(Color(0.36, 0.52, 0.2), 0.7)
	var pts: Array = []
	for k: int in 7:
		var t: float = k / 6.0
		pts.append(Vector3(sin(t * 1.6) * 0.1 * h, t * h * 0.82, 0))
	_tube(n, pts, h * 0.022, green)
	for k: int in 4:
		var big: float = h * (0.42 if k < 2 else 0.26)
		var leaf := MeshInstance3D.new()
		leaf.mesh = _leaf()
		leaf.material_override = TP.mat(Color(0.33, 0.52, 0.17) if k < 2 else Color(0.5, 0.66, 0.27), 0.65)
		leaf.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(k * 180.0 + (90.0 if k > 1 else 0.0) + 12.0)) * Basis(Vector3.BACK, deg_to_rad(24.0 if k < 2 else 50.0)) * Basis.from_scale(Vector3.ONE * big), pts[6 if k > 1 else 5])
		n.add_child(leaf)
	if soil:
		var g: MeshInstance3D = Nature.ground(h * 0.42, h * 0.38, h * 0.14, "farm_soil", Color(0.62, 0.5, 0.4), int(yaw) + 2)
		n.add_child(g)


## One leaf 1 m long along +x, folded a little on its rib and drooping at the tip.
static func _leaf() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N: int = 10
	for face: int in 2:
		for i: int in N + 1:
			var t: float = i / float(N)
			var w: float = 0.3 * pow(sin(PI * pow(t, 0.75)), 0.8) + 0.004
			var y: float = 0.16 * sin(t * PI * 0.8) - 0.12 * t * t
			for s: float in [-1.0, 0.0, 1.0]:
				st.set_normal(Vector3(-0.2, 1.0, s * -0.35).normalized() * (1.0 if face == 0 else -1.0))
				st.add_vertex(Vector3(t, y + absf(s) * w * 0.28 - face * 0.006, s * w))
		var at: int = face * (N + 1) * 3
		for i: int in N:
			for s: int in 2:
				var a: int = at + i * 3 + s
				for q: int in ([a, a + 3, a + 1, a + 1, a + 3, a + 4] if face == 1 else [a, a + 1, a + 3, a + 1, a + 4, a + 3]):
					st.add_index(q)
	return st.commit()


# --- Drawing on paper -----------------------------------------------------------------------------

static func _blank(w: int, h: int, col: Color = PAPER, stains: int = 3, seed_: int = 1) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var nz := FastNoiseLite.new()
	nz.seed = seed_
	nz.frequency = 0.012
	var fine := FastNoiseLite.new()
	fine.seed = seed_ + 5
	fine.frequency = 0.2
	for y: int in h:
		for x: int in w:
			var edge: float = minf(minf(x, w - x), minf(y, h - y)) / float(w)
			var k: float = 1.0 + nz.get_noise_2d(x, y) * 0.09 + fine.get_noise_2d(x, y) * 0.035 - 0.22 * exp(-edge * 34.0)
			img.set_pixel(x, y, Color(col.r * k, col.g * k * 0.995, col.b * k * 0.98))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i: int in stains:
		_dot(img, Vector2(rng.randf() * w, rng.randf() * h), rng.randf_range(0.04, 0.11) * w, Color(0.45, 0.32, 0.16), 0.1)
	return img


## A soft-edged spot. grain: how much of it the paper's tooth leaves bare (crayon, chalk, worn ink).
static func _dot(img: Image, c: Vector2, r: float, col: Color, a: float = 1.0, grain: float = 0.0) -> void:
	for y: int in range(maxi(0, int(c.y - r - 1)), mini(img.get_height(), int(c.y + r + 2))):
		for x: int in range(maxi(0, int(c.x - r - 1)), mini(img.get_width(), int(c.x + r + 2))):
			var k: float = clampf(r + 0.5 - Vector2(x, y).distance_to(c), 0.0, 1.0) * a
			if grain > 0.0 and k > 0.0:
				var g: float = fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0) * 0.6 + 0.4 * (0.5 + 0.5 * sin(x * 0.9 + y * 0.35))
				k *= smoothstep(grain - 0.25, grain + 0.25, g)
			if k > 0.0:
				img.set_pixel(x, y, img.get_pixel(x, y).lerp(col, k))


static func _stroke(img: Image, pts: Array, r: float, col: Color, a: float = 1.0, grain: float = 0.0, wob: float = 0.0) -> void:
	for i: int in pts.size() - 1:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[i + 1]
		var n: int = maxi(1, int(p.distance_to(q) / maxf(r * 0.7, 0.8)))
		for k: int in n + 1:
			var t: float = k / float(n)
			var o := Vector2(sin((i + t) * 5.1 + p.x), cos((i + t) * 4.3 + p.y)) * wob
			_dot(img, p.lerp(q, t) + o, r, col, a, grain)


static func _ring(c: Vector2, r: float, from: float = 0.0, to: float = TAU, sy: float = 1.0, n: int = 40) -> Array:
	return range(n + 1).map(func(i: int) -> Vector2: return c + Vector2(cos(lerpf(from, to, i / float(n))), sin(lerpf(from, to, i / float(n))) * sy) * r)


## A line of handwriting nobody can read: loops in word lengths.
static func _scribble(img: Image, x0: float, x1: float, y: float, size: float, col: Color, seed_: int, r: float = 1.3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var x: float = x0
	while x < x1 - size:
		var end: float = minf(x + size * rng.randf_range(1.8, 5.0), x1)
		var pts: Array = [Vector2(x - size * 0.2, y - size * 0.1)]
		while x < end:
			var kind: float = rng.randf()
			var tall: float = size * (2.0 if kind < 0.2 else (-0.9 if kind < 0.3 else rng.randf_range(0.75, 1.05)))
			var step: float = size * rng.randf_range(0.42, 0.75)
			var loop: float = size * (0.3 if kind < 0.7 else -0.06)
			for k: int in range(1, 11):
				var a: float = TAU * k / 10.0
				pts.append(Vector2(x + step * k / 10.0 + loop * sin(a) + tall * 0.13 * (1.0 - cos(a)), y - tall * 0.5 * (1.0 - cos(a))))
			x += step
		_stroke(img, pts, r, col, 0.9)
		x += size * 0.75


## Lines of type, as grey bars broken into words.
static func _typed(img: Image, x0: float, x1: float, y: float, h: float, col: Color, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var x: float = x0
	while x < x1:
		var w: float = minf(h * rng.randf_range(1.6, 6.0), x1 - x)
		var n: int = maxi(1, int(w / (h * 0.72)))
		for k: int in n:
			var lx: float = x + k * h * 0.72
			var kind: int = rng.randi() % 4
			_stroke(img, [Vector2(lx, y - h), Vector2(lx, y)] if kind < 3 else [Vector2(lx + h * 0.2, y - h * 0.6), Vector2(lx + h * 0.2, y)], h * 0.11, col, 0.85)
			if kind != 2:
				_stroke(img, [Vector2(lx, y - h * (0.5 if kind == 0 else 1.0)), Vector2(lx + h * 0.4, y - h * (0.5 if kind == 0 else 1.0))], h * 0.1, col, 0.8)
			if kind == 1:
				_stroke(img, [Vector2(lx + h * 0.4, y - h), Vector2(lx + h * 0.4, y)], h * 0.1, col, 0.8)
		x += w + h * 0.8


static func _print(img: Image, rough: float = 0.92) -> StandardMaterial3D:
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color(0.74, 0.73, 0.71)  # the studio's key would bleach it
	m.roughness = rough
	m.metallic_specular = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## A sheet of paper along a path: at(t, u) gives where the point t (0 top .. 1 bottom), u (-0.5 .. 0.5
## across) lies. Its back is plain.
static func _sheet(parent: Node3D, img: Image, at: Callable, rows: int = 48, cols: int = 12) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in rows + 1:
		for k: int in cols + 1:
			st.set_uv(Vector2(k / float(cols), i / float(rows)))
			st.add_vertex(at.call(i / float(rows), k / float(cols) - 0.5))
	for i: int in rows:
		for k: int in cols:
			var a: int = i * (cols + 1) + k
			for q: int in [a, a + 1, a + cols + 1, a + 1, a + cols + 2, a + cols + 1]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _print(img)
	parent.add_child(mi)
	return mi


## A sheet propped on a worn board with a leg behind it, its foot at `pos`.
static func _propped(parent: Node3D, img: Image, w: float, pos: Vector3, yaw: float = 0.0, tilt: float = 14.0, curl: float = 0.02, board: Material = null) -> Node3D:
	var h: float = w * img.get_height() / img.get_width()
	var n := Node3D.new()
	n.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, -deg_to_rad(tilt)), pos + Vector3.UP * 0.012)
	parent.add_child(n)
	var wood: Material = board if board != null else DecorProps.wood(Color(0.5, 0.37, 0.25))
	_rbox(n, Vector3(w * 1.12, h * 1.06, 0.012), 0.004, wood, Vector3(0, h * 0.53, -0.008))
	_rbox(n, Vector3(w * 1.12, 0.014, 0.03), 0.004, wood, Vector3(0, 0.005, 0.008))
	var top := Vector3(0, h * 0.8, -0.014)
	var down: Vector3 = n.basis.inverse() * Vector3(0, -1, 0)
	var high: float = (n.basis * top).y + 0.012
	var foot: Vector3 = top + down * (high - 0.004) + n.basis.inverse() * Vector3(0, 0, -h * 0.26).rotated(Vector3.UP, deg_to_rad(yaw))
	n.add_child(EggProps.strut(top, foot, 0.006, wood))
	_sheet(n, img, func(t: float, u: float) -> Vector3:
		var lift: float = curl * w * (pow(absf(u) * 2.0, 4.0) * pow(1.0 - t, 2.0) * 3.0 + 0.6 * pow(maxf(t - 0.7, 0.0) / 0.3, 2.0) * (0.5 + u))
		return Vector3(u * w, h * (1.0 - t) + 0.012, 0.001 + lift))
	return n


static func _pin(parent: Node3D, pos: Vector3, col: Color) -> void:
	TP._part(parent, ProcMesh.sphere(0.008, 12, 6), TP.mat(col, 0.35), pos + Vector3(0, 0, 0.006))


# --- Memory shards --------------------------------------------------------------------------------

static func _shard(root: Node3D, id: String) -> bool:
	match id:
		"back_soon": _back_soon(root)
		"kid_drawing": _kid_drawing(root)
		"gardener_list": _gardener_list(root)
		"receipt": _receipt(root)
		"maint_log": _maint_log(root)
		"pause_memo": _pause_memo(root)
		"voicemail": _voicemail(root)
		"poster": _poster(root)
		_: return false
	return true


## The baker's sign on its string, on a piece of the shop's door. The key is under the blue pot.
static func _back_soon(root: Node3D) -> void:
	var paint := Mats.worn_paint(Color(0.2, 0.33, 0.33), 0.86, 0.12, 4.0, 0.5)
	for k: int in 4:  # the door's planks
		_rbox(root, Vector3(0.118, 0.56 + 0.012 * (k % 2), 0.022), 0.005, paint, Vector3(-0.18 + k * 0.12, 0.29, -0.03))
	for y: float in [0.09, 0.5]:
		_rbox(root, Vector3(0.48, 0.05, 0.018), 0.004, paint, Vector3(0, y, -0.014))
	_rbox(root, Vector3(0.56, 0.02, 0.17), 0.005, DecorProps.wood(Color(0.42, 0.32, 0.23)), Vector3(0, 0.01, 0.02))
	var nail := Vector3(0.01, 0.49, 0.015)
	TP._part(root, ProcMesh.cyl(0.007, 0.007, 0.03, 10), Mats.metal("dark_steel"), nail, Vector3(90, 0, 0))
	var img := _blank(560, 380, Color(0.88, 0.82, 0.66), 2, 6)
	var blue := Color(0.12, 0.23, 0.4)
	# Big brushed letters that are no letters, a loaf, and a clock.
	_scribble(img, 62, 500, 112, 42, blue, 12, 5.5)
	_stroke(img, [Vector2(70, 146), Vector2(300, 140), Vector2(490, 147)], 3.5, RUST, 0.9)
	_stroke(img, _ring(Vector2(150, 262), 78, PI, TAU, 0.7) + [Vector2(228, 306), Vector2(72, 306), Vector2(72, 262)], 5.0, Color(0.5, 0.28, 0.1))
	for k: int in 3:
		_stroke(img, [Vector2(108 + k * 36, 232), Vector2(126 + k * 36, 262)], 4.0, Color(0.5, 0.28, 0.1))
	for k: int in 2:
		_stroke(img, [Vector2(130 + k * 40, 186), Vector2(124 + k * 40, 174), Vector2(136 + k * 40, 162)], 2.5, blue)
	_stroke(img, _ring(Vector2(400, 258), 62), 5.0, blue)
	_stroke(img, [Vector2(400, 214), Vector2(400, 258), Vector2(432, 274)], 5.0, RUST)
	for k: int in 12:
		_dot(img, Vector2(400, 258) + Vector2.from_angle(TAU * k / 12.0) * 52, 3.0, blue)
	var sign_ := Node3D.new()
	sign_.position = Vector3(0.01, 0.27, 0.008)
	sign_.rotation_degrees = Vector3(-3, 0, -3.5)
	root.add_child(sign_)
	_rbox(sign_, Vector3(0.35, 0.238, 0.008), 0.003, TP.mat(Color(0.62, 0.52, 0.38), 0.95), Vector3.ZERO)
	_sheet(sign_, img, func(t: float, u: float) -> Vector3: return Vector3(u * 0.344, 0.116 - t * 0.233, 0.0052), 2, 2)
	var twine := TP.mat(Color(0.66, 0.54, 0.36), 1.0)
	var to: Vector3 = sign_.transform.affine_inverse() * nail
	for x: float in [-0.14, 0.14]:
		TP._part(sign_, ProcMesh.cyl(0.006, 0.006, 0.0105, 12), TP.mat(Color(0.12, 0.1, 0.08), 1.0), Vector3(x, 0.1, 0), Vector3(90, 0, 0))
		_tube(sign_, [Vector3(x, 0.1, 0.006), to + Vector3(0, 0.004, 0)], 0.0022, twine)
	# The blue pot, tipped a little over the key.
	var pot := Node3D.new()
	pot.position = Vector3(0.285, 0.0, 0.13)
	pot.rotation_degrees.z = 0.0
	root.add_child(pot)
	var glaze := TP.mat(Color(0.13, 0.28, 0.52), 0.25)
	pot.add_child(EggProps.mesh(RocketModel.lathe(PackedVector2Array([Vector2(0.0, 0.004), Vector2(0.052, 0.004), Vector2(0.058, 0.012), Vector2(0.074, 0.1), Vector2(0.083, 0.104), Vector2(0.084, 0.126), Vector2(0.072, 0.127), Vector2(0.068, 0.1), Vector2(0.0, 0.098)]), 36), glaze))
	TP._part(pot, ProcMesh.cyl(0.069, 0.069, 0.01, 28), TP.mat(Color(0.2, 0.14, 0.1), 1.0), Vector3(0, 0.106, 0))
	_sprout(pot, Vector3(0, 0.108, 0), 0.13, 20.0, false)
	var brass := TP.mat(TP.BRASS, 0.4, 0.8)
	TP._part(root, ProcMesh.torus(0.009, 0.016, 20, 8), brass, Vector3(0.18, 0.004, 0.185))
	root.add_child(EggProps.strut(Vector3(0.196, 0.004, 0.182), Vector3(0.25, 0.004, 0.17), 0.0035, brass))


## A crayon drawing, folded in four and stood on its fold. The crayons came along.
static func _kid_drawing(root: Node3D) -> void:
	var img := _blank(760, 560, Color(0.9, 0.87, 0.78), 2, 9)
	var blue := Color(0.16, 0.36, 0.72)
	var g: float = 0.42
	for k: int in 34:  # grass, one stroke at a time
		_stroke(img, [Vector2(14 + k * 22, 540), Vector2(20 + k * 22, 486 - 16 * sin(k * 1.7))], 6.0, Color(0.25, 0.55, 0.2), 0.85, g)
	_stroke(img, _ring(Vector2(84, 84), 42), 6.0, Color(0.95, 0.7, 0.1), 0.9, g)
	for k: int in 7:
		_stroke(img, range(2).map(func(i: int) -> Vector2: return Vector2(84, 84) + Vector2.from_angle(k * 0.9) * (56 + i * 34)), 5.0, Color(0.95, 0.7, 0.1), 0.9, g)
	# The round robot: filled the way a six-year-old fills, side to side.
	var c := Vector2(350, 318)
	var zig: Array = []
	for k: int in 40:
		var y: float = -140.0 + k * 7.2
		var w: float = sqrt(maxf(142.0 * 142.0 - y * y, 0.0)) * (1.0 + 0.05 * sin(k * 2.3))
		zig.append(c + Vector2(w if k % 2 == 0 else -w, y))
	_stroke(img, zig, 6.5, blue.lightened(0.18), 0.75, g + 0.08)
	_stroke(img, _ring(c, 144), 7.0, blue, 1.0, g - 0.12, 2.0)
	for y: int in range(-50, 51, 7):
		_stroke(img, [c + Vector2(-sqrt(2600.0 - y * y), y - 24), c + Vector2(sqrt(2600.0 - y * y), y - 24)], 5.0, Color(0.93, 0.92, 0.88), 1.0)
	_stroke(img, _ring(c + Vector2(0, -24), 54), 6.0, INK, 1.0, g - 0.15)
	_dot(img, c + Vector2(10, -20), 24, INK, 1.0, g - 0.2)
	_dot(img, c + Vector2(18, -29), 7, Color(0.95, 0.94, 0.9))
	_stroke(img, _ring(c + Vector2(0, 30), 52, 0.5, PI - 0.5, 0.8), 5.0, Color(0.8, 0.2, 0.16), 1.0, g - 0.1)
	for s: float in [-1.0, 1.0]:
		_stroke(img, [c + Vector2(s * 60, 128), c + Vector2(s * 66, 190), c + Vector2(s * 104, 194)], 7.0, INK, 1.0, g - 0.1)
	_stroke(img, [c + Vector2(0, -144), c + Vector2(6, -186)], 5.0, INK, 1.0, g - 0.1)
	_dot(img, c + Vector2(6, -196), 13, Color(0.85, 0.2, 0.16), 1.0, g - 0.1)
	_stroke(img, [c + Vector2(-138, 20), c + Vector2(-190, 64)], 6.5, INK, 1.0, g - 0.1)
	_stroke(img, [c + Vector2(138, 10), c + Vector2(206, -30), c + Vector2(222, -24)], 6.5, INK, 1.0, g - 0.1)
	var f := Vector2(580, 190)  # the flower he holds, as large as his head
	_stroke(img, [f + Vector2(0, 40), Vector2(574, 330), Vector2(566, 392)], 6.0, Color(0.2, 0.5, 0.18), 1.0, g - 0.1)
	_stroke(img, _ring(Vector2(600, 330), 24, PI * 0.8, PI * 1.9), 6.0, Color(0.2, 0.5, 0.18), 1.0, g - 0.1)
	for k: int in 6:
		_stroke(img, _ring(f + Vector2.from_angle(TAU * k / 6.0) * 46, 19, 0, TAU, 1.0, 14), 9.0, Color(0.86, 0.25, 0.42), 0.9, g)
	_dot(img, f, 24, Color(0.96, 0.74, 0.14), 1.0, g - 0.1)
	for k: int in 3:
		_scribble(img, 440, 720, 455 + k * 30, 13, Color(0.3, 0.32, 0.4), 5 + k, 1.6) if k == 0 else null
	for q: Array in [[Vector2(380, 0), Vector2(380, 560)], [Vector2(0, 280), Vector2(760, 280)]]:  # the folds
		_stroke(img, q, 1.6, Color(0.55, 0.5, 0.42), 0.5)
		_stroke(img, q.map(func(p: Vector2) -> Vector2: return p + Vector2(3, 3)), 1.6, Color(1, 0.98, 0.92), 0.6)
	_sheet(root, img, func(t: float, u: float) -> Vector3:
		var y: float = 0.31 * (1.0 - t)
		var back: float = absf(u) * 0.17 + 0.05 * (1.0 - t) + 0.028 * (0.5 - absf(t - 0.5)) * 2.0
		return Vector3(u * 0.405, y, -back + 0.03 + 0.02 * pow(1.0 - t, 6.0) * pow(absf(u) * 2.0, 3.0)), 40, 40)
	var cols: Array = [Color(0.8, 0.22, 0.17), Color(0.16, 0.36, 0.72), Color(0.95, 0.7, 0.1), Color(0.25, 0.55, 0.2)]
	for k: int in 4:
		_crayon(root, [Vector3(-0.17, 0, 0.09), Vector3(-0.04, 0, 0.125), Vector3(0.13, 0, 0.1), Vector3(0.21, 0, 0.055)][k], [18.0, -12.0, 34.0, -48.0][k], cols[k], [0.085, 0.06, 0.09, 0.05][k])


static func _crayon(root: Node3D, pos: Vector3, yaw: float, col: Color, len_: float) -> void:
	var n := Node3D.new()
	n.position = pos + Vector3.UP * 0.0085
	n.rotation_degrees.y = yaw
	root.add_child(n)
	var wax := TP.mat(col, 0.5)
	TP._part(n, ProcMesh.cyl(0.0075, 0.0075, len_, 16), wax, Vector3.ZERO, Vector3(0, 0, 90))
	TP._part(n, ProcMesh.cyl(0.003, 0.0072, 0.014, 16), wax, Vector3(-len_ * 0.5 - 0.007, 0, 0), Vector3(0, 0, 90))
	TP._part(n, ProcMesh.cyl(0.0084, 0.0084, len_ * 0.72, 16), TP.mat(col.lerp(PAPER, 0.35), 0.9), Vector3(len_ * 0.08, 0, 0), Vector3(0, 0, 90))
	for x: float in [-0.2, 0.36]:
		TP._part(n, ProcMesh.cyl(0.0086, 0.0086, 0.003, 16), TP.mat(INK, 0.9), Vector3(len_ * x, 0, 0), Vector3(0, 0, 90))


## The gardener's list against a tomato pot: some ticks, some not, and the oak at the bottom.
static func _gardener_list(root: Node3D) -> void:
	var img := _blank(420, 600, Color(0.88, 0.85, 0.73), 4, 14)
	for k: int in 15:
		_stroke(img, [Vector2(10, 70 + k * 36), Vector2(410, 70 + k * 36)], 0.8, Color(0.45, 0.58, 0.7), 0.55)
	_stroke(img, [Vector2(62, 0), Vector2(62, 600)], 0.9, Color(0.75, 0.35, 0.3), 0.6)
	var pen := Color(0.16, 0.2, 0.36)
	for k: int in 6:
		var y: float = 104 + k * 72
		_stroke(img, [Vector2(24, y - 24), Vector2(48, y - 25), Vector2(49, y - 1), Vector2(25, y), Vector2(24, y - 24)], 1.6, pen)
		if k in [0, 2, 4]:
			_stroke(img, [Vector2(26, y - 14), Vector2(36, y - 3), Vector2(60, y - 40)], 3.4, Color(0.2, 0.46, 0.2))
		_scribble(img, 76, 290 + 90 * sin(k * 2.0 + 1.0), y, 17, pen, 30 + k, 1.7)
		if k == 1:
			_stroke(img, [Vector2(76, y + 7), Vector2(240, y + 5)], 2.0, RUST)
			_stroke(img, [Vector2(78, y + 13), Vector2(236, y + 11)], 2.0, RUST)
	# A small oak, and one drop.
	_stroke(img, [Vector2(330, 566), Vector2(332, 520), Vector2(330, 566), Vector2(344, 530)], 3.0, Color(0.36, 0.25, 0.15))
	for k: int in 7:
		_stroke(img, _ring(Vector2(334, 496) + Vector2.from_angle(k * 0.9) * 22, 13, 0, TAU, 1.0, 12), 1.8, Color(0.25, 0.42, 0.2))
	_stroke(img, [Vector2(386, 530), Vector2(379, 546), Vector2(386, 553), Vector2(393, 546), Vector2(386, 530)], 1.7, pen)
	var clay := TP.mat(Color(0.6, 0.32, 0.2), 0.9)
	root.add_child(EggProps.mesh(RocketModel.lathe(PackedVector2Array([Vector2(0.0, 0.002), Vector2(0.075, 0.002), Vector2(0.08, 0.01), Vector2(0.108, 0.15), Vector2(0.122, 0.152), Vector2(0.126, 0.158), Vector2(0.126, 0.196), Vector2(0.12, 0.2), Vector2(0.11, 0.198), Vector2(0.104, 0.17), Vector2(0.0, 0.168)]), 44), clay, Vector3(0.05, 0, -0.09)))
	TP._part(root, ProcMesh.cyl(0.107, 0.107, 0.012, 32), TP.mat(Color(0.2, 0.14, 0.1), 1.0), Vector3(0.05, 0.175, -0.09))
	_tomato(root, Vector3(0.05, 0.18, -0.09))
	# The list leans on the pot's rim.
	var h: float = 0.27
	_sheet(root, img, func(t: float, u: float) -> Vector3:
		var y: float = h * (1.0 - t)
		return Vector3(u * 0.19 - 0.055, y * 0.965 + 0.001, 0.115 - y * 0.26 - 0.16 * u * u + 0.018 * pow(maxf(t - 0.8, 0.0) * 5.0, 2.0) * (u + 0.5)))
	var pencil := Node3D.new()
	pencil.position = Vector3(0.12, 0.006, 0.12)
	pencil.rotation_degrees.y = 24.0
	root.add_child(pencil)
	TP._part(pencil, ProcMesh.cyl(0.0055, 0.0055, 0.13, 6), TP.mat(Color(0.26, 0.42, 0.26), 0.5), Vector3.ZERO, Vector3(0, 0, 90))
	TP._part(pencil, ProcMesh.cyl(0.0012, 0.0052, 0.017, 6), TP.mat(Color(0.76, 0.6, 0.4), 0.8), Vector3(-0.0735, 0, 0), Vector3(0, 0, 90))
	TP._part(pencil, ProcMesh.cyl(0.0056, 0.0056, 0.012, 12), TP.mat(Color(0.68, 0.36, 0.33), 0.9), Vector3(0.07, 0, 0), Vector3(0, 0, 90))
	var gloves: Node3D = Nature.piece("garden_gloves_01")
	put(root, gloves, Vector3(0.2, 0, 0.02), 30.0, 0.22)


static func _tomato(root: Node3D, pos: Vector3) -> void:
	var green := TP.mat(Color(0.28, 0.42, 0.16), 0.75)
	root.add_child(EggProps.strut(pos + Vector3(0.015, -0.01, -0.01), pos + Vector3(0.02, 0.29, -0.01), 0.004, DecorProps.wood(Color(0.66, 0.5, 0.32))))
	var pts: Array = range(9).map(func(k: int) -> Vector3: return pos + Vector3(sin(k * 0.8) * 0.012, k * 0.032, cos(k * 0.9) * 0.008))
	_tube(root, pts, 0.0035, green)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k: int in 26:
		var a: float = k * 2.4
		var leaf := MeshInstance3D.new()
		leaf.mesh = _leaf()
		leaf.material_override = TP.mat(Color(0.25, 0.42, 0.14).lerp(Color(0.38, 0.54, 0.2), snappedf(rng.randf(), 0.25)), 0.75)
		leaf.transform = Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.BACK, rng.randf_range(-0.35, 0.5)) * Basis.from_scale(Vector3.ONE * lerpf(0.11, 0.05, k / 26.0) * rng.randf_range(0.8, 1.15)), pts[0].lerp(pts[8], 0.18 + 0.82 * k / 26.0))
		root.add_child(leaf)
	for q: Array in [[0.05, 0.1, 0.07, 0.024, Color(0.75, 0.16, 0.09)], [-0.045, 0.14, 0.05, 0.02, Color(0.78, 0.36, 0.1)], [0.02, 0.17, 0.065, 0.016, Color(0.45, 0.55, 0.18)]]:
		var at: Vector3 = pos + Vector3(q[0], q[1], q[2])
		TP._part(root, ProcMesh.sphere(q[3], 18, 10), TP.mat(q[4], 0.25), at)
		root.add_child(EggProps.strut(at + Vector3.UP * float(q[3]) * 0.9, pos + Vector3(0, float(q[1]) + 0.045, 0), 0.0018, green))


## The last ordinary day: a till receipt down a water bottle and along the ground, a child's dust
## mask, a packet of mixed seeds.
static func _receipt(root: Node3D) -> void:
	var img := _blank(220, 1300, Color(0.9, 0.88, 0.82), 2, 21)
	var ink := Color(0.13, 0.12, 0.2)
	_stroke(img, _ring(Vector2(110, 58), 24), 2.4, ink)
	_stroke(img, [Vector2(96, 64), Vector2(110, 44), Vector2(124, 64)], 2.4, ink)
	for k: int in 3:
		_typed(img, 40 + k * 14, 180 - k * 14, 116 + k * 20, 10, ink, 60 + k)
	for k: int in 26:
		var y: float = 210 + k * 34
		if k in [8, 17, 22]:
			for x: int in range(12, 208, 12):
				_stroke(img, [Vector2(x, y - 5), Vector2(x + 6, y - 5)], 1.1, ink)
			continue
		_typed(img, 14, 60 + 60 * absf(sin(k * 1.9)) + 20, y, 15, ink, 70 + k)
		_typed(img, 166, 206, y, 15, ink, 170 + k)
	for x: int in range(30, 190, 5):  # the bars at the foot
		_stroke(img, [Vector2(x, 1130), Vector2(x, 1210)], 0.8 + 0.9 * absf(sin(x * 3.7)), ink)
	_water_bottle(root, Vector3(-0.03, 0, -0.13), 0.0)
	_water_bottle(root, Vector3(0.062, 0, -0.15), 40.0)
	# down from the bottles' shoulders, along the ground, and curled up at its end
	var path := PackedVector3Array()
	for k: int in 14:
		var t: float = k / 13.0
		path.append(Vector3(0, 0.25 * pow(1.0 - t, 1.15) + 0.002, -0.075 + 0.12 * pow(t, 1.6)))
	for k: int in 10:
		path.append(Vector3(0, 0.002 + 0.006 * sin(k * 0.62), 0.055 + k * 0.012))
	for k: int in 20:
		var a: float = -PI * 0.5 + k * 0.36
		var r: float = 0.026 - k * 0.0006
		path.append(Vector3(0, 0.03 + sin(a) * r, 0.172 + cos(a) * r))
	path[0] += Vector3(0, -0.004, 0.012)
	var run: PackedFloat32Array = [0.0]
	for k: int in range(1, path.size()):
		run.append(run[k - 1] + path[k].distance_to(path[k - 1]))
	_sheet(root, img, func(t: float, u: float) -> Vector3:
		var want: float = t * run[-1]
		var k: int = 1
		while k < path.size() - 1 and run[k] < want:
			k += 1
		var p: Vector3 = path[k - 1].lerp(path[k], clampf((want - run[k - 1]) / maxf(run[k] - run[k - 1], 0.0001), 0.0, 1.0))
		return p + Vector3(u * 0.088 - 0.03 + 0.05 * t * t, 0, 0), 140, 6)
	# the small mask
	var mask := Node3D.new()
	mask.position = Vector3(0.155, 0.0, 0.05)
	mask.rotation_degrees = Vector3(0, -28, 0)
	root.add_child(mask)
	var cloth := TP.mat(Color(0.72, 0.8, 0.82), 0.95)
	var cup := ProcMesh.sphere(0.055, 28, 14)
	var shell := TP._part(mask, cup, cloth, Vector3(0, 0.03, 0), Vector3(-26, 0, 0))
	shell.scale = Vector3(1.0, 0.82, 0.62)
	for k: int in 3:
		var rib := TP._part(mask, ProcMesh.torus(0.052 - k * 0.012, 0.0555 - k * 0.012, 36, 6), cloth, Vector3(0, 0.032 + k * 0.004, 0.012 + 0.012 * k), Vector3(64, 0, 0))
		rib.scale = Vector3(1, 0.6, 0.82)
	TP._part(mask, ProcMesh.cyl(0.015, 0.017, 0.01, 20), TP.mat(Color(0.45, 0.6, 0.66), 0.5), Vector3(0.022, 0.036, 0.036), Vector3(66, 14, 0))
	for s: float in [-1.0, 1.0]:
		_tube(mask, range(12).map(func(k: int) -> Vector3: return Vector3(s * (0.05 + 0.034 * sin(k / 11.0 * PI)), lerpf(0.045, 0.003, minf(k / 6.0, 1.0)) if k < 7 else lerpf(0.003, 0.018, (k - 7) / 4.0), 0.0 + 0.04 * cos(k / 11.0 * PI))), 0.0018, TP.mat(Color(0.9, 0.9, 0.88), 0.9))
	_seed_packet(root, Vector3(-0.15, 0.0, 0.03), 22.0)


static func _water_bottle(root: Node3D, pos: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw
	root.add_child(n)
	var pts := PackedVector2Array([Vector2(0.0, 0.003), Vector2(0.034, 0.002), Vector2(0.04, 0.01)])
	for k: int in 5:
		pts.append_array([Vector2(0.04, 0.022 + k * 0.02), Vector2(0.0375, 0.027 + k * 0.02), Vector2(0.04, 0.032 + k * 0.02)])
	pts.append_array([Vector2(0.04, 0.2), Vector2(0.036, 0.222), Vector2(0.022, 0.246), Vector2(0.0145, 0.256), Vector2(0.0145, 0.27)])
	n.add_child(EggProps.mesh(RocketModel.lathe(pts, 36), Mats.glass(Color(0.62, 0.8, 0.86, 0.5), 0.08)))
	TP._part(n, ProcMesh.cyl(0.0355, 0.0355, 0.13, 28), Mats.glass(Color(0.3, 0.56, 0.66, 0.6), 0.05), Vector3(0, 0.07, 0))
	TP._part(n, ProcMesh.cyl(0.0408, 0.0408, 0.05, 36), TP.mat(Color(0.3, 0.5, 0.62), 0.6), Vector3(0, 0.162, 0))
	TP._part(n, ProcMesh.cyl(0.041, 0.041, 0.008, 36), TP.mat(PAPER, 0.7), Vector3(0, 0.162, 0))
	TP._part(n, ProcMesh.cyl(0.0165, 0.0165, 0.018, 24), TP.mat(Color(0.86, 0.86, 0.84), 0.45), Vector3(0, 0.274, 0))


static func _seed_packet(root: Node3D, pos: Vector3, yaw: float) -> void:
	var img := _blank(240, 330, Color(0.83, 0.77, 0.58), 1, 33)
	for y: int in 60:
		_stroke(img, [Vector2(0, y), Vector2(239, y)], 0.8, Color(0.27, 0.4, 0.24), 0.9)
	_scribble(img, 40, 200, 42, 20, PAPER, 8, 2.6)
	for q: Array in [[Vector2(78, 160), Color(0.8, 0.3, 0.16), 30.0], [Vector2(160, 140), Color(0.86, 0.62, 0.14), 34.0], [Vector2(124, 218), Color(0.36, 0.42, 0.7), 27.0]]:
		_stroke(img, [q[0], Vector2(122, 316)], 3.0, Color(0.27, 0.42, 0.2))
		for k: int in 8:
			_dot(img, (q[0] as Vector2) + Vector2.from_angle(TAU * k / 8.0) * float(q[2]) * 0.68, float(q[2]) * 0.34, q[1])
		_dot(img, q[0], float(q[2]) * 0.32, Color(0.3, 0.18, 0.1))
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = Vector3(0, yaw, 0)
	root.add_child(n)
	_rbox(n, Vector3(0.05, 0.03, 0.03), 0.004, DecorProps.wood(Color(0.5, 0.38, 0.26)), Vector3(0, 0.015, -0.045))
	_sheet(n, img, func(t: float, u: float) -> Vector3:
		var y: float = 0.125 * (1.0 - t)
		return Vector3(u * 0.09, y * 0.95, -y * 0.3 + 0.008 * cos(u * PI) * sin(t * PI)), 16, 12)
	_sheet(n, _blank(24, 33, Color(0.83, 0.77, 0.58), 0, 3), func(t: float, u: float) -> Vector3:
		var y: float = 0.125 * (1.0 - t)
		return Vector3(-u * 0.09, y * 0.95, -y * 0.3 - 0.002), 8, 4)


## The unit's log: a scuffed tablet, its days as bars, the last ones empty. A flower grows by it.
static func _maint_log(root: Node3D) -> void:
	var img := Image.create(640, 440, false, Image.FORMAT_RGB8)
	img.fill(Color(0.012, 0.035, 0.04))
	var lit := Color(0.35, 0.86, 0.76)
	var amber := Color(1.0, 0.62, 0.2)
	_stroke(img, _ring(Vector2(52, 46), 20), 2.6, lit)
	_dot(img, Vector2(52, 46), 9, lit)
	_stroke(img, [Vector2(90, 46), Vector2(500, 46)], 1.2, lit, 0.5)
	_stroke(img, [Vector2(530, 32), Vector2(600, 32), Vector2(600, 60), Vector2(530, 60), Vector2(530, 32)], 2.0, amber)  # the battery
	_stroke(img, [Vector2(606, 41), Vector2(606, 51)], 2.4, amber)
	for x: int in range(537, 554, 2):
		_stroke(img, [Vector2(x, 38), Vector2(x, 54)], 1.4, amber)
	var days: Array = [0.8, 0.95, 0.88, 1.0, 0.9, 0.97, 0.7, 0.0, 0.0, 0.0, 0.0, 0.0]
	for k: int in days.size():
		var x: float = 60 + k * 45
		for y: int in int(float(days[k]) * 20.0):
			_stroke(img, [Vector2(x, 330 - y * 11), Vector2(x + 26, 330 - y * 11)], 3.4, lit, 0.9)
		if float(days[k]) == 0.0:
			_stroke(img, [Vector2(x, 330), Vector2(x + 26, 330)], 2.0, amber, 0.7)
	_stroke(img, [Vector2(40, 346), Vector2(600, 346)], 1.4, lit, 0.6)
	_stroke(img, [Vector2(50, 392), Vector2(180, 392), Vector2(210, 372), Vector2(330, 372), Vector2(360, 400), Vector2(560, 400)], 2.2, lit, 0.7)  # the route
	_dot(img, Vector2(470, 400), 9, amber)
	for k: int in 5:
		_dot(img, Vector2(470, 372) + Vector2.from_angle(TAU * k / 5.0) * 8, 4.5, Color(0.9, 0.9, 0.8))
	for q: Array in [[Vector2(640, 250), Vector2(560, 214), Vector2(530, 160)], [Vector2(560, 214), Vector2(500, 236)], [Vector2(640, 180), Vector2(590, 196), Vector2(560, 214)], [Vector2(590, 196), Vector2(576, 130)]]:
		_stroke(img, q, 1.3, Color(0.75, 0.85, 0.85), 0.75)
	img.generate_mipmaps()
	var n := Node3D.new()
	n.position = Vector3(0, 0.018, 0)
	n.rotation_degrees = Vector3(-24, 0, 0)
	root.add_child(n)
	var shell := Mats.worn_paint(Color(0.78, 0.74, 0.64), 0.8, 0.25, 12.0, 0.7)
	_rbox(n, Vector3(0.4, 0.28, 0.03), 0.012, shell, Vector3(0, 0.14, 0))
	for x: float in [-1.0, 1.0]:
		for y: float in [0.022, 0.258]:
			_rbox(n, Vector3(0.05, 0.05, 0.04), 0.014, Mats.rubber(Color(0.1, 0.1, 0.105)), Vector3(x * 0.182, y, 0))
			TP._part(n, ProcMesh.cyl(0.0055, 0.0055, 0.004, 10), Mats.metal("steel"), Vector3(x * 0.182, y, 0.0205), Vector3(90, 0, 0))
	_rbox(n, Vector3(0.315, 0.222, 0.004), 0.002, TP.mat(Color(0.03, 0.035, 0.04), 0.5), Vector3(-0.012, 0.145, 0.0155))
	var screen := _sheet(n, img, func(t: float, u: float) -> Vector3: return Vector3(u * 0.3 - 0.012, 0.248 - t * 0.206, 0.018), 2, 2)
	var m := screen.material_override as StandardMaterial3D
	m.roughness = 0.15
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = 1.1
	for k: int in 3:
		TP._part(n, ProcMesh.cyl(0.007, 0.007, 0.006, 16), TP.mat([TP.ORANGE, TP.GRAPHITE, TP.GRAPHITE][k], 0.5), Vector3(0.168, 0.19 - k * 0.035, 0.0165), Vector3(90, 0, 0))
	_rbox(n, Vector3(0.09, 0.035, 0.003), 0.001, TP.mat(TP.ORANGE.darkened(0.1), 0.8), Vector3(-0.09, 0.016, 0.0145), Vector3(0, 0, 3))
	# the kerb it leans on, and the flower through the gutter
	var kerb := AssetLib.pbr_material("concrete_floor_worn_001", 2.2, Color(0.8, 0.78, 0.74), true)
	kerb.metallic_texture = null
	kerb.metallic = 0.0
	_rbox(root, Vector3(0.6, 0.13, 0.1), 0.012, kerb, Vector3(0.05, 0.065, -0.118))
	_rbox(root, Vector3(0.6, 0.022, 0.24), 0.008, kerb, Vector3(0.05, 0.007, 0.03))
	var f := Node3D.new()
	f.position = Vector3(0.27, 0.017, -0.02)
	root.add_child(f)
	Nature._grow(f, Nature._leafy(Nature._variant("celandine_01", 2)), Vector3.ZERO, 20.0, 1.05)
	Nature._grow(f, Nature._leafy(Nature._variant("celandine_01", 3)), Vector3(0.012, 0, 0.02), 160.0, 0.8)


## The office memo: typed, clipped, stamped, on a brown folder, with the stamp that did it.
static func _pause_memo(root: Node3D) -> void:
	var img := _memo_img(41, "pause")
	var card := TP.mat(Color(0.62, 0.48, 0.3), 0.92)
	_rbox(root, Vector3(0.33, 0.006, 0.4), 0.002, card, Vector3(0, 0.003, 0), Vector3(0, 7, 0))
	_rbox(root, Vector3(0.32, 0.005, 0.39), 0.002, card, Vector3(0.004, 0.012, 0.0), Vector3(1.2, 4, 0))
	_rbox(root, Vector3(0.09, 0.004, 0.03), 0.0015, card, Vector3(0.09, 0.011, -0.207), Vector3(0, 4, 0))
	var n := Node3D.new()
	n.position = Vector3(-0.012, 0.018, 0.005)
	n.rotation_degrees.y = -5.0
	root.add_child(n)
	_sheet(n, img, func(t: float, u: float) -> Vector3:
		var lift: float = 0.05 * pow(maxf(t - 0.62, 0.0) / 0.38, 2.0) * pow(u + 0.5, 1.4) + 0.012 * pow(1.0 - t, 3.0)
		return Vector3(u * 0.27, 0.002 + lift, (t - 0.5) * 0.37))
	var wire := Mats.metal("steel")
	_tube(n, [Vector3(-0.09, 0.016, -0.15), Vector3(-0.09, 0.018, -0.196), Vector3(-0.084, 0.019, -0.202), Vector3(-0.076, 0.019, -0.202), Vector3(-0.07, 0.018, -0.196), Vector3(-0.07, 0.014, -0.14), Vector3(-0.075, 0.014, -0.134), Vector3(-0.081, 0.014, -0.134), Vector3(-0.085, 0.015, -0.14), Vector3(-0.085, 0.018, -0.188)], 0.0016, wire)
	var st := Node3D.new()
	st.position = Vector3(0.225, 0, 0.05)
	st.rotation_degrees.y = 25.0
	root.add_child(st)
	var wood := DecorProps.wood(Color(0.42, 0.22, 0.13))
	_rbox(st, Vector3(0.085, 0.022, 0.06), 0.006, wood, Vector3(0, 0.018, 0))
	_rbox(st, Vector3(0.078, 0.008, 0.053), 0.002, TP.mat(RUST.darkened(0.2), 0.9), Vector3(0, 0.004, 0))
	st.add_child(EggProps.mesh(RocketModel.lathe(PackedVector2Array([Vector2(0.018, 0.028), Vector2(0.011, 0.04), Vector2(0.0105, 0.062), Vector2(0.021, 0.082), Vector2(0.024, 0.098), Vector2(0.017, 0.114), Vector2(0.0, 0.119)]), 28), wood))


static func _memo_img(seed_: int, kind: String) -> Image:
	var img := _blank(520, 710, Color(0.88, 0.85, 0.76), 3, seed_)
	var ink := Color(0.2, 0.2, 0.25)
	if kind == "pause":
		_stroke(img, _ring(Vector2(260, 66), 34), 3.0, ink)
		for k: int in 5:  # a broom in a ring: the cleaning office
			_stroke(img, [Vector2(252 + k * 4, 72), Vector2(244 + k * 8, 90)], 1.8, ink)
		_stroke(img, [Vector2(260, 40), Vector2(260, 74)], 3.0, ink)
	else:
		for y: int in range(20, 96):
			_stroke(img, [Vector2(24, y), Vector2(496, y)], 0.8, Color(0.22, 0.2, 0.2), 0.95)
		# the mine's mark: two picks crossed
		for s: float in [-1.0, 1.0]:
			_stroke(img, [Vector2(260 - s * 26, 84), Vector2(260 + s * 18, 38)], 3.0, PAPER)
			_stroke(img, _ring(Vector2(260 + s * 6, 60), 34, -PI * 0.5 + s * 0.1, -PI * 0.5 + s * 1.15, 0.9, 10), 3.4, PAPER)
	for k: int in 3:
		_typed(img, 48, 100, 146 + k * 30, 12, ink, seed_ + k)
		_typed(img, 124, 290 + 50 * (k % 2), 146 + k * 30, 12, ink, seed_ + 9 + k)
	_stroke(img, [Vector2(44, 226), Vector2(476, 226)], 1.4, ink)
	var red := RUST
	match kind:
		"pause":
			for k: int in 7:
				_typed(img, 48, [470, 440, 465, 300, 460, 430, 210][k], 268 + k * 32, 12, ink, seed_ + 30 + k)
			var c := Vector2(362, 566)
			for r: float in [84.0, 72.0]:
				_stroke(img, _ring(c, r), 4.0 if r > 80.0 else 2.0, red, 0.85, 0.22)
			for s: float in [-1.0, 1.0]:  # pause
				for w: int in 5:
					_stroke(img, [c + Vector2(s * 22 - 8 + w * 4, -36), c + Vector2(s * 22 - 8 + w * 4, 36)], 3.0, red, 0.85, 0.25)
			_scribble(img, 60, 220, 600, 26, Color(0.14, 0.2, 0.42), 3, 2.2)
		"ochre":  # the pit's steps, closed
			for k: int in 6:
				_stroke(img, _ring(Vector2(260, 380), 190 - k * 30, 0, TAU, 0.5), 2.4, ink)
			_stroke(img, [Vector2(110, 270), Vector2(410, 500)], 9.0, red, 0.85, 0.25)
			_stroke(img, [Vector2(410, 270), Vector2(110, 500)], 9.0, red, 0.85, 0.25)
			for k: int in 3:
				_typed(img, 48, [470, 420, 200][k], 566 + k * 30, 12, ink, seed_ + 30 + k)
		"tidewell":  # the sea bed, before and after; a fish crossed out
			for k: int in 3:
				_stroke(img, range(24).map(func(i: int) -> Vector2: return Vector2(50 + i * 18.4, 280 + k * 18 + 7 * sin(i * 1.1 + k))), 2.4, Color(0.2, 0.36, 0.5))
			_stroke(img, [Vector2(50, 470), Vector2(120, 440), Vector2(170, 466), Vector2(230, 430), Vector2(262, 500), Vector2(300, 520), Vector2(470, 520)], 3.0, ink)
			for k: int in 7:
				_dot(img, Vector2(70 + k * 26, 484 + 9 * (k % 2)), 7, ink)
			_stroke(img, _ring(Vector2(370, 410), 46, 0, TAU, 0.5), 3.0, ink)
			_stroke(img, [Vector2(416, 410), Vector2(446, 388), Vector2(446, 432), Vector2(416, 410)], 3.0, ink)
			_dot(img, Vector2(344, 404), 4, ink)
			_stroke(img, [Vector2(312, 366), Vector2(458, 456)], 7.0, red, 0.85, 0.25)
			for k: int in 3:
				_typed(img, 48, [470, 420, 240][k], 572 + k * 30, 12, ink, seed_ + 30 + k)
		"rime":  # the heat, going down
			_stroke(img, [Vector2(80, 250), Vector2(80, 530), Vector2(460, 530)], 3.0, ink)
			_stroke(img, [Vector2(90, 270), Vector2(170, 284), Vector2(230, 340), Vector2(300, 440), Vector2(370, 500), Vector2(450, 516)], 5.0, red, 0.9)
			_stroke(img, [Vector2(430, 500), Vector2(452, 517), Vector2(426, 526)], 5.0, red, 0.9)
			for k: int in 6:
				_stroke(img, [Vector2(80, 270 + k * 44), Vector2(68, 270 + k * 44)], 2.0, ink)
			var f := Vector2(390, 330)
			for k: int in 6:
				_stroke(img, [f, f + Vector2.from_angle(TAU * k / 6.0) * 44], 3.0, Color(0.25, 0.42, 0.6))
				for s: float in [-0.5, 0.5]:
					_stroke(img, [f + Vector2.from_angle(TAU * k / 6.0) * 26, f + Vector2.from_angle(TAU * k / 6.0) * 26 + Vector2.from_angle(TAU * k / 6.0 + s) * 15], 2.4, Color(0.25, 0.42, 0.6))
			for k: int in 3:
				_typed(img, 48, [470, 420, 240][k], 580 + k * 30, 12, ink, seed_ + 30 + k)
		"anvil":  # four motions, four ticks, and the seal
			for k: int in 4:
				_stroke(img, [Vector2(52, 258 + k * 62), Vector2(76, 258 + k * 62), Vector2(76, 282 + k * 62), Vector2(52, 282 + k * 62), Vector2(52, 258 + k * 62)], 2.0, ink)
				_stroke(img, [Vector2(54, 268 + k * 62), Vector2(64, 280 + k * 62), Vector2(88, 244 + k * 62)], 4.0, red, 0.9)
				_typed(img, 104, 470, 272 + k * 62, 12, ink, seed_ + 40 + k)
				_typed(img, 104, 300 + 40 * (k % 3), 296 + k * 62, 12, ink, seed_ + 50 + k)
			for k: int in 3:
				_scribble(img, 48, 170 + 30 * k, 556 + k * 44, 20, Color(0.14, 0.2, 0.42), 80 + k, 2.0)
	return img


## An answering machine with one message left on it.
static func _voicemail(root: Node3D) -> void:
	var shell := Mats.worn_paint(Color(0.72, 0.67, 0.56), 0.95, 0.05, 21.0, 0.55)
	var dark := TP.mat(Color(0.07, 0.07, 0.075), 0.5)
	_rbox(root, Vector3(0.36, 0.05, 0.25), 0.014, shell, Vector3(0, 0.032, 0))
	var deck := Node3D.new()
	deck.position = Vector3(0, 0.056, 0)
	deck.rotation_degrees.x = 5.0
	root.add_child(deck)
	_rbox(deck, Vector3(0.352, 0.03, 0.242), 0.012, shell, Vector3(0, 0.0, 0))
	for x: float in [-0.14, 0.14]:
		for z: float in [-0.09, 0.09]:
			TP._part(root, ProcMesh.cyl(0.014, 0.014, 0.01, 14), Mats.rubber(), Vector3(x, 0.005, z))
	# the handset lies along the left
	for z: float in [-0.075, 0.075]:
		_rbox(deck, Vector3(0.062, 0.018, 0.05), 0.007, dark, Vector3(-0.122, 0.02, z))
	var cream := TP.mat(Color(0.66, 0.6, 0.49), 0.42)
	var hand := Node3D.new()
	hand.position = Vector3(-0.122, 0.05, 0)
	deck.add_child(hand)
	_rbox(hand, Vector3(0.046, 0.026, 0.17), 0.012, cream, Vector3(0, 0.02, 0))
	for z: float in [-0.085, 0.085]:
		_rbox(hand, Vector3(0.058, 0.042, 0.062), 0.016, cream, Vector3(0, 0.003, z))
		TP._part(hand, ProcMesh.cyl(0.023, 0.02, 0.008, 24), dark, Vector3(0, -0.02, z))
	# the tape window with its two reels
	_rbox(deck, Vector3(0.15, 0.006, 0.09), 0.003, dark, Vector3(0.03, 0.0165, -0.045))
	_rbox(deck, Vector3(0.12, 0.006, 0.064), 0.003, TP.mat(PAPER.darkened(0.12), 0.8), Vector3(0.03, 0.019, -0.045))
	for x: float in [0.002, 0.058]:
		TP._part(deck, ProcMesh.cyl(0.019 if x < 0.03 else 0.0135, 0.019 if x < 0.03 else 0.0135, 0.004, 28), TP.mat(Color(0.2, 0.12, 0.08), 0.5), Vector3(x, 0.0225, -0.045))
		TP._part(deck, ProcMesh.cyl(0.006, 0.006, 0.006, 6), TP.mat(Color(0.85, 0.84, 0.8), 0.5), Vector3(x, 0.0235, -0.045))
	_rbox(deck, Vector3(0.14, 0.003, 0.08), 0.001, Mats.glass(Color(0.7, 0.8, 0.82, 0.16), 0.03), Vector3(0.03, 0.028, -0.045))
	for k: int in 7:  # the loudspeaker
		_rbox(deck, Vector3(0.05, 0.002, 0.004), 0.001, dark, Vector3(0.142, 0.0155, -0.078 + k * 0.011))
	for k: int in 4:  # keys: the first is worn pale
		_rbox(deck, Vector3(0.036, 0.013, 0.026), 0.004, TP.mat([Color(0.62, 0.3, 0.18), TP.GRAPHITE, TP.GRAPHITE, TP.GRAPHITE][k], 0.5), Vector3(-0.026 + k * 0.045, 0.02, 0.045))
	TP._part(deck, ProcMesh.sphere(0.0075, 16, 8), Mats.lamp(Color(0.9, 0.07, 0.03), 1.1), Vector3(-0.026, 0.0165, 0.083))
	TP._part(deck, ProcMesh.torus(0.0075, 0.0105, 20, 8), dark, Vector3(-0.026, 0.0165, 0.083))
	_rbox(deck, Vector3(0.09, 0.002, 0.024), 0.0008, TP.mat(PAPER, 0.9), Vector3(0.065, 0.0158, 0.085), Vector3(0, -2, 0))
	for k: int in 1:  # a heart in biro on its label
		var at := Vector3(0.03, 0.0175, 0.085)
		for s: float in [-1.0, 1.0]:
			_tube(deck, [at + Vector3(0, 0, 0.007), at + Vector3(s * 0.006, 0, 0.0), at + Vector3(s * 0.0045, 0, -0.005), at + Vector3(s * 0.0015, 0, -0.005), at + Vector3(0, 0, -0.002)], 0.0007, TP.mat(Color(0.15, 0.2, 0.45), 0.8))
	# the coiled cord, from the handset round the front
	var coil: Array = []
	for k: int in 260:
		var t: float = k / 259.0
		var mid := Vector3(lerpf(-0.14, -0.1, t) - 0.085 * sin(t * PI), lerpf(0.055, 0.03, t) * pow(absf(1.0 - 2.0 * t), 3.0) + 0.011, 0.12 + 0.055 * sin(t * PI) - 0.0 * t)
		mid.x = -0.19 + 0.17 * t - 0.03 * sin(t * PI)
		var a: float = t * TAU * 21.0
		coil.append(mid + Vector3(0, cos(a) * 0.0075, sin(a) * 0.0075))
	coil.push_front(Vector3(-0.122, 0.07, 0.122))
	_tube(root, coil, 0.0021, cream)


## The smiling robot of the safety poster, still waving, on its board.
static func _poster(root: Node3D) -> void:
	var img := _blank(560, 780, Color(0.8, 0.75, 0.6), 5, 52)
	var teal := Color(0.36, 0.52, 0.5)
	var orange := Color(0.76, 0.46, 0.26)
	var cream := Color(0.85, 0.8, 0.66)
	for y: int in range(28, 560, 3):
		_stroke(img, [Vector2(28, y), Vector2(532, y)], 2.0, teal.lerp(cream, clampf((y - 200.0) / 420.0, 0.0, 0.75)), 0.85)
	for k: int in 14:  # rays from behind it
		var a: float = PI + PI * (k + 0.5) / 14.0
		for w: int in 5:
			_stroke(img, [Vector2(280, 480), Vector2(280, 480) + Vector2.from_angle(a + w * 0.018) * 300], 3.0, cream, 0.22)
	# the ark, high up: a long hull with its dome
	_stroke(img, [Vector2(196, 112), Vector2(360, 112)], 11.0, cream)
	_stroke(img, [Vector2(360, 112), Vector2(388, 114)], 6.0, cream)
	_stroke(img, _ring(Vector2(262, 102), 24, PI, TAU), 5.0, orange)
	_stroke(img, [Vector2(180, 98), Vector2(180, 126)], 5.0, orange)
	for k: int in 6:
		_dot(img, Vector2(216 + k * 26, 113), 2.6, teal.darkened(0.4))
	for k: int in 11:
		_dot(img, Vector2(52 + (k * 137) % 460, 56 + (k * 71) % 150), 2.6, cream)
	# hills, then the robot
	for x: int in range(28, 533, 3):
		_stroke(img, [Vector2(x, 520 - 30 * sin(x * 0.011)), Vector2(x, 616)], 2.0, Color(0.4, 0.48, 0.3), 0.9)
	var c := Vector2(280, 420)
	var dark := Color(0.2, 0.24, 0.25)
	for r: int in range(0, 104, 5):
		_stroke(img, _ring(c, r), 3.4, cream.lerp(Color(0.92, 0.88, 0.76), 0.5))
	_stroke(img, _ring(c, 106), 5.0, dark)
	for w: int in 9:
		_stroke(img, _ring(c + Vector2(0, 34 + w * 3), 98 - w, 0.12, PI - 0.12, 0.16), 2.4, orange)
	for y: int in range(-24, 25, 3):
		_stroke(img, [c + Vector2(-66 + absf(y) * 0.5, y - 26), c + Vector2(66 - absf(y) * 0.5, y - 26)], 2.6, dark)
	for s: float in [-1.0, 1.0]:
		_stroke(img, _ring(c + Vector2(s * 30, -22), 13, PI * 1.1, PI * 1.9), 4.6, Color(0.85, 0.9, 0.8))
		_stroke(img, [c + Vector2(s * 44, 98), c + Vector2(s * 48, 142), c + Vector2(s * 76, 146)], 8.0, dark)
	_stroke(img, _ring(c + Vector2(0, -14), 16, 0.4, PI - 0.4, 0.7), 3.6, Color(0.85, 0.9, 0.8))
	_stroke(img, [c + Vector2(96, -34), c + Vector2(150, -84), c + Vector2(144, -148)], 8.0, dark)
	for k: int in 3:
		_stroke(img, [c + Vector2(144, -148), c + Vector2(126 + k * 20, -178 + 5 * absf(k - 1))], 6.0, dark)
	for k: int in 2:
		_stroke(img, _ring(c + Vector2(148, -156), 48 + k * 15, -0.5, 0.35), 3.4, orange)
	_stroke(img, [c + Vector2(-98, 6), c + Vector2(-146, 66)], 8.0, dark)
	_stroke(img, [c + Vector2(-146, 66), c + Vector2(-150, 128)], 4.0, dark)  # its broom
	for k: int in 6:
		_stroke(img, [c + Vector2(-150, 122), c + Vector2(-172 + k * 9, 158)], 3.0, orange)
	for w: int in 4:
		_typed(img, 60 + (w % 2) * 34, 500 - (w % 2) * 34, 652 + w * 22, 15 if w < 1 else 11, dark, 400 + w) if w < 3 else null
	# what somebody scratched below it, later
	for q: Array in [[Vector2(90, 744), Vector2(130, 728), Vector2(150, 750), Vector2(196, 726), Vector2(240, 748), Vector2(300, 730)], [Vector2(330, 732), Vector2(350, 748), Vector2(388, 716)]]:
		_stroke(img, q, 2.4, Color(0.95, 0.92, 0.85), 0.95)
		_stroke(img, q.map(func(p: Vector2) -> Vector2: return p + Vector2(1.5, 2)), 1.0, dark, 0.6)
	var fade := FastNoiseLite.new()
	fade.frequency = 0.01
	for y: int in img.get_height():  # the sun has had it for years
		for x: int in img.get_width():
			var p: Color = img.get_pixel(x, y)
			img.set_pixel(x, y, p.lerp(Color(0.84, 0.79, 0.66), clampf(0.16 + 0.35 * fade.get_noise_2d(x, y) + 0.2 * x / 560.0, 0.0, 0.5)))
	var board := Node3D.new()
	board.position = Vector3(0, -0.11, 0)
	root.add_child(board)
	var ply := DecorProps.wood(Color(0.5, 0.4, 0.29))
	for x: float in [-0.17, 0.17]:
		_rbox(board, Vector3(0.035, 0.75, 0.03), 0.006, DecorProps.wood(Color(0.36, 0.28, 0.2)), Vector3(x, 0.485, -0.026))
	_rbox(board, Vector3(0.47, 0.6, 0.02), 0.005, ply, Vector3(0, 0.51, 0))
	_rbox(board, Vector3(0.51, 0.03, 0.035), 0.007, DecorProps.wood(Color(0.36, 0.28, 0.2)), Vector3(0, 0.822, 0))
	_rbox(board, Vector3(0.51, 0.03, 0.035), 0.007, DecorProps.wood(Color(0.36, 0.28, 0.2)), Vector3(0, 0.198, 0))
	_sheet(board, img, func(t: float, u: float) -> Vector3:
		var corner: float = pow(clampf((t + u - 1.02) / 0.48, 0.0, 1.0), 1.6)  # one corner has come away
		return Vector3(u * 0.39 - corner * 0.05, 0.783 - t * 0.543 + corner * 0.045, 0.0115 + corner * 0.075 + 0.0025 * sin(t * 9.0 + u * 3.0) + 0.0025), 60, 36)
	for q: Array in [[-0.18, 0.77, Color(0.62, 0.2, 0.14)], [0.18, 0.77, Color(0.7, 0.55, 0.2)], [-0.18, 0.254, Color(0.24, 0.36, 0.44)]]:
		_pin(board, Vector3(q[0], q[1], 0.017), q[2])
	for x: float in [-0.17, 0.17]:
		Nature.tuft(root, Vector3(x + 0.02, 0, 0.0), 0.65, int(x * 100.0) + 20)
	Nature.tuft(root, Vector3(0.03, 0, -0.03), 0.5, 7)
	root.add_child(Nature.ground(0.3, 0.13, 0.03, "farm_soil", Color(0.62, 0.52, 0.42), 4))


# --- Homeward -------------------------------------------------------------------------------------

static func _homeward(root: Node3D, id: String) -> bool:
	match id:
		"charter": _charter(root)
		"buried_worlds": _buried_worlds(root)
		"binary_suns": _binary_suns(root)
		"homecoming": _homecoming(root)
		"verdance_first_orbit": _first_orbit(root)
		"verdance_lights": _river_lights(root)
		_:
			var planet: String = id.get_slice("_", 0)
			if not planet in ["ochre", "tidewell", "rime", "anvil"]:
				return false
			var when: String = id.get_slice("_", 1)
			_world_on_stand(root, planet, {"arrive": 0.0, "half": 0.5, "restored": 1.0}[when])
			_beside(root, planet, when)
	return true


static func _globe(parent: Node3D, planet: String, share: float, r: float, pos: Vector3, rings: bool = false, sun := Vector3(-0.55, 0.5, 0.7)) -> PlanetGlobe:
	var g := PlanetGlobe.new()
	g.radius = r
	g.spin_scale = 0.0
	g.setup(planet, share)
	g.set_lod(2)
	g.set_sun_dirs(sun, sun.rotated(Vector3.UP, 0.24))
	g.position = pos
	if not rings:
		g._ring_pivot.visible = false
	parent.add_child(g)
	return g


## A planet as a globe on a desk stand, a hand's width off the table.
static func _world_on_stand(root: Node3D, planet: String, share: float) -> void:
	var at := Vector3(-0.1, 0.272, -0.06)
	var g := _globe(root, planet, share, 0.2, at)
	if share > 0.0:
		_greened(g, planet, share)
	var dark := TP.mat(TP.GRAPHITE, 0.45, 0.5)
	root.add_child(EggProps.mesh(RocketModel.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.105, 0.0), Vector2(0.11, 0.006), Vector2(0.108, 0.016), Vector2(0.07, 0.026), Vector2(0.024, 0.034), Vector2(0.016, 0.05), Vector2(0.022, 0.062), Vector2(0.05, 0.07), Vector2(0.07, 0.083), Vector2(0.066, 0.085), Vector2(0.0, 0.072)]), 44), dark, Vector3(at.x, 0, at.z)))


## The cleaned ground on a globe, as the map washes it green: patches at half, most of it at the end.
## Tidewell's sea clears as well.
static func _greened(g: PlanetGlobe, planet: String, share: float) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = planet.hash() % 1000
	nz.frequency = 1.25
	nz.fractal_octaves = 6
	var fine := FastNoiseLite.new()
	fine.seed = 7
	fine.frequency = 9.0
	var tones: Dictionary = {
		"ochre": [Color(0.24, 0.36, 0.1), Color(0.4, 0.46, 0.16)], "tidewell": [Color(0.12, 0.34, 0.13), Color(0.3, 0.46, 0.18)],
		"rime": [Color(0.1, 0.36, 0.26), Color(0.3, 0.52, 0.32)], "anvil": [Color(0.14, 0.32, 0.1), Color(0.34, 0.45, 0.15)]}
	var img := Image.create(1024, 512, false, Image.FORMAT_RGBA8)
	var line: float = {"tidewell": 0.12}.get(planet, 0.02) if share < 1.0 else {"tidewell": -0.02}.get(planet, -0.2)
	for y: int in 512:
		var lat: float = PI * (y + 0.5) / 512.0
		for x: int in 1024:
			var lon: float = TAU * x / 1024.0
			var p := Vector3(sin(lat) * sin(lon), cos(lat), sin(lat) * cos(lon))
			var v: float = nz.get_noise_3dv(p)
			var f: float = fine.get_noise_3dv(p)
			var land: float = smoothstep(line - 0.02, line + 0.05, v + f * 0.05)
			var c: Color = (tones[planet][0] as Color).lerp(tones[planet][1], clampf(0.5 + v + f * 0.9, 0.0, 1.0))
			var a: float = land * 0.94
			if planet == "tidewell":
				var sea: Color = Color(0.03, 0.27, 0.33).lerp(Color(0.12, 0.5, 0.48), smoothstep(line - 0.16, line, v + f * 0.03))
				var clear: float = 0.9 if share == 1.0 else 0.9 * smoothstep(-0.12, 0.0, v + f * 0.05)
				c = sea.lerp(c, land)
				a = maxf(clear, a)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.9 if planet != "tidewell" else 0.5
	m.metallic_specular = 0.2
	var wash := MeshInstance3D.new()
	wash.mesh = ProcMesh.sphere(1.004, 96, 48)
	wash.material_override = m
	wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g._body.add_child(wash)


## The thing a planet's page is about, in front of its globe.
static func _beside(root: Node3D, planet: String, when: String) -> void:
	var by := Vector3(0.19, 0, 0.06)
	match planet + "_" + when:
		"ochre_arrive", "tidewell_arrive", "rime_arrive", "anvil_arrive":
			var img := _memo_img(planet.hash() % 90, planet)
			_propped(root, img, 0.2, by + Vector3(0.0, 0, 0.0), -14.0, 15.0, 0.03, TP.mat(Color(0.28, 0.27, 0.27), 0.7))
			match planet:
				"ochre":
					Nature.stand(root, "namaqualand_rocks_01", Vector3(0.06, 0, 0.17), 30.0, 0.55, ["namaqualand_rocks_02_b"])
					Nature.stand(root, "namaqualand_rocks_01", Vector3(0.0, 0, 0.19), 90.0, 0.32, ["namaqualand_rocks_02_d"])
				"tidewell":  # nodules off the sea bed
					for k: int in 5:
						var ball := TP._part(root, Nature._lump(k * 7), TP.mat(Color(0.13, 0.115, 0.11), 0.75, 0.25), Vector3(-0.03 + 0.05 * k - 0.02 * (k % 2), 0.02, 0.19 + 0.03 * (k % 2)))
						ball.scale = Vector3.ONE * (0.05 + 0.008 * (k % 3))
				"rime":  # a core out of the ice
					var ice := Mats.glass(Color(0.66, 0.84, 0.96, 0.75), 0.12)
					for k: int in 3:
						TP._part(root, ProcMesh.cyl(0.022, 0.022, 0.066, 24), ice, Vector3(-0.055 + k * 0.071, 0.0225, 0.2 - k * 0.006), Vector3(0, 4, 90 + k))
						TP._part(root, ProcMesh.cyl(0.0205, 0.0205, 0.012 + 0.006 * k, 20), TP.mat(Color(0.36, 0.42, 0.47), 0.8), Vector3(-0.06 + k * 0.071, 0.0225, 0.2 - k * 0.006), Vector3(0, 4, 90 + k))
				"anvil":
					var seal := Node3D.new()  # the head office's stamp
					seal.position = Vector3(0.02, 0, 0.18)
					root.add_child(seal)
					seal.add_child(EggProps.mesh(RocketModel.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.03, 0.0), Vector2(0.032, 0.012), Vector2(0.012, 0.022), Vector2(0.01, 0.045), Vector2(0.021, 0.062), Vector2(0.02, 0.078), Vector2(0.0, 0.085)]), 30), TP.mat(Color(0.36, 0.17, 0.1), 0.35)))
		"ochre_half":
			var truck := Node3D.new()
			OchreHaulTruck.mount(truck, Transform3D.IDENTITY, "Truck")
			var h := put(root, truck, Vector3(0.17, -0.012, 0.12), -148.0, 0.27)
			h.rotation_degrees.z = 3.0
			for q: Array in [[0.1, 0.17, 0.12, 0.035], [0.27, 0.13, 0.12, 0.045], [0.18, 0.2, 0.13, 0.024]]:
				var d: MeshInstance3D = Nature.ground(q[2], float(q[2]) * 0.6, q[3], "sand_01", Color(0.95, 0.76, 0.54), int(float(q[0]) * 100.0))
				d.position = Vector3(q[0], 0, q[1])
				root.add_child(d)
		"ochre_restored":  # chalk on a piece of the pit wall
			var img := _blank(420, 330, Color(0.52, 0.33, 0.22), 0, 61)
			var chalk := Color(0.92, 0.9, 0.84)
			_stroke(img, [Vector2(210, 260), Vector2(206, 180), Vector2(212, 120)], 6.0, chalk, 0.95, 0.42)
			for s: float in [-1.0, 1.0]:
				_stroke(img, [Vector2(208, 170), Vector2(208 + s * 50, 122), Vector2(208 + s * 104, 116), Vector2(208 + s * 76, 160), Vector2(208, 172)], 6.0, chalk, 0.95, 0.42)
			_stroke(img, _ring(Vector2(210, 262), 110, PI * 1.05, PI * 1.95, 0.24), 6.0, chalk, 0.95, 0.42)
			_stroke(img, _ring(Vector2(348, 66), 24), 5.0, chalk, 0.95, 0.42)
			for k: int in 8:
				_stroke(img, [Vector2(348, 66) + Vector2.from_angle(TAU * k / 8.0) * 34, Vector2(348, 66) + Vector2.from_angle(TAU * k / 8.0) * 50], 4.0, chalk, 0.95, 0.42)
			for k: int in 5:  # one down, four to go
				_stroke(img, [Vector2(48 + k * 17, 44), Vector2(46 + k * 17, 84)], 4.0, chalk, 0.95 if k == 0 else 0.4, 0.42)
			_stroke(img, [Vector2(36, 72), Vector2(62, 54)], 4.0, chalk, 0.95, 0.42)
			var slab := Node3D.new()
			slab.transform = Transform3D(Basis(Vector3.UP, -0.24) * Basis(Vector3.RIGHT, -0.16), by + Vector3(0, 0.0, 0.03))
			root.add_child(slab)
			var rock := AssetLib.pbr_material("quarry_wall", 3.0, Color(0.85, 0.55, 0.38), true)
			rock.metallic_texture = null
			rock.metallic = 0.0
			_rbox(slab, Vector3(0.25, 0.2, 0.05), 0.012, rock, Vector3(0, 0.1, -0.026))
			_rbox(slab, Vector3(0.18, 0.05, 0.05), 0.012, rock, Vector3(0.025, 0.205, -0.03))
			_sheet(slab, img, func(t: float, u: float) -> Vector3: return Vector3(u * 0.236, 0.193 - t * 0.186, 0.0005), 2, 2)
			for k: int in 2:
				TP._part(root, ProcMesh.cyl(0.0065, 0.007, 0.045 - 0.015 * k, 14), TP.mat(chalk, 1.0), Vector3(0.08 + 0.06 * k, 0.007, 0.16 + 0.02 * k), Vector3(0, 30 - 70 * k, 90))
			_flowers(root, "flower_ursinia", [Vector3(0.05, 0, 0.13), Vector3(0.33, 0, 0.1)], 0.42)
		"tidewell_half":  # the harbour radio, and the mangroves
			put(root, TP.build("hand_radio"), by + Vector3(-0.02, 0, 0.06), -16.0, 0.27)
			for k: int in 3:
				_mangrove(root, Vector3(0.06 + 0.12 * k + 0.02 * (k % 2), 0, 0.2 - 0.025 * k), 0.085 + 0.02 * (k % 2), k * 70.0)
		"tidewell_restored":
			_bottle_letter(root, Vector3(0.13, 0, 0.16))
			for k: int in 4:
				_mangrove(root, Vector3(0.18 + 0.055 * k, 0, 0.0 - 0.02 * (k % 2)), 0.19 + 0.03 * (k % 2), k * 70.0)
		"rime_half":  # seedlings in somebody's coat
			_tray(root, Vector3(0.18, 0.024, 0.12), 0.85, 4)
			_coat(root, Vector3(0.18, 0, 0.12))
		"rime_restored":
			_tray(root, Vector3(0.17, 0.0, 0.14), 1.0, 8)
			var img := _blank(300, 230, Color(0.88, 0.84, 0.72), 2, 66)
			for k: int in 3:
				_scribble(img, 24, [270, 240, 150][k], 48 + k * 34, 13, Color(0.32, 0.32, 0.36), 90 + k, 1.5)
			_stroke(img, [Vector2(20, 140), Vector2(280, 138)], 1.0, Color(0.5, 0.48, 0.42), 0.6)
			_scribble(img, 24, 220, 180, 17, Color(0.1, 0.36, 0.72), 95, 2.6)
			_stroke(img, [Vector2(236, 176), Vector2(246, 190), Vector2(276, 152)], 4.0, Color(0.1, 0.5, 0.3))
			_propped(root, img, 0.15, Vector3(0.24, 0, 0.0), -18.0, 12.0, 0.03)
		"anvil_half":  # the counting machine gave up at 215, with leaves in it
			_counter(root, by + Vector3(-0.01, 0, 0.07))
			Nature._grow(root, Nature._leafy(Nature._variant("celandine_01", 2)), Vector3(0.31, 0, 0.09), 30.0, 0.62)
			Nature._grow(root, Nature._leafy(Nature._variant("celandine_01", 3)), Vector3(0.055, 0, 0.16), 150.0, 0.5)
			Nature._grow(root, Nature._leafy(Nature._variant("fern_02", 3)), Vector3(0.28, 0, 0.0), 10.0, 0.26)
		"anvil_restored":  # the clerk's ledger, shut, a flower in it
			_ledger(root, by + Vector3(-0.01, 0, 0.08))


static func _flowers(root: Node3D, model: String, at: Array, s: float) -> void:
	for k: int in at.size():
		Nature._grow(root, Nature._leafy(Nature._variant(model, 1 + k % 2)), at[k], k * 100.0, s)


## A young mangrove: arched roots, a stem and a crown of leaves.
static func _mangrove(root: Node3D, pos: Vector3, h: float, yaw: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw
	root.add_child(n)
	var bark := TP.mat(Color(0.36, 0.26, 0.19), 0.9)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		_tube(n, range(7).map(func(i: int) -> Vector3:
			var t: float = i / 6.0
			return Vector3(cos(a) * h * 0.24 * sqrt(t), h * 0.36 * (1.0 - t * t), sin(a) * h * 0.24 * sqrt(t))), h * 0.014, bark)
	_tube(n, [Vector3(0, h * 0.34, 0), Vector3(h * 0.02, h * 0.6, 0), Vector3(0, h * 0.86, h * 0.01)], h * 0.02, bark)
	for k: int in 15:
		var leaf := MeshInstance3D.new()
		leaf.mesh = _leaf()
		leaf.material_override = TP.mat([Color(0.2, 0.4, 0.16), Color(0.29, 0.5, 0.2), Color(0.38, 0.58, 0.24)][k % 3], 0.5)
		leaf.transform = Transform3D(Basis(Vector3.UP, k * 2.4) * Basis(Vector3.BACK, 0.15 + 0.05 * k) * Basis.from_scale(Vector3(0.32, 0.32, 0.38) * h * (1.1 - 0.03 * k)), Vector3(0, h * (0.58 + 0.021 * k), 0))
		n.add_child(leaf)


static func _bottle_letter(root: Node3D, pos: Vector3) -> void:
	var sand: MeshInstance3D = Nature.ground(0.16, 0.085, 0.022, "damp_sand", Color(0.95, 0.88, 0.76), 9)
	sand.position = pos
	root.add_child(sand)
	var n := Node3D.new()
	n.position = pos + Vector3(-0.09, 0.045, 0.0)
	n.rotation_degrees = Vector3(0, 12, -84)
	root.add_child(n)
	n.add_child(EggProps.mesh(RocketModel.lathe(PackedVector2Array([Vector2(0.0, 0.004), Vector2(0.03, 0.0), Vector2(0.034, 0.006), Vector2(0.034, 0.12), Vector2(0.028, 0.14), Vector2(0.0135, 0.158), Vector2(0.012, 0.192), Vector2(0.015, 0.194), Vector2(0.015, 0.202), Vector2(0.011, 0.203)]), 34), Mats.glass(Color(0.22, 0.5, 0.36, 0.42), 0.05)))
	TP._part(n, ProcMesh.cyl(0.0115, 0.0095, 0.026, 16), TP.mat(Color(0.62, 0.45, 0.28), 0.95), Vector3(0, 0.206, 0))
	TP._part(n, ProcMesh.cyl(0.017, 0.017, 0.1, 20), TP.mat(PAPER, 0.95), Vector3(0.006, 0.07, 0))
	TP._part(n, ProcMesh.cyl(0.0176, 0.0176, 0.006, 20), TP.mat(RUST, 0.9), Vector3(0.006, 0.07, 0))
	for k: int in 2:  # two small shells
		var shell := TP._part(root, ProcMesh.hemisphere(0.014, 16, 6), TP.mat(Color(0.84, 0.72, 0.62), 0.5), pos + Vector3(-0.1 + 0.19 * k, 0.004, 0.06), Vector3(0, 40 * k, 0))
		shell.scale = Vector3(1, 0.6, 0.8 + 0.3 * k)


## The greenhouse's seed tray: `n` seedlings of size `grown`.
static func _tray(root: Node3D, pos: Vector3, grown: float, n: int) -> void:
	var wood := DecorProps.wood(Color(0.5, 0.37, 0.25))
	var t := Node3D.new()
	t.position = pos
	t.rotation_degrees.y = -10.0
	root.add_child(t)
	_rbox(t, Vector3(0.22, 0.008, 0.12), 0.002, wood, Vector3(0, 0.006, 0))
	for z: float in [-0.058, 0.058]:
		_rbox(t, Vector3(0.23, 0.036, 0.008), 0.0025, wood, Vector3(0, 0.02, z))
	for x: float in [-0.111, 0.111]:
		_rbox(t, Vector3(0.008, 0.036, 0.112), 0.0025, wood, Vector3(x, 0.02, 0))
	_rbox(t, Vector3(0.214, 0.022, 0.108), 0.004, TP.mat(Color(0.2, 0.14, 0.1), 1.0), Vector3(0, 0.02, 0))
	for k: int in n:
		var cols: int = 4 if n > 4 else n
		var at := Vector3(-0.078 + (k % cols) * 0.156 / maxf(cols - 1, 1), 0.03, -0.025 + 0.05 * int(k / float(cols)) if n > 4 else 0.0)
		_sprout(t, at, (0.105 + 0.02 * sin(k * 2.1)) * lerpf(0.65, 1.0, grown), k * 47.0, false)


## Somebody's wool coat put round the tray: a ragged fall of cloth from the tray's rim to the table,
## its collar behind, its buttons down one side and a sleeve lying forward.
static func _coat(root: Node3D, pos: Vector3) -> void:
	var cloth := TP.mat(Color(0.27, 0.2, 0.15), 1.0)
	var inside := TP.mat(Color(0.5, 0.4, 0.27), 1.0)
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = -10.0
	root.add_child(n)
	var rim := func(a: float, out: float) -> Vector3:
		var c: float = cos(a)
		var s: float = sin(a)
		return Vector3(signf(c) * pow(absf(c), 0.42) * (0.118 + out), 0, signf(s) * pow(absf(s), 0.42) * (0.066 + out))
	for layer: int in 2:  # the lining shows over the rim, the wool falls outside it
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in 19:
			for k: int in 161:
				var a: float = TAU * k / 160.0
				var t: float = i / 18.0
				var fold: float = 0.55 * sin(a * 11.0 + sin(a * 3.0) * 2.0) + 0.45 * sin(a * 5.0 + 1.3)
				var reach: float = 0.034 + 0.03 * maxf(sin(a), 0.0) + 0.016 * sin(a * 3.0 + 1.0)
				var high: float = 0.074 + 0.012 * maxf(-sin(a), 0.0) * 2.0 + 0.004 * sin(a * 7.0)
				var p: Vector3
				if layer == 1:
					p = rim.call(a, 0.004 + reach * pow(t, 1.7) + 0.007 * fold * t)
					p.y = maxf(0.0035, high * (1.0 - pow(t, 1.35)) * (1.0 + 0.1 * fold * t)) if i < 18 else 0.0
				else:
					p = rim.call(a, 0.006 - 0.02 * sin(t * PI * 0.5) + 0.001 * fold)
					p.y = high + 0.007 * sin(t * PI) - 0.034 * t
				st.set_uv(Vector2(k / 16.0, t))
				st.add_vertex(p)
		for i: int in 18:
			for k: int in 160:
				var q: int = i * 161 + k
				for v: int in ([q, q + 161, q + 1, q + 1, q + 161, q + 162] if layer == 0 else [q, q + 1, q + 161, q + 1, q + 162, q + 161]):
					st.add_index(v)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := (cloth if layer == 1 else inside).duplicate() as StandardMaterial3D
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		n.add_child(mi)
	var arm: Array = [Vector3(0.1, 0.035, 0.085), Vector3(0.092, 0.023, 0.115), Vector3(0.066, 0.018, 0.138), Vector3(0.03, 0.017, 0.15), Vector3(-0.012, 0.0165, 0.152), Vector3(-0.05, 0.016, 0.144)]
	for k: int in 46:  # so close together that they make one sleeve
		var t: float = k / 45.0 * (arm.size() - 1)
		var i: int = mini(int(t), arm.size() - 2)
		TP._part(n, ProcMesh.sphere(1.0, 20, 10), cloth, (arm[i] as Vector3).lerp(arm[i + 1], t - i)).scale = Vector3(0.0185, 0.0165, 0.02) * (1.0 + 0.05 * sin(k * 0.9))
	TP._part(n, ProcMesh.cyl(0.0165, 0.0165, 0.004, 24), inside, Vector3(-0.079, 0.0168, 0.1355), Vector3(0, -16, 90))
	for k: int in 3:
		var a: float = PI * 0.62 + k * 0.17
		var at: Vector3 = rim.call(a, 0.02 + 0.006 * k)
		TP._part(n, ProcMesh.cyl(0.0068, 0.0068, 0.004, 16), TP.mat(Color(0.6, 0.45, 0.25), 0.4), at + Vector3(0, 0.052 - 0.004 * k, 0.012), Vector3(48, 0, 0))


static func _counter(root: Node3D, pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = -14.0
	root.add_child(n)
	var shell := Mats.worn_paint(Color(0.34, 0.36, 0.36), 0.82, 0.4, 31.0, 0.6)
	_rbox(n, Vector3(0.2, 0.1, 0.12), 0.016, shell, Vector3(0, 0.056, 0))
	_rbox(n, Vector3(0.212, 0.014, 0.132), 0.005, Mats.metal("dark_steel"), Vector3(0, 0.008, 0))
	_rbox(n, Vector3(0.15, 0.05, 0.008), 0.003, TP.mat(Color(0.06, 0.06, 0.065), 0.5), Vector3(-0.012, 0.066, 0.0595))
	for k: int in 4:  # 0 2 1 5 on its drums
		var img := _blank(48, 64, Color(0.86, 0.83, 0.74), 0, 5 + k)
		var ink := Color(0.1, 0.1, 0.12) if k < 3 else RUST
		match k:
			0: _stroke(img, _ring(Vector2(24, 32), 17, 0, TAU, 1.25), 3.0, ink)
			1: _stroke(img, _ring(Vector2(24, 22), 12, PI, TAU + 0.5) + [Vector2(12, 52), Vector2(38, 52)], 3.0, ink)
			2: _stroke(img, [Vector2(16, 20), Vector2(26, 11), Vector2(26, 53)], 3.0, ink)
			3: _stroke(img, [Vector2(36, 11), Vector2(15, 11), Vector2(14, 29)] + _ring(Vector2(23, 39), 13, -PI * 0.65, PI * 0.8), 3.0, ink)
		_sheet(n, img, func(t: float, u: float) -> Vector3: return Vector3(-0.066 + k * 0.036 + u * 0.031, 0.066 + 0.019 * cos(t * PI), 0.0615 + 0.007 * sin(t * PI)), 12, 2)
	TP._part(n, ProcMesh.cyl(0.016, 0.018, 0.014, 24), TP.mat(TP.ORANGE.darkened(0.15), 0.5), Vector3(-0.05, 0.111, 0))
	n.add_child(EggProps.strut(Vector3(0.1, 0.055, 0), Vector3(0.122, 0.055, 0), 0.006, Mats.metal("steel")))
	n.add_child(EggProps.strut(Vector3(0.12, 0.055, 0), Vector3(0.126, 0.12, 0.012), 0.005, Mats.metal("steel")))
	TP._part(n, ProcMesh.sphere(0.012, 16, 8), TP.mat(Color(0.08, 0.08, 0.085), 0.4), Vector3(0.127, 0.128, 0.013))
	_sprout(n, Vector3(0.045, 0.1, -0.01), 0.1, 30.0, false)  # out of the top slot
	_rbox(n, Vector3(0.05, 0.003, 0.02), 0.001, TP.mat(Color(0.05, 0.05, 0.05), 0.9), Vector3(0.045, 0.106, -0.01))


static func _ledger(root: Node3D, pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = -20.0
	root.add_child(n)
	var cloth := TP.mat(Color(0.2, 0.28, 0.24), 0.85)
	var hide := TP.mat(Color(0.4, 0.22, 0.13), 0.65)
	_rbox(n, Vector3(0.2, 0.006, 0.25), 0.002, cloth, Vector3(0, 0.004, 0))
	_rbox(n, Vector3(0.186, 0.036, 0.236), 0.003, TP.mat(PAPER.darkened(0.08), 0.95), Vector3(0.003, 0.025, 0))
	for k: int in 6:
		_rbox(n, Vector3(0.1865, 0.0008, 0.2365), 0.0002, TP.mat(PAPER.darkened(0.3), 1.0), Vector3(0.003, 0.012 + k * 0.005, 0))
	_rbox(n, Vector3(0.2, 0.006, 0.25), 0.002, cloth, Vector3(0, 0.046, 0))
	_rbox(n, Vector3(0.018, 0.049, 0.252), 0.008, hide, Vector3(-0.098, 0.025, 0))
	for z: float in [-1.0, 1.0]:
		_rbox(n, Vector3(0.036, 0.0075, 0.036), 0.002, hide, Vector3(0.0835, 0.0465, z * 0.1085))
	_rbox(n, Vector3(0.085, 0.002, 0.05), 0.0008, TP.mat(PAPER, 0.9), Vector3(0.005, 0.05, -0.045))
	for k: int in 2:
		n.add_child(EggProps.strut(Vector3(-0.025, 0.0515, -0.055 + k * 0.016), Vector3(0.035 - 0.012 * k, 0.0515, -0.054 + k * 0.016), 0.0009, TP.mat(INK, 0.9)))
	# a flower kept between the pages, its stem out of the side; another laid on top
	n.add_child(EggProps.strut(Vector3(0.09, 0.03, 0.04), Vector3(0.14, 0.022, 0.058), 0.0016, TP.mat(Color(0.32, 0.45, 0.2), 0.8)))
	for f: Array in [[Vector3(0.146, 0.021, 0.06), 0.017], [Vector3(-0.005, 0.054, 0.045), 0.024]]:
		for k: int in 9:
			var petal := MeshInstance3D.new()
			petal.mesh = _leaf()
			petal.material_override = TP.mat(Color(0.9, 0.62, 0.16), 0.7)
			petal.transform = Transform3D(Basis(Vector3.UP, TAU * k / 9.0) * Basis.from_scale(Vector3.ONE * float(f[1])), f[0])
			n.add_child(petal)
		TP._part(n, ProcMesh.sphere(float(f[1]) * 0.28, 14, 7), TP.mat(Color(0.36, 0.2, 0.08), 0.9), (f[0] as Vector3) + Vector3.UP * 0.001)
	n.add_child(EggProps.strut(Vector3(-0.005, 0.052, 0.045), Vector3(0.055, 0.051, 0.1), 0.0018, TP.mat(Color(0.32, 0.45, 0.2), 0.8)))
	_flowers(root, "flower_gazania", [pos + Vector3(0.13, 0, -0.02)], 0.75)
	_flowers(root, "celandine_01", [pos + Vector3(-0.13, 0, 0.09)], 0.55)
	Nature._grow(root, Nature._leafy(Nature._variant("fern_02", 3)), pos + Vector3(0.1, 0, -0.1), 40.0, 0.3)


# --- Out in space ---------------------------------------------------------------------------------

## Stars behind everything. Over 60 m wide, so the framing leaves it out.
static func _stars(root: Node3D, z: float, seed_: int) -> void:
	var img := Image.create(1024, 1024, false, Image.FORMAT_RGB8)
	var nz := FastNoiseLite.new()
	nz.seed = seed_
	nz.frequency = 0.0045
	nz.fractal_octaves = 5
	nz.frequency = 0.018
	var cloud: Image = nz.get_seamless_image(256, 256)
	for y: int in 256:
		for x: int in 256:
			var v: float = clampf(cloud.get_pixel(x, y).r * 1.7 - 0.6, 0.0, 1.0)
			img.fill_rect(Rect2i(x * 4, y * 4, 4, 4), Color(0.035, 0.045, 0.075).lerp(Color(0.13, 0.15, 0.24), v * v))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for k: int in 1500:
		var c: float = pow(rng.randf(), 5.0)
		_dot(img, Vector2(rng.randf(), rng.randf()) * 1024, 0.35 + c * 1.5, Color(0.75, 0.85, 1.0).lerp(Color(1.0, 0.86, 0.66), rng.randf()), 0.3 + 0.7 * c)
	var q := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 64.0
	q.mesh = quad
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_scale = Vector3.ONE * 64.0 / (absf(z) * 1.6)
	m.texture_repeat = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA  # drawn after the studio's floor, which would cut the sky in half
	m.render_priority = 1
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var all: Array = [g.material_override]
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			for s: int in (g as MeshInstance3D).mesh.get_surface_count():
				all.append_array([(g as MeshInstance3D).get_surface_override_material(s), (g as MeshInstance3D).mesh.surface_get_material(s)])
		for x: Material in all:
			while x != null:
				x.render_priority = maxi(x.render_priority, 2)
				x = x.next_pass
	q.material_override = m
	q.position.z = z
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(q)


static func _glow(parent: Node3D, pos: Vector3, size: float, col: Color, a: float) -> void:
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	halo.mesh = q
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.width = 256
	t.height = 256
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.gradient = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = t
	m.albedo_color = Color(col.r, col.g, col.b, a)
	halo.material_override = m
	halo.position = pos
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(halo)


## A star: its face mottled and darker to the edge, and its glow round it.
static func _sun(root: Node3D, pos: Vector3, r: float, col: Color, deep: Color) -> void:
	var nz := FastNoiseLite.new()
	nz.frequency = 5.0
	nz.fractal_octaves = 4
	var img := Image.create(512, 256, false, Image.FORMAT_RGB8)
	for y: int in 256:
		var lat: float = PI * (y + 0.5) / 256.0
		for x: int in 512:
			var lon: float = TAU * x / 512.0
			var p := Vector3(sin(lat) * sin(lon), cos(lat), sin(lat) * cos(lon))
			var edge: float = pow(clampf(p.z, 0.0, 1.0), 0.45)
			img.set_pixel(x, y, deep.lerp(col, clampf(edge * (0.8 + 0.55 * nz.get_noise_3dv(p)), 0.0, 1.0)))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = ImageTexture.create_from_image(img)
	var core := TP._part(root, ProcMesh.sphere(r, 64, 32), m, pos)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow(root, pos + Vector3(0, 0, -r * 0.2), r * 7.0, deep.lerp(col, 0.35), 0.9)


## The ark that keeps the promise, over the planet it left.
static func _charter(root: Node3D) -> void:
	var ark := CradleShip.new()
	ark.scale = Vector3.ONE * 0.05
	ark.rotation_degrees = Vector3(4, 124, 3)
	root.add_child(ark)
	_globe(root, "verdance", 0.0, 0.72, Vector3(0.95, -0.5, -1.7))
	_stars(root, -9.0, 3)


## Five worlds under their trash.
static func _buried_worlds(root: Node3D) -> void:
	for q: Array in [["verdance", 0.62, Vector3(0, -0.06, 0.4)], ["ochre", 0.4, Vector3(-1.02, 0.36, -0.2)], ["anvil", 0.52, Vector3(1.08, 0.34, -0.5)], ["tidewell", 0.36, Vector3(-0.78, -0.56, 0.1)], ["rime", 0.33, Vector3(0.88, -0.56, 0.2)]]:
		_globe(root, q[0], 0.0, q[1], q[2])
	_stars(root, -9.0, 5)


## Hearth and Ember, and a world that sees them both.
static func _binary_suns(root: Node3D) -> void:
	_sun(root, Vector3(-0.42, 0.1, -0.6), 0.5, Color(1.0, 0.93, 0.74), Color(0.98, 0.66, 0.3))
	_sun(root, Vector3(0.72, 0.42, -0.9), 0.19, Color(1.0, 0.6, 0.28), Color(0.85, 0.26, 0.08))
	_globe(root, "ochre", 0.4, 0.24, Vector3(0.62, -0.42, 0.7), false, Vector3(-0.8, 0.5, 0.35))
	_globe(root, "rime", 0.4, 0.1, Vector3(-1.02, -0.5, 0.3), false, Vector3(0.6, 0.6, 0.4))
	_stars(root, -9.0, 8)


## Up out of the shadow of Verdance: six small lights below, two suns ahead.
static func _first_orbit(root: Node3D) -> void:
	var g := _globe(root, "verdance", 0.12, 1.05, Vector3(-0.3, -0.5, -0.6), false, Vector3(0.86, 0.62, -0.28))
	for k: int in 6:
		var a := Vector3([-0.42, -0.2, 0.02, -0.5, -0.12, 0.2][k], [0.42, 0.2, 0.44, 0.08, -0.04, 0.16][k], 0.0)
		a.z = sqrt(1.0 - a.length_squared())
		TP._part(root, ProcMesh.sphere(0.012, 12, 6), Mats.lamp(Color(1.0, 0.7, 0.32), 1.6), g.position + a * 1.055)
		_glow(root, g.position + a * 1.075, 0.2, Color(1.0, 0.6, 0.24), 0.95)
	_sun(root, Vector3(1.1, 0.5, -1.4), 0.17, Color(1.0, 0.93, 0.74), Color(0.98, 0.66, 0.3))
	_sun(root, Vector3(1.5, 0.3, -1.5), 0.08, Color(1.0, 0.6, 0.28), Color(0.85, 0.26, 0.08))
	var ship := ShipModel.for_display(5, 1.0)
	ship.scale = Vector3.ONE * 0.085
	ship.rotation_degrees = Vector3(-14, 52, 12)
	ship.position = Vector3(0.42, -0.38, 0.9)
	root.add_child(ship)
	_stars(root, -9.0, 11)


## The Wend at night: every window on the bank, and every one again in the water, upside down.
static func _river_lights(root: Node3D) -> void:
	var lit: Array = [Color(1.0, 0.66, 0.28), Color(1.0, 0.78, 0.44), Color(0.95, 0.5, 0.2), Color(1.0, 0.72, 0.36)].map(func(c: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		return m)
	var walls: Array = [Color(0.055, 0.06, 0.085), Color(0.08, 0.062, 0.06), Color(0.065, 0.075, 0.08)].map(func(c: Color) -> Material: return TP.mat(c, 0.9))
	var tiles := TP.mat(Color(0.03, 0.032, 0.045), 0.85)
	for flip: float in [1.0, -1.08]:  # the water draws them a little longer
		var rng := RandomNumberGenerator.new()
		rng.seed = 23
		var bank := Node3D.new()
		bank.scale.y = flip
		root.add_child(bank)
		for row: int in 2:
			var x: float = -1.75 - row * 0.2
			while x < 1.75:
				var w: float = rng.randf_range(0.24, 0.4)
				var h: float = rng.randf_range(0.26, 0.5) + row * 0.22
				var z: float = -0.75 - row * 0.5
				_rbox(bank, Vector3(w, h, 0.34), 0.008, walls[rng.randi() % 3], Vector3(x + w * 0.5, 0.05 + h * 0.5, z))
				var gable := MeshInstance3D.new()
				var prism := PrismMesh.new()
				prism.size = Vector3(w * 1.12, w * rng.randf_range(0.4, 0.62), 0.38)
				gable.mesh = prism
				gable.material_override = tiles
				gable.position = Vector3(x + w * 0.5, 0.05 + h + prism.size.y * 0.5, z)
				bank.add_child(gable)
				_rbox(bank, Vector3(0.035, 0.12, 0.035), 0.004, walls[1], Vector3(x + w * 0.76, 0.05 + h + prism.size.y * 0.75, z))
				var cols: int = 3 if w > 0.32 else 2
				for f: int in int((h - 0.04) / 0.125):
					for c: int in cols:
						var at := Vector3(x + w * (c + 0.75) / (cols + 0.5), 0.13 + f * 0.125, z + 0.171)
						_rbox(bank, Vector3(0.044, 0.062, 0.004), 0.001, lit[rng.randi() % 4], at)
						_rbox(bank, Vector3(0.0035, 0.062, 0.006), 0.001, tiles, at)
						_rbox(bank, Vector3(0.044, 0.0035, 0.006), 0.001, tiles, at + Vector3(0, 0.008, 0))
				x += w + rng.randf_range(0.0, 0.05)
		_rbox(bank, Vector3(3.9, 0.05, 1.2), 0.008, TP.mat(Color(0.05, 0.05, 0.06), 0.95), Vector3(0, 0.025, -1.05))
		for k: int in 8:  # lamps along the quay
			var at := Vector3(-1.55 + k * 0.44, 0.05, -0.5)
			bank.add_child(EggProps.strut(at, at + Vector3.UP * 0.17, 0.005, tiles))
			TP._part(bank, ProcMesh.sphere(0.016, 14, 7), lit[1], at + Vector3.UP * 0.18)
			_glow(bank, at + Vector3(0, 0.18, 0.02), 0.26, Color(1.0, 0.66, 0.32), 0.75 if flip > 0.0 else 0.4)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(64, 64)  # too wide to count for the framing
	water.mesh = plane
	water.position = Vector3(0, 0.002, 0)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.01, 0.03, 0.06, 0.42)
	m.roughness = 0.6
	m.metallic_specular = 0.0
	water.material_override = m
	root.add_child(water)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.016, 0.024, 0.045)
	for k: int in 260:  # ripples cut the lights into strokes
		var z: float = -0.4 + 3.2 * pow(rng.randf(), 1.5)
		TP._part(root, ProcMesh.sphere(0.5, 16, 4), dark, Vector3(rng.randf_range(-1.7, 1.7), 0.006, z)).scale = Vector3(rng.randf_range(0.08, 0.34), 0.0006, 0.01 + 0.012 * maxf(z, 0.0))
	_stars(root, -7.0, 14)


## One seed in a bed with a yellow fence. The rocket built from five worlds waits behind it.
static func _homecoming(root: Node3D) -> void:
	var ship := ShipModel.for_display(5)
	ship.scale = Vector3.ONE * 0.15
	ship.rotation_degrees.y = -62.0
	ship.position = Vector3(-0.1, 0, -0.62)
	root.add_child(ship)
	var bed := Node3D.new()
	bed.position = Vector3(0.1, 0, 0.35)
	root.add_child(bed)
	var yellow := Mats.worn_paint(Color(0.86, 0.62, 0.14), 0.93, 0.05, 6.0, 0.3)
	var w: float = 0.86
	var d: float = 0.6
	for s: float in [-1.0, 1.0]:
		for y: float in [0.05, 0.105]:
			_rbox(bed, Vector3(w, 0.022, 0.012), 0.004, yellow, Vector3(0, y, s * d * 0.5))
			_rbox(bed, Vector3(0.012, 0.022, d), 0.004, yellow, Vector3(s * w * 0.5, y, 0))
		for k: int in 10:
			_picket(bed, Vector3(-w * 0.5 + 0.045 + k * (w - 0.09) / 9.0, 0, s * (d * 0.5 + 0.011)), 0.0, yellow, k)
		for k: int in 7:
			_picket(bed, Vector3(s * (w * 0.5 + 0.011), 0, -d * 0.5 + 0.045 + k * (d - 0.09) / 6.0), 90.0, yellow, k + 4)
	bed.add_child(Nature.ground(w * 0.49, d * 0.48, 0.1, "farm_soil", Color(0.62, 0.5, 0.4), 8))
	Nature.crumbs(bed, w * 0.46, d * 0.44, 0.1, 0.022, 26, Color(0.3, 0.21, 0.15))
	_sprout(bed, Vector3(0, 0.09, 0.02), 0.3, 25.0, false)
	for k: int in 7:
		Nature.tuft(root, Vector3(-0.62 + k * 0.23, 0, 0.72 + 0.05 * (k % 2) - (0.42 if k in [0, 6] else 0.0)), 0.6, k + 3)


static func _picket(bed: Node3D, pos: Vector3, yaw: float, m: Material, k: int) -> void:
	var h: float = 0.135 + 0.006 * sin(k * 2.7)
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = Vector3(0, yaw, 1.4 * sin(k * 1.9))
	bed.add_child(n)
	_rbox(n, Vector3(0.042, h, 0.01), 0.003, m, Vector3(0, h * 0.5, 0))
	var tip := TP._part(n, ProcMesh.cyl(0.0, 0.0297, 0.028, 4), m, Vector3(0, h + 0.012, 0), Vector3(0, 45, 0))
	tip.scale = Vector3(1, 1, 1)
	tip.basis = Basis.from_scale(Vector3(1, 1, 0.24)) * Basis(Vector3.UP, PI * 0.25)


# --- The first look -------------------------------------------------------------------------------

## The Telescope with its dome open and the tube run out (automation/telescope.gd _pose).
static func _observatory(root: Node3D) -> void:
	TelescopeModel.body(root)
	var dome := Node3D.new()
	dome.position = TelescopeModel.DOME_AT
	dome.rotation.y = 0.2
	root.add_child(dome)
	TelescopeModel.ring(dome)
	for s: float in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position.x = s * (TelescopeModel.HINGE_X + 0.32)
		hinge.rotation.z = -s * deg_to_rad(16.0)
		dome.add_child(hinge)
		TelescopeModel.shell(hinge, s > 0.0)
	var up: Vector3 = TelescopeModel.PIVOT_AT + Vector3.UP * 0.35
	var lift := Node3D.new()
	lift.position = up
	root.add_child(lift)
	TelescopeModel.lift(lift)
	var tube := Node3D.new()
	tube.position = up
	tube.rotation.x = deg_to_rad(57.0)
	root.add_child(tube)
	TelescopeModel.tube(tube)
	for k: int in 7:
		var a: float = 0.2 + k * 0.55
		Nature.tuft(root, Vector3(cos(a) * 2.15, 0, sin(a) * 2.15), 1.9, k)


# --- The Museum's sets ----------------------------------------------------------------------------

## A low stand of two steps, its front at z 0.25.
static func _steps(root: Node3D, w: float) -> void:
	var m := DecorProps.paint(MuseumHall.GRAPHITE, 0.6)
	_rbox(root, Vector3(w, 0.05, 0.56), 0.012, m, Vector3(0, 0.025, 0))
	_rbox(root, Vector3(w * 0.92, 0.12, 0.26), 0.012, m, Vector3(0, 0.1, -0.14))


static func _exhibit(root: Node3D, id: String) -> void:
	var low: float = 0.05
	var high: float = 0.16
	match str(Museum.exhibit(id)["kind"]):
		"eggs":
			_steps(root, 0.95)
			put(root, EggProps.build("cairn"), Vector3(-0.31, high, -0.14), 10.0, 0.26)
			put(root, EggProps.build("gnome", 3), Vector3(-0.03, high, -0.14), 8.0, 0.3)
			put(root, EggProps.build("jukebox"), Vector3(0.27, high, -0.14), -18.0, 0.33)
			put(root, EggProps.build("snail"), Vector3(-0.3, low, 0.14), 40.0, 0.18)
			put(root, EggProps.build("duck"), Vector3(-0.02, low, 0.14), 20.0, 0.17)
			put(root, EggProps.build("bottle"), Vector3(0.27, low, 0.14), -14.0, 0.24)
		"trinkets":
			_steps(root, 0.95)
			put(root, TP.build("lumi_star_chart"), Vector3(-0.29, high, -0.14), 14.0, 0.27)
			put(root, TP.build("capsule_tiny_cactus"), Vector3(-0.01, high, -0.14), 0.0, 0.27)
			put(root, TP.build("tin_robot"), Vector3(0.27, high, -0.14), -16.0, 0.28)
			put(root, TP.build("brass_compass"), Vector3(-0.31, low, 0.15), 22.0, 0.19)
			put(root, TP.build("capsule_rubber_frog"), Vector3(-0.02, low, 0.16), 8.0, 0.18)
			put(root, TP.build("capsule_moon_rock"), Vector3(0.26, low, 0.15), -20.0, 0.18)
		"shards":
			_steps(root, 0.95)
			for q: Array in [["poster", Vector3(-0.28, high, -0.14), 10.0, 0.36], ["back_soon", Vector3(0.07, high, -0.14), 0.0, 0.29], ["gardener_list", Vector3(0.34, high, -0.14), -12.0, 0.27],
				["kid_drawing", Vector3(-0.23, low, 0.13), 10.0, 0.25], ["voicemail", Vector3(0.09, low, 0.14), -6.0, 0.22], ["maint_log", Vector3(0.35, low, 0.14), -14.0, 0.22]]:
				var one := Node3D.new()
				_shard(one, q[0])
				put(root, one, q[1], q[2], q[3])
		"things":
			_steps(root, 0.95)
			var some: Array[String] = Museum.thing_ids(str(Museum.exhibit(id)["planet"]))
			for i: int in mini(5, some.size()):
				var back: bool = i < 2
				put(root, TP.build(some[i]), Vector3((i - 0.5) * 0.46 if back else (i - 3) * 0.32, high if back else low, -0.14 if back else 0.15), 10.0 - 9.0 * (i % 3), 0.3 if back else 0.2)
		"visions":
			var m := Museum.new()
			for q: Array in [[Vector3(-0.1, 0, 0.0), 16.0, 0.62], [Vector3(0.46, 0, -0.22), -22.0, 0.46]]:
				put(root, m._piece({"id": "visions", "kind": "visions"}, Vector2i(1, 1)), q[0], q[1], q[2])
			m.free()
			Nature.dim(put(root, EggProps.build("tv"), Vector3(-0.68, 0, -0.35), 28.0, 0.62), 0.72, 0.3)
		"ferry":
			_steps(root, 0.95)
			var at: Array = [[Vector3(-0.27, low, 0.14), 24.0, 0.25], [Vector3(0.24, low, 0.13), -16.0, 0.27], [Vector3(-0.17, high, -0.14), 12.0, 0.33], [Vector3(0.2, high, -0.15), -10.0, 0.28]]
			for i: int in 4:
				var stand: Node3D = FieldRelics.model(str(FieldRelics.catalog()[i]["id"]))
				var item: Node3D = stand.get_node("Lens")
				stand.remove_child(item)
				stand.free()
				item.transform = Transform3D.IDENTITY
				Nature.dim(put(root, item, at[i][0], at[i][1], at[i][2]), 0.85, 0.25)
		"cds":
			var wood := DecorProps.wood(Color(0.2, 0.14, 0.1))
			_rbox(root, Vector3(1.0, 0.03, 0.42), 0.008, wood, Vector3(0, 0.015, 0))
			_rbox(root, Vector3(1.0, 0.42, 0.025), 0.008, wood, Vector3(0, 0.23, -0.19))
			_rbox(root, Vector3(0.94, 0.018, 0.02), 0.005, wood, Vector3(0, 0.038, -0.02))
			var ids: Array[String] = Museum.cd_ids()
			for i: int in 6:
				var s := MeshInstance3D.new()
				s.mesh = MuseumSmall.record(ids[(i * 7) % ids.size()], true).mesh()
				s.transform = Transform3D(Basis(Vector3.RIGHT, -0.32 - 0.02 * (i % 2)) * Basis.from_scale(Vector3.ONE), Vector3(-0.32 + (i % 3) * 0.32 + 0.035 * int(i / 3.0), 0.176 + 0.008 * int(i / 3.0), -0.078 - 0.034 * int(i / 3.0)))
				root.add_child(s)
				Nature.dim(s, 0.46)
			Nature.dim(put(root, CdFinds.build_cd(false, true), Vector3(-0.2, 0.03, 0.105), 18.0, 0.27), 0.7)
			Nature.dim(put(root, CdFinds.build_cd(), Vector3(0.17, 0.03, 0.115), -24.0, 0.24), 0.7)
