extends RefCounted
## What belongs to the night at the Pan Light (wind_watch.gd): the gallery round the lamp, the lamp on
## its turntable with Lumi's bench, the crew's raft, the terns and the storm tide round the light.
## y = 0 is the gallery's floor or the sea, -Z the way out over the sea.

const COAT := preload("res://art/shaders/fauna.gdshader")
const TIMBER := "paint:#8f6a47"
const TIMBER_DARK := "paint:#664a33"
const ROPE := "paint:#a08a60"
const CREAM := "paint:#f1e8d2"
const RED := "paint:#a8482f"
const BRASS := "paint:#b98a3a"
const GREEN := "paint:#2f5a4c"
const NAVY := "paint:#2c3a44"
const WOOL := "paint:#8c3f38"
const RAIL_R: float = 2.72
const RAIL_Y: float = 1.06
const LENS_Y: float = 1.72
const BENCH := Vector3(1.02, 0.5, -0.3)
const CAP := Color(0.05, 0.05, 0.06)
const HEAD_PART: float = 5.0

static var _birds: Dictionary = {}


static func _done(root: Node3D, b: KitMesh.Builder) -> Node3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
	return root


# --- The light ------------------------------------------------------------------------------------

## What stands still: the round floor of planks, its iron edge and the railing.
static func gallery() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5601, {}, "restored")
	b.cyl("dark_steel", 2.95, 0.16, KitMesh.xf(Vector3(0, -0.2, 0)), 0.04, 40)
	var planks: int = 19
	for k: int in planks:
		var x: float = lerpf(-2.7, 2.7, float(k) / (planks - 1))
		var side: float = absf(x) + 0.136
		var half: float = sqrt(2.88 * 2.88 - side * side)
		b.box(TIMBER if k % 3 != 1 else TIMBER_DARK, Vector3(0.272, 0.05, half * 2.0), KitMesh.xf(Vector3(x, -0.02, 0)), 0.012)
	var posts: int = 20
	for h: float in [0.42, 0.74]:
		b.tube("steel", _circle(RAIL_R, h, 40), 0.018, 6)
	b.tube(CREAM, _circle(RAIL_R, RAIL_Y, 60), 0.042, 8)
	b.tube(RED, _circle(RAIL_R, 0.07, 40), 0.045, 6)
	for k: int in posts:
		var a: float = TAU * k / posts
		var foot := Vector3(sin(a) * RAIL_R, 0.0, cos(a) * RAIL_R)
		b.rod(CREAM, foot, foot + Vector3(0, RAIL_Y, 0), 0.03, 8)
		b.cyl("dark_steel", 0.07, 0.03, KitMesh.xf(foot), 0.008, 10)
	# A coil of rope and a life ring hang where the hands find them.
	for a: float in [-0.62, 0.55]:
		var at := Transform3D(Basis(Vector3.UP, -a), Vector3(sin(a), 0.0, -cos(a)) * (RAIL_R - 0.09) + Vector3(0, 0.62, 0))
		var ring := PackedVector3Array()
		for q: int in 17:
			ring.append(at * Vector3(cos(TAU * q / 16.0) * 0.27, sin(TAU * q / 16.0) * 0.27, 0))
		if a < 0.0:
			b.tube(CREAM, ring, 0.075, 8)
			for q: int in 4:
				var c: float = TAU * q / 4.0 + 0.4
				b.box(RED, Vector3(0.17, 0.12, 0.17), at * KitMesh.xf(Vector3(cos(c) * 0.27, sin(c) * 0.27, 0), Vector3(0, 0, rad_to_deg(c))), 0.05)
		else:
			for q: int in 5:
				b.tube(ROPE, PackedVector3Array(Array(ring).map(func(p: Vector3) -> Vector3: return p + at.basis.z * (0.034 * q - 0.05))), 0.022, 6)
	return _done(root, b)


