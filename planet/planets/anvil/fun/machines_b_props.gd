extends RefCounted
## The models and effects of the woken machines at Anvil's bases 9 and 14 to 19, 7 and 8 (machines_b.gd):
## the small stand Lumi works each one from, and what the machine sends out. y = 0 is the ground, a
## stand's +Z looks at who uses it, its "Arm" is the piece that moves. Art kit, one mesh per thing.

const DIR := "res://planet/planets/anvil/fun/machines_b_"
const IRON := "paint:#4a4744"
const DARK := "paint:#33312f"
const ACCENT := "paint:#a34a28"
const BRASS := "paint:#94713a"
const CREAM := "paint:#efe6cf"
const TIMBER := "wood:#8a6644"
const CLAY := "paint:#b9643c"
const SOIL := "paint:#3d2b20"
const LEAF: Array[String] = ["paint:#5f9a3c", "paint:#77ad45", "paint:#4f8a3f"]
const SEE_M: float = 130.0
const PAPER := Color(1.0, 0.5, 0.17)

static var _meshes: Dictionary = {}


static func _b(seed_v: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(8800 + seed_v, {}, "restored")


static func _mesh(b: KitMesh.Builder, nm: String) -> MeshInstance3D:
	var m: MeshInstance3D = KitMesh.instance(b, b.state, true)
	m.name = nm
	m.visibility_range_end = SEE_M
	return m


static func _shader(what: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + what + ".gdshader") as Shader
	return m


static func _x(at: Vector3, turn: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(at, turn)


# --- The stands -----------------------------------------------------------------------------------

## kind: lever, mallet, wheel, chain, crank, tube, lantern_box, bellows, pump
static func stand(kind: String) -> Node3D:
	var root := Node3D.new()
	var b := _b(1)
	var arm := _b(2)
	var pivot := Vector3.ZERO
	match kind:
		"lever":
			_plinth(b, 0.62)
			b.box(IRON, Vector3(0.5, 0.34, 0.62), _x(Vector3(0, 0.34, 0)), 0.04)
			for x: float in [-0.13, 0.13]:
				b.add(DARK, KitMesh.bevel_cylinder(0.36, 0.05, 0.01, 18), _x(Vector3(x + 0.025, 0.52, 0), Vector3(0, 0, 90)))
			pivot = Vector3(0, 0.5, 0)
			arm.rod("steel", Vector3.ZERO, Vector3(0, 1.02, 0), 0.04, 8)
			arm.rod(ACCENT, Vector3(0, 0.84, 0), Vector3(0, 1.16, 0), 0.06, 10)
			arm.rod("steel", Vector3(0, 0.62, 0.08), Vector3(0, 0.98, 0.1), 0.015, 5)
		"mallet":
			# The rail the glass stands on: low sleepers and a timber, eight shards 1.2 m apart (shard()).
			b.box(TIMBER, Vector3(9.6, 0.16, 0.34), _x(Vector3(0, 0.2, 0)), 0.03)
			for k: int in 5:
				b.box(DARK, Vector3(0.22, 0.14, 0.8), _x(Vector3(-4.4 + k * 2.2, 0.07, 0)), 0.02)
			for k: int in 8:
				b.box(IRON, Vector3(0.5, 0.05, 0.4), _x(Vector3(-4.2 + k * 1.2, 0.3, 0)), 0.01)
			pivot = Vector3(-4.9, 0.3, 0.2)
			arm.rod(TIMBER, Vector3.ZERO, Vector3(0, 0.95, 0), 0.03, 7)
			arm.cyl(CREAM, 0.12, 0.3, _x(Vector3(0, 0.95, -0.15), Vector3(90, 0, 0)), 0.04, 14)
		"wheel":
			_plinth(b, 0.55)
			b.tube("paint:#6f7f78", PackedVector3Array([Vector3(0, 0.1, -0.1), Vector3(0, 1.0, -0.1), Vector3(0, 1.0, -0.62), Vector3(0, 0.05, -0.62)]), 0.12, 12, 0.22)
			b.cyl(DARK, 0.18, 0.1, _x(Vector3(0, 0.5, -0.1)), 0.02, 14)
			b.rod("steel", Vector3(0, 0.88, -0.1), Vector3(0, 0.88, 0.2), 0.035, 8)
			pivot = Vector3(0, 0.88, 0.22)
			_hand_wheel(arm, 0.36)
		"chain":
			_plinth(b, 0.55)
			b.rod(IRON, Vector3(0, 0.2, -0.2), Vector3(0, 2.5, -0.2), 0.07, 10)
			b.rod(IRON, Vector3(0, 2.44, -0.2), Vector3(0, 2.44, 0.36), 0.05, 8)
			b.rod(IRON, Vector3(0, 2.0, -0.2), Vector3(0, 2.4, 0.14), 0.03, 6)
			# Two little flues on the post, twins like the big ones.
			for x: float in [-0.16, 0.16]:
				b.rod(ACCENT, Vector3(x, 1.5, -0.2), Vector3(x, 2.75, -0.2), 0.06, 10)
				b.cyl(DARK, 0.09, 0.08, _x(Vector3(x, 2.72, -0.2)), 0.015, 12)
			b.box(IRON, Vector3(0.44, 0.07, 0.1), _x(Vector3(0, 1.62, -0.2)), 0.015)
			pivot = Vector3(0, 2.42, 0.34)
			for k: int in 13:
				var link: Transform3D = _x(Vector3(0, -0.06 - k * 0.085, 0), Vector3(90, 0, 90 if k % 2 == 0 else 0))
				arm.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.03, -0.011, 0), Vector3(0.05, -0.011, 0), Vector3(0.05, 0.011, 0), Vector3(0.03, 0.011, 0), Vector3(0.03, -0.011, 0)]), 9), link)
			arm.rod(ACCENT, Vector3(-0.17, -1.22, 0), Vector3(0.17, -1.22, 0), 0.045, 10)
		"crank":
			_plinth(b, 0.6)
			for x: float in [-0.34, 0.34]:
				b.box(IRON, Vector3(0.09, 0.95, 0.5), _x(Vector3(x, 0.6, 0)), 0.025)
			b.add("steel", KitMesh.bevel_cylinder(0.24, 0.6, 0.03, 20), _x(Vector3(0.3, 0.8, 0), Vector3(0, 0, 90)))
			for k: int in 3:
				b.add("paint:#aeb6bc", KitMesh.bevel_cylinder(0.27 + 0.01 * k, 0.12, 0.01, 20), _x(Vector3(0.24 - k * 0.17, 0.8, 0), Vector3(0, 0, 90)))
			b.box("paint:#aeb6bc", Vector3(0.3, 0.012, 0.7), _x(Vector3(0, 0.52, 0.36), Vector3(38, 0, 0)), 0.002)
			pivot = Vector3(0.42, 0.8, 0)
			arm.rod("steel", Vector3(-0.08, 0, 0), Vector3(0.05, 0, 0), 0.05, 10)
			arm.box("steel", Vector3(0.05, 0.46, 0.08), _x(Vector3(0.05, 0.19, 0)), 0.015)
			arm.rod(ACCENT, Vector3(0.05, 0.38, 0), Vector3(0.32, 0.38, 0), 0.05, 10)
		"tube":
			_plinth(b, 0.6)
			b.tube(BRASS, PackedVector3Array([Vector3(0, 0.1, -0.2), Vector3(0, 1.55, -0.2), Vector3(0, 1.55, 0.1)]), 0.17, 16, 0.24)
			b.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0.17, 0, 1), Vector3(0.25, 0.16, 1), Vector3(0.22, 0.16, 1), Vector3(0.14, 0, 1)]), 18), _x(Vector3(0, 1.55, 0.02), Vector3(90, 0, 0)))
			for y: float in [0.34, 1.02]:
				b.cyl(DARK, 0.215, 0.09, _x(Vector3(0, y, -0.2)), 0.02, 16)
			b.box(IRON, Vector3(0.8, 0.05, 0.4), _x(Vector3(0, 0.62, 0.14)), 0.015)
			for x: float in [-0.34, 0.34]:
				b.rod(IRON, Vector3(x, 0.18, 0.26), Vector3(x, 0.62, 0.26), 0.025, 6)
			for k: int in 3:
				_can(b, _x(Vector3(-0.26 + k * 0.25, 0.65, 0.16)), k)
			pivot = Vector3(0, 1.79, 0.2)
			arm.box(DARK, Vector3(0.42, 0.44, 0.035), _x(Vector3(0, -0.22, 0)), 0.012)
			arm.rod("steel", Vector3(-0.2, 0, 0), Vector3(0.2, 0, 0), 0.022, 6)
			arm.rod(ACCENT, Vector3(0, -0.4, 0.02), Vector3(0, -0.4, 0.14), 0.025, 7)
		"lantern_box":
			b.box(TIMBER, Vector3(1.15, 0.07, 0.62), _x(Vector3(0, 0.72, 0)), 0.02)
			for x: float in [-0.48, 0.48]:
				for z: float in [-0.23, 0.23]:
					b.box(TIMBER, Vector3(0.08, 0.7, 0.08), _x(Vector3(x, 0.35, z)), 0.012)
			b.box(TIMBER, Vector3(1.0, 0.05, 0.5), _x(Vector3(0, 0.26, 0)), 0.012)
			for k: int in 5:  # folded flat, waiting
				b.cyl(["paint:#e08a4a", "paint:#efc07a", "paint:#c9563c"][k % 3], 0.2, 0.045, _x(Vector3(-0.32, 0.77 + k * 0.05, -0.02)), 0.012, 14)
			for k: int in 3:
				b.cyl("paint:#efc07a", 0.17, 0.045, _x(Vector3(0.22, 0.3 + k * 0.05, 0.0)), 0.012, 14)
			b.cyl(BRASS, 0.09, 0.09, _x(Vector3(0.36, 0.76, 0.05)), 0.015, 14)
			pivot = Vector3(0.36, 0.86, 0.05)
			arm.add("trim:#ffb14a", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.035, 0.03, 0), Vector3(0.028, 0.07, 0), Vector3(0, 0.15, 0)]), 8), Transform3D.IDENTITY)
		"bellows":
			_plinth(b, 0.7)
			# A dish of coals on three legs, the bellows on a trestle beside it.
			for k: int in 3:
				var a: float = TAU * k / 3.0 + 0.4
				b.rod(DARK, Vector3(0.55 + cos(a) * 0.12, 0.62, sin(a) * 0.12), Vector3(0.55 + cos(a) * 0.36, 0.0, sin(a) * 0.36), 0.03, 7)
			b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0, 0.56, 0), Vector3(0.26, 0.6, 0), Vector3(0.4, 0.78, 1), Vector3(0.36, 0.78, 1), Vector3(0.24, 0.66, 0), Vector3(0, 0.64, 0)]), 20), _x(Vector3(0.55, 0, 0)))
			b.box(TIMBER, Vector3(0.12, 0.5, 0.4), _x(Vector3(-0.45, 0.35, 0)), 0.02)
			b.rod("steel", Vector3(-0.12, 0.66, 0), Vector3(0.24, 0.68, 0), 0.035, 8)
			b.box(TIMBER, Vector3(0.75, 0.05, 0.44), _x(Vector3(-0.5, 0.62, 0)), 0.02)
			pivot = Vector3(-0.14, 0.66, 0)
			# Pleats and the top board, hinged at the nozzle.
			for k: int in 4:
				arm.box("paint:#6b3a2a", Vector3(0.66, 0.06, 0.4 - 0.05 * (k % 2)), _x(Vector3(-0.38, 0.04 + k * 0.055, 0), Vector3(0, 0, -4.0 - k * 4.0)), 0.02)
			arm.box(TIMBER, Vector3(0.8, 0.05, 0.44), _x(Vector3(-0.4, 0.27, 0), Vector3(0, 0, -20)), 0.02)
			arm.rod(ACCENT, Vector3(-0.74, 0.42, 0), Vector3(-1.02, 0.52, 0), 0.035, 8)
		"pump":
			b.cyl("concrete", 0.62, 0.22, Transform3D.IDENTITY, 0.04, 12)
			b.cyl("paint:#3f7d5c", 0.13, 1.05, _x(Vector3(0, 0.2, 0)), 0.03, 14)
			b.add("paint:#3f7d5c", KitMesh.lathe(PackedVector3Array([Vector3(0.18, 0, 1), Vector3(0.18, 0.1, 1), Vector3(0.06, 0.2, 0), Vector3(0, 0.22, 0)]), 14), _x(Vector3(0, 1.24, 0)))
			b.tube("paint:#3f7d5c", PackedVector3Array([Vector3(0, 0.95, 0), Vector3(0.36, 0.95, 0), Vector3(0.42, 0.8, 0)]), 0.045, 9, 0.1)
			b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.16, 0, 1), Vector3(0.22, 0.3, 1), Vector3(0.2, 0.3, 1), Vector3(0.14, 0.03, 0), Vector3(0, 0.03, 0)]), 16), _x(Vector3(0.45, 0.22, 0)))
			pivot = Vector3(0, 1.3, 0)
			arm.rod("steel", Vector3(0.12, -0.02, 0), Vector3(-0.72, 0.3, 0), 0.035, 8)
			arm.rod(ACCENT, Vector3(-0.56, 0.24, 0), Vector3(-0.8, 0.33, 0), 0.05, 8)
	root.add_child(_mesh(b, "Body"))
	var moving: MeshInstance3D = _mesh(arm, "Arm")
	moving.position = pivot
	root.add_child(moving)
	return root


