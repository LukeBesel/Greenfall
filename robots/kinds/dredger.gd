extends RefCounted
## [planets] Tidewell's Dredger: a flat work float that grabs trash off the sea floor in the
## shallows. Two sponsons under a flat deck (Mk IV: an air-cushion skirt), a low cab with a visor
## at the stern, an open hold amidships where the bales stack, and a short luffing, slewing crane
## on the port foredeck with a clamshell grab on a cable. Work cycle: the jib reaches out,
## the open grab is lowered into the water, the jaws close, it is hoisted, the jib swings back over
## the hold (slewing a little to line up), the jaws open, and it comes back out. Idle: the grab
## hangs closed, plumb under the jib tip, and sways a little as the float rolls.
## Pale warm shell, deep sea green on the hull bands and crane, dark mechanics, stained waterline.

const WetSalvage := preload("res://robots/kinds/wet_salvage.gd")
const GREEN := Color(0.16, 0.42, 0.36)
const PALE := Color(0.84, 0.8, 0.7)
const MINT := Color(0.45, 1.0, 0.6)
const HEAD_W: float = 0.58
const CAB_Z: float = 0.44
## Raked bow: from BOW_Z0 (sponson space) forward the bottom sweeps up by BOW_RAKE of the depth
## toward BOW_T (the sponson top).
const BOW_Z0: float = -0.355
const BOW_RAKE: float = 0.66
const BOW_T: float = 0.19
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
## Personality: the idle hoist-and-look and the hello (seconds).
const QUIRK_S: float = 2.8
const HELLO_S: float = 1.3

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
	var green: Material  # the role colour: hull sides, cab, head, crane
	var hull: Material  # sponson sides, stained at the waterline
	var pale: Material  # warm pale panels
	var dark: Material
	var bottom: Material  # dark bottom paint below the waterline
	var rail: Material = Mats.rubber(Color(0.09, 0.085, 0.08))
	var deck_mat: Material
	var strip_col := Color(0, 0, 0, 0)
	match lk:
		"salvage":
			var g1: Color = GREEN.lerp(Color(0.42, 0.45, 0.38), 0.3)
			green = v._worn(g1, 0.66, 0.6, 0.55, 0.4)
			hull = _stained(v, g1, 0.62, 0.65, 0.95, 0.4, 0.1, 0.24)
			pale = v._worn(PALE.darkened(0.08), 0.7, 0.6, 0.6, 0.3)
			dark = v._worn(Color(0.17, 0.17, 0.18), 0.6, 0.75, 0.6, 0.2)
			bottom = v._worn(Color(0.2, 0.2, 0.15), 0.55, 0.85, 0.95, 0.2)
			deck_mat = v._worn(Color(0.19, 0.24, 0.22), 0.62, 0.7, 0.7, 0.3)
		"restored":
			green = v._worn(GREEN, 0.95, 0.2, 0.3, 0.0)
			hull = _stained(v, GREEN, 0.93, 0.3, 0.6, 0.02, 0.1, 0.2)
			pale = v._worn(PALE, 0.95, 0.25, 0.3, 0.03)
			dark = v._worn(Color(0.15, 0.155, 0.165), 0.92, 0.3, 0.4, 0.0)
			bottom = v._worn(Color(0.12, 0.13, 0.12), 0.9, 0.4, 0.8, 0.0)
			deck_mat = v._worn(Color(0.13, 0.22, 0.2), 0.93, 0.3, 0.5, 0.0)
		"modern":
			green = v._gloss(GREEN, 0.3, 0.05, 0.6)
			hull = green
			pale = v._gloss(PALE.lightened(0.15), 0.32, 0.0, 0.5)
			dark = v._gloss(Color(0.08, 0.085, 0.09), 0.38, 0.4, 0.3)
			bottom = v._gloss(Color(0.1, 0.12, 0.11), 0.55, 0.0, 0.2)
			deck_mat = v._gloss(Color(0.11, 0.2, 0.18), 0.7, 0.0, 0.0)
			strip_col = MINT
		_:
			green = v._gloss(GREEN, 0.22, 0.1, 0.9)
			hull = green
			pale = v._gloss(PALE.lightened(0.2), 0.2, 0.05, 0.9)
			dark = v._gloss(Color(0.06, 0.065, 0.07), 0.22, 0.3, 0.8)
			bottom = dark
			deck_mat = v._gloss(Color(0.11, 0.2, 0.18), 0.6, 0.0, 0.2)
			strip_col = MINT
	v.theme_paint(green, pale, hull)
	var b: Node3D = v._body
	var deck: float
	if hov:
		deck = _hover_hull(v, b, green, pale, rail, deck_mat, dark)
	else:
		deck = _float_hull(v, b, deck_mat, hull, pale, bottom, rail, dark)
	# Hold amidships: a pale coaming round a dark opening. The bales stack in it.
	var walls: Array = []
	for s: float in [-1.0, 1.0]:
		walls.append(ProcMesh.part(ProcMesh.box(Vector3(0.035, 0.1, 0.46)), ProcMesh.xf(Vector3(s * 0.2625, 0, 0))))
		walls.append(ProcMesh.part(ProcMesh.box(Vector3(0.49, 0.1, 0.035)), ProcMesh.xf(Vector3(0, 0, s * 0.2125))))
	v._mi(b, ProcMesh.merge(walls), pale, Vector3(0, deck + 0.05, HOLD_Z))
	v._mi(b, ProcMesh.box(Vector3(0.5, 0.01, 0.4)), _plain(Color(0.05, 0.05, 0.055), 0.95), Vector3(0, deck + 0.01, HOLD_Z))
	v.hopper_point = Vector3(0, deck + 0.02, HOLD_Z)
	# Cab at the stern: a pale machinery housing (the shoulders), a dark neck, and the big head on
	# top, turned on the neck to watch the grab.
	v._mi(b, _rb(Vector3(0.56, 0.15, 0.4), 0.05, 1), pale, Vector3(0, deck + 0.075, CAB_Z))
	v._mi(b, _rb(Vector3(0.5, 0.05, 0.34), 0.02, 1), green, Vector3(0, deck + 0.16, CAB_Z))
	v._mi(b, ProcMesh.cyl(0.09, 0.1, 0.07, 12), dark, Vector3(0, deck + 0.2, CAB_Z))
	var neck: Node3D = v._node(b, Vector3(0, deck + 0.2, CAB_Z))
	var e: float = 1.6
	PlanetRobots.face(v, neck, Vector3(0, HEAD_W * 0.8 * 0.5 + 0.0, 0), HEAD_W, green, pale, MINT,
		{"antenna": true, "tip": v._glow(RobotVisual.WARM, 1.4), "energy": e})
	if strip_col.a > 0.0:
		# The thin light line: across the front of the housing.
		v._mi(b, ProcMesh.box(Vector3(0.4, 0.012, 0.006)), v._glow(strip_col, 1.6), Vector3(0, deck + 0.1, CAB_Z - 0.201))
	# Fenders hanging over the sides amidships.
	var fender_mat: Material = _plain(Color(0.58, 0.48, 0.33), 0.95) if lk == "salvage" else Mats.rubber(Color(0.1, 0.1, 0.1))
	var fx: float = 0.53
	for s: float in [-1.0, 1.0]:
		v._mi(b, ProcMesh.cyl(0.04, 0.04, 0.15, 8), fender_mat, Vector3(s * fx, deck - 0.14, 0.2))
		v._rod(b, Vector3(s * fx, deck - 0.06, 0.2), Vector3(s * (fx - 0.04), deck + 0.005, 0.2), 0.005, fender_mat, 4)
	if lk in ["salvage", "restored"]:
		v._stencil(b, "DRG-%d" % (1 if lk == "salvage" else 2), Vector3(0.497, 0.245 if not hov else 0.265, 0.3), Vector3(0, 90, 0), 30, Color(0.93, 0.9, 0.8, 0.85))
	_crane(v, b, deck, green, pale, dark, lk)
	var d: Dictionary = v.get_meta("dr")
	d["neck"] = neck
	d["neck_y"] = neck.position.y
	# One drop of water that runs off the grab in the idle quirk (hidden otherwise).
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.72, 0.86, 0.9, 0.75)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.05
	wet.metallic_specular = 0.9
	var drop: MeshInstance3D = v._mi(d["hang"], ProcMesh.sphere(0.011, 6, 3), wet, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.6, 1.0))
	drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drop.visible = false
	d["drop"] = drop


