extends RefCounted
## The hot side of the casting yard: the cupola, the ladle on its bogie, the stream, the moulds and the
## vents that cool them. Reached through cast_props.gd, which has the list of what moves them.

const Kit := preload("res://planet/planets/anvil/cast_kit.gd")
const FLAME: Shader = preload("res://planet/planets/anvil/cast_flame.gdshader")
const DIAL: Shader = preload("res://planet/planets/anvil/cast_dial.gdshader")

const MOUTH_Y: float = 5.55
const TRUNNION_Y: float = 1.45
const TILT_MAX: float = 0.85                # rad
const GATE_Z: float = -3.3                  # every pouring cup is on this line, under the ladle's lip
const FILL_DEEP: float = 0.28
const MOULD_R: Dictionary = {"ring": 1.5, "copper": 1.5, "glass": 1.75, "two_gates": 2.0, "bronze": 2.0, "cool": 2.3, "cold": 2.3, "turning": 2.8, "steel": 2.8}
const DIAL_SWEEP: float = 2.18        # rad either side of straight up


# --- The cupola ------------------------------------------------------------------------------------------

## The furnace: brick hearth with an open arch on the glowing bath, a riveted shell, its lining showing at
## the top, a blower, a chimney behind the crane's rail. "Mouth" takes the crates (MOUTH_Y), "Spout" is where
## it runs into the ladle, "Gauge/Needle", "Gauge/Band", "Valve" and "Seat" stand in front on the right.
static func furnace() -> Node3D:
	var root: Node3D = Kit.node("Furnace")
	var b: KitMesh.Builder = Kit.builder(8200)
	var id := Transform3D.IDENTITY
	var gap: float = deg_to_rad(74.0)
	var arc: float = 360.0 - 74.0
	var turn := Transform3D(Basis(Vector3.UP, -(PI * 0.5 + gap * 0.5)), Vector3.ZERO)   # the gap looks along +Z
	b.add("concrete", KitMesh.bevel_cylinder(1.95, 0.14, 0.04, 28), id)
	b.add("cast:brick", Kit.lathe(PackedVector3Array([Vector3(1.56, 0.12, 1), Vector3(1.56, 0.5, 0), Vector3(1.5, 0.55, 1), Vector3(1.5, 1.95, 0), Vector3(0.95, 1.95, 0)]), 40), id)
	b.add("cast:brick", Kit.lathe(PackedVector3Array([Vector3(1.5, 1.95, 0), Vector3(1.5, 2.95, 0)]), 32, arc), turn)
	b.add("cast:brick", Kit.lathe(PackedVector3Array([Vector3(1.5, 2.95, 0), Vector3(1.5, 3.25, 0), Vector3(1.4, 3.3, 1)]), 40), id)
	# Cast iron round the arch, and the iron that holds the brick together.
	var wide: float = rad_to_deg(gap) + 12.0
	var front := Transform3D(Basis(Vector3.UP, -(PI * 0.5 - deg_to_rad(wide) * 0.5)), Vector3.ZERO)
	for y: Vector2 in [Vector2(1.82, 1.98), Vector2(2.9, 3.1)]:
		b.add(Kit.IRON_DARK, Kit.lathe(PackedVector3Array([Vector3(1.3, y.x, 1), Vector3(1.62, y.x, 1), Vector3(1.64, y.x + 0.02, 1), Vector3(1.64, y.y - 0.02, 1), Vector3(1.62, y.y, 1), Vector3(1.3, y.y, 1)]), 16, wide), front)
	for s: float in [-1.0, 1.0]:
		var a: float = PI * 0.5 + s * (gap * 0.5 + 0.045)
		var out := Vector3(cos(a), 0, sin(a))
		Kit.box(b, Kit.IRON_DARK, Vector3(0.34, 1.0, 0.16), Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), out * 1.47 + Vector3(0, 2.44, 0)), 0.02)
	for y: float in [0.72, 1.5, 3.2]:
		b.add(Kit.IRON, Kit.lathe(PackedVector3Array([Vector3(1.5, y - 0.06, 1), Vector3(1.535, y - 0.055, 1), Vector3(1.535, y + 0.055, 1), Vector3(1.5, y + 0.06, 1)]), 40), id)
	for k: int in 7:
		var a: float = PI * 0.5 + gap * 0.5 + 0.3 + k * (TAU - gap - 0.6) / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		if absf(a - TAU) < 0.3:
			continue   # the spout is there
		Kit.bar(b, Kit.IRON, out * 1.56 + Vector3(0, 0.12, 0), out * 1.56 + Vector3(0, 3.3, 0), 0.12, 0.07)
		for y: float in [0.72, 1.5, 3.2]:
			b.add("steel", KitMesh.bolt(0.045, 0.05), KitMesh.look_y(out * 1.59 + Vector3(0, y, 0), out), -1.0, 0.0)
	# An ash door low down.
	Kit.box(b, Kit.IRON_DARK, Vector3(0.7, 0.62, 0.1), Kit.at(Vector3(0, 0.95, 1.5)), 0.02)
	Kit.box(b, "cast:rust", Vector3(0.54, 0.46, 0.05), Kit.at(Vector3(0.0, 0.95, 1.56)), 0.012)
	for y: float in [0.82, 1.08]:
		Kit.box(b, Kit.IRON, Vector3(0.6, 0.05, 0.03), Kit.at(Vector3(-0.02, y, 1.595)), 0.006)
	b.rod("steel", Vector3(0.2, 0.86, 1.62), Vector3(0.2, 1.04, 1.62), 0.016, 6)
	# The shell over it, lapped and riveted, then the brick of the lining at the lip.
	b.add("cast:rust", Kit.lathe(PackedVector3Array([Vector3(1.38, 3.28, 1), Vector3(1.38, 4.2, 0), Vector3(1.41, 4.22, 1), Vector3(1.41, 4.34, 1), Vector3(1.35, 4.36, 0), Vector3(1.32, 5.1, 0), Vector3(1.37, 5.12, 1), Vector3(1.37, 5.26, 1), Vector3(1.25, 5.26, 1)]), 40), id)
	Kit.rivets_round(b, id, 1.41, 4.28, 26)
	Kit.rivets_round(b, id, 1.37, 5.19, 26)
	b.add("cast:brick", Kit.lathe(PackedVector3Array([Vector3(1.24, 5.2, 0), Vector3(1.24, 5.5, 0.3), Vector3(1.2, 5.53, 1), Vector3(0.92, 5.53, 0.6)]), 32), id)
	# The charging hood: a flared half collar at the back that keeps the crates' load in.
	var hood := Transform3D(Basis(Vector3.UP, deg_to_rad(12.0)), Vector3.ZERO)
	b.add("cast:rust", Kit.lathe(PackedVector3Array([Vector3(1.38, 5.1, 1), Vector3(1.86, 5.95, 0), Vector3(1.88, 6.0, 1), Vector3(1.84, 6.0, 1), Vector3(1.34, 5.12, 1)]), 24, -204.0 + 360.0 + 48.0), hood * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	# The wind belt and its pipes into the hearth, each with a peep glass.
	b.add(Kit.GREEN, Kit.lathe(PackedVector3Array([Vector3(1.4, 3.5, 0), Vector3(1.74, 3.5, 1), Vector3(1.78, 3.54, 1), Vector3(1.78, 3.92, 1), Vector3(1.74, 3.96, 1), Vector3(1.38, 3.96, 0)]), 40), id)
	Kit.rivets_round(b, id, 1.78, 3.86, 24)
	for k: int in 6:
		var a: float = PI * 0.5 + 0.95 + k * (TAU - 1.9) / 5.0
		var out := Vector3(cos(a), 0, sin(a))
		b.tube(Kit.GREEN, PackedVector3Array([out * 1.68 + Vector3(0, 3.55, 0), out * 1.74 + Vector3(0, 3.16, 0), out * 1.5 + Vector3(0, 2.86, 0)]), 0.075, 8, 0.12)
		b.cyl("cast:bronze", 0.05, 0.05, KitMesh.look_y(out * 1.76 + Vector3(0, 3.2, 0), out), 0.01, 8)
	_gallery(b)
	_blower(b)
	_door(b)
	# The spout, clay in an iron trough.
	Kit.box(b, Kit.IRON_DARK, Vector3(1.3, 0.05, 0.36), Kit.at(Vector3(1.98, 1.94, 0), Vector3(0, 0, -5)), 0.01)
	for z: float in [-0.17, 0.17]:
		Kit.box(b, Kit.IRON_DARK, Vector3(1.3, 0.2, 0.04), Kit.at(Vector3(1.98, 2.02, z), Vector3(0, 0, -5)), 0.01)
		Kit.box(b, "cast:sand", Vector3(1.28, 0.13, 0.08), Kit.at(Vector3(1.97, 2.01, z * 0.7), Vector3(0, 0, -5)), 0.02)
	Kit.box(b, "cast:sand", Vector3(1.28, 0.05, 0.3), Kit.at(Vector3(1.97, 1.98, 0), Vector3(0, 0, -5)), 0.01)
	Kit.bar(b, Kit.IRON, Vector3(1.5, 1.3, 0), Vector3(2.3, 1.9, 0), 0.07, 0.05)
	_gauge_stand(b)
	Kit.commit(b, "Body", root)
	# Inside: the lining glows with the bath.
	b = Kit.builder(8201)
	b.add("cast:lining", Kit.lathe(PackedVector3Array([Vector3(1.3, 2.98, 0), Vector3(0.98, 2.98, 0), Vector3(0.98, 1.9, 0)]), 28, arc), turn)
	b.add("cast:lining", Kit.lathe(PackedVector3Array([Vector3(0.0, 2.98, 0), Vector3(1.3, 2.98, 0)]), 28), Kit.at(Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 5.96, 0)))
	b.add("cast:lining", Kit.lathe(PackedVector3Array([Vector3(0.93, 5.53, 0), Vector3(0.9, 4.7, 0), Vector3(0.0, 4.7, 0)]), 28), id)
	for s: float in [-1.0, 1.0]:
		var a: float = PI * 0.5 + s * gap * 0.5
		var out := Vector3(cos(a), 0, sin(a))
		Kit.box(b, "cast:lining", Vector3(0.5, 1.06, 0.05), Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), out * 1.2 + Vector3(0, 2.45, 0)), 0.01)
	# Lining and coke hang under "Melt", so whatever heats the bath heats them.
	var bath: MeshInstance3D = _bath(root, "Melt", 1.24, Vector3(0, 2.06, 0), "steel")
	var inside: MeshInstance3D = Kit.commit(b, "Lining", bath)
	inside.position = -bath.position
	var lining: ShaderMaterial = Kit.brick(0.0, 90.0, 99.0)
	lining.set_shader_parameter("hot", 1.0)
	inside.set_surface_override_material(0, lining)
	Kit.hot(root, inside)
	# The coke bed inside the lip, and the flame over it.
	b = Kit.builder(8202)
	Kit.heap(b, "cast:sand", Vector3(0, 4.72, 0), Vector3(0.88, 0.34, 0.88), 2)
	var bed: MeshInstance3D = Kit.commit(b, "Bed", bath)
	bed.position = -bath.position
	var bed_mat: ShaderMaterial = Kit.melt("steel", {"grain": 7.0, "cold_col": Color(0.05, 0.05, 0.052), "cold_metal": 0.0, "share": 0.72})
	bed_mat.set_meta("own_look", true)
	bed.set_surface_override_material(0, bed_mat)
	Kit.hot(root, bed)
	var flame: Node3D = Kit.frame("Flame", Vector3(0, 5.2, 0), root)
	for k: int in 3:
		var card := MeshInstance3D.new()
		card.name = "Card%d" % k
		var q := QuadMesh.new()
		q.size = Vector2([1.5, 0.95, 0.8][k], [1.5, 1.95, 1.2][k])
		q.center_offset = Vector3([0.0, 0.22, -0.3][k], q.size.y * 0.5, 0.12 * k)
		card.mesh = q
		card.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2.2, 2))
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.material_override = Kit.shader_mat(FLAME, {"seed": float(k) * 0.37})
		Kit.hot(root, card)
		flame.add_child(card)
	_stack(root)
	_gauge(root)
	var valve: Node3D = Kit.frame("Valve", Vector3(1.15, 1.16, 2.72), root)
	valve.rotation.x = -0.5
	b = Kit.builder(8203)
	Kit.handwheel(b, Kit.RED, id, 0.32)
	b.rod("steel", Vector3(0.27, 0, 0), Vector3(0.27, 0, 0.13), 0.025, 8)
	Kit.commit(b, "Wheel", valve)
	Kit.marker("Mouth", Vector3(0, MOUTH_Y, 0), root)
	Kit.marker("Spout", Vector3(2.63, 1.96, 0), root)
	Kit.marker("SmokeAt", Vector3(0, 14.4, -8.6), root)
	Kit.marker("Seat", Vector3(1.15, 0.06, 3.5), root)
	Kit.hot_light(root, Vector3(0, 2.7, 1.7), 3.4, 7.5)
	Kit.set_heat(root, 0.0)
	return root