static func _plinth(b: KitMesh.Builder, r: float) -> void:
	b.add("concrete", KitMesh.bevel_cylinder(r, 0.18, 0.03, 8), _x(Vector3.ZERO, Vector3(0, 22.5, 0)))


static func _hand_wheel(b: KitMesh.Builder, r: float) -> void:
	var rim := PackedVector3Array()
	for k: int in 21:
		rim.append(Vector3(cos(TAU * k / 20.0) * r, sin(TAU * k / 20.0) * r, 0))
	b.tube(ACCENT, rim, 0.035, 8)
	for k: int in 3:
		var d := Vector3(cos(PI * k / 3.0), sin(PI * k / 3.0), 0) * r
		b.rod(ACCENT, -d, d, 0.02, 6)
	b.cyl(DARK, 0.07, 0.08, _x(Vector3(0, 0, -0.04), Vector3(90, 0, 0)), 0.01, 12)


static func _can(b: KitMesh.Builder, t: Transform3D, k: int) -> void:
	b.cyl(["paint:#c9563c", "paint:#4f7f86", "paint:#b98a35"][k % 3], 0.085, 0.2, t, 0.012, 14)
	for y: float in [0.0, 0.185]:
		b.cyl("steel", 0.09, 0.016, t * _x(Vector3(0, y, 0)), 0.004, 14)


