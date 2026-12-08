extends RefCounted
## [planets] Tidewell's Dredger: a flat work float that grabs trash off the sea floor in the
## shallows. Two sponsons under a flat deck (Mk IV: an air-cushion skirt), a low cab with a visor
## at the stern, an open hold amidships where the bales stack, and a short luffing, slewing crane
## on the port foredeck with a clamshell grab on a cable. Work cycle: the jib reaches out,
## the open grab is lowered into the water, the jaws close, it is hoisted, the jib swings back over
## the hold (slewing a little to line up), the jaws open, and it comes back out. Idle: the grab
## hangs closed, plumb under the jib tip, and sways a little as the float rolls.
## Pale warm shell, deep sea green on the hull bands and crane, dark mechanics, stained waterline.

const GREEN := Color(0.16, 0.42, 0.36)
const JIB_L: float = 0.64
## Crane slew ring on the deck (x, z); y is the deck top.
const CRANE_XZ := Vector2(-0.2, -0.46)
## Jib hinge in the slew node's space.
const JIB_PIVOT := Vector3(0, 0.12, -0.04)
## Luffing ram ends: on the turret front (slew space) and on the jib (jib space).
const RAM_FOOT := Vector3(0, 0.04, -0.15)
const RAM_EAR := Vector3(0, -0.04, -0.24)
const HOLD_Z: float = -0.15
## Idle pose: [luff deg, slew deg, cable m, open 0..1].
const IDLE: Array = [55.0, 0.0, 0.22, 0.0]
## Work cycle keys: [phase, luff deg, slew deg, cable m, open 0..1]. Reach out and lower the open
## grab into the water, close, hoist, swing back over the hold, open, return. Slew is positive
## toward port: out over the port bow to dig, back toward the centreline over the hold.
const KEYS: Array = [
	[0.0, 40.0, 8.0, 0.36, 1.0],
	[0.2, 40.0, 8.0, 0.86, 1.0],
	[0.3, 40.0, 8.0, 0.86, 0.0],
	[0.36, 40.0, 8.0, 0.84, 0.0],
	[0.54, 40.0, 8.0, 0.32, 0.0],
	[0.72, 128.0, 34.0, 0.26, 0.0],
	[0.8, 128.0, 34.0, 0.26, 1.0],
	[0.87, 128.0, 34.0, 0.26, 1.0],
	[1.0, 40.0, 8.0, 0.36, 1.0],
]
const CYCLE_S: float = 7.0
const START_S: float = 0.8
const JAW_OPEN_DEG: float = 34.0

static var _rb_cache: Dictionary = {}


## Rounded box (ProcMesh's own winding is front-facing; RobotVisual._rbox flips it inside out).
static func _rb(size: Vector3, r: float, seg: int = 2) -> ArrayMesh:
	var key: String = "%s|%.3f|%d" % [size, r, seg]
	if not _rb_cache.has(key):
		_rb_cache[key] = ProcMesh.rounded_box(size, r, seg)
	return _rb_cache[key]


