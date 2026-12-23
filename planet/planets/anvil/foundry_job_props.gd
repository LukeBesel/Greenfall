extends RefCounted
## What stands at the spots of Anvil's own jobs (foundry_jobs.gd), before and after the work.
## y = 0 is the ground, +Z looks at the pad. Built with the art kit, like the bases (anvil_hubs.gd).

const IRON := "paint:#4a4744"
const IRON_DARK := "paint:#33312f"
const ACCENT := "paint:#e0592b"
const YELLOW := "paint:#e0a52e"
const CLAY := "paint:#b9643c"
const CLAY_DARK := "paint:#8f4a2d"
const SOIL := "paint:#3d2b20"
const TIMBER := "paint:#7d5b3f"
const CREAM := "paint:#efe6cf"
const LEAF: Array[String] = ["paint:#5f9a3c", "paint:#77ad45", "paint:#4f8a3f"]
const BLOOM: Array[String] = ["paint:#f2c14e", "paint:#ef7f5a", "paint:#e9e3f5", "paint:#d96a8a"]
const COVERS: Array[String] = ["paint:#2f5d4a", "paint:#7a2f2a", "paint:#2f466b"]
const LAMP_GLOW := Color(1.0, 0.76, 0.42)
const SEE_M: float = 170.0
const Row := preload("res://planet/planets/anvil/foundry_job_props_row.gd")
const GLOW: Shader = preload("res://planet/planets/anvil/job_glow.gdshader")
const Water := preload("res://planet/planets/anvil/foundry_job_props_water.gd")
static var _glow_mat: ShaderMaterial