## Two sponsons with raked bows: deep green sides, a pale sheer stripe, dark bottom paint up to
## the waterline; a flat deck across, a rub rail round the edge, bollards at the bow. Returns the
## deck top height.
static func _float_hull(v: RobotVisual, b: Node3D, deck_mat: Material, hull: Material, pale: Material, bottom: Material, rail: Material, dark: Material) -> float:
	var deck: float = 0.345
	var sp: Mesh = _bow(_rb(Vector3(0.24, 0.38, 1.42), 0.07, 2), Vector3.ZERO)
	# Bottom paint: a skin a hair outside the hull from the keel to just above the waterline.
	var bt: Mesh = _bow(_rb(Vector3(0.248, 0.165, 1.432), 0.06, 2), Vector3(0, -0.11, 0))
	var stripe: Mesh = _bow(_rb(Vector3(0.25, 0.06, 1.42), 0.025, 2), Vector3(0, 0.065, 0.0))
	for x: float in [-0.37, 0.37]:
		v._mi(b, sp, hull, Vector3(x, 0.1, 0))
		v._mi(b, bt, bottom, Vector3(x, 0.1, 0))
		v._mi(b, stripe, pale, Vector3(x, 0.1, 0))
	v._mi(b, _rb(Vector3(0.98, 0.06, 1.3), 0.02, 1), deck_mat, Vector3(0, deck - 0.03, 0.04))
	v._mi(b, _rb(Vector3(1.04, 0.035, 1.36), 0.017, 1), rail, Vector3(0, 0.29, 0.04))
	var bol: Array = []
	for x: float in [-0.3, 0.3]:
		bol.append(ProcMesh.part(ProcMesh.cyl(0.028, 0.032, 0.07, 10), ProcMesh.xf(Vector3(x, 0.035, 0))))
		bol.append(ProcMesh.part(ProcMesh.cyl(0.04, 0.04, 0.012, 10), ProcMesh.xf(Vector3(x, 0.07, 0))))
	v._mi(b, ProcMesh.merge(bol), dark, Vector3(0, deck, -0.55))
	# Steerable thruster legs down through the water behind each sponson: how it gets about.
	var legs: Array = []
	for x: float in [-0.37, 0.37]:
		legs.append(ProcMesh.part(ProcMesh.cyl(0.032, 0.032, deck + 0.12, 8), ProcMesh.xf(Vector3(x, (deck - 0.12) * 0.5, 0.73))))
		legs.append(ProcMesh.part(ProcMesh.cyl(0.055, 0.06, 0.06, 10), ProcMesh.xf(Vector3(x, deck + 0.03, 0.71))))
	v._mi(b, ProcMesh.merge(legs), dark, Vector3.ZERO)
	if v.look == "salvage":
		# Barnacles along the waterline, a patch plate off another hull, a rope bow fender.
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var bar: Material = _plain(Color(0.66, 0.64, 0.57), 0.92)
		for s: float in [-1.0, 1.0]:
			var parts: Array = []
			for i: int in 7:
				var z: float = rng.randf_range(-0.3, 0.62)
				var y: float = rng.randf_range(0.005, 0.05)
				var r: float = rng.randf_range(0.012, 0.024)
				parts.append(ProcMesh.part(ProcMesh.hemisphere(r, 6, 1), ProcMesh.xf(Vector3(0, y, z), Vector3(0, 0, -90 * s))))
			v._mi(b, ProcMesh.merge(parts), bar, Vector3(s * (0.37 + 0.122), 0, 0))
		var patch: Material = v._worn(Color(0.5, 0.29, 0.19), 0.6, 0.8, 0.5, 0.4)
		v._mi(b, ProcMesh.box(Vector3(0.012, 0.11, 0.2)), patch, Vector3(0.37 + 0.127, 0.15, 0.05))
		v._mi(b, ProcMesh.cyl(0.032, 0.032, 0.2, 8), _plain(Color(0.58, 0.48, 0.33), 0.95), Vector3(0.37, 0.27, -0.66), Vector3(0, 0, 90))
	return deck