static func _plain(c: Color, rough: float, metal: float = 0.0, two_sided: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## A worn-paint material whose grime gathers at the waterline of a mesh centred at height `cy`.
static func _stained(v: RobotVisual, c: Color, cov: float, rust: float, grime: float, fade: float, cy: float, band: float) -> Material:
	var m: ShaderMaterial = v._worn(c, cov, rust, grime, fade)
	m.set_shader_parameter("grime_floor", -cy)
	m.set_shader_parameter("grime_height", band)
	return m


static func build(v: RobotVisual) -> void:
	var lk: String = v.look
	var hov: bool = v.hover
	var shell: Material
	var hull: Material
	var accent: Material
	var dark: Material
	var boot: Material
	var rail: Material = Mats.rubber(Color(0.09, 0.085, 0.08))
	var visor: Material = v._gloss(Color(0.03, 0.035, 0.04), 0.08, 0.3, 1.0)
	var deck_mat: Material
	var eye_col: Color = RobotVisual.WARM
	var eye_e: float = 3.0
	var strip_col := Color(0, 0, 0, 0)
	match lk:
		"salvage":
			shell = v._worn(Color(0.74, 0.71, 0.63), 0.74, 0.6, 0.6, 0.3)
			hull = _stained(v, Color(0.72, 0.69, 0.61), 0.7, 0.7, 0.95, 0.3, 0.09, 0.2)
			accent = v._worn(GREEN.lerp(Color(0.5, 0.55, 0.5), 0.25), 0.68, 0.6, 0.55, 0.35)
			dark = v._worn(Color(0.17, 0.17, 0.18), 0.6, 0.75, 0.6, 0.2)
			boot = v._worn(Color(0.2, 0.22, 0.16), 0.55, 0.85, 0.95, 0.2)
			deck_mat = v._worn(Color(0.44, 0.43, 0.4), 0.62, 0.7, 0.7, 0.3)
			eye_col = RobotVisual.AMBER
			eye_e = 2.2
		"restored":
			shell = v._worn(Color(0.86, 0.84, 0.78), 0.95, 0.25, 0.3, 0.03)
			hull = shell
			accent = v._worn(GREEN, 0.95, 0.2, 0.3, 0.0)
			dark = v._worn(Color(0.15, 0.155, 0.165), 0.92, 0.3, 0.4, 0.0)
			boot = v._worn(Color(0.12, 0.14, 0.12), 0.9, 0.4, 0.8, 0.0)
			deck_mat = v._worn(Color(0.46, 0.46, 0.44), 0.93, 0.3, 0.5, 0.0)
		"modern":
			shell = v._gloss(Color(0.92, 0.91, 0.88), 0.32, 0.0, 0.5)
			hull = shell
			accent = v._gloss(GREEN, 0.3, 0.05, 0.6)
			dark = v._gloss(Color(0.08, 0.085, 0.09), 0.38, 0.4, 0.3)
			boot = v._gloss(Color(0.1, 0.12, 0.11), 0.55, 0.0, 0.2)
			deck_mat = v._gloss(Color(0.46, 0.465, 0.455), 0.7, 0.0, 0.0)
			eye_col = RobotVisual.LIME
			eye_e = 3.2
			strip_col = RobotVisual.LIME
		_:
			shell = v._gloss(Color(0.95, 0.94, 0.92), 0.2, 0.05, 0.9)
			hull = shell
			accent = v._gloss(GREEN, 0.22, 0.1, 0.9)
			dark = v._gloss(Color(0.06, 0.065, 0.07), 0.22, 0.3, 0.8)
			boot = dark
			deck_mat = v._gloss(Color(0.46, 0.465, 0.455), 0.6, 0.0, 0.2)
			eye_col = RobotVisual.WARM
			eye_e = 3.2
			strip_col = RobotVisual.WARM
	var b: Node3D = v._body
	var deck: float
	if hov:
		deck = _hover_hull(v, b, shell, accent, rail, deck_mat)
	else:
		deck = _float_hull(v, b, deck_mat, hull, accent, boot, rail, dark)
	# Hold amidships: a coaming round a dark opening. The bales stack in it.
	var walls: Array = []
	for s: float in [-1.0, 1.0]:
		walls.append(ProcMesh.part(ProcMesh.box(Vector3(0.035, 0.1, 0.46)), ProcMesh.xf(Vector3(s * 0.2625, 0, 0))))
		walls.append(ProcMesh.part(ProcMesh.box(Vector3(0.49, 0.1, 0.035)), ProcMesh.xf(Vector3(0, 0, s * 0.2125))))
	v._mi(b, ProcMesh.merge(walls), shell, Vector3(0, deck + 0.05, HOLD_Z))
	v._mi(b, ProcMesh.box(Vector3(0.5, 0.01, 0.4)), _plain(Color(0.05, 0.05, 0.055), 0.95), Vector3(0, deck + 0.01, HOLD_Z))
	v.hopper_point = Vector3(0, deck + 0.02, HOLD_Z)
	# Cab at the stern: a machinery housing, a neck, and the head with its visor and two eyes.
	v._mi(b, _rb(Vector3(0.56, 0.16, 0.36), 0.04, 1), shell, Vector3(0, deck + 0.08, 0.46))
	v._mi(b, ProcMesh.cyl(0.085, 0.095, 0.06, 12), dark, Vector3(0, deck + 0.18, 0.47))
	v._head = v._node(b, Vector3(0, deck + 0.2, 0.47))
	v._mi(v._head, _rb(Vector3(0.46, 0.2, 0.3), 0.07, 2), shell, Vector3(0, 0.1, 0))
	v._mi(v._head, _rb(Vector3(0.46, 0.2, 0.3), 0.07, 1), accent, Vector3(0, 0.168, 0), Vector3.ZERO, Vector3(1.04, 0.2, 1.05))
	v._mi(v._head, _rb(Vector3(0.36, 0.095, 0.05), 0.035, 2), visor, Vector3(0, 0.095, -0.138))
	v._eye = v._node(v._head, Vector3(0, 0.095, -0.165))
	v._eye_mat = v._glow(eye_col, eye_e)
	for x: float in [-0.075, 0.075]:
		v._mi(v._eye, ProcMesh.cyl(0.027, 0.027, 0.01, 14), v._eye_mat, Vector3(x, 0, 0), Vector3(90, 0, 0))
	if strip_col.a > 0.0:
		v._mi(b, ProcMesh.box(Vector3(0.34, 0.012, 0.006)), v._glow(strip_col, 2.2), Vector3(0, deck + 0.11, 0.278))
	# Mast with the work lamp, at the back of the housing.
	var mast_top := Vector3(-0.2, deck + 0.62, 0.6)
	v._rod(b, Vector3(-0.2, deck + 0.16, 0.6), mast_top, 0.012, dark, 6)
	v._beacon(b, mast_top + Vector3(0, 0.05, 0), RobotVisual.AMBER, 0.05)
	# Fenders hanging over the sides amidships.
	var fender_mat: Material = _plain(Color(0.58, 0.48, 0.33), 0.95) if lk == "salvage" else Mats.rubber(Color(0.1, 0.1, 0.1))
	var fx: float = 0.56 if hov else 0.53
	for s: float in [-1.0, 1.0]:
		v._mi(b, ProcMesh.cyl(0.04, 0.04, 0.15, 8), fender_mat, Vector3(s * fx, deck - 0.14, 0.2))
		v._rod(b, Vector3(s * fx, deck - 0.06, 0.2), Vector3(s * (fx - 0.04), deck + 0.005, 0.2), 0.005, fender_mat, 4)
	if lk in ["salvage", "restored"]:
		var sx: float = 0.497
		v._stencil(b, "DRG-%d" % (1 if lk == "salvage" else 2), Vector3(sx, 0.17 if not hov else 0.265, 0.3), Vector3(0, 90, 0), 30, Color(0.93, 0.92, 0.86, 0.85))
	_crane(v, b, deck, accent, dark, lk)


## Two sponsons with a boot-top at the waterline and a green band, a flat deck across, a rub rail
## round the edge, bollards at the bow. Returns the deck top height.
static func _float_hull(v: RobotVisual, b: Node3D, deck_mat: Material, hull: Material, accent: Material, boot: Material, rail: Material, dark: Material) -> float:
	var deck: float = 0.345
	var sp: Mesh = _rb(Vector3(0.24, 0.38, 1.42), 0.07, 2)
	for x: float in [-0.37, 0.37]:
		v._mi(b, sp, hull, Vector3(x, 0.1, 0))
		v._mi(b, sp, boot, Vector3(x, 0.02, 0), Vector3.ZERO, Vector3(1.03, 0.184, 1.01))
		v._mi(b, ProcMesh.box(Vector3(0.252, 0.07, 1.27)), accent, Vector3(x, 0.17, 0))
	v._mi(b, _rb(Vector3(0.98, 0.06, 1.38), 0.02, 1), deck_mat, Vector3(0, deck - 0.03, 0))
	v._mi(b, _rb(Vector3(1.04, 0.035, 1.44), 0.017, 1), rail, Vector3(0, 0.29, 0))
	var bol: Array = []
	for x: float in [-0.3, 0.3]:
		bol.append(ProcMesh.part(ProcMesh.cyl(0.028, 0.032, 0.07, 10), ProcMesh.xf(Vector3(x, 0.035, 0))))
		bol.append(ProcMesh.part(ProcMesh.cyl(0.04, 0.04, 0.012, 10), ProcMesh.xf(Vector3(x, 0.07, 0))))
	v._mi(b, ProcMesh.merge(bol), dark, Vector3(0, deck, -0.6))
	# Steerable thruster legs down through the water behind each sponson: how it gets about.
	var legs: Array = []
	for x: float in [-0.37, 0.37]:
		legs.append(ProcMesh.part(ProcMesh.cyl(0.032, 0.032, deck + 0.12, 8), ProcMesh.xf(Vector3(x, (deck - 0.12) * 0.5, 0.73))))
		legs.append(ProcMesh.part(ProcMesh.cyl(0.055, 0.06, 0.06, 10), ProcMesh.xf(Vector3(x, deck + 0.03, 0.71))))
	v._mi(b, ProcMesh.merge(legs), dark, Vector3.ZERO)
	if v.look == "salvage":
		# Barnacles along the waterline, a patch plate off another hull, a rusty streak of age.
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var bar: Material = _plain(Color(0.66, 0.64, 0.57), 0.92)
		for s: float in [-1.0, 1.0]:
			var parts: Array = []
			for i: int in 7:
				var z: float = rng.randf_range(-0.66, 0.62)
				var y: float = rng.randf_range(0.005, 0.05)
				var r: float = rng.randf_range(0.012, 0.024)
				parts.append(ProcMesh.part(ProcMesh.hemisphere(r, 6, 1), ProcMesh.xf(Vector3(0, y, z), Vector3(0, 0, -90 * s))))
			v._mi(b, ProcMesh.merge(parts), bar, Vector3(s * (0.37 + 0.122), 0, 0))
		var patch: Material = v._worn(Color(0.5, 0.29, 0.19), 0.6, 0.8, 0.5, 0.4)
		v._mi(b, ProcMesh.box(Vector3(0.012, 0.13, 0.22)), patch, Vector3(0.37 + 0.127, 0.15, -0.34))
		v._mi(b, ProcMesh.box(Vector3(0.13, 0.12, 0.012)), patch, Vector3(-0.385, 0.13, -0.713), Vector3(0, 0, 5))
		# A rope bow fender lashed across the starboard bow.
		v._mi(b, ProcMesh.cyl(0.036, 0.036, 0.2, 8), _plain(Color(0.58, 0.48, 0.33), 0.95), Vector3(0.37, 0.2, -0.735), Vector3(0, 0, 90))
	return deck


## Mk IV: a soft air-cushion skirt under one flat hull, a warm light on the water under it, and
## two ducted fans at the stern. Returns the deck top height.
static func _hover_hull(v: RobotVisual, b: Node3D, shell: Material, accent: Material, rail: Material, deck_mat: Material) -> float:
	var deck: float = 0.38
	v._mi(b, _rb(Vector3(1.4, 0.2, 0.94), 0.095, 2), Mats.rubber(Color(0.13, 0.12, 0.11)), Vector3(0, 0.12, 0))
	var hullm: Mesh = _rb(Vector3(1.5, 0.17, 1.02), 0.05, 2)
	v._mi(b, hullm, shell, Vector3(0, 0.295, 0))
	v._mi(b, _rb(Vector3(1.5, 0.17, 1.02), 0.05, 1), accent, Vector3(0, 0.265, 0), Vector3.ZERO, Vector3(1.01, 0.3, 1.015))
	v._mi(b, _rb(Vector3(1.53, 0.03, 1.05), 0.015, 1), rail, Vector3(0, 0.3, 0))
	v._mi(b, _rb(Vector3(1.38, 0.012, 0.9), 0.006, 1), deck_mat, Vector3(0, deck + 0.0, 0))
	# The cushion's warm light on the water.
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	var gm: StandardMaterial3D = v._additive(Color(1.0, 0.62, 0.3, 0.35))
	gm.albedo_texture = gt
	var q := PlaneMesh.new()
	q.size = Vector2(1.5, 2.0)
	var pool := v._mi(b, q, gm, Vector3(0, 0.015, 0))
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ducted fans either side of the cab push it along.
	var dk: Material = v._gloss(Color(0.06, 0.065, 0.07), 0.22, 0.3, 0.8)
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * 0.42, deck + 0.13, 0.6)
		v._mi(b, ProcMesh.torus(0.08, 0.115, 16, 6), dk, c, Vector3(90, 0, 0), Vector3(1, 1.6, 1))
		v._mi(b, ProcMesh.box(Vector3(0.03, 0.06, 0.08)), dk, c + Vector3(0, -0.12, 0))
		var spin := v._ring(b, c, Vector3(90, 0, 0), 5.0 * s)
		var blades: Array = [ProcMesh.part(ProcMesh.sphere(0.025, 8, 4))]
		for k: int in 5:
			blades.append(ProcMesh.part(ProcMesh.box(Vector3(0.04, 0.005, 0.06)), ProcMesh.xf(Vector3(sin(k * TAU / 5.0), 0, cos(k * TAU / 5.0)) * 0.05, Vector3(0, k * 72.0, 30))))
		v._mi(spin, ProcMesh.merge(blades), shell, Vector3.ZERO)
	return deck


