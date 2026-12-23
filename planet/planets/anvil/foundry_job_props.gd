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
const GLOW: Shader = preload("res://planet/planets/anvil/job_glow.gdshader")
static var _glow_mat: ShaderMaterial


## The spot as it looks with the work done or still to do. index keeps each spot's shape its own.
static func spot(kind: String, index: int, done: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(7100 + index * 17, {}, "restored")
	match kind:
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
	_commit(root, b)
	return root


## Where things are taken to or fetched from: the office hoist for the logbooks, a barrow of saplings.
static func dock(kind: String, brought: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(7099, {}, "restored")
	if kind == "logbooks":
		_hoist(b, brought)
	else:
		_barrow(b)
	_commit(root, b)
	return root


## What Lumi carries over his head: one logbook, or a sapling for each hole he can still fill.
static func load_of(kind: String, count: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(7098, {}, "restored")
	if kind == "logbooks":
		_logbook(b, Transform3D(Basis(Vector3.UP, 0.3), Vector3.ZERO), 0)
	else:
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
