extends RefCounted
## The things of Derrick Nine's sledge yard (sledges.gd), built with the kit the base is made of.
## Each function returns a node whose own y = 0 is the snow. The ice is the base's own.

const Lead := preload("res://planet/planets/rime/jobs/sledges_lead.gd")
const BEAM_Y: float = 1.0  # the dock's cable beam
const DRUM_R: float = 0.62
const DRUM_Y: float = 1.25
const NOSE_Y: float = 0.42

static var _clear: ShaderMaterial


static func M(k: String) -> String:
	return TideProps.m(null, k)


static func builder(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, TideProps.PALETTES["rime"], "repaired")


static func _mesh(b: KitMesh.Builder) -> MeshInstance3D:
	return KitMesh.instance(b, "repaired")


## Glassy ice in one mesh: parts are [Mesh, Transform3D].
static func ice(parts: Array, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in parts:
		st.append_from(p[0], 0, p[1])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi


static func block(size: Vector3) -> ArrayMesh:
	return TideProps.kit_mesh(KitMesh.bevel_box(size, 0.05))


# --- The winch ------------------------------------------------------------------------------------

## The winch on its skid: a motor in a painted hood, two side frames for the drum (drum() turns between
## them), a tin roof on four posts, a lamp. Its cable leaves toward +x, its lever stands at +z.
static func winch() -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = builder(911)
	var o := Vector3.ZERO
	var bs := Basis()
	for z: float in [-1.05, 1.05]:
		TideProps.box(b, o, bs, Vector3(0, 0.02, z), Vector3(4.4, 0.36, 0.3), M("dark"), Vector3.ZERO, 0.03)
		TideProps.box(b, o, bs, Vector3(0, 0.03, z * 1.17), Vector3(4.1, 0.2, 0.05), "hazard", Vector3.ZERO, 0.01)
	for x: float in [-1.9, -0.7, 0.6, 1.9]:
		TideProps.box(b, o, bs, Vector3(x, 0.02, 0), Vector3(0.24, 0.26, 2.2), M("dark"), Vector3.ZERO, 0.02)
	TideProps.box(b, o, bs, Vector3(0, 0.22, 0), Vector3(4.3, 0.07, 2.3), M("steel"), Vector3.ZERO, 0.01)
	# The side frames: A-shaped plates with a bearing, one each side of the drum.
	for z: float in [-0.72, 0.72]:
		for sd: float in [-1.0, 1.0]:
			TideProps.box(b, o, bs, Vector3(0.75 + sd * 0.42, 0.78, z), Vector3(0.2, 1.25, 0.16), M("orange"), Vector3(0, 0, sd * 26.0), 0.03)
		TideProps.box(b, o, bs, Vector3(0.75, 0.36, z), Vector3(1.6, 0.2, 0.18), M("orange"), Vector3.ZERO, 0.03)
		TideProps.pipe(b, o, bs, Vector3(0.75, DRUM_Y, z - 0.13), Vector3(0.75, DRUM_Y, z + 0.13), 0.2, M("dark"), 14)
		TideProps.pipe(b, o, bs, Vector3(0.75, DRUM_Y, z - 0.17), Vector3(0.75, DRUM_Y, z + 0.17), 0.09, M("steel"), 10)
	# The motor: a hood with louvres, its exhaust, the gear case beside the drum.
	TideProps.box(b, o, bs, Vector3(-1.15, 0.8, 0), Vector3(1.5, 1.05, 1.25), M("navy"), Vector3.ZERO, 0.1)
	TideProps.box(b, o, bs, Vector3(-1.15, 1.36, 0), Vector3(1.6, 0.08, 1.35), M("orange"), Vector3.ZERO, 0.03)
	for k: int in 5:
		TideProps.box(b, o, bs, Vector3(-1.15, 0.52 + k * 0.13, 0.64), Vector3(1.0, 0.05, 0.05), M("dark"), Vector3(28, 0, 0), 0.01)
	TideProps.decal(b, o, bs, Vector3(-1.91, 0.85, 0), Vector3(-1, 0, 0), 0.6, 0.6, "warn")
	TideProps.pipe(b, o, bs, Vector3(-1.6, 1.38, -0.35), Vector3(-1.6, 2.05, -0.35), 0.07, M("dark"), 10)
	TideProps.pipe(b, o, bs, Vector3(-1.6, 1.6, -0.35), Vector3(-1.6, 1.9, -0.35), 0.11, M("steel"), 10)
	TideProps.box(b, o, bs, Vector3(-0.15, 0.95, 0.0), Vector3(0.5, 0.75, 0.8), M("dark"), Vector3.ZERO, 0.08)
	TideProps.pipe(b, o, bs, Vector3(0.0, DRUM_Y, -0.5), Vector3(0.0, DRUM_Y, -0.86), 0.34, M("steel"), 16)
	TideProps.pipe(b, o, bs, Vector3(0.75, DRUM_Y, -0.82), Vector3(0.75, DRUM_Y, -0.9), 0.5, M("steel"), 20)
	# The roof: a bent tin sheet with snow on it.
	for x: float in [-2.0, 2.0]:
		for z: float in [-1.15, 1.15]:
			TideProps.pipe(b, o, bs, Vector3(x, 0.2, z), Vector3(x, 2.72 if z < 0.0 else 3.02, z), 0.06, M("steel"), 8)
	TideProps.box(b, o, bs, Vector3(0, 2.95, 0), Vector3(4.9, 0.07, 3.1), M("slate"), Vector3(-7.0, 0, 0), 0.02)
	for k: int in 9:
		TideProps.box(b, o, bs, Vector3(-2.2 + k * 0.55, 2.99, 0), Vector3(0.07, 0.07, 3.1), M("slate"), Vector3(-7.0, 0, 0), 0.02)
	b.add(M("snow"), RimeHubSite._roof_drift(2.15, 1.25, 2.0), Transform3D(Basis.from_euler(Vector3(deg_to_rad(-7.0), 0, 0)) * Basis.from_scale(Vector3(1, 0.7, 1)), Vector3(0, 3.0, 0)))
	TideProps.solid_box(root, o, bs, Vector3(0, 1.0, 0), Vector3(4.4, 2.0, 2.3))
	root.add_child(_mesh(b))
	return root


## The drum with its cable wound on, its axle along z.
static func drum() -> MeshInstance3D:
	var b: KitMesh.Builder = builder(912)
	for z: float in [-0.5, 0.5]:
		TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, 0, z - 0.04), Vector3(0, 0, z + 0.04), DRUM_R + 0.16, M("orange"), 22)
		for k: int in 5:  # holes in the flange: so one sees it turn
			var a: float = TAU * k / 5.0
			TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(cos(a) * 0.46, sin(a) * 0.46, z - 0.055), Vector3(cos(a) * 0.46, sin(a) * 0.46, z + 0.055), 0.1, M("dark"), 8)
	for k: int in 9:
		var z: float = -0.41 + k * 0.1025
		TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, 0, z - 0.05), Vector3(0, 0, z + 0.05), DRUM_R - 0.05 - 0.02 * (k % 2), M("dark"), 18)
	return _mesh(b)