## Pedestal, slewing turret, luffing jib with its ram, cable and the clamshell grab.
static func _crane(v: RobotVisual, b: Node3D, deck: float, accent: Material, dark: Material, lk: String) -> void:
	var at := Vector3(CRANE_XZ.x, deck, CRANE_XZ.y)
	v._mi(b, ProcMesh.cyl(0.09, 0.11, 0.1, 14), dark, at + Vector3(0, 0.05, 0))
	var crane := v._node(b, at + Vector3(0, 0.1, 0))
	# On v._rings with zero speed: the kit measurer leaves it out, nothing else turns it.
	crane.set_meta("spd", 0.0)
	v._rings.append(crane)
	v._mi(crane, _rb(Vector3(0.2, 0.14, 0.3), 0.04, 1), accent, Vector3(0, 0.07, -0.02))
	v._mi(crane, ProcMesh.cyl(0.045, 0.045, 0.24, 12), dark, JIB_PIVOT, Vector3(0, 0, 90))
	var jib := v._node(crane, JIB_PIVOT)
	v._mi(jib, _rb(Vector3(0.075, 0.075, JIB_L + 0.08), 0.022, 1), accent, Vector3(0, 0, -JIB_L * 0.5 + 0.02))
	var steel: Material = Mats.metal("steel")
	v._mi(jib, ProcMesh.cyl(0.036, 0.036, 0.07, 12), steel, Vector3(0, 0, -JIB_L), Vector3(0, 0, 90))
	if lk == "modern":
		v._mi(jib, ProcMesh.box(Vector3(0.006, 0.01, JIB_L * 0.6)), v._glow(RobotVisual.LIME, 2.0), Vector3(0.039, 0.0, -JIB_L * 0.5))
	# Luffing ram: barrel on the turret, rod on the jib.
	var barrel := v._node(crane, RAM_FOOT)
	v._mi(barrel, ProcMesh.cyl(0.026, 0.026, 0.2, 10), dark, Vector3(0, 0.1, 0))
	var rod := v._node(crane, RAM_FOOT)
	v._mi(rod, ProcMesh.cyl(0.013, 0.013, 0.2, 8), steel, Vector3(0, 0.1, 0))
	# Hang point at the jib tip: cable and grab hang plumb from it and swing.
	var hang := v._node(crane, Vector3.ZERO)
	var cable := v._mi(hang, ProcMesh.cyl(0.007, 0.007, 1.0, 6), Mats.rubber(Color(0.07, 0.07, 0.075)), Vector3.ZERO)
	var grab := v._node(hang, Vector3.ZERO)
	v._mi(grab, _rb(Vector3(0.1, 0.07, 0.17), 0.018, 1), accent if lk != "salvage" else dark, Vector3(0, -0.035, 0))
	v._mi(grab, ProcMesh.cyl(0.014, 0.014, 0.19, 8), dark, Vector3(0, -0.075, 0), Vector3(90, 0, 0))
	# Clamshell: two rounded half-buckets hinged on the pin, dark where they meet (the inside).
	var jaw_mat: StandardMaterial3D = _plain(Color.WHITE, 0.45, 0.6)
	jaw_mat.vertex_color_use_as_albedo = true
	var steel_c: Color = Color(0.36, 0.36, 0.37) if lk != "salvage" else Color(0.36, 0.29, 0.22)
	var jaws: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var j := v._node(grab, Vector3(0, -0.075, 0))
		var shell_part := ProcMesh.part(_rb(Vector3(0.07, 0.125, 0.18), 0.045, 2), ProcMesh.xf(Vector3(s * 0.036, -0.062, 0)), steel_c)
		var inside := ProcMesh.part(ProcMesh.box(Vector3(0.004, 0.1, 0.15)), ProcMesh.xf(Vector3(s * 0.0005, -0.065, 0)), Color(0.03, 0.03, 0.03))
		v._mi(j, ProcMesh.merge([shell_part, inside]), jaw_mat, Vector3.ZERO)
		j.set_meta("side", s)
		jaws.append(j)
	v._emitter = v._node(grab, Vector3(0, -0.2, 0))
	v.set_meta("dr", {"crane": crane, "jib": jib, "barrel": barrel, "rod": rod, "hang": hang, "cable": cable,
		"grab": grab, "jaws": jaws, "t": 0.0, "pose": IDLE.duplicate(), "sway": Vector2.ZERO, "sway_v": Vector2.ZERO,
		"tip_prev": Vector3.ZERO, "tip_v": Vector3.ZERO, "trim": 0.0, "first": true})
	_pose(v, IDLE)
	var tip: Vector3 = crane.position + _tip(IDLE[0], IDLE[1])
	v.emitter_point = tip - Vector3(0, float(IDLE[2]) + 0.2, 0)
	v.nozzle_point = v.emitter_point
	v.fork_point = Vector3(0, deck, -0.74)