## A round bath of metal: a disc fine enough for its skin to drift.
static func _bath(root: Node3D, nm: String, r: float, pos: Vector3, metal: String) -> MeshInstance3D:
	var b: KitMesh.Builder = Kit.builder(8204)
	b.add("cast:melt", Kit.lathe(PackedVector3Array([Vector3(r, 0, 0), Vector3(0, 0, 0)]), 36), Transform3D.IDENTITY, 0.5, 0.0)
	var mi: MeshInstance3D = Kit.commit(b, nm, root)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_surface_override_material(0, Kit.melt(metal))
	Kit.hot(root, mi)
	return mi


## The stage round the back of the shell, for the one who watched the charge, and its ladder.
static func _gallery(b: KitMesh.Builder) -> void:
	var turn := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var y: float = 4.4
	b.add("cast:tread", Kit.lathe(PackedVector3Array([Vector3(1.42, y, 1), Vector3(2.2, y, 1), Vector3(2.2, y + 0.06, 1), Vector3(1.42, y + 0.06, 1)]), 20, 180.0), turn)
	for k: int in 6:
		var a: float = PI + PI * k / 5.0
		var out := Vector3(cos(a), 0, sin(a))
		Kit.bar(b, Kit.IRON, out * 1.36 + Vector3(0, y - 0.55, 0), out * 2.1 + Vector3(0, y, 0), 0.05, 0.05)
		b.rod(Kit.OCHRE, out * 2.14 + Vector3(0, y, 0), out * 2.14 + Vector3(0, y + 1.0, 0), 0.024, 6)
	for h: float in [0.5, 1.0]:
		var line := PackedVector3Array()
		for k: int in 17:
			line.append(Vector3(cos(PI + PI * k / 16.0) * 2.14, y + h, sin(PI + PI * k / 16.0) * 2.14))
		b.tube(Kit.OCHRE, line, 0.022, 6)
	for x: float in [-0.2, 0.2]:
		b.rod(Kit.OCHRE, Vector3(1.1 + x, 0.1, -2.16), Vector3(1.1 + x, y + 0.9, -2.16), 0.024, 6)
	for k: int in 14:
		b.rod("steel", Vector3(0.9, 0.4 + k * 0.3, -2.16), Vector3(1.3, 0.4 + k * 0.3, -2.16), 0.015, 5)