## The lever by the winch: a cast stand with a slotted head; the arm is its child "Arm" and tips over x.
static func lever() -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = builder(913)
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, 0.08, 0), Vector3(0.7, 0.26, 0.6), M("concrete"), Vector3.ZERO, 0.04)
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, 0.5, 0), Vector3(0.24, 0.7, 0.3), M("navy"), Vector3.ZERO, 0.04)
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(-0.17, 0.86, 0), Vector3(0.17, 0.86, 0), 0.24, M("navy"), 16)
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(sd * 0.16, 0.86, 0), Vector3(sd * 0.2, 0.86, 0), 0.09, M("steel"), 10)
	root.add_child(_mesh(b))
	var arm: KitMesh.Builder = builder(914)
	TideProps.pipe(arm, Vector3.ZERO, Basis(), Vector3(0, 0.1, 0), Vector3(0, 0.82, 0), 0.05, M("steel"), 8)
	TideProps.pipe(arm, Vector3.ZERO, Basis(), Vector3(0, 0.78, 0), Vector3(0, 1.08, 0), 0.075, M("orange"), 10)
	var turn: MeshInstance3D = _mesh(arm)
	turn.name = "Arm"
	turn.position.y = 0.86
	root.add_child(turn)
	TideProps.solid_box(root, Vector3.ZERO, Basis(), Vector3(0, 0.6, 0), Vector3(0.5, 1.2, 0.5))
	return root


