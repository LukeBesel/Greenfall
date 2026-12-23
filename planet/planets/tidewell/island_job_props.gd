extends RefCounted
## What stands at the spots of the islands' own jobs (island_jobs.gd), before and after the work.
## y = 0 is the ground. Built with the art kit, like the bases (sites.gd, tide_props.gd).

const LIVE_CORAL: Array[String] = ["paint:#f2785a", "paint:#ffb347", "paint:#c46bd6", "paint:#4fc3b0", "paint:#f25c8a", "paint:#ffd166"]
const BLEACHED: Array[String] = ["paint:#e9e3d3", "paint:#d8d0bf"]
const KELP: Array[String] = ["paint:#6b6a2a", "paint:#7d7226", "paint:#55602a", "paint:#8c7a2e"]
const TIMBER := "paint:#8f6a47"
const TIMBER_DARK := "paint:#664a33"
const ROPE := "paint:#a08a60"
const LAMP_GLOW := Color(1.0, 0.78, 0.45)
const NET_R: float = 1.7


## The spot as it looks with the work done or still to do. index keeps each spot's shape its own.
static func spot(kind: String, index: int, done: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5100 + index * 17, {}, "restored" if done else "broken")
	match kind:
		"nets":
			_coral(b, index, done)
			if not done:
				root.add_child(_net())
		"lamps":
			_lamp(b, done)
			if done:
				root.add_child(_light())
		"pages":
			_bottle(b, done)
		"freight":
			if not done:
				_crate(b, Transform3D(Basis(Vector3.UP, index * 1.3), Vector3.ZERO), index)
		"kelp":
			_kelp_line(b, index, done)
	_commit(root, b)
	return root


## Where things are taken to or fetched from: a pallet for the ferry's crates, a tub of cuttings.
static func dock(kind: String, crates: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5099, {}, "restored")
	if kind == "freight":
		for k: int in 5:
			b.box(TIMBER, Vector3(0.34, 0.05, 2.4), KitMesh.xf(Vector3(-0.96 + k * 0.48, 0.16, 0)), 0.01)
		for z: float in [-1.0, 0.0, 1.0]:
			b.box(TIMBER_DARK, Vector3(2.3, 0.13, 0.14), KitMesh.xf(Vector3(0, 0.07, z)), 0.01)
		for k: int in crates:
			var layer: int = k / 4
			var at := Vector3(-0.55 + (k % 2) * 1.1, 0.19 + layer * 0.86, -0.55 + (k / 2 % 2) * 1.1)
			_crate(b, Transform3D(Basis(Vector3.UP, 0.12 * sin(k * 2.7)), at), k)
	else:
		b.box(TIMBER, Vector3(2.2, 0.62, 1.0), KitMesh.xf(Vector3(0, 0.31, 0)), 0.03)
		b.box("paint:#2e5a5c", Vector3(2.0, 0.04, 0.8), KitMesh.xf(Vector3(0, 0.63, 0)), 0.01)
		for x: float in [-0.9, 0.0, 0.9]:
			b.box(TIMBER_DARK, Vector3(0.1, 0.7, 1.08), KitMesh.xf(Vector3(x, 0.35, 0)), 0.01)
		for k: int in 12:
			_blade(b, Vector3(-0.8 + (k % 6) * 0.32, 0.62, -0.2 + (k / 6) * 0.4), 0.5 + 0.2 * sin(k * 1.9), k)
	_commit(root, b)
	return root


## What Lumi carries over his head: a crate, or a bundle of cuttings for each bed he can still plant.
static func load_of(kind: String, count: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5098, {}, "restored")
	if kind == "freight":
		_crate(b, Transform3D(Basis.from_scale(Vector3.ONE * 0.8), Vector3.ZERO), 0)
	else:
		for k: int in count:
			for j: int in 3:
				_blade(b, Vector3((k - (count - 1) * 0.5) * 0.3 + (j - 1) * 0.07, 0.0, (j - 1) * 0.08), 0.55, k * 3 + j)
	_commit(root, b)
	return root


static func _commit(root: Node3D, b: KitMesh.Builder) -> void:
	if b.surface_count() == 0:
		return
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = 170.0
	root.add_child(mesh)