## The fan on its bed, and the pipe that takes the wind up to the belt.
static func _blower(b: KitMesh.Builder) -> void:
	var o := Vector3(-3.0, 0, 0.7)
	Kit.box(b, "concrete", Vector3(1.5, 0.3, 1.4), Kit.at(o + Vector3(0, 0.13, 0)), 0.04)
	b.cyl(Kit.GREEN, 0.68, 0.46, Kit.at(o + Vector3(0, 1.0, -0.23), Vector3(90, 0, 0)), 0.05, 28)
	for z: float in [-0.2, 0.26]:
		b.cyl(Kit.GREEN, 0.72, 0.035, Kit.at(o + Vector3(0, 1.0, z - 0.03), Vector3(90, 0, 0)), 0.01, 28)
	b.cyl("dark_steel", 0.28, 0.06, Kit.at(o + Vector3(0, 1.0, 0.27), Vector3(90, 0, 0)), 0.02, 18)
	for k: int in 6:
		var a: float = PI * k / 6.0
		b.rod("steel", o + Vector3(cos(a) * 0.27, 1.0 + sin(a) * 0.27, 0.345), o + Vector3(-cos(a) * 0.27, 1.0 - sin(a) * 0.27, 0.345), 0.01, 5)
	for x: float in [-0.45, 0.45]:
		Kit.bar(b, Kit.IRON, o + Vector3(x, 0.28, 0), o + Vector3(x * 0.8, 0.75, 0), 0.12, 0.4)
	b.cyl(Kit.IRON, 0.24, 0.6, Kit.at(o + Vector3(0, 1.0, -0.95), Vector3(90, 0, 0)), 0.03, 16)
	Kit.box(b, Kit.IRON, Vector3(0.4, 0.5, 0.5), Kit.at(o + Vector3(0, 0.52, -0.65)), 0.03)
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([o + Vector3(0.42, 1.2, 0), o + Vector3(0.42, 3.73, 0), Vector3(-1.55, 3.73, 0.35)]), 0.23, Kit.GREEN)


## The hearth's iron door, swung open to the left.
static func _door(b: KitMesh.Builder) -> void:
	var hinge := Transform3D(Basis(Vector3.UP, deg_to_rad(-112.0)), Vector3(-1.08, 2.42, 1.32))
	Kit.box(b, Kit.IRON_DARK, Vector3(0.92, 0.96, 0.06), hinge * Kit.at(Vector3(0.5, 0, 0)), 0.02)
	Kit.box(b, "cast:brick", Vector3(0.78, 0.82, 0.1), hinge * Kit.at(Vector3(0.5, 0, -0.07)), 0.02)
	for y: float in [-0.3, 0.3]:
		Kit.box(b, Kit.IRON, Vector3(0.96, 0.07, 0.03), hinge * Kit.at(Vector3(0.44, y, 0.045)), 0.008)
		b.cyl("steel", 0.04, 0.16, hinge * Kit.at(Vector3(0, y - 0.08, 0.03)), 0.008, 10)
	b.rod("steel", hinge * Vector3(0.84, -0.12, 0.1), hinge * Vector3(0.84, 0.12, 0.1), 0.018, 6)


## The flue goes into the ground before the crane's rail and comes up in the chimney behind it.
static func _stack(root: Node3D) -> void:
	var b: KitMesh.Builder = Kit.builder(8205)
	Kit.box(b, "cast:brick", Vector3(1.0, 1.15, 2.6), Kit.at(Vector3(0, 0.45, -2.6)), 0.03)
	Kit.box(b, "concrete", Vector3(1.14, 0.1, 2.66), Kit.at(Vector3(0, 1.06, -2.6)), 0.02)
	Kit.box(b, "cast:brick", Vector3(1.0, 1.0, 0.9), Kit.at(Vector3(0, 0.05, -4.1), Vector3(-34, 0, 0)), 0.03)
	for z: float in [-1.9, -3.3]:
		Kit.box(b, Kit.IRON, Vector3(1.06, 0.07, 0.07), Kit.at(Vector3(0, 0.8, z)), 0.01)
	var c := Vector3(0, 0, -8.6)
	Kit.box(b, "concrete", Vector3(2.3, 0.3, 2.3), Kit.at(c + Vector3(0, 0.1, 0)), 0.04)
	Kit.box(b, "cast:brick_stack", Vector3(1.9, 2.1, 1.9), Kit.at(c + Vector3(0, 1.2, 0)), 0.02)
	Kit.box(b, "concrete", Vector3(2.06, 0.14, 2.06), Kit.at(c + Vector3(0, 2.3, 0)), 0.03)
	Kit.box(b, Kit.IRON_DARK, Vector3(0.6, 0.7, 0.06), Kit.at(c + Vector3(0, 0.75, 0.96)), 0.015)
	b.add("cast:brick_stack", Kit.lathe(PackedVector3Array([Vector3(0.86, 2.36, 0), Vector3(0.6, 13.3, 0), Vector3(0.68, 13.36, 1), Vector3(0.68, 13.56, 0), Vector3(0.75, 13.62, 1), Vector3(0.75, 13.95, 1), Vector3(0.44, 13.95, 1), Vector3(0.42, 12.5, 0)]), 28), Kit.at(c))
	for k: int in 7:
		var y: float = 3.4 + k * 1.5
		var r: float = lerpf(0.86, 0.6, (y - 2.36) / 10.94)
		b.add("cast:rust", Kit.lathe(PackedVector3Array([Vector3(r, y - 0.05, 1), Vector3(r + 0.022, y - 0.045, 1), Vector3(r + 0.02, y + 0.045, 1), Vector3(r - 0.002, y + 0.05, 1)]), 28), Kit.at(c))
	for k: int in 34:   # step irons
		var y: float = 2.7 + k * 0.31
		var z: float = lerpf(0.86, 0.6, (y - 2.36) / 10.94)
		var x: float = 0.13 * (1 if k % 2 else -1)
		Kit.box(b, "dark_steel", Vector3(0.2, 0.02, 0.1), Kit.at(c + Vector3(x, y, z + 0.03)), 0.005)
	Kit.commit(b, "Stack", root)