## The spot as it looks with the work done or still to do. index keeps each spot's shape its own.
static func spot(kind: String, index: int, done: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(7100 + index * 17, {}, "restored")
	match kind:
		"chairs":
			Row.chair_spot(b, index, done)
		"clocks":
			Row.clock(b, index, done)
		"points":
			_points(b, done)
		"pots":
			_pot(b, index, done)
		"orchard":
			_tree(b, index, done)
		"stands":
			_stand(b, done)
		"logbooks":
			_desk_box(b, index, done)
		"lanterns":
			_lantern(b, done)
			if done:
				root.add_child(_light(Vector3(0, 2.5, 0), LAMP_GLOW))
		"gates":
			_gate(b, done)
			if not done:
				root.add_child(_light(Vector3(0, 0.6, 0.6), Color(1.0, 0.42, 0.14)))
		"buckets":
			_bucket_spot(b, index, done)
		"funnels":
			_funnel(b, index, done)
		"bricks":
			_bricks(b, index, done)
		"wheels":
			_wheels(b, done)
		"beams":
			_beam_spot(b, index, done)
		"turf", "valves", "moorings":
			Water.spot(root, b, kind, index, done)
	_commit(root, b)
	return root


## Where things are taken to or fetched from: the office hoist for the logbooks, a barrow of saplings.
static func dock(kind: String, brought: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(7099, {}, "restored")
	match kind:
		"chairs":
			Row.table(b, brought)
		"logbooks":
			_hoist(b, brought)
		"buckets":
			_bucket_rack(b, brought)
		"beams":
			_trestles(b, brought)
		"turf":
			Water.pallet(b)
		_:
			_barrow(b)
	_commit(root, b)
	return root


## What Lumi carries over his head: one logbook, or a sapling for each hole he can still fill.
static func load_of(kind: String, count: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(7098, {}, "restored")
	match kind:
		"chairs":
			Row.chair(b, Transform3D())
		"logbooks":
			_logbook(b, Transform3D(Basis(Vector3.UP, 0.3), Vector3.ZERO), 0)
		"buckets":
			_bucket(b, Transform3D(Basis(), Vector3(0, 0.05, 0)))
		"beams":
			_beam(b, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.1, 0)))
		"turf":
			Water.rolls(b, count)
		_:
			for k: int in count:
				_sapling(b, Vector3((k - (count - 1) * 0.5) * 0.42, 0.0, 0.0), k)
	_commit(root, b)
	return root


static func _commit(root: Node3D, b: KitMesh.Builder) -> void:
	if b.surface_count() == 0:
		return
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = SEE_M
	for i: int in mesh.mesh.get_surface_count():
		var m: ShaderMaterial = mesh.get_active_material(i) as ShaderMaterial
		if m and m.shader == KitMat.TRIM_SHADER:
			mesh.set_surface_override_material(i, _glow())
	root.add_child(mesh)


static func _glow() -> ShaderMaterial:
	if _glow_mat == null:
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = GLOW
	return _glow_mat


static func _light(at: Vector3, color: Color) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = 1.5
	light.omni_range = 7.0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 70.0
	light.distance_fade_length = 20.0
	return light


## A points lever beside its two sleepers: thrown over, and its disc turned from red to green.
static func _points(b: KitMesh.Builder, thrown: bool) -> void:
	for z: float in [-0.45, 0.45]:
		b.box(TIMBER, Vector3(2.3, 0.16, 0.3), KitMesh.xf(Vector3(0, 0.08, z)), 0.02)
	b.box(IRON, Vector3(0.62, 0.24, 1.0), KitMesh.xf(Vector3(0.55, 0.28, 0)), 0.03)
	for z: float in [-0.16, 0.16]:
		b.box(IRON_DARK, Vector3(0.44, 0.3, 0.06), KitMesh.xf(Vector3(0.55, 0.5, z)), 0.015)
	var lean: float = 0.62 if thrown else -0.62
	var foot := Vector3(0.55, 0.42, 0)
	var tip: Vector3 = foot + Vector3(sin(lean), cos(lean), 0) * 1.25
	b.rod("steel", foot, tip, 0.045, 8)
	b.rod(ACCENT, foot.lerp(tip, 0.78), tip, 0.065, 8)
	b.cyl(IRON_DARK, 0.2, 0.12, KitMesh.xf(Vector3(-0.7, 0.16, 0)), 0.02, 12)
	b.rod(IRON, Vector3(-0.7, 0.2, 0), Vector3(-0.7, 2.0, 0), 0.05, 8)
	var face: Transform3D = KitMesh.xf(Vector3(-0.7, 2.05, 0.05), Vector3(90, 0, 0))
	b.cyl(CREAM, 0.34, 0.05, face, 0.015, 20)
	b.cyl("paint:#4f9a48" if thrown else "paint:#c23a2a", 0.27, 0.075, face, 0.015, 20)
	b.rod("steel", Vector3(-0.6, 0.2, 0.3), Vector3(0.3, 0.2, 0.3), 0.03, 6)


## A numbered clay pot: a dry stalk before, in leaf and flower once it has had water.
static func _pot(b: KitMesh.Builder, index: int, watered: bool) -> void:
	var s: float = 0.95 + 0.12 * sin(index * 2.3)
	var profile := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.3, 0, 1), Vector3(0.44, 0.56, 0), Vector3(0.5, 0.56, 1), Vector3(0.52, 0.72, 1), Vector3(0.43, 0.72, 1), Vector3(0.4, 0.62, 1), Vector3(0, 0.62, 0)])
	b.add(CLAY if index % 3 != 1 else CLAY_DARK, KitMesh.lathe(profile, 18), Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO))
	b.cyl(SOIL, 0.4 * s, 0.03, KitMesh.xf(Vector3(0, 0.62 * s, 0)), 0.005, 16)
	b.box(CREAM, Vector3(0.3, 0.2, 0.03), KitMesh.xf(Vector3(0, 0.34 * s, 0.4 * s), Vector3(-14, 0, 0)), 0.008)
	b.box(IRON_DARK, Vector3(0.05 + 0.03 * (index % 3), 0.12, 0.04), KitMesh.xf(Vector3(-0.05, 0.34 * s, 0.405 * s), Vector3(-14, 0, 0)), 0.004)
	b.box(IRON_DARK, Vector3(0.04, 0.12, 0.04), KitMesh.xf(Vector3(0.07, 0.34 * s, 0.405 * s), Vector3(-14, 0, 0)), 0.004)
	var top := Vector3(0, 0.64 * s, 0)
	if not watered:
		for k: int in 3:
			var a: float = k * 2.2 + index
			var knee: Vector3 = top + Vector3(cos(a) * 0.1, 0.34, sin(a) * 0.1)
			b.rod("paint:#8a7348", top, knee, 0.022, 6)
			b.rod("paint:#8a7348", knee, knee + Vector3(cos(a) * 0.22, -0.12, sin(a) * 0.22), 0.016, 5)
		return
	for k: int in 7:
		var a: float = TAU * k / 7.0 + index
		var out: float = 0.18 + 0.12 * (k % 2)
		var head: Vector3 = top + Vector3(cos(a) * out, 0.38 + 0.2 * (k % 3), sin(a) * out)
		b.rod(LEAF[k % 3], top, head, 0.02, 5)
		b.add(LEAF[(k + index) % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.2, 0.07, 0.12)), top.lerp(head, 0.6) + Vector3(cos(a), 0, sin(a)) * 0.08))
		b.add(BLOOM[(index + k / 3) % BLOOM.size()], KitMesh.pebble((k + 1) % 4), Transform3D(Basis().scaled(Vector3(0.12, 0.09, 0.12)), head))