static func _coral(b: KitMesh.Builder, index: int, alive: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + index  # the same head before and after
	var main: String = LIVE_CORAL[index % LIVE_CORAL.size()] if alive else BLEACHED[0]
	var second: String = LIVE_CORAL[(index * 3 + 1) % LIVE_CORAL.size()] if alive else BLEACHED[1]
	b.add(second, KitMesh.pebble(index % 4), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.15, 0.4, 0.95)), Vector3(0, 0.12, 0)))
	b.add(main, KitMesh.pebble((index + 1) % 4), Transform3D(Basis().scaled(Vector3(0.5, 0.42, 0.5)), Vector3(0.45, 0.5, -0.3)))
	for k: int in 4:
		var foot := Vector3(rng.randf_range(-0.7, 0.4), 0.35, rng.randf_range(-0.5, 0.6))
		_branch(b, foot, Vector3(rng.randf_range(-0.4, 0.4), 1.0, rng.randf_range(-0.4, 0.4)).normalized(), 0.45, 0.075, 2, rng, main)
	for k: int in 3:
		var tube := Vector3(rng.randf_range(-0.9, 0.9), 0.1, rng.randf_range(-0.8, 0.8))
		b.cyl(second, 0.09, rng.randf_range(0.4, 0.8), Transform3D(Basis(Vector3.FORWARD, rng.randf_range(-0.25, 0.25)), tube), 0.03, 10)


static func _branch(b: KitMesh.Builder, from: Vector3, dir: Vector3, length: float, r: float, depth: int, rng: RandomNumberGenerator, key: String) -> void:
	var tip: Vector3 = from + dir * length
	b.rod(key, from, tip, r, 6)
	b.add(key, KitMesh.pebble(depth), Transform3D(Basis().scaled(Vector3.ONE * r * 1.15), tip))
	if depth == 0:
		return
	for k: int in 2:
		var next: Vector3 = (dir + Vector3(rng.randf_range(-0.7, 0.7), 0.3, rng.randf_range(-0.7, 0.7))).normalized()
		_branch(b, tip, next, length * 0.72, r * 0.78, depth - 1, rng, key)


## The ghost net over a coral head: a sagging dome of the sea's own net shader. Named, so that the
## job can lift it off.
static func _net() -> MeshInstance3D:
	const RINGS: int = 7
	const SIDES: int = 20
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in RINGS + 1:
		var out: float = float(ring) / RINGS
		for k: int in SIDES:
			var a: float = TAU * k / SIDES
			var sag: float = 1.0 + 0.1 * sin(a * 3.0 + 0.7) * out
			st.set_uv(Vector2(0.5 + cos(a) * out * 0.42, 0.5 + sin(a) * out * 0.42))
			st.add_vertex(Vector3(cos(a) * out * NET_R * sag, 1.55 * (1.0 - out * out) * (1.0 + 0.12 * sin(a * 4.0)) + 0.04, sin(a) * out * NET_R * sag))
	for ring: int in RINGS:
		for k: int in SIDES:
			var a0: int = ring * SIDES + k
			var a1: int = ring * SIDES + (k + 1) % SIDES
			for v: int in [a0, a1, a0 + SIDES, a1, a1 + SIDES, a0 + SIDES]:
				st.add_index(v)
	st.generate_normals()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://planet/planets/tidewell/net.gdshader")
	var net := MeshInstance3D.new()
	net.name = "Net"
	net.mesh = st.commit()
	net.material_override = mat
	net.visibility_range_end = 170.0
	return net


static func _lamp(b: KitMesh.Builder, lit: bool) -> void:
	b.cyl("paint:#8c8478", 0.42, 0.3, Transform3D.IDENTITY, 0.06, 10)
	b.rod(TIMBER_DARK, Vector3(0, 0.1, 0), Vector3(0, 2.7, 0), 0.11, 8)
	for y: float in [0.75, 0.9, 1.05]:
		b.cyl(ROPE, 0.15, 0.12, KitMesh.xf(Vector3(0, y, 0)), 0.04, 10)
	b.rod("steel", Vector3(0, 2.55, 0), Vector3(0, 2.6, 0.55), 0.03, 6)
	b.rod("steel", Vector3(0, 2.6, 0.55), Vector3(0, 2.45, 0.55), 0.015, 5)
	b.cyl("paint:red" if lit else "paint:#8a5a4c", 0.19, 0.1, KitMesh.xf(Vector3(0, 2.38, 0.55)), 0.03, 10)
	b.cyl("trim:warm" if lit else "paint:#5d6466", 0.13, 0.28, KitMesh.xf(Vector3(0, 2.1, 0.55)), 0.02, 10)
	b.cyl("paint:red" if lit else "paint:#8a5a4c", 0.17, 0.06, KitMesh.xf(Vector3(0, 2.04, 0.55)), 0.02, 10)