static func _gauge_stand(b: KitMesh.Builder) -> void:
	var o := Vector3(2.75, 0, 2.05)
	b.cyl(Kit.IRON, 0.34, 0.12, Kit.at(o + Vector3(0, -0.01, 0)), 0.02, 20)
	b.add(Kit.GREEN, Kit.lathe(PackedVector3Array([Vector3(0.24, 0.1, 1), Vector3(0.12, 0.3, 0.2), Vector3(0.095, 1.5, 0), Vector3(0.14, 1.62, 1), Vector3(0.1, 1.74, 0.4), Vector3(0.1, 2.5, 0)]), 16), Kit.at(o))
	# The air pipe to the dial, and the one the valve works on.
	b.tube("cast:copper", PackedVector3Array([Vector3(1.72, 3.7, 0.6), Vector3(2.4, 3.7, 1.2), o + Vector3(0, 1.0, -0.22), Vector3(1.15, 0.12, 2.3)]), 0.03, 7, 0.3)
	b.cyl(Kit.IRON, 0.2, 0.1, Kit.at(Vector3(1.15, 0, 2.5)), 0.02, 16)
	b.rod(Kit.IRON, Vector3(1.15, 0.08, 2.5), Vector3(1.15, 0.95, 2.5), 0.07, 12)
	Kit.box(b, Kit.IRON, Vector3(0.2, 0.22, 0.24), Kit.at(Vector3(1.15, 1.04, 2.52), Vector3(-28, 0, 0)), 0.03)
	b.rod("steel", Vector3(1.15, 1.06, 2.54), Vector3(1.15, 1.16, 2.72), 0.028, 8)
	Kit.box(b, "cast:tread", Vector3(1.0, 0.05, 0.9), Kit.at(Vector3(1.15, 0.03, 3.5)), 0.01)
	Kit.box(b, "hazard", Vector3(1.0, 0.052, 0.07), Kit.at(Vector3(1.15, 0.031, 3.95)), 0.006)


## The gauge: two metres of enamel, so it reads from the camera. The node's +Z is its face.
static func _gauge(root: Node3D) -> void:
	var g: Node3D = Kit.frame("Gauge", Vector3(2.75, 2.75, 2.12), root)
	g.rotation = Vector3(-0.2, -0.1, 0)
	var b: KitMesh.Builder = Kit.builder(8206)
	var up := Kit.at(Vector3.ZERO, Vector3(90, 0, 0))     # a lathe's +Y becomes +Z
	b.add(Kit.IRON_DARK, Kit.lathe(PackedVector3Array([Vector3(0, -0.22, 0), Vector3(0.8, -0.22, 1), Vector3(0.94, -0.14, 0.3), Vector3(0.96, 0.0, 0)]), 44), up)
	b.add("cast:bronze", Kit.lathe(PackedVector3Array([Vector3(0.96, 0.0, 0), Vector3(1.02, 0.01, 1), Vector3(1.02, 0.07, 1), Vector3(0.96, 0.1, 1), Vector3(0.885, 0.1, 1), Vector3(0.86, 0.03, 0)]), 44), up)
	b.add("cast:dial", Kit.lathe(PackedVector3Array([Vector3(0.87, 0.03, 0), Vector3(0, 0.03, 0)]), 44), up, 0.5, 0.0)
	for k: int in 8:
		var a: float = TAU * (k + 0.5) / 8.0
		b.add("steel", KitMesh.bolt(0.022, 0.02), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(cos(a) * 0.95, sin(a) * 0.95, 0.098)), -1.0, 0.0)
	for k: int in 6:
		var a: float = DIAL_SWEEP * (k / 2.5 - 1.0)
		Kit.letters(b, "paint:#1d1d1e", str(k * 2), 0.13, 0.002, Kit.at(Vector3(sin(a) * 0.5, cos(a) * 0.5, 0.034)))
	b.cyl(Kit.IRON, 0.1, 0.22, Kit.at(Vector3(0, -1.0, -0.06)), 0.02, 14)
	var face: MeshInstance3D = Kit.commit(b, "Case", g)
	Kit.override(face, "cast:dial", Kit.shader_mat(DIAL))
	b = Kit.builder(8207)
	b.add("cast:band", Kit.lathe(PackedVector3Array([Vector3(0.79, 0.037, 0), Vector3(0.63, 0.037, 0)]), 96), up, 0.5, 0.0)
	var band: MeshInstance3D = Kit.commit(b, "Band", g)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	band.set_surface_override_material(0, Kit.shader_mat(DIAL, {"band": 1.0}))
	var needle: Node3D = Kit.frame("Needle", Vector3(0, 0, 0.062), g)
	b = Kit.builder(8208)
	Kit.box(b, "paint:#24211f", Vector3(0.05, 0.5, 0.012), Kit.at(Vector3(0, 0.3, 0)), 0.004)
	b.add("paint:#8f2a1c", Kit.lathe(PackedVector3Array([Vector3(0.05, 0, 1), Vector3(0.05, 0.012, 1), Vector3(0, 0.012, 0)]), 3), Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, -PI * 0.5) * Basis.from_scale(Vector3(3.6, 1, 1)), Vector3(0, 0.6, -0.006)))
	Kit.box(b, "paint:#24211f", Vector3(0.085, 0.2, 0.012), Kit.at(Vector3(0, -0.14, 0)), 0.004)
	b.cyl("cast:bronze", 0.075, 0.03, Kit.at(Vector3(0, 0, -0.008), Vector3(90, 0, 0)), 0.008, 18)
	Kit.commit(b, "Hand", needle)
	set_gauge(root, 0.0, 0.45, 0.65)


## The needle at v, the band lo..hi, all 0..1 of the scale.
static func set_gauge(one: Node3D, v: float, lo: float, hi: float) -> void:
	(one.get_node("Gauge/Needle") as Node3D).rotation.z = -lerpf(-DIAL_SWEEP, DIAL_SWEEP, clampf(v, -0.02, 1.03))
	var m: ShaderMaterial = (one.get_node("Gauge/Band") as MeshInstance3D).get_surface_override_material(0)
	m.set_shader_parameter("lo", lo)
	m.set_shader_parameter("hi", hi)
	m.set_shader_parameter("inside", 1.0 if v >= lo and v <= hi else 0.0)


# --- The ladle -------------------------------------------------------------------------------------------