## A dug hole with its stake; planted, a young fruit tree tied to it.
static func _tree(b: KitMesh.Builder, index: int, planted: bool) -> void:
	for k: int in 9:
		var a: float = TAU * k / 9.0
		b.add(SOIL, KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a * 1.7).scaled(Vector3(0.3, 0.16, 0.24)), Vector3(cos(a) * 0.62, 0.05, sin(a) * 0.62)))
	b.cyl("paint:#2a1d15" if not planted else SOIL, 0.5, 0.06 if not planted else 0.14, Transform3D.IDENTITY, 0.02, 16)
	b.rod(TIMBER, Vector3(0.32, 0, 0), Vector3(0.34, 1.35, 0), 0.04, 7)
	if not planted:
		b.box(YELLOW, Vector3(0.26, 0.16, 0.02), KitMesh.xf(Vector3(0.45, 1.24, 0)), 0.004)
		return
	var fork := Vector3(0.03, 1.15, 0.02)
	b.rod("paint:#6b4a33", Vector3(0, 0.05, 0), fork, 0.06, 8)
	b.rod("paint:#a08a60", Vector3(0.33, 0.85, 0), Vector3(0.0, 0.85, 0), 0.02, 5)
	for k: int in 6:
		var a: float = TAU * k / 6.0 + index * 0.9
		var crown: Vector3 = fork + Vector3(cos(a) * 0.42, 0.34 + 0.24 * (k % 2), sin(a) * 0.42)
		b.rod("paint:#6b4a33", fork, crown, 0.028, 6)
		b.add(LEAF[(k + index) % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.42, 0.32, 0.38)), crown))
		if k % 2 == 0:
			b.add("paint:#f08a2c", KitMesh.pebble((k + 1) % 4), Transform3D(Basis().scaled(Vector3.ONE * 0.09), crown + Vector3(cos(a) * 0.3, -0.16, sin(a) * 0.3)))
	b.add(LEAF[index % 3], KitMesh.pebble(index % 4), Transform3D(Basis().scaled(Vector3(0.4, 0.34, 0.4)), fork + Vector3(0, 0.82, 0)))


## A rolling stand: two housings, two rolls and a handwheel. Running, a hot strip lies between the
## rolls and its lamp is amber; stopped, the strip has gone cold and the lamp is green.
static func _stand(b: KitMesh.Builder, stopped: bool) -> void:
	b.box(IRON_DARK, Vector3(2.5, 0.24, 1.5), KitMesh.xf(Vector3(0, 0.12, 0)), 0.03)
	for x: float in [-0.85, 0.85]:
		b.box(ACCENT, Vector3(0.34, 1.9, 0.95), KitMesh.xf(Vector3(x, 1.18, 0)), 0.05)
		b.box(IRON, Vector3(0.38, 0.9, 0.42), KitMesh.xf(Vector3(x, 1.12, 0)), 0.03)
	b.box(ACCENT, Vector3(2.1, 0.28, 0.8), KitMesh.xf(Vector3(0, 2.2, 0)), 0.05)
	for y: float in [0.86, 1.4]:
		b.cyl("steel", 0.24, 1.4, KitMesh.xf(Vector3(0.7, y, 0), Vector3(0, 0, 90)), 0.03, 18)
	b.box("paint:#6d6a66" if stopped else "trim:#ff5a14", Vector3(1.05, 0.04, 2.6), KitMesh.xf(Vector3(0, 1.13, 0)), 0.008)
	for z: float in [-1.15, 1.15]:
		b.cyl("steel", 0.09, 1.2, KitMesh.xf(Vector3(0.6, 1.02, z), Vector3(0, 0, 90)), 0.02, 12)
		for x: float in [-0.55, 0.55]:
			b.rod(IRON, Vector3(x, 0, z), Vector3(x, 1.0, z), 0.05, 7)
	b.rod("steel", Vector3(0, 2.3, 0), Vector3(0, 2.62, 0), 0.07, 8)
	var rim := PackedVector3Array()
	for k: int in 17:
		var a: float = TAU * k / 16.0
		rim.append(Vector3(cos(a) * 0.4, 2.62, sin(a) * 0.4))
	b.tube(YELLOW, rim, 0.045, 7)
	for k: int in 3:
		var a: float = PI * k / 3.0
		b.rod(YELLOW, Vector3(cos(a) * -0.4, 2.62, sin(a) * -0.4), Vector3(cos(a) * 0.4, 2.62, sin(a) * 0.4), 0.025, 6)
	b.cyl("trim:#4fc84a" if stopped else "trim:#ff9a1e", 0.1, 0.16, KitMesh.xf(Vector3(0.85, 2.34, 0.25)), 0.03, 12)