# --- What belongs to one machine -----------------------------------------------------------------

## Blackglass Cut: shard k of the row, the longest first. Its own material, so that one can ring alone.
static func shard(k: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "Shard%d" % k
	m.mesh = AnvilHubs.shard_mesh(k % 5)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.1, 0.07, 0.16).lerp(Color(0.2, 0.14, 0.3), k / 7.0)
	glass.roughness = 0.12
	glass.metallic_specular = 0.7
	glass.emission_enabled = true
	glass.emission = Color(0.62, 0.48, 1.0)
	glass.emission_energy_multiplier = 0.0
	m.material_override = glass
	var tall: float = 2.05 - k * 0.15
	m.scale = Vector3(tall * 0.95, tall, tall * 0.8)
	m.visibility_range_end = SEE_M
	return m


## The light on the glass: the face's own shape once more (anvil_hubs.gd _blackglass_cut).
static func face_light() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = AnvilHubs.glass_face_mesh(62.0, 13.4, -2.3, 1715)
	m.material_override = _shader("glass")
	m.position = Vector3(0, 0, -27.0 - 4.15)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	return m


static func ribbon(length: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 150
	for k: int in n + 1:
		for side: float in [-0.5, 0.5]:
			st.set_uv(Vector2(float(k) / n, side))
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(side, -length * k / n, 0))
	for k: int in n:
		for i: int in [0, 1, 2, 2, 1, 3]:
			st.add_index(k * 2 + i)
	var m := MeshInstance3D.new()
	m.name = "Ribbon"
	m.mesh = st.commit()
	m.custom_aabb = AABB(Vector3(-6, -length - 2.0, -3), Vector3(12, length + 4.0, 7))
	var steel: ShaderMaterial = _shader("ribbon")
	steel.set_shader_parameter("len", length)
	m.material_override = steel
	m.visibility_range_end = 170.0
	return m