## Jib tip in the crane node's parent space, relative to the crane node.
static func _tip(luff_deg: float, slew_deg: float) -> Vector3:
	var l: float = deg_to_rad(luff_deg)
	var p: Vector3 = JIB_PIVOT + Vector3(0, JIB_L * sin(l), -JIB_L * cos(l))
	return p.rotated(Vector3.UP, deg_to_rad(slew_deg))


static func _aim(n: Node3D, from: Vector3, to: Vector3) -> void:
	var y: Vector3 = (to - from).normalized()
	var x: Vector3 = (Vector3.RIGHT - y * y.dot(Vector3.RIGHT)).normalized()
	n.transform = Transform3D(Basis(x, y, x.cross(y)), from)


## Sets the crane to a pose: [luff deg, slew deg, cable m, open 0..1].
static func _pose(v: RobotVisual, p: Array) -> void:
	var d: Dictionary = v.get_meta("dr")
	var crane: Node3D = d["crane"]
	var jib: Node3D = d["jib"]
	var luff: float = deg_to_rad(float(p[0]))
	crane.rotation.y = deg_to_rad(float(p[1]))
	jib.rotation.x = luff
	var ear: Vector3 = JIB_PIVOT + RAM_EAR.rotated(Vector3.RIGHT, luff)
	_aim(d["barrel"], RAM_FOOT, ear)
	_aim(d["rod"], ear, RAM_FOOT)
	var hang: Node3D = d["hang"]
	hang.position = JIB_PIVOT + Vector3(0, JIB_L * sin(luff), -JIB_L * cos(luff))
	var c: float = float(p[2])
	var cable: MeshInstance3D = d["cable"]
	cable.position = Vector3(0, -c * 0.5, 0)
	cable.scale = Vector3(1, c, 1)
	(d["grab"] as Node3D).position = Vector3(0, -c, 0)
	for j: Node3D in d["jaws"]:
		j.rotation.z = float(j.get_meta("side")) * deg_to_rad(JAW_OPEN_DEG) * float(p[3])