## A burst office box with one of the logbooks standing in it; empty once the logbook is taken.
static func _desk_box(b: KitMesh.Builder, index: int, taken: bool) -> void:
	var turn := Basis(Vector3.UP, index * 1.1)
	b.box("paint:#8d7a5c", Vector3(0.95, 0.05, 0.75), Transform3D(turn, Vector3(0, 0.03, 0)), 0.005)
	for side: Array in [[Vector3(0, 0.2, 0.36), Vector3(0.95, 0.36, 0.03), Vector3(12, 0, 0)], [Vector3(0, 0.2, -0.36), Vector3(0.95, 0.36, 0.03), Vector3(-9, 0, 0)],
			[Vector3(0.46, 0.2, 0), Vector3(0.03, 0.36, 0.72), Vector3(0, 0, -14)], [Vector3(-0.46, 0.2, 0), Vector3(0.03, 0.36, 0.72), Vector3(0, 0, 8)]]:
		b.box("paint:#a58f6c", side[1], Transform3D(turn, Vector3.ZERO) * KitMesh.xf(side[0], side[2]), 0.005)
	for k: int in 4:
		b.box(CREAM, Vector3(0.3, 0.008, 0.22), Transform3D(Basis(Vector3.UP, k * 1.9 + index), Vector3(cos(k * 2.4) * 0.85, 0.02, sin(k * 2.4) * 0.8)), 0.001)
	if not taken:
		_logbook(b, Transform3D(turn * Basis(Vector3.RIGHT, -1.15), Vector3(0, 0.36, 0)), index)


## A thick office logbook lying flat: cloth covers, a paper block and a brass corner.
static func _logbook(b: KitMesh.Builder, at: Transform3D, index: int) -> void:
	var cover: String = COVERS[index % COVERS.size()]
	b.box(CREAM, Vector3(0.62, 0.13, 0.46), at * KitMesh.xf(Vector3(0.01, 0.09, 0)), 0.01)
	for y: float in [0.015, 0.165]:
		b.box(cover, Vector3(0.68, 0.025, 0.52), at * KitMesh.xf(Vector3(0, y, 0)), 0.006)
	b.box(cover, Vector3(0.03, 0.17, 0.52), at * KitMesh.xf(Vector3(-0.33, 0.09, 0)), 0.01)
	b.box(CREAM, Vector3(0.3, 0.006, 0.18), at * KitMesh.xf(Vector3(0.02, 0.18, 0)), 0.002)
	for z: float in [-0.21, 0.21]:
		b.box(YELLOW, Vector3(0.1, 0.03, 0.1), at * KitMesh.xf(Vector3(0.29, 0.168, z)), 0.004)


## The goods hoist up to the head office: a mast, a pulley and the tray the logbooks go up in.
static func _hoist(b: KitMesh.Builder, brought: int) -> void:
	b.box(IRON_DARK, Vector3(2.0, 0.18, 1.9), KitMesh.xf(Vector3(0, 0.09, 0)), 0.03)
	for x: float in [-0.75, 0.75]:
		b.box(ACCENT, Vector3(0.16, 4.2, 0.16), KitMesh.xf(Vector3(x, 2.2, -0.7)), 0.02)
	for k: int in 4:
		b.box(IRON, Vector3(1.5, 0.08, 0.08), KitMesh.xf(Vector3(0, 0.9 + k * 1.05, -0.7)), 0.01)
	b.box(ACCENT, Vector3(1.9, 0.2, 0.24), KitMesh.xf(Vector3(0, 4.35, -0.7)), 0.03)
	b.rod(ACCENT, Vector3(0, 4.35, -0.7), Vector3(0, 4.35, 0.25), 0.07, 8)
	b.cyl(YELLOW, 0.24, 0.1, KitMesh.xf(Vector3(0.05, 4.2, 0.12), Vector3(0, 0, 90)), 0.02, 16)
	for x: float in [-0.55, 0.55]:
		b.rod("steel", Vector3(0, 3.95, 0.12), Vector3(x, 1.15, 0.12), 0.018, 5)
	b.box("steel", Vector3(1.4, 0.06, 1.0), KitMesh.xf(Vector3(0, 0.62, 0.1)), 0.01)
	for z: float in [-0.38, 0.58]:
		b.box(YELLOW, Vector3(1.4, 0.2, 0.04), KitMesh.xf(Vector3(0, 0.74, z)), 0.01)
	for x: float in [-0.68, 0.68]:
		b.box(YELLOW, Vector3(0.04, 0.2, 1.0), KitMesh.xf(Vector3(x, 0.74, 0.1)), 0.01)
	for k: int in brought:
		_logbook(b, Transform3D(Basis(Vector3.UP, 0.14 * sin(k * 2.7)), Vector3(-0.33 + (k % 2) * 0.68, 0.66 + (k / 2) * 0.185, 0.1)), k)