## The ladle on its bogie; it rolls along X and pours towards +Z. "Bowl" turns about its trunnions (tilt),
## "Bowl/Melt" is its bath, "Bowl/Lip" where the metal leaves it. "Seat" is on the step at the +X end,
## facing the mould (+Z): the view is best from the front, so sit with "fwd" = the yard's -Z.
static func ladle() -> Node3D:
	var root: Node3D = Kit.node("Ladle")
	var b: KitMesh.Builder = Kit.builder(8300)
	for z: float in [-0.5, 0.5]:
		Kit.box(b, Kit.IRON, Vector3(2.9, 0.16, 0.12), Kit.at(Vector3(0.42, 0.52, z)), 0.015)
	for x: float in [-0.98, -0.6, 0.62, 1.82]:
		Kit.box(b, Kit.IRON, Vector3(0.12, 0.13, 1.0), Kit.at(Vector3(x, 0.52, 0)), 0.015)
	Kit.box(b, "cast:tread", Vector3(1.15, 0.035, 1.12), Kit.at(Vector3(1.3, 0.615, 0)), 0.008)
	for x: float in [-0.72, 1.3]:
		for z: float in [-0.45, 0.45]:
			b.cyl("steel", 0.23, 0.09, Kit.at(Vector3(x, 0.32, z - 0.045), Vector3(90, 0, 0)), 0.02, 22)
			b.cyl("steel", 0.265, 0.02, Kit.at(Vector3(x, 0.32, z - 0.05 * signf(z) - 0.01), Vector3(90, 0, 0)), 0.006, 22)
			Kit.box(b, Kit.IRON_DARK, Vector3(0.26, 0.24, 0.12), Kit.at(Vector3(x, 0.36, z + 0.11 * signf(z))), 0.03)
		b.rod("dark_steel", Vector3(x, 0.32, -0.5), Vector3(x, 0.32, 0.5), 0.04, 8)
	Kit.box(b, "hazard", Vector3(0.06, 0.2, 1.14), Kit.at(Vector3(-1.05, 0.52, 0)), 0.012)
	for z: float in [-0.35, 0.35]:
		b.cyl("dark_steel", 0.09, 0.1, Kit.at(Vector3(-1.05, 0.52, z), Vector3(0, 0, 90)), 0.02, 12)
	# Two A-frames carry the trunnions.
	for x: float in [-0.76, 0.76]:
		for z: float in [-0.42, 0.42]:
			Kit.bar(b, Kit.IRON, Vector3(x, 0.58, z), Vector3(x, TRUNNION_Y - 0.06, z * 0.16), 0.13, 0.06)
		Kit.box(b, Kit.IRON, Vector3(0.05, 0.1, 0.6), Kit.at(Vector3(x, 0.92, 0)), 0.01)
		b.cyl(Kit.IRON, 0.14, 0.14, Kit.at(Vector3(x + 0.07, TRUNNION_Y, 0), Vector3(0, 0, 90)), 0.02, 18)
		b.cyl("cast:bronze", 0.07, 0.17, Kit.at(Vector3(x + 0.085, TRUNNION_Y, 0), Vector3(0, 0, 90)), 0.01, 14)
	# The tilting gear and the wheel Lumi turns, a rail at his back, a brake.
	b.cyl(Kit.IRON, 0.3, 0.05, Kit.at(Vector3(0.92, TRUNNION_Y, 0), Vector3(0, 0, 90)), 0.01, 28)
	for k: int in 28:
		var a: float = TAU * k / 28.0
		Kit.box(b, "steel", Vector3(0.05, 0.03, 0.03), Kit.at(Vector3(0.895, TRUNNION_Y + cos(a) * 0.31, sin(a) * 0.31), Vector3(rad_to_deg(a), 0, 0)), 0.006)
	b.cyl("steel", 0.08, 0.09, Kit.at(Vector3(0.94, TRUNNION_Y - 0.2, 0.33), Vector3(0, 0, 90)), 0.01, 12)
	b.rod("steel", Vector3(0.86, TRUNNION_Y - 0.2, 0.33), Vector3(1.22, TRUNNION_Y - 0.2, 0.33), 0.022, 8)
	Kit.box(b, Kit.GREEN, Vector3(0.2, 0.22, 0.2), Kit.at(Vector3(1.26, TRUNNION_Y - 0.2, 0.33)), 0.03)
	Kit.bar(b, Kit.IRON, Vector3(1.26, 0.6, 0.36), Vector3(1.26, 1.15, 0.34), 0.08, 0.05)
	Kit.handwheel(b, Kit.RED, Kit.at(Vector3(1.26, TRUNNION_Y - 0.2, 0.18)), 0.24)
	for x: float in [0.82, 1.82]:
		b.rod(Kit.OCHRE, Vector3(x, 0.62, -0.52), Vector3(x, 1.45, -0.52), 0.022, 6)
	for y: float in [1.05, 1.45]:
		b.rod(Kit.OCHRE, Vector3(0.82, y, -0.52), Vector3(1.82, y, -0.52), 0.02, 6)
	b.rod("steel", Vector3(1.7, 0.6, 0.3), Vector3(1.82, 1.3, 0.3), 0.02, 6)
	b.rod(Kit.RED, Vector3(1.805, 1.2, 0.3), Vector3(1.83, 1.36, 0.3), 0.03, 8)
	# A heat shield between him and the bowl.
	Kit.box(b, "cast:rust", Vector3(0.03, 0.75, 0.62), Kit.at(Vector3(0.83, 1.02, -0.36)), 0.008)
	Kit.commit(b, "Bogie", root)
	var bowl: Node3D = Kit.frame("Bowl", Vector3(0, TRUNNION_Y, 0), root)
	b = Kit.builder(8301)
	b.add("cast:rust", Kit.lathe(PackedVector3Array([Vector3(0, -0.66, 0), Vector3(0.42, -0.66, 1), Vector3(0.5, -0.6, 0.6), Vector3(0.6, 0.3, 0), Vector3(0.63, 0.32, 1), Vector3(0.63, 0.38, 1), Vector3(0.58, 0.38, 1)]), 36), Transform3D.IDENTITY)
	b.add("cast:sand", Kit.lathe(PackedVector3Array([Vector3(0.59, 0.36, 0), Vector3(0.58, 0.41, 0), Vector3(0.5, 0.41, 0), Vector3(0.48, 0.34, 0), Vector3(0.42, -0.52, 0), Vector3(0, -0.52, 0)]), 32), Transform3D.IDENTITY)
	for y: float in [-0.36, 0.0]:
		var r: float = lerpf(0.5, 0.6, (y + 0.6) / 0.9)
		b.add(Kit.IRON, Kit.lathe(PackedVector3Array([Vector3(r, y - 0.05, 1), Vector3(r + 0.03, y - 0.045, 1), Vector3(r + 0.035, y + 0.045, 1), Vector3(r + 0.005, y + 0.05, 1)]), 36), Transform3D.IDENTITY)
		Kit.rivets_round(b, Transform3D.IDENTITY, r + 0.03, y, 20)
	for s: float in [-1.0, 1.0]:
		b.cyl("steel", 0.065, 0.28, Kit.at(Vector3(0.6 * s, 0, 0), Vector3(0, 0, -90 * s)), 0.01, 14)
		Kit.box(b, Kit.IRON, Vector3(0.05, 0.3, 0.3), Kit.at(Vector3(0.6 * s, 0, 0)), 0.015)
	# The lip: a clay-lined beak.
	var beak := Kit.at(Vector3(0, 0.3, 0.68), Vector3(-14, 0, 0))
	Kit.box(b, "cast:rust", Vector3(0.3, 0.035, 0.34), beak * Kit.at(Vector3(0, -0.05, 0)), 0.01)
	for x: float in [-0.14, 0.14]:
		Kit.box(b, "cast:rust", Vector3(0.035, 0.17, 0.34), beak * Kit.at(Vector3(x, 0.02, 0), Vector3(0, 9 * signf(x), 0)), 0.01)
		Kit.box(b, "cast:sand", Vector3(0.05, 0.13, 0.34), beak * Kit.at(Vector3(x * 0.72, 0.02, 0.005), Vector3(0, 9 * signf(x), 0)), 0.015)
	Kit.box(b, "cast:sand", Vector3(0.24, 0.04, 0.35), beak * Kit.at(Vector3(0, -0.02, 0.005)), 0.012)
	Kit.commit(b, "Shell", bowl)
	_bath(root, "Melt", 1.0, Vector3.ZERO, "steel").reparent(bowl, false)
	Kit.marker("Lip", Vector3(0, 0.32, 0.86), bowl)
	Kit.marker("Seat", Vector3(1.28, 0.64, -0.18), root, Basis(Vector3.UP, PI))
	Kit.hot_light(root, Vector3(0, TRUNNION_Y + 0.9, 0.2), 1.8, 5.0)
	root.set_meta("level", 1.0)
	Kit.set_heat(root, 0.0)
	tilt(root, 0.0)
	return root