static func _circle(r: float, y: float, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k: int in n + 1:
		out.append(Vector3(sin(TAU * k / n) * r, y, cos(TAU * k / n) * r))
	return out


## What turns: the lamp in its brass frame, Lumi's bench with a blanket and a mug, and Ruth's page.
static func lamp() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5602, {}, "restored")
	b.cyl("dark_steel", 1.5, 0.05, KitMesh.xf(Vector3(0, 0.01, 0)), 0.015, 40)
	b.tube(BRASS, _circle(1.5, 0.05, 48), 0.022, 6)
	# The iron drum the lens stands on, with the turning wheel towards the bench.
	b.cyl(GREEN, 0.46, 0.95, KitMesh.xf(Vector3(0, 0.05, 0)), 0.03, 24)
	for y: float in [0.1, 0.9]:
		b.cyl(BRASS, 0.49, 0.06, KitMesh.xf(Vector3(0, y, 0)), 0.02, 24)
	for k: int in 10:
		var a: float = TAU * k / 10.0
		b.cyl(BRASS, 0.022, 0.02, Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(sin(a), 0, cos(a)) * 0.455 + Vector3(0, 0.24, 0)), 0.005, 8)
	var hub := Vector3(0.6, 0.78, -0.12)
	b.rod("steel", Vector3(0.4, 0.78, -0.12), hub, 0.035, 8)
	var wheel := PackedVector3Array()
	for k: int in 17:
		wheel.append(hub + Vector3(0, sin(TAU * k / 16.0), cos(TAU * k / 16.0)) * 0.21)
	b.tube(BRASS, wheel, 0.022, 7)
	for k: int in 5:
		var a: float = TAU * k / 5.0
		b.rod(BRASS, hub, hub + Vector3(0, sin(a), cos(a)) * 0.21, 0.012, 5)
	_lens(b)
	_bench(b)
	# Ruth's page hangs on the lens's frame, where the lamp lights it.
	var page: Transform3D = KitMesh.xf(Vector3(0.33, 1.98, 0.36), Vector3(-4, 34, 2))
	b.box(TIMBER_DARK, Vector3(0.38, 0.46, 0.03), page, 0.01)
	b.box("paint:#efe3c4", Vector3(0.31, 0.39, 0.008), page * KitMesh.xf(Vector3(0, 0, 0.02), Vector3(0, 0, -2)), 0.002)
	for k: int in 7:
		b.box("paint:#5a5648", Vector3(0.23 if k % 3 != 2 else 0.14, 0.011, 0.003), page * KitMesh.xf(Vector3(-0.005 if k % 3 != 2 else -0.05, 0.13 - 0.042 * k, 0.026), Vector3(0, 0, -2)), 0.0)
	b.cyl(BRASS, 0.014, 0.02, page * KitMesh.xf(Vector3(0, 0.175, 0.024), Vector3(90, 0, 0)), 0.004, 8)
	return _done(root, b)


## A beehive of ground glass rings between brass uprights, a bull's eye to the sea and a copper hood.
static func _lens(b: KitMesh.Builder) -> void:
	var rib := PackedVector3Array([Vector3(0, 1.06, 0)])
	var ribs: int = 11
	for k: int in ribs:
		var f: float = (k + 0.5) / ribs
		var r: float = 0.24 + 0.14 * sin(PI * f)
		var y: float = lerpf(1.06, 2.38, float(k) / ribs)
		rib.append(Vector3(r - 0.03, y + 0.005, 1))
		rib.append(Vector3(r + 0.025, y + 0.045, 1))
		rib.append(Vector3(r - 0.02, y + 0.115, 1))
	rib.append(Vector3(0, 2.38, 0))
	b.add("trim:warm", KitMesh.lathe(rib, 28), Transform3D.IDENTITY)
	for k: int in range(1, ribs):
		var f: float = float(k) / ribs
		b.tube("paint:#8a5a24", _circle(0.232 + 0.14 * sin(PI * f), lerpf(1.06, 2.38, f), 28), 0.013, 5)
	for k: int in 6:
		var a: float = TAU * (k + 0.5) / 6.0
		var bar := PackedVector3Array()
		for q: int in 9:
			var f: float = q / 8.0
			bar.append(Vector3(sin(a), 0, cos(a)) * (0.28 + 0.14 * sin(PI * f)) + Vector3(0, lerpf(1.03, 2.4, f), 0))
		b.tube(BRASS, bar, 0.017, 6)
	var eye: Transform3D = KitMesh.xf(Vector3(0, LENS_Y, -0.4), Vector3(-90, 0, 0))
	b.cyl(BRASS, 0.34, 0.1, eye, 0.03, 28)
	b.cyl("trim:warm", 0.3, 0.13, eye, 0.06, 28)
	b.cyl(BRASS, 0.5, 0.07, KitMesh.xf(Vector3(0, 1.0, 0)), 0.02, 28)
	b.cyl(BRASS, 0.42, 0.06, KitMesh.xf(Vector3(0, 2.38, 0)), 0.02, 28)
	var hood := PackedVector3Array([Vector3(0, 2.42, 0), Vector3(0.47, 2.42, 1), Vector3(0.45, 2.47, 0.5), Vector3(0.27, 2.62, 0), Vector3(0.13, 2.68, 1), Vector3(0.12, 2.8, 1), Vector3(0.2, 2.83, 1), Vector3(0.17, 2.9, 0), Vector3(0, 2.94, 0)])
	b.add(RED, KitMesh.lathe(hood, 28), Transform3D.IDENTITY)