## A wheelbarrow of young trees.
static func _barrow(b: KitMesh.Builder) -> void:
	b.box("paint:#4f7f9a", Vector3(1.5, 0.08, 1.0), KitMesh.xf(Vector3(0, 0.52, 0)), 0.02)
	for z: float in [-0.52, 0.52]:
		b.box("paint:#4f7f9a", Vector3(1.6, 0.42, 0.05), KitMesh.xf(Vector3(0, 0.74, z), Vector3(12.0 * signf(z), 0, 0)), 0.015)
		b.rod(TIMBER, Vector3(0.9, 0.48, z * 0.6), Vector3(-1.5, 0.74, z * 0.85), 0.04, 7)
		b.rod(IRON, Vector3(-0.45, 0.5, z * 0.7), Vector3(-0.55, 0.0, z * 0.75), 0.035, 6)
	b.box("paint:#4f7f9a", Vector3(0.05, 0.42, 1.05), KitMesh.xf(Vector3(0.78, 0.74, 0), Vector3(0, 0, -12)), 0.015)
	b.cyl(IRON_DARK, 0.3, 0.14, KitMesh.xf(Vector3(1.02, 0.3, -0.07), Vector3(90, 0, 0)), 0.05, 18)
	b.box(SOIL, Vector3(1.4, 0.2, 0.92), KitMesh.xf(Vector3(0, 0.66, 0)), 0.04)
	for k: int in 6:
		_sapling(b, Vector3(-0.5 + (k % 3) * 0.5, 0.74, -0.2 + (k / 3) * 0.42), k)


static func _sapling(b: KitMesh.Builder, foot: Vector3, index: int) -> void:
	b.add(SOIL, KitMesh.pebble(index % 4), Transform3D(Basis().scaled(Vector3(0.14, 0.12, 0.14)), foot + Vector3(0, 0.08, 0)))
	var top: Vector3 = foot + Vector3(0.04 * sin(index * 2.0), 0.72, 0.03)
	b.rod("paint:#6b4a33", foot + Vector3(0, 0.12, 0), top, 0.02, 6)
	for k: int in 4:
		var a: float = k * 1.9 + index
		b.add(LEAF[(k + index) % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.15, 0.1, 0.12)), foot.lerp(top, 0.62 + k * 0.13) + Vector3(cos(a), 0, sin(a)) * 0.09))


## A court lantern on a brick foot, like the great one: dark and dusty, then lit.
static func _lantern(b: KitMesh.Builder, lit: bool) -> void:
	b.box("paint:#8c4632", Vector3(0.62, 0.5, 0.62), KitMesh.xf(Vector3(0, 0.25, 0)), 0.03)
	b.box(CREAM, Vector3(0.7, 0.08, 0.7), KitMesh.xf(Vector3(0, 0.54, 0)), 0.02)
	b.cyl(IRON_DARK, 0.07, 1.6, KitMesh.xf(Vector3(0, 0.56, 0)), 0.01, 10)
	b.cyl("paint:#b3372c" if lit else "paint:#6e4438", 0.3, 0.08, KitMesh.xf(Vector3(0, 2.14, 0)), 0.02, 6)
	b.cyl("trim:#ff7414" if lit else "paint:#5d574d", 0.23, 0.55, KitMesh.xf(Vector3(0, 2.22, 0)), 0.02, 6)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		b.rod(IRON_DARK, Vector3(cos(a) * 0.26, 2.2, sin(a) * 0.26), Vector3(cos(a) * 0.26, 2.8, sin(a) * 0.26), 0.022, 5)
	var hood := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.4, 0, 1), Vector3(0.36, 0.07, 1), Vector3(0.1, 0.3, 1), Vector3(0, 0.34, 0)])
	b.add("paint:#b3372c" if lit else "paint:#6e4438", KitMesh.lathe(hood, 6), KitMesh.xf(Vector3(0, 2.78, 0)))
	b.cyl(YELLOW if lit else IRON, 0.05, 0.14, KitMesh.xf(Vector3(0, 3.08, 0)), 0.02, 8)