## Turns the bowl to `a` (0..TILT_MAX rad). The bath stays level: it sinks and grows long as metal runs out
## over the lip. How much is in it: ladle.set_meta("level", 0..1).
static func tilt(one: Node3D, a: float) -> void:
	var bowl: Node3D = one.get_node("Bowl")
	var bath: Node3D = bowl.get_node("Melt")
	bowl.rotation = Vector3(a, 0, 0)
	var full: float = lerpf(-0.5, 0.27, float(one.get_meta("level", 1.0)))
	bath.visible = float(one.get_meta("level", 1.0)) > 0.02
	# In the bowl's frame the level plane is y = c + z tan(a); it can stand no higher than the lip.
	var slope: float = tan(a)
	var r: float = lerpf(0.42, 0.475, clampf((full + 0.52) / 0.86, 0.0, 1.0))
	var c: float = minf(full, 0.36 - r * slope)
	var back: float = -r
	if slope > 0.01:
		back = maxf(back, (-0.5 - c) / slope)
	var mid: float = (r + back) * 0.5
	bath.transform = Transform3D(Basis(Vector3.RIGHT, -a) * Basis.from_scale(Vector3(r, 1.0, (r - back) * 0.5 / cos(a))), Vector3(0, c + mid * slope, mid))


## Its track along X at z, let into the slab.
static func ladle_track(z: float, x0: float, x1: float) -> Node3D:
	var root: Node3D = Kit.node("LadleTrack")
	var b: KitMesh.Builder = Kit.builder(8302)
	var l: float = x1 - x0
	for dz: float in [-0.45, 0.45]:
		Kit.box(b, "steel", Vector3(l, 0.05, 0.07), Kit.at(Vector3(x0 + l * 0.5, 0.065, z + dz)), 0.012)
		Kit.box(b, "cast:rust", Vector3(l, 0.045, 0.13), Kit.at(Vector3(x0 + l * 0.5, 0.022, z + dz)), 0.008)
	for k: int in int(l / 0.9) + 1:
		Kit.box(b, "cast:rust", Vector3(0.16, 0.026, 1.16), Kit.at(Vector3(x0 + 0.2 + k * 0.9, 0.012, z)), 0.005)
	for x: float in [x0 + 0.06, x1 - 0.06]:
		for dz: float in [-0.45, 0.45]:
			Kit.box(b, "hazard", Vector3(0.14, 0.34, 0.2), Kit.at(Vector3(x, 0.17, z + dz)), 0.02)
	Kit.commit(b, "Rails", root)
	return root


## Falling metal: see set_stream(). Its foot lights up what it falls into.
static func stream() -> Node3D:
	var root: Node3D = Kit.node("Stream")
	var b: KitMesh.Builder = Kit.builder(8303)
	var line := PackedVector3Array()
	for k: int in 17:
		line.append(Vector3(1.0, -1.0 + k / 16.0, 0))
	var a: Array = Kit.lathe(line, 12).duplicate(true)
	var uv: PackedVector2Array = a[KitMesh.ARR_UV]
	var v: PackedVector3Array = a[KitMesh.ARR_V]
	for i: int in uv.size():
		uv[i] = Vector2(uv[i].x / TAU, -v[i].y)
	a[KitMesh.ARR_UV] = uv
	b.add("cast:stream", a, Transform3D.IDENTITY, 0.5, 0.0)
	var mi: MeshInstance3D = Kit.commit(b, "Metal", root)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_surface_override_material(0, stream_material())
	Kit.light("Splash", Vector3.ZERO, Color(1.0, 0.5, 0.18), 0.0, 4.5, root)
	root.visible = false
	return root


static func stream_material() -> ShaderMaterial:
	return Kit.melt("steel", {"stream": 1.0, "heat": 1.0})


## Between two points of the stream's parent; k 0..1 = how much runs, 0 hides it.
static func set_stream(one: Node3D, from: Vector3, to: Vector3, k: float) -> void:
	one.visible = k > 0.01
	if not one.visible:
		return
	var thick: float = lerpf(0.028, 0.085, clampf(k, 0.0, 1.0))
	# It leaves the lip with a little way on, so it leans, and falls ever straighter: a slight shear does.
	one.transform = Transform3D(Basis(Vector3.RIGHT * thick, from - to, Vector3.BACK * thick), from)
	var lamp: OmniLight3D = one.get_node("Splash")
	lamp.position = Vector3(0, -0.8, 0)
	lamp.light_energy = 1.6 * clampf(k, 0.0, 1.0)


# --- Moulds ----------------------------------------------------------------------------------------------