## Raked bow on a sponson-centred mesh (vertices offset by `off` first): the bottom sweeps up
## toward the deck and the hull narrows a little, from BOW_Z0 forward. Normals follow.
static func _bow(m: Mesh, off: Vector3) -> ArrayMesh:
	var arr: Array = m.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ep: float = 0.002
	for i: int in vs.size():
		var p: Vector3 = vs[i] + off
		var f: float = _bow_f(p.z)
		var g: float = _bow_g(p.z)
		var fd: float = (_bow_f(p.z + ep) - _bow_f(p.z - ep)) / (2.0 * ep)
		var gd: float = (_bow_g(p.z + ep) - _bow_g(p.z - ep)) / (2.0 * ep)
		var a: float = 1.0 - g
		var bb: float = 1.0 - f
		var c: float = -p.x * gd
		var dd: float = (BOW_T - p.y) * fd
		var n: Vector3 = ns[i]
		ns[i] = Vector3(n.x / a, n.y / bb, n.z - c * n.x / a - dd * n.y / bb).normalized()
		vs[i] = Vector3(p.x * a, p.y + (BOW_T - p.y) * f, p.z)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_TANGENT] = null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


static func _bow_s(z: float) -> float:
	return clampf((BOW_Z0 - z) / (BOW_Z0 + 0.71), 0.0, 1.0)