## A slag gate across its channel: open with the slag still glowing, then shut and cooled.
static func _gate(b: KitMesh.Builder, shut: bool) -> void:
	for x: float in [-0.95, 0.95]:
		b.box("paint:#6f4a3a", Vector3(0.4, 0.5, 2.6), KitMesh.xf(Vector3(x, 0.25, 0)), 0.04)
		b.box(ACCENT, Vector3(0.2, 2.3, 0.3), KitMesh.xf(Vector3(x, 1.4, 0)), 0.03)
	b.box("paint:#3a3532" if shut else "trim:#ff4d0c", Vector3(1.5, 0.12, 2.5), KitMesh.xf(Vector3(0, 0.12, 0)), 0.02)
	for k: int in 5:
		b.add("paint:#2c2826", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.3).scaled(Vector3(0.26, 0.08, 0.2)), Vector3(-0.5 + 0.25 * k, 0.17, 0.9 * sin(k * 2.1))))
	b.box(ACCENT, Vector3(2.3, 0.24, 0.36), KitMesh.xf(Vector3(0, 2.6, 0)), 0.04)
	var y: float = 0.62 if shut else 1.75
	b.box(IRON, Vector3(1.66, 0.95, 0.12), KitMesh.xf(Vector3(0, y, 0)), 0.02)
	b.box("hazard", Vector3(1.6, 0.14, 0.14), KitMesh.xf(Vector3(0, y - 0.3, 0)), 0.01)
	b.rod("steel", Vector3(0, y + 0.4, 0), Vector3(0, 3.0, 0), 0.05, 8)
	var rim := PackedVector3Array()
	for k: int in 17:
		var a: float = TAU * k / 16.0
		rim.append(Vector3(cos(a) * 0.34, 2.95, sin(a) * 0.34))
	b.tube(YELLOW, rim, 0.04, 7)
	for k: int in 2:
		var a: float = PI * k / 2.0
		b.rod(YELLOW, Vector3(cos(a) * -0.34, 2.95, sin(a) * -0.34), Vector3(cos(a) * 0.34, 2.95, sin(a) * 0.34), 0.022, 6)
	b.cyl("trim:#4fc84a" if shut else "trim:#f0301a", 0.09, 0.14, KitMesh.xf(Vector3(0.95, 2.72, 0)), 0.03, 12)


## One of the digger's buckets, open at the top: a heavy back plate, three walls, a lip and its teeth.
static func _bucket(b: KitMesh.Builder, t: Transform3D) -> void:
	b.box(ACCENT, Vector3(0.95, 0.72, 0.07), t * KitMesh.xf(Vector3(0, 0.38, -0.36)), 0.02)
	b.box(ACCENT, Vector3(0.95, 0.07, 0.74), t * KitMesh.xf(Vector3(0, 0.05, 0)), 0.02)
	b.box(ACCENT, Vector3(0.95, 0.46, 0.07), t * KitMesh.xf(Vector3(0, 0.25, 0.36), Vector3(-14, 0, 0)), 0.02)
	for x: float in [-0.45, 0.45]:
		b.box(ACCENT, Vector3(0.07, 0.5, 0.72), t * KitMesh.xf(Vector3(x, 0.27, 0)), 0.02)
		b.box(IRON, Vector3(0.1, 0.24, 0.26), t * KitMesh.xf(Vector3(x, 0.66, -0.3)), 0.02)
	b.box(IRON, Vector3(1.0, 0.1, 0.11), t * KitMesh.xf(Vector3(0, 0.46, 0.43)), 0.02)
	for k: int in 4:
		b.box("steel", Vector3(0.11, 0.24, 0.07), t * KitMesh.xf(Vector3(-0.36 + k * 0.24, 0.6, 0.46), Vector3(12, 0, 0)), 0.015)


## A bucket half sunk in slag; taken, the hole it left.
static func _bucket_spot(b: KitMesh.Builder, index: int, taken: bool) -> void:
	for k: int in 10:
		var a: float = TAU * k / 10.0 + index
		b.add("paint:#4a3a30" if k % 3 else SOIL, KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a * 1.9).scaled(Vector3(0.34, 0.2, 0.28)), Vector3(cos(a) * 0.72, 0.05, sin(a) * 0.66)))
	b.cyl("paint:#2a1d15", 0.6, 0.05, Transform3D.IDENTITY, 0.02, 16)
	if not taken:
		_bucket(b, Transform3D(Basis(Vector3.UP, index * 1.3) * Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.BACK, 0.3), Vector3(0, 0.02, 0)))


## The rack by the wheel: two frames and a rail, a hook for each of the five buckets.
static func _bucket_rack(b: KitMesh.Builder, brought: int) -> void:
	for x: float in [-3.1, 3.1]:
		for z: float in [-0.7, 0.7]:
			b.rod(IRON, Vector3(x, 0, z), Vector3(x, 2.35, 0), 0.07, 8)
		b.box(IRON_DARK, Vector3(0.3, 0.12, 1.8), KitMesh.xf(Vector3(x, 0.06, 0)), 0.02)
	b.box(YELLOW, Vector3(6.6, 0.2, 0.2), KitMesh.xf(Vector3(0, 2.4, 0)), 0.03)
	for k: int in 5:
		var x: float = -2.4 + k * 1.2
		b.rod("steel", Vector3(x, 2.3, 0), Vector3(x, 1.5 if k < brought else 1.9, 0), 0.025, 6)
		if k < brought:
			for side: float in [-0.44, 0.44]:
				b.rod("steel", Vector3(x, 1.5, 0), Vector3(x + side, 1.12, -0.3), 0.02, 5)
			_bucket(b, Transform3D(Basis(), Vector3(x, 0.42, 0)))
		else:
			b.tube("steel", PackedVector3Array([Vector3(x, 1.9, 0), Vector3(x + 0.1, 1.82, 0), Vector3(x + 0.08, 1.7, 0), Vector3(x - 0.05, 1.68, 0)]), 0.025, 6)