static func _bench(b: KitMesh.Builder) -> void:
	var at: Transform3D = KitMesh.xf(Vector3(BENCH.x, 0.05, BENCH.z))
	for x: float in [-0.3, 0.3]:
		for z: float in [-0.24, 0.24]:
			b.box(TIMBER_DARK, Vector3(0.07, 0.4, 0.07), at * KitMesh.xf(Vector3(x, 0.2, z)), 0.012)
	for k: int in 4:
		b.box(TIMBER, Vector3(0.8, 0.045, 0.155), at * KitMesh.xf(Vector3(0, 0.415, -0.255 + 0.17 * k)), 0.012)
	# A wool blanket over the seat, one end hanging down to the back.
	b.box(WOOL, Vector3(0.62, 0.035, 0.6), at * KitMesh.xf(Vector3(0, 0.455, 0.02), Vector3(0, 3, 0)), 0.016, 2)
	b.box(WOOL, Vector3(0.62, 0.26, 0.03), at * KitMesh.xf(Vector3(0.015, 0.335, 0.33), Vector3(-5, 3, 0)), 0.014, 2)
	for s: float in [-0.19, 0.19]:
		b.box(CREAM, Vector3(0.05, 0.262, 0.034), at * KitMesh.xf(Vector3(0.015 + s, 0.336, 0.33), Vector3(-5, 3, 0)), 0.01)
		b.box(CREAM, Vector3(0.05, 0.038, 0.602), at * KitMesh.xf(Vector3(s, 0.456, 0.02), Vector3(0, 3, 0)), 0.01)
	var mug: Transform3D = at * KitMesh.xf(Vector3(0.36, 0.44, 0.2))
	b.cyl("paint:#3f86a8", 0.045, 0.1, mug, 0.01, 14)
	b.tube("paint:#3f86a8", PackedVector3Array([mug * Vector3(0.04, 0.08, 0), mug * Vector3(0.085, 0.07, 0), mug * Vector3(0.085, 0.035, 0), mug * Vector3(0.04, 0.02, 0)]), 0.01, 5, 0.3)


# --- Out at sea -----------------------------------------------------------------------------------

## The late crew's raft: planks on four drums, a mast with their lamp and a crate of lost floats.
static func raft() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5603, {}, "restored")
	for x: float in [-1.05, 1.05]:
		for z: float in [-0.85, 0.85]:
			b.cyl(NAVY if x * z > 0.0 else RED, 0.31, 1.25, KitMesh.xf(Vector3(x, 0.02, z - 0.62), Vector3(90, 0, 0)), 0.04, 16)
	for z: float in [-1.2, 0.0, 1.2]:
		b.box(TIMBER_DARK, Vector3(3.0, 0.12, 0.16), KitMesh.xf(Vector3(0, 0.36, z)), 0.02)
	for k: int in 11:
		b.box(TIMBER if k % 4 != 2 else "paint:#9c7f52", Vector3(0.265, 0.06, 3.0 + 0.08 * sin(k * 2.3)), KitMesh.xf(Vector3(-1.4 + 0.28 * k, 0.45, 0.03 * cos(k * 1.7))), 0.012)
	for x: float in [-1.3, 1.3]:
		for z: float in [-0.9, 0.9]:
			for q: int in 3:
				b.box(ROPE, Vector3(0.34, 0.045, 0.05), KitMesh.xf(Vector3(x, 0.49, z - 0.06 + 0.06 * q)), 0.018)
	var mast := Vector3(0.0, 0.48, 1.05)
	b.rod(TIMBER_DARK, mast, mast + Vector3(0, 2.3, 0), 0.05, 9)
	b.rod(TIMBER_DARK, mast + Vector3(0, 2.1, 0), mast + Vector3(0, 2.1, -0.55), 0.03, 7)
	for x: float in [-1.35, 1.35]:
		b.rod(ROPE, mast + Vector3(0, 2.2, 0), Vector3(x, 0.5, 1.4), 0.012, 5)
	b.cyl("dark_steel", 0.11, 0.05, KitMesh.xf(mast + Vector3(0, 1.98, -0.5)), 0.015, 12)
	b.cyl("trim:warm", 0.085, 0.2, KitMesh.xf(mast + Vector3(0, 1.78, -0.5)), 0.02, 12)
	b.cyl("dark_steel", 0.1, 0.04, KitMesh.xf(mast + Vector3(0, 1.75, -0.5)), 0.012, 12)
	for k: int in 4:
		b.add("paint:#e06a2c" if k % 2 == 0 else CREAM, KitMesh.pebble(1), Transform3D(Basis().scaled(Vector3.ONE * 0.17), Vector3(-0.95 + 0.27 * (k % 2), 0.64 + 0.2 * floorf(k / 2.0), 1.1)))
	return _done(root, b)