# --- The dock -------------------------------------------------------------------------------------

## Four places side by side behind which the cable runs along a beam and out over a roller at each.
## h: Callable(Vector2) -> the snow's height there. flip: -1 when the yard is mirrored.
static func dock(h: Callable, flip: float) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = builder(921)
	var o := Vector3.ZERO
	var bs := Basis()
	var top: float = beam_y(h)
	var from: float = Lead.WINCH.x + 2.4
	const TO := 7.9
	TideProps.box(b, o, bs, Vector3((from + TO) * 0.5 * flip, top, Lead.ROLLER_Z - 0.15), Vector3(TO - from, 0.26, 0.24), M("orange"), Vector3.ZERO, 0.03)
	TideProps.box(b, o, bs, Vector3((from + TO) * 0.5 * flip, top - 0.42, Lead.ROLLER_Z - 0.15), Vector3(TO - from, 0.14, 0.14), M("steel"), Vector3.ZERO, 0.02)
	for x: float in [-7.75, -3.8, 0.0, 3.8, 7.6]:
		var at := Vector2(x, Lead.ROLLER_Z - 0.15)
		var y: float = h.call(at)
		TideProps.box(b, o, bs, Vector3(x * flip, y + 0.02, at.y), Vector3(0.7, 0.4, 0.7), M("concrete"), Vector3.ZERO, 0.05)
		TideProps.box(b, o, bs, Vector3(x * flip, (y + top + 1.5) * 0.5, at.y), Vector3(0.2, top + 1.5 - y, 0.2), M("navy"), Vector3.ZERO, 0.03)
		TideProps.box(b, o, bs, Vector3(x * flip, (y + top) * 0.5 - 0.1, at.y - 0.55), Vector3(0.12, 1.25, 0.12), M("steel"), Vector3(38, 0, 0), 0.02)
	TideProps.box(b, o, bs, Vector3(-0.07 * flip, top + 1.5, Lead.ROLLER_Z - 0.15), Vector3(15.7, 0.12, 0.3), M("navy"), Vector3.ZERO, 0.02)
	for k: int in 4:
		var x: float = Lead.BAYS[k]
		# Its number, a roller between two cheeks, two timber skids to stand on.
		TideProps.box(b, o, bs, Vector3(x * flip, top + 1.12, Lead.ROLLER_Z - 0.08), Vector3(0.95, 0.72, 0.06), M("orange"), Vector3.ZERO, 0.02)
		TideProps.decal(b, o, bs, Vector3(x * flip, top + 1.12, Lead.ROLLER_Z - 0.045), Vector3(0, 0, 1), 0.62, 0.62, "num_0%d" % (k + 1))
		for sd: float in [-0.16, 0.16]:
			TideProps.box(b, o, bs, Vector3(x * flip + sd, top, Lead.ROLLER_Z + 0.12), Vector3(0.06, 0.44, 0.42), M("steel"), Vector3.ZERO, 0.02)
		TideProps.pipe(b, o, bs, Vector3(x * flip - 0.12, top, Lead.ROLLER_Z + 0.2), Vector3(x * flip + 0.12, top, Lead.ROLLER_Z + 0.2), 0.12, M("dark"), 12)
		for sd: float in [-0.8, 0.8]:
			var y0: float = h.call(Vector2(x, -2.4))
			var y1: float = h.call(Vector2(x, 3.4))
			TideProps.box(b, o, bs, Vector3(x * flip + sd, (y0 + y1) * 0.5 - 0.02, 0.5), Vector3(0.34, 0.14, 6.0), M("timber2"), Vector3(rad_to_deg(atan2(y0 - y1, 5.8)), 0, 0), 0.03)
		TideProps.box(b, o, bs, Vector3(x * flip, h.call(Vector2(x, -2.75)) + 0.2, -2.75), Vector3(2.1, 0.32, 0.3), M("timber"), Vector3.ZERO, 0.04)
	root.add_child(_mesh(b))
	TideProps.solid_box(root, o, bs, Vector3((from + TO) * 0.5 * flip, top - 0.2, Lead.ROLLER_Z - 0.2), Vector3(TO - from, 1.6, 0.5))
	return root