## A small rain funnel on its stem, knocked over; set upright, it stands in its ring with water in the cup.
static func _funnel(b: KitMesh.Builder, index: int, upright: bool) -> void:
	b.cyl("concrete", 0.55, 0.2, KitMesh.xf(Vector3(0, 0.1, 0)), 0.03, 18)
	b.cyl(IRON_DARK, 0.2, 0.14, KitMesh.xf(Vector3(0, 0.26, 0)), 0.02, 14)
	var t := Transform3D(Basis(), Vector3(0, 0.3, 0))
	if not upright:
		t = Transform3D(Basis(Vector3.UP, index * 1.7) * Basis(Vector3.RIGHT, 1.36), Vector3(0, 0.34, 0) + Basis(Vector3.UP, index * 1.7) * Vector3(0, 0, 0.6))
	b.rod("steel" if upright else IRON, t * Vector3.ZERO, t * Vector3(0, 1.45, 0), 0.075, 10)
	var cup := PackedVector3Array([Vector3(0.08, 0, 1), Vector3(0.22, 0.16, 1), Vector3(0.74, 0.62, 1), Vector3(0.8, 0.66, 1), Vector3(0.74, 0.68, 1), Vector3(0.2, 0.22, 1), Vector3(0, 0.18, 0)])
	b.add("paint:#4f9aa8" if upright else "paint:#6f7f7c", KitMesh.lathe(cup, 20), t * KitMesh.xf(Vector3(0, 1.4, 0)))
	for k: int in 3:
		var a: float = TAU * k / 3.0
		b.rod(YELLOW, t * Vector3(cos(a) * 0.07, 0.95, sin(a) * 0.07), t * Vector3(cos(a) * 0.5, 1.82, sin(a) * 0.5), 0.022, 6)
	if upright:
		b.cyl("glass", 0.5, 0.03, KitMesh.xf(Vector3(0, 2.13, 0)), 0.005, 18)


## Fallen bricks round their pallet; stacked, four neat layers with every second one turned.
static func _bricks(b: KitMesh.Builder, index: int, stacked: bool) -> void:
	for z: float in [-0.42, 0.0, 0.42]:
		b.box(TIMBER, Vector3(1.3, 0.09, 0.16), KitMesh.xf(Vector3(0, 0.045, z)), 0.01)
	for k: int in 5:
		b.box(TIMBER, Vector3(0.2, 0.05, 1.08), KitMesh.xf(Vector3(-0.54 + k * 0.27, 0.115, 0)), 0.01)
	var size := Vector3(0.38, 0.17, 0.19)
	for k: int in 36:
		var paint: String = [CLAY, CLAY_DARK, "paint:#a9552f"][(k * 5 + index) % 3]
		if stacked:
			var layer: int = k / 9
			var at := Vector3((k % 3 - 1) * 0.4, 0.225 + layer * 0.18, ((k / 3) % 3 - 1) * 0.3)
			var t := Transform3D(Basis(), at) if layer % 2 == 0 else Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(at.z * 1.33, at.y, at.x * 0.75))
			b.box(paint, size, t, 0.012)
		elif k < 22:
			var a: float = k * 2.4 + index
			var r: float = 0.25 + 0.075 * k
			b.box(paint, size, Transform3D(Basis(Vector3.UP, a * 1.7) * Basis(Vector3.BACK, 0.5 * sin(k * 1.9)), Vector3(cos(a) * r, (0.24 if r < 0.75 else 0.09) + 0.05 * (k % 2), sin(a) * r)), 0.012)