static func _light() -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.2, 0.55)
	light.light_color = LAMP_GLOW
	light.light_energy = 1.6
	light.omni_range = 8.0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 70.0
	light.distance_fade_length = 20.0
	return light


## Pim's bottle, propped between stones so that it stands up; empty once the page is read.
static func _bottle(b: KitMesh.Builder, read: bool) -> void:
	for k: int in 5:
		var a: float = TAU * k / 5.0
		b.add("paint:#8f8a7e", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.2, 0.15, 0.17)), Vector3(cos(a) * 0.26, 0.05, sin(a) * 0.26)))
	b.cyl("paint:#4f8f7c", 0.13, 0.42, KitMesh.xf(Vector3(0, 0.06, 0)), 0.05, 12)
	b.cyl("paint:#4f8f7c", 0.05, 0.2, KitMesh.xf(Vector3(0, 0.46, 0)), 0.01, 10)
	if not read:
		b.cyl(ROPE, 0.045, 0.09, KitMesh.xf(Vector3(0, 0.64, 0)), 0.01, 8)
		b.cyl("paint:#efe6cf", 0.05, 0.5, KitMesh.xf(Vector3(0.22, 0.06, 0.05), Vector3(0, 0, -14)), 0.005, 8)
		b.rod("steel", Vector3(-0.1, 0.0, -0.1), Vector3(-0.12, 1.25, -0.1), 0.02, 5)
		b.box("paint:red", Vector3(0.36, 0.22, 0.015), KitMesh.xf(Vector3(0.06, 1.12, -0.1)), 0.003)


static func _crate(b: KitMesh.Builder, at: Transform3D, index: int) -> void:
	b.box(TIMBER, Vector3(0.9, 0.78, 0.9), at * KitMesh.xf(Vector3(0, 0.42, 0)), 0.015)
	for x: float in [-0.42, 0.42]:
		for z: float in [-0.42, 0.42]:
			b.box(TIMBER_DARK, Vector3(0.12, 0.84, 0.12), at * KitMesh.xf(Vector3(x, 0.42, z)), 0.01)
	for y: float in [0.06, 0.78]:
		b.box(TIMBER_DARK, Vector3(0.98, 0.1, 0.98), at * KitMesh.xf(Vector3(0, y, 0)), 0.01)
	b.box(["paint:red", "paint:navy", "paint:sky"][index % 3], Vector3(0.4, 0.26, 0.02), at * KitMesh.xf(Vector3(0, 0.44, 0.455)), 0.004)


## Two stakes with a rope between them; planted, the kelp hangs over it and lies along the ground.
static func _kelp_line(b: KitMesh.Builder, index: int, planted: bool) -> void:
	for x: float in [-1.5, 1.5]:
		b.rod(TIMBER_DARK, Vector3(x, -0.3, 0), Vector3(x, 0.95, 0), 0.06, 7)
		b.cyl("paint:#e06a2c", 0.12, 0.2, KitMesh.xf(Vector3(x, 0.86, 0)), 0.05, 10)
	var rope := PackedVector3Array()
	for k: int in 9:
		var t: float = k / 8.0
		rope.append(Vector3(-1.5 + 3.0 * t, 0.82 - 0.22 * sin(t * PI), 0))
	b.tube(ROPE, rope, 0.025, 6, 0.0)
	if planted:
		for k: int in 13:
			var t: float = (k + 0.5) / 13.0
			_blade(b, Vector3(-1.5 + 3.0 * t, 0.0, 0.14 * sin(k * 2.3)), 0.75 + 0.3 * sin(k * 1.7 + index), k + index)


static func _blade(b: KitMesh.Builder, foot: Vector3, height: float, index: int) -> void:
	var color: String = KELP[index % KELP.size()]
	var mid: Vector3 = foot + Vector3(0.1 * sin(index * 2.1), height * 0.55, 0.12 * cos(index * 1.3))
	var tip: Vector3 = mid + Vector3(0.16 * sin(index * 1.7), height * 0.45, 0.18 * cos(index * 2.9))
	for part: Array in [[foot, mid, 0.17], [mid, tip, 0.12]]:
		var up: Vector3 = (part[1] as Vector3) - (part[0] as Vector3)
		b.box(color, Vector3(part[2], up.length() + 0.03, 0.02), KitMesh.look_y(part[0], up) * KitMesh.xf(Vector3(0, up.length() * 0.5, 0), Vector3(0, index * 47.0, 0)), 0.006)