static func beam_y(h: Callable) -> float:
	var top: float = -INF
	for x: float in [-7.75, -3.8, 0.0, 3.8, 7.6]:
		top = maxf(top, h.call(Vector2(x, Lead.ROLLER_Z)))
	return top + BEAM_Y


## The lamp over a place, lit once its sledge stands there.
static func bay_lamp(lit: bool) -> MeshInstance3D:
	var b: KitMesh.Builder = builder(931)
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, 0, 0), Vector3(0, 0, 0.5), 0.035, M("dark"), 6)
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, -0.02, 0.5), Vector3(0, 0.1, 0.5), 0.24, M("dark"), 14)
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, -0.12, 0.5), Vector3(0, 0.0, 0.5), 0.17, M("lamp_warm") if lit else M("glass"), 12)
	return _mesh(b)


# --- Out in the snow -------------------------------------------------------------------------------

## A loaded sledge, its nose at +z: runners turned up in front, a timber deck with stakes, clear ice
## strapped down. number: painted on its nose board. frozen: child "Crust" is the ice that holds it.
static func sledge(number: int, base: RimeHubSite, frozen: bool, trailer: bool) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = builder(940 + number)
	var o := Vector3.ZERO
	var bs := Basis()
	for sd: float in [-1.0, 1.0]:
		TideProps.box(b, o, bs, Vector3(sd * 0.8, 0.1, -0.15), Vector3(0.13, 0.2, 4.1), M("steel"), Vector3.ZERO, 0.03)
		TideProps.box(b, o, bs, Vector3(sd * 0.8, 0.2, 2.03), Vector3(0.13, 0.17, 0.5), M("steel"), Vector3(-28, 0, 0), 0.03)
		TideProps.box(b, o, bs, Vector3(sd * 0.8, 0.42, 2.32), Vector3(0.13, 0.16, 0.36), M("steel"), Vector3(-66, 0, 0), 0.03)
		for z: float in [-1.75, -0.6, 0.6, 1.7]:
			TideProps.box(b, o, bs, Vector3(sd * 0.8, 0.32, z), Vector3(0.1, 0.32, 0.14), M("steel"), Vector3.ZERO, 0.02)
			TideProps.box(b, o, bs, Vector3(sd * 1.03, 0.92, z), Vector3(0.09, 0.95, 0.11), M("timber2"), Vector3.ZERO, 0.02)
	for z: float in [-1.75, -0.6, 0.6, 1.7]:
		TideProps.box(b, o, bs, Vector3(0, 0.44, z), Vector3(2.0, 0.12, 0.16), M("timber2"), Vector3.ZERO, 0.02)
	for k: int in 7:
		TideProps.box(b, o, bs, Vector3(-0.87 + k * 0.29, 0.53, -0.05), Vector3(0.26, 0.07, 4.05), M("timber"), Vector3(0, 0, 0), 0.015)
	TideProps.pipe(b, o, bs, Vector3(-0.8, 0.5, 2.36), Vector3(0.8, 0.5, 2.36), 0.06, M("steel"), 10)
	TideProps.box(b, o, bs, Vector3(0, NOSE_Y, 2.18), Vector3(0.22, 0.12, 0.7), M("dark"), Vector3.ZERO, 0.03)
	TideProps.box(b, o, bs, Vector3(0, 0.9, 1.9), Vector3(1.7, 0.6, 0.08), M("orange"), Vector3(-8, 0, 0), 0.02)
	if not trailer:
		TideProps.decal(b, o, bs * Basis.from_euler(Vector3(deg_to_rad(-8.0), 0, 0)), Vector3(0, 0.64, 2.08), Vector3(0, 0, 1), 0.46, 0.46, "num_0%d" % number)
	# The load: two layers of clear blocks, no two alike, straps over them, a little snow on top.
	var rng := RandomNumberGenerator.new()
	rng.seed = 88 + number * 7 + (3 if trailer else 0)
	var parts: Array = []
	var cube: ArrayMesh = block(Vector3(0.88, 0.62, 1.12))
	for layer: int in 2:
		for i: int in 3:
			for sd: float in [-0.46, 0.46]:
				if layer == 1 and i == 0 and sd > 0.0 and number % 2 == 0:
					continue
				var size := Vector3(rng.randf_range(0.95, 1.0), rng.randf_range(0.93, 1.03), rng.randf_range(0.93, 1.0))
				var turn: Basis = Basis(Vector3.UP, rng.randf_range(-0.035, 0.035)) * Basis.from_scale(size)
				parts.append([cube, Transform3D(turn, Vector3(sd, 0.89 + layer * 0.64, -1.35 + i * 1.18))])
	if _clear == null:
		_clear = ShaderMaterial.new()
		_clear.shader = preload("res://planet/planets/rime/jobs/sledges_ice.gdshader")
	root.add_child(ice(parts, _clear))
	for z: float in [-0.95, 0.4]:
		TideProps.box(b, o, bs, Vector3(0, 1.88, z), Vector3(1.86, 0.025, 0.1), M("dark"), Vector3.ZERO, 0.005)
		for sd: float in [-1.0, 1.0]:
			TideProps.box(b, o, bs, Vector3(sd * 0.935, 1.22, z), Vector3(0.025, 1.34, 0.1), M("dark"), Vector3.ZERO, 0.005)
	for k: int in 3:
		TideProps.add_mesh(b, M("snow"), base._lumpy(k + number, 0.3, 1.5), Transform3D(Basis(Vector3.UP, k * 1.9) * Basis.from_scale(Vector3(0.42, 0.1, 0.5)), Vector3(rng.randf_range(-0.4, 0.4), 1.85, -1.3 + k * 1.1)))
	root.add_child(_mesh(b))
	if frozen:
		var crust := Node3D.new()
		crust.name = "Crust"
		root.add_child(crust)
		var c: KitMesh.Builder = builder(960 + number)
		var shards: Array = []
		for k: int in 12:
			var side: float = -1.0 if k % 2 else 1.0
			var at := Vector3(side * rng.randf_range(0.85, 1.12), -0.06, -2.1 + k * 0.38)
			TideProps.add_mesh(c, M("snow"), base._lumpy(k % 5, 0.35, 1.6), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(0.62, rng.randf_range(0.26, 0.42), 0.5)), at))
			if k % 2 == 0 or k > 8:
				shards.append([base._floe(k), Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, side * rng.randf_range(0.3, 0.7))) * Basis.from_scale(Vector3(0.6, 0.34, 0.5)), at + Vector3(side * 0.15, 0.2, 0.0))])
		crust.add_child(_mesh(c))
		crust.add_child(ice(shards, base._ice_mat("frost")))
	TideProps.solid_box(root, o, bs, Vector3(0, 0.95, 0), Vector3(2.15, 1.9, 4.5))
	return root