## An engine's spare wheels on a short piece of track: brown and seized, then oiled and bright.
static func _wheels(b: KitMesh.Builder, oiled: bool) -> void:
	for x: float in [-0.9, 0.0, 0.9]:
		b.box(TIMBER, Vector3(0.28, 0.14, 2.3), KitMesh.xf(Vector3(x, 0.07, 0)), 0.02)
	for z: float in [-0.72, 0.72]:
		b.box("rusty", Vector3(2.7, 0.12, 0.09), KitMesh.xf(Vector3(0, 0.2, z)), 0.01)
		var face: Transform3D = KitMesh.xf(Vector3(0, 0.82, z), Vector3(90, 0, 0))
		b.cyl("steel" if oiled else "rusty", 0.58, 0.12, face, 0.02, 28)
		b.cyl("paint:#8f2f26" if oiled else "paint:#5c4334", 0.5, 0.15, face, 0.02, 28)
		b.cyl("steel" if oiled else "rusty", 0.64, 0.04, KitMesh.xf(Vector3(0, 0.82, z - 0.08 * signf(z)), Vector3(90, 0, 0)), 0.01, 28)
		b.cyl(YELLOW if oiled else IRON, 0.15, 0.24, face, 0.02, 14)
		for k: int in 5:
			var a: float = TAU * k / 5.0
			b.cyl("paint:#2b2826", 0.09, 0.17, KitMesh.xf(Vector3(cos(a) * 0.32, 0.82 + sin(a) * 0.32, z), Vector3(90, 0, 0)), 0.005, 10)
	b.rod("steel" if oiled else "rusty", Vector3(0, 0.82, -0.75), Vector3(0, 0.82, 0.75), 0.085, 12)
	for x: float in [-0.66, 0.66]:
		b.box(TIMBER, Vector3(0.24, 0.2, 0.2), KitMesh.xf(Vector3(x, 0.34, 0.72), Vector3(0, 0, 24 * signf(x))), 0.015)
	if oiled:
		b.cyl(YELLOW, 0.12, 0.22, KitMesh.xf(Vector3(1.05, 0.25, 0.1)), 0.02, 12)
		b.rod("steel", Vector3(1.05, 0.34, 0.1), Vector3(1.32, 0.56, 0.1), 0.015, 5)


## A steel beam of the bridge, along X, with its bolt plates.
static func _beam(b: KitMesh.Builder, t: Transform3D) -> void:
	b.box(ACCENT, Vector3(2.3, 0.26, 0.04), t * KitMesh.xf(Vector3(0, 0.17, 0)), 0.008)
	for y: float in [0.03, 0.31]:
		b.box(ACCENT, Vector3(2.3, 0.04, 0.24), t * KitMesh.xf(Vector3(0, y, 0)), 0.008)
	for x: float in [-1.0, 1.0]:
		b.box(IRON, Vector3(0.26, 0.2, 0.08), t * KitMesh.xf(Vector3(x, 0.17, 0)), 0.01)
		for k: int in 4:
			b.cyl("steel", 0.022, 0.11, t * KitMesh.xf(Vector3(x - 0.07 + 0.14 * (k % 2), 0.12 + 0.1 * (k / 2), 0), Vector3(90, 0, 0)), 0.004, 8)


## A beam lying askew where it fell; taken, the dent and a snapped tie plate.
static func _beam_spot(b: KitMesh.Builder, index: int, taken: bool) -> void:
	var turn := Basis(Vector3.UP, 0.5 + index * 1.2)
	b.box("paint:#2a1d15", Vector3(2.4, 0.03, 0.42), Transform3D(turn, Vector3(0, 0.015, 0)), 0.01)
	for k: int in 7:
		b.add(SOIL, KitMesh.pebble(k % 4), Transform3D(turn, Vector3.ZERO) * Transform3D(Basis(Vector3.UP, k * 1.7).scaled(Vector3(0.28, 0.13, 0.2)), Vector3(-1.1 + k * 0.36, 0.03, 0.34 * (1 if k % 2 else -1))))
	b.box("rusty", Vector3(0.4, 0.03, 0.26), Transform3D(turn * Basis(Vector3.BACK, 0.2), Vector3(0.9, 0.07, 0.8)), 0.005)
	if not taken:
		_beam(b, Transform3D(turn * Basis(Vector3.BACK, 0.13) * Basis(Vector3.RIGHT, 0.35), Vector3(0, 0.12, 0)))


## The trestles by the stacks: the beams lie across them, three below and two on top.
static func _trestles(b: KitMesh.Builder, brought: int) -> void:
	for x: float in [-0.75, 0.75]:
		b.box(TIMBER, Vector3(0.16, 0.16, 1.7), KitMesh.xf(Vector3(x, 0.72, 0)), 0.015)
		for z: float in [-0.68, 0.68]:
			for lean: float in [-0.26, 0.26]:
				b.rod(TIMBER, Vector3(x + lean, 0, z), Vector3(x, 0.7, z), 0.05, 6)
		b.box(YELLOW, Vector3(0.17, 0.08, 0.2), KitMesh.xf(Vector3(x, 0.77, 0.78)), 0.01)
	for k: int in mini(brought, 6):
		_beam(b, Transform3D(Basis(), Vector3(0.05 * sin(k * 2.0), 0.8 if k < 3 else 1.15, (k - 1) * 0.42 if k < 3 else (k - 3.5) * 0.42)))