static func _sample(ph: float) -> Array:
	for i: int in range(1, KEYS.size()):
		var k1: Array = KEYS[i]
		if ph <= float(k1[0]):
			var k0: Array = KEYS[i - 1]
			var u: float = smoothstep(float(k0[0]), float(k1[0]), ph)
			return [lerpf(k0[1], k1[1], u), lerpf(k0[2], k1[2], u), lerpf(k0[3], k1[3], u), lerpf(k0[4], k1[4], u)]
	var kl: Array = KEYS[KEYS.size() - 1]
	return [kl[1], kl[2], kl[3], kl[4]]


static func animate(v: RobotVisual, speed: float, working: bool, delta: float) -> void:
	if not v.has_meta("dr"):
		return
	var d: Dictionary = v.get_meta("dr")
	var dt: float = clampf(delta, 0.0, 0.1)
	var target: Array
	if working:
		# Work starts with the open grab already on its way down (the follow below eases it in).
		d["t"] = (float(d["t"]) if float(d["t"]) > 0.0 else START_S) + dt
		target = _sample(fmod(float(d["t"]), CYCLE_S) / CYCLE_S)
	else:
		d["t"] = 0.0
		target = IDLE
	# Heavy follow: the crane eases toward the keyed pose rather than snapping to it.
	var pose: Array = d["pose"]
	var k: float = 1.0 - exp(-dt * 5.0)
	for i: int in 4:
		pose[i] = lerpf(float(pose[i]), float(target[i]), k)
	_pose(v, pose)
	# The grab hangs plumb (against the float's roll) and swings as the tip moves.
	var tip: Vector3 = _tip(pose[0], pose[1])
	var tip_v: Vector3 = Vector3.ZERO if d["first"] or dt <= 0.0 else (tip - (d["tip_prev"] as Vector3)) / dt
	var acc: Vector3 = Vector3.ZERO if dt <= 0.0 else (tip_v - (d["tip_v"] as Vector3)) / dt
	d["first"] = false
	d["tip_prev"] = tip
	d["tip_v"] = tip_v
	var len_: float = maxf(float(pose[2]) + 0.15, 0.25)
	var sw: Vector2 = d["sway"]
	var sv: Vector2 = d["sway_v"]
	var drive := Vector2(acc.x, acc.z).limit_length(6.0)
	sv += (-sw * (9.8 / len_) - drive / len_) * dt
	sv *= exp(-dt * 1.6)
	sw = (sw + sv * dt).limit_length(0.35)
	d["sway"] = sw
	d["sway_v"] = sv
	var body: Node3D = v._body
	var roll := Vector2(body.rotation.z, body.rotation.x).rotated(-deg_to_rad(float(pose[1])))
	var hang: Node3D = d["hang"]
	var breeze: float = sin(v._t * 0.9 + 1.3) * 0.015
	hang.rotation.z = -roll.x + sw.x + breeze
	hang.rotation.x = -roll.y - sw.y - clampf(speed * 0.08, 0.0, 0.12) + breeze * 0.5
	# A loaded grab out over the side trims the float a touch by the bow and lists it toward the crane.
	if not v.hover:
		var out: float = clampf(-tip.z - 0.3, 0.0, 0.8) * (1.0 - float(pose[3])) * clampf(float(pose[2]) / 0.8, 0.3, 1.0)
		d["trim"] = lerpf(float(d["trim"]), out, 1.0 - exp(-dt * 2.0))
		body.rotation.x -= float(d["trim"]) * 0.04
		body.rotation.z -= signf(CRANE_XZ.x) * float(d["trim"]) * 0.03