static func _bow_f(z: float) -> float:
	return BOW_RAKE * _bow_s(z)


static func _bow_g(z: float) -> float:
	return 0.1 * _bow_s(z)


## Mk IV: a soft air-cushion skirt under one long flat hull, a warm-to-green light on the water
## under it, and two ducted fans at the stern. Returns the deck top height.
static func _hover_hull(v: RobotVisual, b: Node3D, green: Material, pale: Material, rail: Material, deck_mat: Material, dk: Material) -> float:
	var deck: float = 0.38
	v._mi(b, _rb(Vector3(0.94, 0.2, 1.4), 0.095, 2), Mats.rubber(Color(0.13, 0.12, 0.11)), Vector3(0, 0.12, 0))
	v._mi(b, _rb(Vector3(1.02, 0.17, 1.5), 0.06, 2), green, Vector3(0, 0.295, 0))
	v._mi(b, _rb(Vector3(1.02, 0.17, 1.5), 0.05, 1), pale, Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(1.012, 0.22, 1.008))
	v._mi(b, _rb(Vector3(1.05, 0.03, 1.53), 0.015, 1), rail, Vector3(0, 0.235, 0))
	v._mi(b, _rb(Vector3(0.9, 0.012, 1.38), 0.006, 1), deck_mat, Vector3(0, deck, 0))
	# A thin green light line round the skirt and the cushion's light on the water: warm in the
	# middle, the role green at the rim.
	v._mi(b, _rb(Vector3(0.87, 0.012, 1.33), 0.006, 1), v._glow(MINT, 0.6), Vector3(0, 0.028, 0))
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.66, 0.34, 0.55))
	g.add_point(0.55, Color(0.45, 0.95, 0.6, 0.26))
	g.set_color(g.get_point_count() - 1, Color(0.45, 1.0, 0.6, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	var gm: StandardMaterial3D = v._additive(Color(1, 1, 1, 1))
	gm.albedo_texture = gt
	var q := PlaneMesh.new()
	q.size = Vector2(1.7, 2.2)
	var pool := v._mi(b, q, gm, Vector3(0, 0.015, 0))
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ducted fans either side of the cab push it along.
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * 0.47, deck + 0.13, 0.64)
		v._mi(b, ProcMesh.torus(0.08, 0.115, 16, 6), dk, c, Vector3(90, 0, 0), Vector3(1, 1.6, 1))
		v._mi(b, ProcMesh.box(Vector3(0.03, 0.06, 0.08)), dk, c + Vector3(0, -0.12, 0))
		var spin := v._ring(b, c, Vector3(90, 0, 0), 5.0 * s)
		var blades: Array = [ProcMesh.part(ProcMesh.sphere(0.025, 8, 4))]
		for k: int in 5:
			blades.append(ProcMesh.part(ProcMesh.box(Vector3(0.04, 0.005, 0.06)), ProcMesh.xf(Vector3(sin(k * TAU / 5.0), 0, cos(k * TAU / 5.0)) * 0.05, Vector3(0, k * 72.0, 30))))
		v._mi(spin, ProcMesh.merge(blades), pale, Vector3.ZERO)
	return deck


## Pedestal, slewing turret, luffing jib with its ram, cable and the clamshell grab.
static func _crane(v: RobotVisual, b: Node3D, deck: float, accent: Material, pale: Material, dark: Material, lk: String) -> void:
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
		v._mi(jib, ProcMesh.box(Vector3(0.006, 0.01, JIB_L * 0.6)), v._glow(MINT, 1.4), Vector3(0.039, 0.0, -JIB_L * 0.5))
	# Luffing ram: barrel on the turret, rod on the jib.
	var barrel := v._node(crane, RAM_FOOT)
	v._mi(barrel, ProcMesh.cyl(0.026, 0.026, 0.2, 10), dark, Vector3(0, 0.1, 0))
	var rod := v._node(crane, RAM_FOOT)
	v._mi(rod, ProcMesh.cyl(0.013, 0.013, 0.2, 8), steel, Vector3(0, 0.1, 0))
	# Hang point at the jib tip: cable and grab hang plumb from it and swing.
	var hang := v._node(crane, Vector3.ZERO)
	var cable := v._mi(hang, ProcMesh.cyl(0.012, 0.012, 1.0, 6), Mats.rubber(Color(0.07, 0.07, 0.075)), Vector3.ZERO)
	var grab := v._node(hang, Vector3.ZERO)
	v._mi(grab, _rb(Vector3(0.1, 0.07, 0.17), 0.018, 1), pale, Vector3(0, -0.035, 0))
	v._mi(grab, ProcMesh.cyl(0.014, 0.014, 0.19, 8), dark, Vector3(0, -0.075, 0), Vector3(90, 0, 0))
	# Clamshell: two rounded half-buckets hinged on the pin, dark where they meet (the inside).
	var jaw_mat: StandardMaterial3D = _plain(Color.WHITE, 0.36, 0.43)
	jaw_mat.vertex_color_use_as_albedo = true
	jaw_mat.vertex_color_is_srgb = true
	var steel_c := Color("#858880") if lk != "salvage" else Color("#91694b")
	var jaws: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var j := v._node(grab, Vector3(0, -0.075, 0))
		var shell_part := ProcMesh.part(_rb(Vector3(0.086, 0.125, 0.193), 0.045, 2), ProcMesh.xf(Vector3(s * 0.044, -0.062, 0)), steel_c)
		var inside := ProcMesh.part(ProcMesh.box(Vector3(0.004, 0.1, 0.15)), ProcMesh.xf(Vector3(s * 0.0005, -0.065, 0)), Color(0.03, 0.03, 0.03))
		# High-visibility bands on the wet jaws and tooth caps on the working edge.
		var jaw := [shell_part, inside]
		jaw.append(ProcMesh.part(_rb(Vector3(0.023, 0.047, 0.178), 0.01, 1), ProcMesh.xf(Vector3(s * 0.081, -0.056, 0)), Color("#fbb23d")))
		for z: float in [-0.062, 0.0, 0.062]:
			jaw.append(ProcMesh.part(ProcMesh.box(Vector3(0.049, 0.026, 0.036)), ProcMesh.xf(Vector3(s * 0.029, -0.123, z), Vector3(0, 0, s * 18)), Color("#c3cbcc")))
		v._mi(j, ProcMesh.merge(jaw), jaw_mat, Vector3.ZERO)
		j.set_meta("side", s)
		jaws.append(j)
	v._emitter = v._node(grab, Vector3(0, -0.2, 0))
	var catch_ := WetSalvage.new()
	b.add_child(catch_)
	v.set_meta("dr", {"catch": catch_, "crane": crane, "jib": jib, "barrel": barrel, "rod": rod, "hang": hang, "cable": cable,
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
	# Personality. Quirk: the grab is hoisted up clear of the water, its jaws crack and it drips;
	# then a slow look over the side, the float leaning a touch with it. Hello: the jib waves the
	# grab from side to side.
	var q: Vector2 = _quirk(v, speed, working, delta, QUIRK_S)
	var u: float = q.x
	var hl: float = _hello(v, speed, working, delta, HELLO_S)
	var side: float = 1.0 if _h01(7.0, v._seed) > 0.5 else -1.0
	var over: float = _env(u, 0.46, 0.72, 0.86, 1.0) * q.y
	if not working:
		var lift: float = _env(u, 0.0, 0.3, 0.64, 0.92) * q.y
		var crack: float = _env(u, 0.28, 0.36, 0.56, 0.66) * q.y
		var wave: float = sin(maxf(hl, 0.0) * TAU * 1.6) * 13.0 * _env(hl, 0.0, 0.12, 0.6, 1.0)
		target = [lerpf(float(IDLE[0]), 66.0, lift), float(IDLE[1]) + wave, lerpf(float(IDLE[2]), 0.1, lift), lerpf(float(IDLE[3]), 0.22, crack)]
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
	# Lift a wet bundle between the closing jaws. On the return stroke it drops through
	# the coaming, starting exactly where the swinging grab released it.
	var catch_: WetSalvage = d["catch"]
	var phase := fmod(float(d["t"]), CYCLE_S) / CYCLE_S
	if working and phase >= 0.30 and phase < 0.78:
		var grip: Transform3D = d["crane"].transform * hang.transform * d["grab"].transform
		catch_.carry(grip.translated_local(Vector3(0, -0.208, 0)), 0.9 * smoothstep(0.30, 0.38, phase))
	else:
		catch_.release(v.hopper_point, working and phase >= 0.78, dt)
	# The head turns on its neck to watch the grab (the generic glance and nod ride on top).
	var neck: Node3D = d.get("neck")
	if neck != null:
		var crane: Node3D = d["crane"]
		var grab_p: Vector3 = crane.position + tip - Vector3(0, float(pose[2]) + 0.1, 0)
		var to: Vector3 = grab_p - neck.position - Vector3(0, HEAD_W * 0.4, 0)
		var yaw: float = atan2(-to.x, -to.z)
		var pitch: float = atan2(to.y, Vector2(to.x, to.z).length())
		var kk: float = 1.0 - exp(-dt * 3.0)
		var w_: float = 1.0 if working else 0.45
		neck.rotation.y = lerp_angle(neck.rotation.y, yaw * w_ * (1.0 - over) + side * 1.25 * over, kk)
		neck.rotation.x = lerpf(neck.rotation.x, (clampf(pitch + 0.25, -0.35, 0.1) if working else 0.0) - 0.32 * over, kk)
		# Idle: the float does not hop; the head gives a happy little bob on its neck instead.
		var bob: float = 0.0
		if v.idle and not working:
			var ph: float = fmod(v._idle_t + v._seed, 5.5)
			if ph < 0.45:
				var hop: float = sin(ph / 0.45 * PI)
				if not v.hover:
					v._body.position.y -= hop * 0.07
				bob = hop * 0.035
		neck.position.y = float(d["neck_y"]) + bob
	# A loaded grab out over the side trims the float a touch by the bow and lists it toward the crane.
	if not v.hover:
		var out: float = clampf(-tip.z - 0.3, 0.0, 0.8) * (1.0 - float(pose[3])) * clampf(float(pose[2]) / 0.8, 0.3, 1.0)
		d["trim"] = lerpf(float(d["trim"]), out, 1.0 - exp(-dt * 2.0))
		body.rotation.x -= float(d["trim"]) * 0.04
		body.rotation.z -= signf(CRANE_XZ.x) * float(d["trim"]) * 0.03
	body.rotation.z += side * 0.014 * over
	# The drips: three drops, one after another, off the bottom of the cracked jaws.
	var drop: MeshInstance3D = d.get("drop")
	if drop != null:
		drop.visible = false
		for ui: float in [0.34, 0.46, 0.58]:
			var tau: float = (u - ui) * QUIRK_S
			if u >= 0.0 and tau >= 0.0 and tau < 0.3:
				drop.visible = true
				drop.position = Vector3(0, -float(pose[2]) - 0.19 - 4.9 * tau * tau, 0)


# --- Personality: one rare idle quirk and a hello ---------------------------------------------
## State lives in metas on the visual (body scripts are static). The quirk plays when the robot has
## stood parked and awake (not working, not settled into rest, nobody to look at) for 10-20 s, a
## rhythm of its own from v._seed so a crew is never in step. The hello plays once per approach:
## Lumi (v.attend) stops close by a parked, awake robot; it starts with v.nod(0.6).

## Quirk progress (x: 0..1 while it plays, -1 otherwise) and its weight (y: fades it out if the
## robot gets busy halfway). `pause_on_work`: work only pauses the wait (the Keeper sends often).
static func _quirk(v: RobotVisual, speed: float, working: bool, delta: float, length: float, pause_on_work: bool = false) -> Vector2:
	var calm: bool = absf(speed) < 0.1 and not working and v._rest < 0.5 and v.attend == Vector3.ZERO
	var still: float = float(v.get_meta("qk_still", 0.0))
	if calm:
		still += delta
	elif not (pause_on_work and working and absf(speed) < 0.1):
		still = 0.0
	var n: float = float(v.get_meta("qk_n", 0.0))
	var next: float = float(v.get_meta("qk_next", 10.0 + 10.0 * _h01(n, v._seed)))
	var qt: float = float(v.get_meta("qk_t", -1.0))
	var w: float = float(v.get_meta("qk_w", 0.0))
	if qt >= 0.0:
		qt += delta
		w = move_toward(w, 1.0 if calm else 0.0, delta * 3.0)
		if qt >= length or w <= 0.0:
			qt = -1.0
	elif calm and still >= next:
		qt = 0.0
		still = 0.0
		n += 1.0
		next = 10.0 + 10.0 * _h01(n, v._seed)
		w = 1.0
	v.set_meta("qk_still", still)
	v.set_meta("qk_n", n)
	v.set_meta("qk_next", next)
	v.set_meta("qk_t", qt)
	v.set_meta("qk_w", w)
	return Vector2(qt / length if qt >= 0.0 else -1.0, w)


## Hello progress (0..1 while it plays, -1 otherwise). Lumi close: v.attend within 5 m and nearly
## still for half a second, by a parked, awake robot. Once, then not again until she has been out
## of sight for 6 s.
static func _hello(v: RobotVisual, speed: float, working: bool, delta: float, length: float) -> float:
	var a: Vector3 = v.attend
	var near: bool = false
	if a != Vector3.ZERO and v.is_inside_tree() and delta > 0.0:
		var prev: Vector3 = v.get_meta("hl_prev", Vector3.ZERO)
		near = v.global_position.distance_to(a) < 5.0 and prev.distance_to(a) < delta * 1.0
	v.set_meta("hl_prev", a)
	var hold: float = (float(v.get_meta("hl_hold", 0.0)) + delta) if near else 0.0
	var away: float = 0.0 if near else float(v.get_meta("hl_away", 0.0)) + delta
	var armed: bool = bool(v.get_meta("hl_armed", true)) or away > 6.0
	var ht: float = float(v.get_meta("hl_t", -1.0))
	if ht >= 0.0:
		ht = ht + delta if ht + delta < length else -1.0
	elif armed and hold > 0.5 and absf(speed) < 0.1 and not working and v._rest < 0.5:
		ht = 0.0
		armed = false
		v.nod(0.6)
	v.set_meta("hl_hold", hold)
	v.set_meta("hl_away", away)
	v.set_meta("hl_armed", armed)
	v.set_meta("hl_t", ht)
	return ht / length if ht >= 0.0 else -1.0


## 0 -> 1 over u in [a, b], back to 0 over [c, d] (0 when u < 0: not playing).
static func _env(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


## Stable pseudo-random 0..1 for step n and seed s.
static func _h01(n: float, s: float) -> float:
	var x: float = sin(n * 12.9898 + s * 78.233) * 43758.5453
	return x - floorf(x)