## The turntable's gangplanks, one at each end of the deck: foot and head in the deck's own metres.
const PLANK: Array[Vector3] = [Vector3(6.4, 0.14, 3.3), Vector3(6.4, 1.0, 1.25)]


## A gangplank at each end of the turntable's deck, and a bell. (The deck is 1 m up, more than Lumi hops.)
static func deck_gear() -> Node3D:
	var root := Node3D.new()
	var b := _b(17)
	for s: float in [-1.0, 1.0]:
		var half := Basis(Vector3.UP, 0.0 if s > 0.0 else PI)
		var t: Transform3D = Transform3D(half, Vector3.ZERO) * plank()
		var long: float = PLANK[0].distance_to(PLANK[1])
		for k: int in 4:
			b.box(TIMBER, Vector3(0.36, 0.07, long), t * _x(Vector3(-0.57 + k * 0.38, 0, 0)), 0.012)
		for k: int in 5:
			b.box(IRON, Vector3(1.5, 0.035, 0.06), t * _x(Vector3(0, 0.045, -long * 0.42 + k * long * 0.21)), 0.008)
		for x: float in [-0.7, 0.7]:
			b.rod(DARK, t * Vector3(x, -0.05, long * 0.25), half * Vector3(PLANK[1].x + x, 0.35, PLANK[1].z), 0.04, 6)
		b.box("hazard", Vector3(1.54, 0.05, 0.12), t * _x(Vector3(0, 0.035, long * 0.5 - 0.04)), 0.01)
	var post := Vector3(7.6, 1.0, -0.95)
	b.rod(IRON, post, post + Vector3(0, 1.35, 0), 0.045, 8)
	b.rod(IRON, post + Vector3(0, 1.3, 0), post + Vector3(0, 1.3, 0.42), 0.035, 7)
	root.add_child(_mesh(b, "Body"))
	var bell := _b(18)
	bell.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, -0.01, 0), Vector3(0.1, -0.08, 0), Vector3(0.12, -0.2, 0), Vector3(0.18, -0.29, 1), Vector3(0.15, -0.29, 1), Vector3(0.08, -0.1, 0), Vector3(0, -0.06, 0)]), 18), Transform3D.IDENTITY)
	bell.rod(CREAM, Vector3(0, -0.2, 0), Vector3(0, -0.56, 0), 0.014, 5)
	bell.cyl(ACCENT, 0.03, 0.1, _x(Vector3(0, -0.64, 0)), 0.01, 8)
	var arm: MeshInstance3D = _mesh(bell, "Arm")
	arm.position = post + Vector3(0, 1.28, 0.38)
	root.add_child(arm)
	return root