## The drawbar between two coupled sledges, from the front one's tail (z = 0) back to the other's nose.
static func drawbar(ln: float) -> MeshInstance3D:
	var b: KitMesh.Builder = builder(971)
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, 0, 0), Vector3(0, 0, -ln), 0.06, M("orange"), 8)
	for z: float in [0.0, -ln]:
		TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, -0.12, z), Vector3(0, 0.14, z), 0.09, M("dark"), 10)
	return _mesh(b)


## An old iron post to lead a cable round, on a concrete foot, waist high.
static func post(b: KitMesh.Builder, at: Vector3) -> void:
	TideProps.pipe(b, at, Basis(), Vector3(0, -0.3, 0), Vector3(0, 0.16, 0), 0.62, M("concrete"), 12)
	TideProps.pipe(b, at, Basis(), Vector3(0, 0.1, 0), Vector3(0, 1.02, 0), 0.24, M("dark"), 16)
	TideProps.pipe(b, at, Basis(), Vector3(0, 0.16, 0), Vector3(0, 0.26, 0), 0.34, M("dark"), 16)
	TideProps.pipe(b, at, Basis(), Vector3(0, 0.98, 0), Vector3(0, 1.16, 0), 0.36, M("orange"), 16)
	TideProps.pipe(b, at, Basis(), Vector3(0, 0.74, 0), Vector3(0, 0.84, 0), 0.255, M("cream"), 16)


## A small warm light over the dock, once everything is home.
static func dock_light() -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = KitMat.GLOW["warm"]
	light.omni_range = 12.0
	light.light_energy = 1.6
	light.shadow_enabled = false
	return light