## A sand mould in its iron flask. kind: "ring" (copper), "glass", "two_gates" (bronze), "cool" (cold pipe, with
## "Vent0..3" where the vents stand, their +Z at the mould) or "turning" (steel, on a turntable); a metal's
## name will do, or give the metal too: "ring", "cold" is a plain mould of ring 4's size. "Turn" carries the
## flask and turns, "Turn/Fill" is the metal (set_fill), "Lid" the iron cover: take it off before the pour. "Gate0", "Gate1" are the pouring cups, all on GATE_Z under the ladle's lip.
static func mould(kind: String, metal: String = "") -> Node3D:
	var r: float = float(MOULD_R.get(metal, MOULD_R.get(kind, 1.5)))
	var turning: bool = kind == "turning" or kind == "steel"
	var root: Node3D = Kit.node("Mould_" + kind)
	root.set_meta("r", r)
	var y: float = 0.2 if turning else 0.0
	var turn: Node3D = Kit.frame("Turn", Vector3(0, y, 0), root)
	var out: float = r + 0.44
	var b: KitMesh.Builder = Kit.builder(8310 + int(r * 10.0))
	# The flask: a cast hoop with flanges, ribs and lugs.
	b.add(Kit.IRON, Kit.lathe(PackedVector3Array([Vector3(out - 0.05, 0, 1), Vector3(out + 0.1, 0, 1), Vector3(out + 0.1, 0.035, 1), Vector3(out + 0.02, 0.05, 0), Vector3(out + 0.02, 0.44, 0), Vector3(out + 0.1, 0.455, 1), Vector3(out + 0.1, 0.5, 1), Vector3(out - 0.03, 0.5, 1), Vector3(out - 0.03, 0.42, 0)]), 48), Transform3D.IDENTITY)
	var ribs: int = int(out * 7.0)
	for k: int in ribs:
		var t: Transform3D = _spoke(TAU * k / ribs, out + 0.055)
		Kit.box(b, Kit.IRON, Vector3(0.07, 0.42, 0.03), t * Kit.at(Vector3(0, 0.25, 0)), 0.006)
	for k: int in 4:
		var t: Transform3D = _spoke(TAU * (k + 0.5) / 4.0, out + 0.17)
		Kit.box(b, Kit.IRON, Vector3(0.24, 0.12, 0.22), t * Kit.at(Vector3(0, 0.4, 0)), 0.025)
		b.cyl("steel", 0.035, 0.3, t * Kit.at(Vector3(0.02, 0.3, 0)), 0.01, 10)
		Kit.box(b, "cast:rust", Vector3(0.1, 0.05, 0.1), t * Kit.at(Vector3(0.02, 0.5, 0)), 0.01)
	# The sand, struck off level, with the ring's bed cut in it.
	b.add("cast:sand", Kit.lathe(PackedVector3Array([Vector3(out, 0.47, 0), Vector3(r + 0.2, 0.485, 0), Vector3(r + 0.125, 0.47, 0.4), Vector3(r + 0.11, 0.47 - FILL_DEEP, 0), Vector3(r - 0.11, 0.47 - FILL_DEEP, 0), Vector3(r - 0.125, 0.47, 0.4), Vector3(r - 0.2, 0.485, 0), Vector3(r * 0.5, 0.475, 0), Vector3(0, 0.48, 0)]), 64), Transform3D.IDENTITY)
	for k: int in 7:   # crumbs, and holes pricked to let the gas out
		var a: float = k * 2.4 + r
		b.add("cast:sand", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.05, 0.035, 0.045) * (1.0 + 0.5 * (k % 3))), Vector3(cos(a), 0, sin(a)) * (r - 0.32 - 0.13 * (k % 4)) + Vector3(0, 0.475, 0)))
	for k: int in 12:
		var a: float = TAU * k / 12.0 + 0.13
		b.cyl("paint:#16120f", 0.016, 0.008, Kit.at(Vector3(cos(a), 0, sin(a)) * (r + 0.28) + Vector3(0, 0.478, 0)), 0.002, 6)
	b.cyl(Kit.IRON_DARK, 0.11, 0.05, Kit.at(Vector3(0, 0.47, 0)), 0.01, 14)
	b.rod("steel", Vector3(0, 0.5, 0), Vector3(0, 0.66, 0), 0.03, 8)
	Kit.commit(b, "Flask", turn)
	b = Kit.builder(8330)
	b.add("cast:melt", Kit.lathe(PackedVector3Array([Vector3(r + 0.122, FILL_DEEP, 0), Vector3(r, FILL_DEEP, 0), Vector3(r - 0.122, FILL_DEEP, 0)]), 72), Transform3D.IDENTITY, 0.5, 0.0)
	var fill: MeshInstance3D = Kit.commit(b, "Fill", turn)
	fill.position.y = 0.47 - FILL_DEEP
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fill.set_surface_override_material(0, Kit.melt(_metal_of(kind) if metal == "" else metal, {"grain": 5.0}))
	Kit.hot(root, fill)
	fill.set_meta("round", true)
	fill.add_to_group("anvil_hot")  # no animal walks over it (fauna/planets/anvil_life.gd)
	_lid(root, r, y)
	b = Kit.builder(8331)
	if turning:
		_turntable(b, out)
	var gates: Array[float] = [0.0]
	if kind == "two_gates" or kind == "bronze":
		gates.assign([-1.1, 1.1])
	for i: int in gates.size():
		var top: Vector3 = _cup(b, gates[i], r, y)
		Kit.marker("Gate%d" % i, top, root)
		_run(root, i, top, r, y)
	Kit.commit(b, "Runners", root)
	if kind == "cool" or kind == "cold":
		for k: int in 4:
			var a: float = PI * 0.5 * (k + 0.5)
			var o := Vector3(cos(a), 0, sin(a))
			Kit.marker("Vent%d" % k, o * (out + 0.75), root, Basis(Vector3.UP.cross(-o), Vector3.UP, -o))
	Kit.hot_light(root, Vector3(0, 1.1, 0), 1.5, r + 3.0)
	Kit.set_heat(root, 0.0)
	set_fill(root, 0.0)
	return root


static func _metal_of(kind: String) -> String:
	return str({"ring": "copper", "two_gates": "bronze", "cool": "cold", "turning": "steel"}.get(kind, kind))


## +X out at angle a, on radius r.
static func _spoke(a: float, r: float) -> Transform3D:
	var o := Vector3(cos(a), 0, sin(a))
	return Transform3D(Basis(o, Vector3.UP, o.cross(Vector3.UP)), o * r)


static func set_fill(one: Node3D, k: float) -> void:
	var fill: Node3D = one.get_node("Turn/Fill")
	fill.visible = k > 0.005
	(one.get_node("HotLight") as Node3D).visible = fill.visible
	fill.scale.y = clampf(k, 0.02, 0.97)