## The +X end's plank: its middle, +Z down it.
static func plank() -> Transform3D:
	var down: Vector3 = (PLANK[0] - PLANK[1]).normalized()
	return Transform3D(Basis(Vector3.RIGHT, down.cross(Vector3.RIGHT).normalized(), down), (PLANK[0] + PLANK[1]) * 0.5)


## Tins turned bottom up under the Manifold Tree, to be dripped on.
static func tins(at: Array[Vector3]) -> MeshInstance3D:
	var b := _b(19)
	for k: int in at.size():
		var r: float = 0.46 - 0.045 * k
		var h: float = 0.5 - 0.03 * k
		var t: Transform3D = _x(at[k], Vector3(0, k * 40.0, 0))
		b.add([CLAY, "paint:#4f7f86", "paint:#b98a35"][k % 3], KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 1), Vector3(r * 0.92, h, 1), Vector3(0, h + 0.02, 0)]), 20), t)
		b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(r + 0.03, 0, 1), Vector3(r + 0.03, 0.05, 1), Vector3(r - 0.02, 0.05, 1)]), 20), t)
		b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(r * 0.92 + 0.015, h - 0.03, 1), Vector3(r * 0.92 + 0.015, h + 0.02, 1), Vector3(r * 0.8, h + 0.02, 1)]), 20), t)
	return _mesh(b, "Tins")