## A thin pole with a small worn flag beside the old road.
static func flag(b: KitMesh.Builder, at: Vector3, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	TideProps.pipe(b, at, bs, Vector3(0, -0.3, 0), Vector3(0, 1.9, 0), 0.035, M("timber"), 6)
	TideProps.box(b, at, bs, Vector3(0.25, 1.7, 0), Vector3(0.46, 0.3, 0.02), M("red"), Vector3(0, 0, -5), 0.005)


## A pressure ridge: slabs of ice shoved up through a bank of snow, r metres round.
static func ridge(b: KitMesh.Builder, shards: Array, base: RimeHubSite, at: Vector3, r: float, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + seed_
	var along := Basis(Vector3.UP, rng.randf() * TAU)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		var out: float = r * 0.45 if k else 0.0
		TideProps.add_mesh(b, M("snow"), base._lumpy(k % 5, 0.35, 1.6), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(r * 0.52, rng.randf_range(0.6, 1.0), r * 0.48)), at + Vector3(cos(a) * out, -0.15, sin(a) * out)))
	for k: int in 9:
		var t: float = (k - 4.0) / 4.0
		var pos: Vector3 = along * Vector3(t * r * 0.68, 0.25, rng.randf_range(-0.35, 0.35) * r)
		var tall: float = (1.0 - absf(t) * 0.45) * rng.randf_range(0.85, 1.15)
		var turn: Basis = along * Basis.from_euler(Vector3(deg_to_rad(rng.randf_range(38, 66)), rng.randf_range(-0.4, 0.4), deg_to_rad(rng.randf_range(-14, 14))))
		shards.append([base._floe(k + seed_), Transform3D(turn * Basis.from_scale(Vector3(1.9, 0.6, 3.0) * tall), at + pos)])


## The hook: a swivel, the bent steel, a safety tongue. Its eye is the origin, it hangs down -y.
static func hook() -> MeshInstance3D:
	var b: KitMesh.Builder = builder(981)
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, 0.02, 0), Vector3(0, -0.16, 0), 0.075, M("orange"), 10)
	var pts := PackedVector3Array()
	for k: int in 11:
		var a: float = lerpf(PI * 0.5, -PI * 0.95, k / 10.0)
		pts.append(Vector3(cos(a) * 0.13, -0.33 + sin(a) * 0.15, 0))
	b.tube(M("orange"), pts, 0.045, 8)
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(-0.1, -0.22, 0), Vector3(-0.1, -0.36, 0), 0.02, M("steel"), 6)
	return _mesh(b)


## The cable: one bar a metre long, drawn as often as it takes (sledges.gd lays them end to end).
static func cable(most: int) -> MultiMeshInstance3D:
	var bar := CylinderMesh.new()
	bar.top_radius = 0.028
	bar.bottom_radius = 0.028
	bar.height = 1.0
	bar.radial_segments = 6
	bar.rings = 1
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.09, 0.1, 0.12)
	steel.metallic = 0.4
	steel.roughness = 0.5
	bar.material = steel
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bar
	mm.instance_count = most
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-45, -12, -20), Vector3(90, 30, 100))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	return mi


## A ribbon along a way for sledges_track.gdshader. at: Callable(Vector2) -> the point on the snow.
static func ribbon(ways: Array, at: Callable, half: float, runners: bool) -> MeshInstance3D:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	const COLS := 5
	for way: PackedVector2Array in ways:
		var first: int = v.size()
		var rows: int = 0
		for i: int in range(0, way.size(), 2):
			var ahead: Vector2 = (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized()
			for c: int in COLS:
				var off: float = lerpf(-half, half, c / (COLS - 1.0))
				v.append(at.call(way[i] + Vector2(-ahead.y, ahead.x) * off) + Vector3(0, 0.03, 0))
				n.append(Vector3.UP)
				uv.append(Vector2(off, i * Lead.STEP))
			rows += 1
		for r: int in rows - 1:
			for c: int in COLS - 1:
				var q: int = first + r * COLS + c
				for k: int in [q, q + 1, q + COLS + 1, q, q + COLS + 1, q + COLS]:
					idx.append(k)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://planet/planets/rime/jobs/sledges_track.gdshader")
	mat.set_shader_parameter("runners", runners)
	mat.render_priority = 1 if runners else 0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