## Each quarter of the ring's own share of its heat, from +X towards +Z: quarter k lies by "Vent<k>".
static func set_quarters(one: Node3D, heat: Vector4) -> void:
	((one.get_node("Turn/Fill") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("quarters", heat)


## The iron cover over the bed: a ring of plate with ribs and two eyes for the crane.
static func _lid(root: Node3D, r: float, y: float) -> void:
	var b: KitMesh.Builder = Kit.builder(8332)
	b.add("cast:rust", Kit.lathe(PackedVector3Array([Vector3(r - 0.3, 0.5, 1), Vector3(r + 0.36, 0.5, 1), Vector3(r + 0.36, 0.55, 1), Vector3(r + 0.3, 0.56, 1), Vector3(r + 0.24, 0.6, 0), Vector3(r - 0.18, 0.6, 0), Vector3(r - 0.24, 0.56, 1), Vector3(r - 0.3, 0.55, 1), Vector3(r - 0.3, 0.5, 1)]), 56), Transform3D.IDENTITY)
	for k: int in 12:
		Kit.box(b, "cast:rust", Vector3(0.5, 0.05, 0.03), _spoke(TAU * k / 12.0, r + 0.03) * Kit.at(Vector3(0, 0.62, 0)), 0.006)
	for k: int in 2:
		Kit.bar(b, Kit.IRON, Vector3(-r - 0.2, 0.67, 0).rotated(Vector3.UP, PI * 0.5 * k), Vector3(r + 0.2, 0.67 + 0.001 * k, 0).rotated(Vector3.UP, PI * 0.5 * k), 0.1, 0.09)
	for s: float in [-1.0, 1.0]:
		var eye := PackedVector3Array()
		for q: int in 9:
			eye.append(Vector3(s * r * 0.55, 0.7 + sin(PI * q / 8.0) * 0.16, cos(PI * q / 8.0) * 0.08))
		b.tube("dark_steel", eye, 0.02, 7)
	Kit.commit(b, "Lid", root).position.y = y


## The turntable under the big mould: a rack ring on rollers, and the crank that drives it.
static func _turntable(b: KitMesh.Builder, out: float) -> void:
	b.add("dark_steel", Kit.lathe(PackedVector3Array([Vector3(out - 0.5, 0.0, 1), Vector3(out - 0.2, 0.0, 1), Vector3(out - 0.2, 0.05, 1), Vector3(out - 0.5, 0.05, 1)]), 48), Transform3D.IDENTITY)
	for k: int in 14:
		var t: Transform3D = _spoke(TAU * (k + 0.5) / 14.0, out - 0.35)
		b.cyl("steel", 0.07, 0.26, t * Kit.at(Vector3(0.13, 0.12, 0), Vector3(0, 0, 90)), 0.012, 12)
	b.cyl(Kit.IRON, 0.3, 0.2, Kit.at(Vector3.ZERO), 0.02, 20)
	var g: Transform3D = _spoke(PI * 0.75, out + 0.42)
	Kit.box(b, Kit.GREEN, Vector3(0.44, 0.4, 0.4), g * Kit.at(Vector3(0.12, 0.2, 0)), 0.04)
	b.cyl("steel", 0.15, 0.08, g * Kit.at(Vector3(-0.2, 0.14, 0)), 0.01, 16)
	Kit.handwheel(b, Kit.RED, g * Kit.at(Vector3(0.44, 0.42, 0), Vector3(0, 90, 0)), 0.2)


## A pouring cup at x on GATE_Z and its runner into the bed. Returns the cup's mouth.
static func _cup(b: KitMesh.Builder, x: float, r: float, lift: float) -> Vector3:
	var y: float = 0.56 + lift
	var c := Vector3(x, y, GATE_Z)
	b.add(Kit.IRON_DARK, Kit.lathe(PackedVector3Array([Vector3(0.0, -0.02, 0), Vector3(0.17, -0.02, 1), Vector3(0.29, 0.17, 0.2), Vector3(0.3, 0.2, 1), Vector3(0.25, 0.2, 1)]), 22), Kit.at(c))
	b.add("cast:sand", Kit.lathe(PackedVector3Array([Vector3(0.27, 0.19, 0), Vector3(0.24, 0.2, 0), Vector3(0.12, 0.05, 0), Vector3(0, 0.04, 0)]), 22), Kit.at(c))
	var bed: float = -sqrt(maxf(r * r - x * x, 0.01))
	var from := Vector3(x, y + 0.05, GATE_Z + 0.18)
	var to := Vector3(x, lift + 0.53, bed - 0.02)
	var l: float = from.distance_to(to)
	var t: Transform3D = KitMesh.look_y(from, to - from)
	if t.basis.z.y < 0.0:      # the trough opens upwards
		t = t * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	Kit.box(b, Kit.IRON_DARK, Vector3(0.26, l, 0.03), t * Kit.at(Vector3(0, l * 0.5, -0.03)), 0.006)
	Kit.box(b, "cast:sand", Vector3(0.16, l, 0.03), t * Kit.at(Vector3(0, l * 0.5, -0.01)), 0.006)
	for s: float in [-1.0, 1.0]:
		Kit.box(b, Kit.IRON_DARK, Vector3(0.03, l, 0.12), t * Kit.at(Vector3(0.13 * s, l * 0.5, 0.02)), 0.006)
		Kit.box(b, "cast:sand", Vector3(0.04, l, 0.09), t * Kit.at(Vector3(0.1 * s, l * 0.5, 0.02)), 0.01)
	Kit.bar(b, Kit.IRON, Vector3(x - 0.2, 0, GATE_Z), Vector3(x - 0.08, y, GATE_Z), 0.05, 0.05)
	Kit.bar(b, Kit.IRON, Vector3(x + 0.2, 0, GATE_Z), Vector3(x + 0.08, y, GATE_Z), 0.05, 0.05)
	return c + Vector3(0, 0.15, 0)


## The metal in a cup and its runner while it is poured: "Run<i>", see set_run().
static func _run(root: Node3D, i: int, top: Vector3, r: float, lift: float) -> void:
	var b: KitMesh.Builder = Kit.builder(8350)
	b.add("cast:melt", Kit.lathe(PackedVector3Array([Vector3(0.21, 0, 0), Vector3(0, 0, 0)]), 20), Kit.at(top - Vector3(0, 0.03, 0)), 0.5, 0.0)
	var bed: float = -sqrt(maxf(r * r - top.x * top.x, 0.01))
	var from := Vector3(top.x, lift + 0.632, GATE_Z + 0.16)
	var to := Vector3(top.x, lift + 0.552, bed - 0.02)
	Kit.box(b, "cast:melt", Vector3(0.15, 0.02, from.distance_to(to)), Transform3D(Basis(Vector3.RIGHT, atan2(from.y - to.y, to.z - from.z)), (from + to) * 0.5), 0.006)
	Kit.box(b, "cast:melt", Vector3(0.13, 0.14, 0.03), Kit.at(to - Vector3(0, 0.07, -0.02)), 0.01)
	var mi: MeshInstance3D = Kit.commit(b, "Run%d" % i, root)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_surface_override_material(0, Kit.melt("steel", {"heat": 1.0, "grain": 5.0}))
	mi.visible = false


## Metal in the cup and runner of gate i: 1 = running, falling = what stays behind cools, 0 = gone.
static func set_run(one: Node3D, i: int, k: float) -> void:
	var run: MeshInstance3D = one.get_node_or_null("Run%d" % i)
	if run != null:
		run.visible = k > 0.01
		(run.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("heat", k)


## An air vent for the cooling: a box with a nozzle towards +Z and a "Flap" on its top; see set_vent().
static func vent() -> Node3D:
	var root: Node3D = Kit.node("Vent")
	var b: KitMesh.Builder = Kit.builder(8340)
	Kit.box(b, Kit.GREEN, Vector3(0.66, 0.5, 0.6), Kit.at(Vector3(0, 0.27, -0.1)), 0.035)
	Kit.box(b, Kit.IRON, Vector3(0.74, 0.05, 0.68), Kit.at(Vector3(0, 0.03, -0.1)), 0.01)
	Kit.box(b, Kit.IRON, Vector3(0.72, 0.05, 0.66), Kit.at(Vector3(0, 0.52, -0.1)), 0.01)
	Kit.box(b, "paint:#141312", Vector3(0.52, 0.02, 0.46), Kit.at(Vector3(0, 0.548, -0.1)), 0.004)
	Kit.box(b, Kit.GREEN, Vector3(0.5, 0.2, 0.34), Kit.at(Vector3(0, 0.38, 0.32), Vector3(-12, 0, 0)), 0.02)
	Kit.box(b, "paint:#141312", Vector3(0.42, 0.13, 0.02), Kit.at(Vector3(0, 0.415, 0.49), Vector3(-12, 0, 0)), 0.004)
	b.cyl(Kit.GREEN, 0.15, 0.5, Kit.at(Vector3(0, 0.25, -0.38), Vector3(-90, 0, 0)), 0.02, 14)
	b.cyl(Kit.IRON, 0.19, 0.05, Kit.at(Vector3(0, 0.25, -0.84), Vector3(-90, 0, 0)), 0.01, 14)
	for x: float in [-0.28, 0.28]:
		b.cyl("steel", 0.03, 0.09, Kit.at(Vector3(x + 0.045, 0.565, -0.36), Vector3(0, 0, 90)), 0.006, 8)
	Kit.commit(b, "Box", root)
	var flap: Node3D = Kit.frame("Flap", Vector3(0, 0.565, -0.36), root)
	b = Kit.builder(8341)
	Kit.box(b, Kit.RED, Vector3(0.58, 0.03, 0.54), Kit.at(Vector3(0, 0.01, 0.27)), 0.008)
	for x: float in [-0.18, 0.18]:
		Kit.box(b, Kit.IRON, Vector3(0.05, 0.025, 0.54), Kit.at(Vector3(x, 0.035, 0.27)), 0.006)
	b.rod("steel", Vector3(-0.1, 0.07, 0.46), Vector3(0.1, 0.07, 0.46), 0.016, 6)
	Kit.commit(b, "Plate", flap)
	return root


static func set_vent(one: Node3D, k: float) -> void:
	(one.get_node("Flap") as Node3D).rotation.x = -1.25 * clampf(k, 0.0, 1.0)