## Old Smelt: the big flower by the pump. "Head" turns on its stalk.
static func flower() -> Node3D:
	var root := Node3D.new()
	var b := _b(20)
	b.add(CLAY, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.36, 0, 1), Vector3(0.5, 0.6, 0), Vector3(0.57, 0.6, 1), Vector3(0.58, 0.76, 1), Vector3(0.48, 0.76, 1), Vector3(0.45, 0.66, 0), Vector3(0, 0.66, 0)]), 20), Transform3D.IDENTITY)
	b.cyl(SOIL, 0.45, 0.04, _x(Vector3(0, 0.65, 0)), 0.01, 16)
	b.tube("paint:#4f8a3f", PackedVector3Array([Vector3(0, 0.6, 0), Vector3(0.05, 1.2, -0.05), Vector3(0, 1.85, 0)]), 0.045, 9, 0.2)
	for k: int in 5:
		var a: float = TAU * k / 5.0 + 0.4
		var leaf := Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.5 - 0.1 * (k % 2))
		b.add(LEAF[k % 3], KitMesh.pebble(k % 4), Transform3D(leaf * Basis.from_scale(Vector3(0.38, 0.05, 0.17)), Vector3(cos(a) * 0.3, 0.92 + 0.13 * k, -sin(a) * 0.3)))
	root.add_child(_mesh(b, "Body"))
	var h := _b(21)
	for k: int in 14:
		var a: float = TAU * k / 14.0
		var out := Vector3(cos(a), sin(a), 0)
		var petal := Basis(Vector3.BACK, a) * Basis(Vector3.UP, -0.28 if k % 2 == 0 else -0.1)
		h.add("paint:#f0b63c" if k % 2 == 0 else "paint:#e99a2e", KitMesh.pebble(k % 4), Transform3D(petal * Basis.from_scale(Vector3(0.27, 0.13, 0.03)), out * 0.46 + Vector3(0, 0, 0.05)))
	h.add("paint:#5a3a22", KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3(0.3, 0.3, 0.12)), Vector3(0, 0, 0.05)))
	h.add("paint:#7a5230", KitMesh.pebble(2), Transform3D(Basis.from_scale(Vector3(0.17, 0.17, 0.1)), Vector3(0, 0, 0.1)))
	h.add("paint:#4f8a3f", KitMesh.pebble(3), Transform3D(Basis.from_scale(Vector3(0.22, 0.22, 0.12)), Vector3(0, 0, -0.08)))
	var head: MeshInstance3D = _mesh(h, "Head")
	head.position = Vector3(0, 1.88, 0)
	root.add_child(head)
	return root


# --- What a machine sends out ---------------------------------------------------------------------