## The two that stayed out too long. They face the way the raft goes.
static func crew() -> Array[RobotVisual]:
	var out: Array[RobotVisual] = []
	for k: int in 2:
		var v := RobotVisual.new()
		v.build("skimmer", "restored" if k == 0 else "salvage")
		v.position = Vector3(-0.62 + 1.24 * k, 0.5, -0.45 + 0.35 * k)
		v.rotation.y = 0.25 - 0.45 * k
		out.append(v)
	return out


## A tern: the game's gull in flight or at rest, with the black cap and the red bill that gulls lack.
static func tern(flying: bool) -> Mesh:
	var id: String = "gull_fly" if flying else "gull"
	if _birds.has(id):
		return _birds[id]
	var from: Mesh = FaunaModels.mesh(id)
	var arrays: Array = from.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var col: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var rig: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var top: float = -INF
	var low: float = INF
	for i: int in at.size():
		if is_equal_approx(rig[i * 4 + 3], HEAD_PART):
			top = maxf(top, at[i].y)
			low = minf(low, at[i].y)
	for i: int in at.size():
		if not is_equal_approx(rig[i * 4 + 3], HEAD_PART):
			continue
		if col[i].r > 0.8 and col[i].b < 0.4:
			col[i] = Color(0.8, 0.12, 0.06)
		elif at[i].y > lerpf(low, top, 0.68) and col[i].get_luminance() > 0.5:
			col[i] = CAP
	arrays[Mesh.ARRAY_COLOR] = col
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, (from as ArrayMesh).surface_get_format(0) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	made.surface_set_material(0, from.surface_get_material(0))
	_birds[id] = made
	return made


## Animals of one kind, moved by the fauna shader's rig (pose()).
static func herd(mesh: Mesh, count: int, wet: bool = false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.custom_aabb = AABB(Vector3.ONE * -300.0, Vector3.ONE * 600.0)
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	var coats := PackedVector3Array()
	coats.resize(8)
	coats.fill(Vector3(0.55, 0.63, 0.68) if wet else Vector3.ONE)
	var mat := ShaderMaterial.new()
	mat.shader = COAT
	mat.set_shader_parameter("coats", coats)
	if wet:
		mat.set_shader_parameter("fur_rim", 0.12)
		mat.set_shader_parameter("roughness_base", 0.4)
	out.material_override = mat
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i: int in count:
		mm.set_instance_color(i, Color.WHITE)
		pose(out, i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO), 0.0, 0.0)
	return out


static func pose(of: MultiMeshInstance3D, i: int, at: Transform3D, phase: float, gait: float, head: float = 0.0, tail: float = 0.0) -> void:
	of.multimesh.set_instance_transform(i, at)
	of.multimesh.set_instance_custom_data(i, Fauna.pack_custom(phase, gait, head, 0.0, 0, tail))


## The storm tide: rings of sea round the light, close together near it. Its height and its waves
## are the shader's (wind_tide.gdshader).
static func tide(reach_m: float, half_arc: float) -> ArrayMesh:
	var rings: int = 84
	var parts: int = 120
	var v := PackedVector3Array()
	for r: int in rings + 1:
		var d: float = 7.0 * pow(reach_m / 7.0, float(r) / rings)
		for k: int in parts + 1:
			var a: float = lerpf(-half_arc, half_arc, float(k) / parts)
			v.append(Vector3(sin(a) * d, 0.0, -cos(a) * d))
	var idx := PackedInt32Array()
	for r: int in rings:
		for k: int in parts:
			var i: int = r * (parts + 1) + k
			idx.append_array([i, i + parts + 1, i + 1, i + 1, i + parts + 1, i + parts + 2])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_INDEX] = idx
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = n
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.custom_aabb = AABB(Vector3(-reach_m, -90.0, -reach_m), Vector3(reach_m * 2.0, 100.0, reach_m * 2.0))
	return out