## Soft puffs or petals from these points (one draw call). Animate "age" 0..1. want: the uniforms of
## machines_b_puff.gdshader, and per (puffs a point), ring (they spread the way they stand round the middle).
static func puffs(from: Array[Vector3], want: Dictionary) -> MultiMeshInstance3D:
	var per: int = int(want.get("per", 6))
	var life: float = float(want.get("life", 0.5))
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = from.size() * per
	var box := AABB(from[0], Vector3.ZERO)
	var mid := Vector3.ZERO
	for at: Vector3 in from:
		mid += at / from.size()
	for k: int in mm.instance_count:
		@warning_ignore("integer_division")
		var at: Vector3 = from[k / per]
		box = box.expand(at)
		var way: float = fposmod(atan2(at.z - mid.z, at.x - mid.x) / TAU, 1.0) if want.has("ring") else rng.randf()
		mm.set_instance_transform(k, Transform3D(Basis(), at))
		var start: float = 0.0 if want.has("ring") else (float(k % per) + rng.randf() * 0.8) / per * (1.0 - life)
		mm.set_instance_custom_data(k, Color(start, way, rng.randf_range(0.7, 1.25), 0))
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	var mat: ShaderMaterial = _shader("puff")
	for key: String in want:
		if not key in ["per", "ring"]:
			mat.set_shader_parameter(key, want[key])
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var drift: Vector3 = want.get("drift", Vector3(0, 4, 0))
	m.custom_aabb = box.merge(AABB(box.position + drift, box.size)).grow(float(want.get("spread", 1.0)) + float(want.get("size_to", 2.0)) + 1.0)
	return m


## Many small pieces of one mesh that come one after another. Animate "grow" 0..1.
static func row(mesh: Mesh, at: Array[Transform3D], colors: Array[Color], order: PackedFloat32Array, glow: float = 0.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = at.size()
	for k: int in at.size():
		mm.set_instance_transform(k, at[k])
		mm.set_instance_color(k, colors[k])
		mm.set_instance_custom_data(k, Color(order[k], fposmod(k * 0.618, 1.0), 0, 0))
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	var mat: ShaderMaterial = _shader("grow")
	mat.set_shader_parameter("glow", glow)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 170.0
	return m


## A leaf 1 m long from its foot at the origin, folded a little along the middle.
static func leaf_mesh() -> ArrayMesh:
	if not _meshes.has("leaf"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var p: Array[Vector3] = [Vector3.ZERO, Vector3(-0.26, 0.42, 0.1), Vector3(0, 0.5, 0), Vector3(0.26, 0.42, 0.1), Vector3(0, 1.0, 0.08)]
		for tri: Array in [[0, 1, 2], [0, 2, 3], [1, 4, 2], [2, 4, 3]]:
			for i: int in tri:
				st.add_vertex(p[i])
		st.generate_normals()
		_meshes["leaf"] = st.commit()
	return _meshes["leaf"]


## A lathe with UV.y from 0 at its foot to 1 at its top (the lit shader's gradient).
static func _turned(profile: PackedVector2Array, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low: float = profile[0].y
	var tall: float = maxf(profile[profile.size() - 1].y - low, 0.01)
	for p: Vector2 in profile:
		for k: int in sides + 1:
			var a: float = TAU * k / sides
			st.set_uv(Vector2(float(k) / sides, (p.y - low) / tall))
			st.add_vertex(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
	for i: int in profile.size() - 1:
		for k: int in sides:
			var a: int = i * (sides + 1) + k
			for v: int in [a, a + 1, a + sides + 1, a + sides + 1, a + 1, a + sides + 2]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()


static func _lit(mesh: Mesh, tint: Color, energy: float, ribs: float = 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	var mat: ShaderMaterial = _shader("lit")
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("energy", energy)
	mat.set_shader_parameter("ribs", ribs)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## A paper lantern, 0.75 m tall, open at the foot, its foot at the origin.
static func paper_lantern(k: int = 0) -> MeshInstance3D:
	if not _meshes.has("lantern"):
		_meshes["lantern"] = _turned(PackedVector2Array([Vector2(0.17, 0), Vector2(0.27, 0.1), Vector2(0.33, 0.28), Vector2(0.34, 0.46), Vector2(0.27, 0.64), Vector2(0.12, 0.74), Vector2(0.0, 0.76)]), 14)
	return _lit(_meshes["lantern"], [PAPER, Color(1.0, 0.62, 0.26), Color(1.0, 0.38, 0.15)][k % 3], 0.95, 6.0)


## A band of light round something r metres thick.
static func band(r: float, tall: float, tint: Color = Color(1.0, 0.7, 0.36)) -> MeshInstance3D:
	return _lit(_turned(PackedVector2Array([Vector2(r, -tall * 0.5), Vector2(r + 0.12, 0), Vector2(r, tall * 0.5)]), 40), tint, 1.6)


static func coals() -> MeshInstance3D:
	return _lit(_turned(PackedVector2Array([Vector2(0.33, 0), Vector2(0.27, 0.06), Vector2(0.14, 0.11), Vector2(0, 0.12)]), 12), Color(1.0, 0.34, 0.1), 0.35)


## A tin on a paper parachute; its foot at the origin.
static func can(k: int, chute: bool) -> Node3D:
	var root := Node3D.new()
	var b := _b(22)
	_can(b, Transform3D.IDENTITY, k)
	if chute:
		var top := Vector3(0, 1.25, 0)
		b.add(CREAM, KitMesh.lathe(PackedVector3Array([Vector3(0.5, -0.32, 1), Vector3(0.42, -0.12, 0), Vector3(0.24, 0.02, 0), Vector3(0, 0.07, 0), Vector3(0.23, -0.01, 0), Vector3(0.4, -0.14, 0), Vector3(0.48, -0.32, 1)]), 8), _x(top))
		for q: int in 4:
			var a: float = TAU * q / 4.0
			b.rod(CREAM, Vector3(0, 0.2, 0), top + Vector3(cos(a) * 0.48, -0.31, sin(a) * 0.48), 0.008, 4)
	root.add_child(_mesh(b, "Can"))
	return root


static func sheet() -> MeshInstance3D:
	var b := _b(23)
	b.box(CREAM, Vector3(0.5, 0.012, 0.68), Transform3D.IDENTITY, 0.002)
	for k: int in 5:
		b.box(DARK, Vector3(0.34 - 0.05 * (k % 3), 0.014, 0.012), _x(Vector3(-0.02 * (k % 3), 0.001, -0.22 + k * 0.1)), 0.0)
	return _mesh(b, "Sheet")


static func chestnut() -> MeshInstance3D:
	var b := _b(24)
	b.add("paint:#6b2f1a", KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3(0.09, 0.075, 0.09)), Vector3.ZERO))
	b.add("paint:#d8b98a", KitMesh.pebble(2), Transform3D(Basis.from_scale(Vector3(0.05, 0.03, 0.05)), Vector3(0, -0.055, 0)))
	return _mesh(b, "Chestnut")


static func drop() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	if not _meshes.has("drop"):
		_meshes["drop"] = _turned(PackedVector2Array([Vector2(0, 0), Vector2(0.09, 0.05), Vector2(0.1, 0.12), Vector2(0.05, 0.25), Vector2(0, 0.38)]), 10)
		var water := StandardMaterial3D.new()
		water.albedo_color = Color(0.72, 0.86, 0.9, 0.8)
		water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		water.roughness = 0.05
		_meshes["water"] = water
	m.mesh = _meshes["drop"]
	m.material_override = _meshes["water"]
	return m


static func rainbow(r: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 49:
		var a: float = PI * k / 48.0
		for side: int in 2:
			st.set_uv(Vector2(k / 48.0, side))
			st.add_vertex(Vector3(cos(a), sin(a), 0) * (r - side * r * 0.13))
	for k: int in 48:
		for i: int in [0, 1, 2, 2, 1, 3]:
			st.add_index(k * 2 + i)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _shader("bow")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m
