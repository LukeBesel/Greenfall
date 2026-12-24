extends RefCounted
## Scrap Cutter (Anvil): the heaviest crew robot. Cuts foundry scrap too big to bale into pieces
## that fit its hopper. Two broad steel tracks (drive sprocket at the back, idler at the front,
## road wheels between), a squat armoured hull, a hopper bin at the back, a cab with a visor head
## on the front right, and a two-joint hydraulic arm on a turret at the front left: boom + stick
## with visible rams, ending in a round saw inside a half guard.
## Working: the arm lowers to knee height, the saw spins up and a few short-lived warm sparks come
## off the cut. Idle: arm folded up over the front deck, saw still.
## Mk I salvage: rust, a welded patch, a bent saw guard, no ram shield or bumper. Mk II restored:
## repainted, every guard on. Mk III modern: clean lacquer, a thin warm light strip. Mk IV hover:
## two heavy low hover skids with a warm under-glow instead of tracks.

const ACCENT := Color(0.78, 0.5, 0.12)
const EYE := Color(1.0, 0.68, 0.2)
## The family head: width and the neck it sits on (where a driver would sit, beside the arm).
const HEAD_W: float = 0.64
const NECK := Vector3(0.25, 0.74, -0.33)
static var _pool_tex: GradientTexture2D
const SAW_R: float = 0.2
const SPARKS: int = 4
## The steel tracks: drum radius to the shoes' faces, shoes round one drum, and what follows from
## them: the spacing along the belt and the straight runs' length (a whole number of shoes).
const TRACK_R: float = 0.18
const SHOE_H: float = 0.016
const DRUM_SHOES: int = 8
const SHOE_D: float = TAU * TRACK_R / DRUM_SHOES
const RUN_L: float = SHOE_D * 8.0
## Arm angles (degrees): boom from the turret, stick relative to the boom.
const IDLE_BOOM: float = 60.0
const IDLE_STICK: float = -140.0
const WORK_BOOM: float = 3.0
const WORK_STICK: float = -71.0
## Pivots and lugs (turret, boom and stick frames).
const SHOULDER := Vector3(0, 0.2, 0.04)
const ELBOW := Vector3(0, 0, -0.6)
const SAW_AT := Vector3(-0.088, 0, -0.5)
const BOOM_FOOT := Vector3(0, -0.1, -0.1)     # turret frame
const BOOM_EAR := Vector3(0, -0.075, -0.34)   # boom frame
const STICK_FOOT := Vector3(0, 0.16, -0.18)   # boom frame
const STICK_EAR := Vector3(0, -0.05, 0.14)    # stick frame
## Personality: the idle saw check and the hello (seconds).
const QUIRK_S: float = 2.1
const HELLO_S: float = 1.1


## A cylinder without the middle ring ProcMesh.cyl adds (a third fewer triangles).
static func _cyl(r_top: float, r_bot: float, h: float, segs: int = 10) -> CylinderMesh:
	var m: CylinderMesh = ProcMesh.cyl(r_top, r_bot, h, segs)
	m.rings = 0
	return m


static func _add(bag: Dictionary, key: String, mesh: Mesh, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> void:
	if not bag.has(key):
		bag[key] = []
	(bag[key] as Array).append(ProcMesh.part(mesh, ProcMesh.xf(pos, rot, scl)))


## A cylinder from a to b as a merge part.
static func _add_rod(bag: Dictionary, key: String, a: Vector3, b: Vector3, r: float, segs: int = 8) -> void:
	var d: Vector3 = b - a
	var l: float = maxf(d.length(), 0.001)
	var y: Vector3 = d / l
	var ref: Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x: Vector3 = y.cross(ref).normalized()
	var z: Vector3 = x.cross(y)
	if not bag.has(key):
		bag[key] = []
	(bag[key] as Array).append(ProcMesh.part(_cyl(r, r, l, segs), Transform3D(Basis(x, y, z), (a + b) * 0.5)))


## One MeshInstance per material key under `parent`.
static func _flush(v: RobotVisual, parent: Node3D, bag: Dictionary, mats: Dictionary) -> void:
	for k: String in bag:
		var mi: MeshInstance3D = v._mi(parent, ProcMesh.merge(bag[k]), mats[k], Vector3.ZERO)
		if k == "glowpool":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bag.clear()


## Half guard over a saw disc: a curved band and two half-annulus side plates covering the +Z
## half (the side towards the stick). Both windings, so it reads from inside too.
static func _guard_mesh(r_in: float, r_out: float, w: float, segs: int = 10) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = w * 0.5
	for i: int in segs:
		var a0: float = PI * float(i) / float(segs)
		var a1: float = PI * float(i + 1) / float(segs)
		var d0 := Vector3(0, cos(a0), sin(a0))
		var d1 := Vector3(0, cos(a1), sin(a1))
		var dm: Vector3 = (d0 + d1).normalized()
		# Band.
		_quad(st, Vector3(-hw, 0, 0) + d0 * r_out, Vector3(hw, 0, 0) + d0 * r_out, Vector3(hw, 0, 0) + d1 * r_out, Vector3(-hw, 0, 0) + d1 * r_out, dm)
		# Side plates.
		for sx: float in [-hw, hw]:
			var o := Vector3(sx, 0, 0)
			_quad(st, o + d0 * r_in, o + d0 * r_out, o + d1 * r_out, o + d1 * r_in, Vector3(signf(sx), 0, 0))
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	for side: int in 2:
		var nn: Vector3 = n if side == 0 else -n
		var pts: Array = [a, b, c, a, c, d] if side == 0 else [a, c, b, a, d, c]
		for p: Vector3 in pts:
			st.set_normal(nn)
			st.add_vertex(p)


static func build(v: RobotVisual) -> void:
	var lk: String = v.look
	var body: Node3D = v._body
	# Paint: most of the body in the role colour (deep amber), dark steel mechanics, a few pale panels.
	var paint: Material
	var pale: Material
	var dark: Material
	var plates: Material
	var blade: Material
	var eye_col: Color = EYE
	match lk:
		"salvage":
			paint = v._worn(RobotVisual.scrap(ACCENT), 0.51, 1.0, 0.85, 0.15)
			pale = v._worn(RobotVisual.IRON, 0.5, 1.0, 0.8, 0.2)
			dark = v._worn(Color(0.22, 0.21, 0.2), 0.45, 0.9, 0.9)
			plates = v._worn(Color(0.17, 0.15, 0.13), 0.3, 1.0, 1.0)
			blade = v._worn(Color(0.5, 0.5, 0.5), 0.2, 0.6, 0.6)
		"restored":
			paint = v._worn(ACCENT, 0.56, 0.7, 0.45, 0.05)
			pale = v._worn(Color(0.84, 0.81, 0.74), 0.57, 0.7, 0.45, 0.05)
			dark = Mats.metal("dark_steel")
			plates = v._worn(Color(0.15, 0.15, 0.15), 0.6, 0.5, 0.7)
			blade = Mats.metal("steel")
		"modern":
			paint = v._gloss(ACCENT, 0.3, 0.1, 0.6)
			pale = v._gloss(Color(0.88, 0.86, 0.82), 0.32, 0.0, 0.5)
			dark = v._gloss(Color(0.13, 0.13, 0.14), 0.45, 0.5, 0.2)
			plates = v._gloss(Color(0.09, 0.09, 0.1), 0.7, 0.6, 0.0)
			blade = Mats.metal("chrome")
		_:
			paint = v._gloss(ACCENT, 0.22, 0.1, 1.0)
			pale = v._gloss(Color(0.92, 0.9, 0.86), 0.2, 0.05, 1.0)
			dark = v._gloss(Color(0.1, 0.1, 0.11), 0.3, 0.6, 0.4)
			plates = dark
			blade = Mats.metal("chrome")
	v.theme_paint(paint, pale)
	var gear: Material = v._worn(Color(0.36, 0.34, 0.31), 0.3, 0.8, 0.8) if lk == "salvage" else Mats.metal("steel")
	var mats: Dictionary = {"paint": paint, "pale": pale, "dark": dark, "plates": plates, "blade": blade, "gear": gear}
	var b: Dictionary = {}

	# --- Running gear --------------------------------------------------------------------
	var tracks: Array = []  # [drive sprocket, top shoes, bottom shoes] a side
	if not v.hover:
		for sx: float in [-1.0, 1.0]:
			var x: float = 0.43 * sx
			var w: float = 0.24
			# Steel track loop: top and bottom runs, faceted wraps round idler and sprocket.
			# The belt lies a little inside; the shoes on it make the full size and run (animate()).
			_add(b, "plates", ProcMesh.box(Vector3(w, 0.021, RUN_L)), Vector3(x, 0.3355, 0))
			_add(b, "plates", ProcMesh.box(Vector3(w, 0.021, RUN_L)), Vector3(x, 0.0245, 0))
			for z: float in [-RUN_L * 0.5, RUN_L * 0.5]:
				_add(b, "plates", _cyl(0.166, 0.166, w, 8), Vector3(x, TRACK_R, z), Vector3(0, 0, 90))
			var top: MeshInstance3D = v._mi(body, _shoes_mesh(w, sx), gear, Vector3(x, TRACK_R * 2.0, 0))
			var low: MeshInstance3D = v._mi(body, _shoes_mesh(w, sx), gear, Vector3(x, 0, 0), Vector3(180, 0, 0))
			# Track frame and road wheels inside the loop.
			_add(b, "dark", ProcMesh.box(Vector3(0.15, 0.13, 0.9)), Vector3(x, 0.2, 0))
			for z2: float in [-0.27, 0.0, 0.27]:
				_add(b, "gear", _cyl(0.075, 0.075, 0.21, 8), Vector3(x, 0.11, z2), Vector3(0, 0, 90))
			# Drive sprocket (back) and idler (front): they turn with the drive.
			for z3: float in [RUN_L * 0.5, -RUN_L * 0.5]:
				var wn := v._node(body, Vector3(x, TRACK_R, z3))
				wn.set_meta("r", TRACK_R)
				v._wheels.append(wn)
				if z3 > 0.0:
					tracks.append([wn, top, low])
				var wb: Dictionary = {}
				# The shoes on the bend turn with the drum and meet the ones on the runs.
				for i6: int in DRUM_SHOES:
					var a6: float = i6 * TAU / DRUM_SHOES
					_add(wb, "gear", _shoe(w, sx), Vector3(0, cos(a6), sin(a6)) * (TRACK_R - SHOE_H * 0.5), Vector3(rad_to_deg(a6), 0, 0))
				_add(wb, "gear", _cyl(0.15, 0.15, w + 0.03, 10), Vector3.ZERO, Vector3(0, 0, 90))
				_add(wb, "gear", ProcMesh.box(Vector3(w + 0.045, 0.22, 0.045)), Vector3.ZERO)
				_add(wb, "gear", _cyl(0.055, 0.055, w + 0.07, 6), Vector3.ZERO, Vector3(0, 0, 90))
				_flush(v, wn, wb, mats)
		# Chassis between the tracks.
		_add(b, "dark", ProcMesh.box(Vector3(0.64, 0.16, 0.9)), Vector3(0, 0.24, 0))
	else:
		# Two heavy low hover skids, painted, with a warm under-glow and a soft pool of light below.
		mats["glow"] = v._glow(Color(1.0, 0.62, 0.22), 2.0)
		for sx: float in [-1.0, 1.0]:
			var x: float = 0.42 * sx
			_add(b, "paint", RobotVisual._rbox(Vector3(0.27, 0.19, 1.46), 0.085, 2), Vector3(x, 0.265, 0))
			_add(b, "dark", RobotVisual._rbox(Vector3(0.22, 0.05, 1.2), 0.02, 1), Vector3(x, 0.17, 0))
			_add(b, "dark", ProcMesh.box(Vector3(0.012, 0.035, 1.1)), Vector3(x + 0.137 * sx, 0.26, 0))
			_add(b, "glow", RobotVisual._rbox(Vector3(0.2, 0.014, 1.14), 0.006, 1), Vector3(x, 0.143, 0))
		_add(b, "dark", ProcMesh.box(Vector3(0.6, 0.14, 0.8)), Vector3(0, 0.3, 0))
		# Pooled light: radial-falloff quads (no hard edges), a broad warm one and one per skid.
		var pool_mat: StandardMaterial3D = _pool_mat(v, Color(1.0, 0.56, 0.2, 0.55))
		var skid_pool: StandardMaterial3D = _pool_mat(v, Color(1.0, 0.62, 0.22, 0.95))
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.0, 1.0)
		var big: MeshInstance3D = v._mi(body, pm, pool_mat, Vector3(0, 0.012, 0), Vector3.ZERO, Vector3(1.7, 1, 2.3))
		big.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for sx2: float in [-1.0, 1.0]:
			var spi: MeshInstance3D = v._mi(body, pm, skid_pool, Vector3(0.42 * sx2, 0.016, 0), Vector3.ZERO, Vector3(0.6, 1, 1.9))
			spi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# --- Hull: soft-bevelled, amber upper, dark steel skirt -----------------------------------
	_add(b, "dark", RobotVisual._rbox(Vector3(1.02, 0.09, 1.36), 0.03, 1), Vector3(0, 0.405, 0))
	_add(b, "paint", RobotVisual._rbox(Vector3(1.1, 0.25, 1.44), 0.06, 2), Vector3(0, 0.55, 0))
	# Pale flank panels (the hull's two-tone band) and a pale sloped nose plate.
	for sx7: float in [-1.0, 1.0]:
		_add(b, "pale", RobotVisual._rbox(Vector3(0.03, 0.09, 0.96), 0.012, 1), Vector3(0.545 * sx7, 0.54, 0.05))
	_add(b, "pale", RobotVisual._rbox(Vector3(0.9, 0.045, 0.2), 0.018, 1), Vector3(0, 0.6, -0.735), Vector3(38, 0, 0))
	# Rear cooling grille under the hopper.
	_add(b, "dark", RobotVisual._rbox(Vector3(0.7, 0.17, 0.03), 0.01, 1), Vector3(0, 0.55, 0.715))
	for i2: int in 4:
		_add(b, "paint", ProcMesh.box(Vector3(0.68, 0.014, 0.03)), Vector3(0, 0.49 + i2 * 0.04, 0.73))

	# Engine deck grille between the head and the hopper.
	_add(b, "dark", RobotVisual._rbox(Vector3(0.34, 0.03, 0.2), 0.01, 1), Vector3(0.25, 0.68, -0.02))
	for i5: int in 4:
		_add(b, "pale", ProcMesh.box(Vector3(0.3, 0.012, 0.022)), Vector3(0.25, 0.698, -0.095 + i5 * 0.05))

	# --- Hopper bin at the back ------------------------------------------------------------
	var hy: float = 0.82
	var hz: float = 0.39
	_add(b, "paint", RobotVisual._rbox(Vector3(0.96, 0.32, 0.05), 0.015, 1), Vector3(0, hy, hz - 0.29))
	_add(b, "paint", RobotVisual._rbox(Vector3(0.96, 0.3, 0.05), 0.015, 1), Vector3(0, hy - 0.01, hz + 0.29))
	for sx3: float in [-1.0, 1.0]:
		_add(b, "paint", RobotVisual._rbox(Vector3(0.05, 0.32, 0.62), 0.015, 1), Vector3(0.46 * sx3, hy, hz))
		_add(b, "dark", ProcMesh.box(Vector3(0.012, 0.28, 0.54)), Vector3(0.43 * sx3, hy, hz))
		for rz: float in [-0.12, 0.12]:
			_add(b, "dark", ProcMesh.box(Vector3(0.025, 0.3, 0.035)), Vector3(0.49 * sx3, hy - 0.005, hz + rz))
	_add(b, "dark", ProcMesh.box(Vector3(0.88, 0.02, 0.54)), Vector3(0, 0.68, hz))
	_add(b, "dark", ProcMesh.box(Vector3(0.88, 0.28, 0.012)), Vector3(0, hy, hz - 0.26))
	_add(b, "dark", ProcMesh.box(Vector3(0.88, 0.26, 0.012)), Vector3(0, hy, hz + 0.26))
	# Rim.
	_add(b, "dark", ProcMesh.box(Vector3(1.0, 0.035, 0.06)), Vector3(0, hy + 0.17, hz - 0.29))
	_add(b, "dark", ProcMesh.box(Vector3(1.0, 0.035, 0.06)), Vector3(0, hy + 0.16, hz + 0.29))
	for sx4: float in [-1.0, 1.0]:
		_add(b, "dark", ProcMesh.box(Vector3(0.06, 0.035, 0.64)), Vector3(0.47 * sx4, hy + 0.17, hz))
	v.hopper_point = Vector3(0, 1.0, hz)

	# --- Neck collar where the cab was ------------------------------------------------------
	_add(b, "dark", RobotVisual._rbox(Vector3(0.3, 0.07, 0.3), 0.025, 1), NECK + Vector3(0, -0.06, 0))
	_add(b, "dark", _cyl(0.09, 0.11, 0.1, 12), NECK + Vector3(0, 0.0, 0))
	# Two work lamps on the nose, lighting the cut.
	mats["lamp"] = Mats.lamp(Color(1.0, 0.82, 0.55), 1.6)
	for lx: float in [-0.36, 0.36]:
		_add(b, "dark", RobotVisual._rbox(Vector3(0.11, 0.07, 0.04), 0.015, 1), Vector3(lx, 0.5, -0.725))
		_add(b, "lamp", ProcMesh.box(Vector3(0.08, 0.04, 0.01)), Vector3(lx, 0.5, -0.746))

	# --- Per-look details ------------------------------------------------------------------
	match lk:
		"salvage":
			# Welded bare-metal patch on the nose, a bead of weld round it.
			mats["patch"] = v._worn(Color(0.45, 0.4, 0.34), 0.35, 0.9, 0.7, 0.3)
			var pc := Vector3(0.16, 0.52, -0.727)
			_add(b, "patch", ProcMesh.box(Vector3(0.26, 0.13, 0.012)), pc, Vector3(0, 0, -4))
			mats["weld"] = v._gloss(Color(0.16, 0.12, 0.09), 0.85, 0.4, 0.0)
			_add_rod(b, "weld", pc + Vector3(-0.132, 0.075, -0.008), pc + Vector3(0.137, 0.056, -0.008), 0.007, 5)
			_add_rod(b, "weld", pc + Vector3(-0.137, -0.056, -0.008), pc + Vector3(0.132, -0.075, -0.008), 0.007, 5)
			_add_rod(b, "weld", pc + Vector3(-0.132, 0.075, -0.008), pc + Vector3(-0.137, -0.056, -0.008), 0.007, 5)
			_add_rod(b, "weld", pc + Vector3(0.137, 0.056, -0.008), pc + Vector3(0.132, -0.075, -0.008), 0.007, 5)
			v._stencil(body, "SC-1", Vector3(0.486, 0.83, 0.5), Vector3(0, 90, 0), 44, Color(0.92, 0.9, 0.84, 0.7))
		"restored":
			# Front bumper guard.
			_add(b, "dark", RobotVisual._rbox(Vector3(1.0, 0.07, 0.06), 0.02, 1), Vector3(0, 0.36, -0.78))
			for sx5: float in [-0.3, 0.3]:
				_add(b, "dark", ProcMesh.box(Vector3(0.06, 0.06, 0.08)), Vector3(sx5, 0.38, -0.74))
			v._stencil(body, "SC-2", Vector3(0.486, 0.83, 0.5), Vector3(0, 90, 0), 44, Color(0.2, 0.18, 0.15, 0.9))
		"modern":
			# One thin light line along the hull top edge.
			mats["strip"] = v._glow(Color(1.0, 0.7, 0.3), 2.0)
			_add(b, "strip", ProcMesh.box(Vector3(0.5, 0.012, 0.006)), Vector3(0, 0.64, -0.723))
			for sx6: float in [-1.0, 1.0]:
				_add(b, "strip", ProcMesh.box(Vector3(0.006, 0.012, 1.1)), Vector3(0.553 * sx6, 0.64, 0.0))
	_flush(v, body, b, mats)

	# --- Head: the family face on a neck where a driver would sit, turned to watch the saw ---
	var neck := v._node(body, NECK)
	var tip: Material = v._glow(eye_col, 0.9)
	PlanetRobots.face(v, neck, Vector3(0, HEAD_W * 0.38, 0), HEAD_W, paint, dark, eye_col, {"antenna": true, "tip": tip, "squash": 0.8})

	# --- Turret and arm (front left) --------------------------------------------------------
	var turret := v._node(body, Vector3(-0.3, 0.69, -0.4))
	var tb: Dictionary = {}
	_add(tb, "dark", _cyl(0.2, 0.21, 0.07, 14), Vector3(0, -0.01, 0))
	_add(tb, "paint", RobotVisual._rbox(Vector3(0.2, 0.2, 0.26), 0.04, 2), Vector3(0, 0.12, 0.04))
	_add(tb, "dark", _cyl(0.04, 0.04, 0.26, 10), SHOULDER, Vector3(0, 0, 90))
	_add(tb, "dark", ProcMesh.box(Vector3(0.09, 0.12, 0.08)), BOOM_FOOT + Vector3(0, 0.07, 0))
	if lk != "salvage":
		# Shield plate in front of the boom ram foot.
		_add(tb, "pale", RobotVisual._rbox(Vector3(0.24, 0.12, 0.03), 0.012, 1), Vector3(0, 0.05, -0.2), Vector3(-15, 0, 0))
	_flush(v, turret, tb, mats)

	var boom := v._node(turret, SHOULDER, Vector3(IDLE_BOOM, 0, 0))
	var bb: Dictionary = {}
	_add(bb, "paint", RobotVisual._rbox(Vector3(0.12, 0.16, 0.42), 0.04, 1), Vector3(0, 0.03, -0.16), Vector3(10.6, 0, 0))
	_add(bb, "paint", RobotVisual._rbox(Vector3(0.12, 0.14, 0.36), 0.04, 1), Vector3(0, 0.03, -0.46), Vector3(-12.0, 0, 0))
	# Two contrasting bands keep the elbow legible against Anvil's rusty floor.
	for dz: float in [-0.095, -0.02]:
		var offset := Basis(Vector3.RIGHT, deg_to_rad(-12.0)) * Vector3(0, 0, dz)
		_add(bb, "dark", ProcMesh.box(Vector3(0.124, 0.145, 0.031)), Vector3(0, 0.03, -0.46) + offset, Vector3(-12.0, 0, 0))
	_add(bb, "dark", _cyl(0.036, 0.036, 0.18, 10), ELBOW, Vector3(0, 0, 90))
	_add(bb, "dark", ProcMesh.box(Vector3(0.05, 0.06, 0.06)), BOOM_EAR + Vector3(0, 0.025, 0))
	_add(bb, "dark", ProcMesh.box(Vector3(0.05, 0.06, 0.06)), STICK_FOOT + Vector3(0, -0.03, 0))
	# Hoses along the boom.
	for hx: float in [-0.035, 0.035]:
		_add_rod(bb, "dark", Vector3(hx, 0.07, 0.02), Vector3(hx, 0.1, -0.3), 0.009, 5)
		_add_rod(bb, "dark", Vector3(hx, 0.1, -0.3), Vector3(hx, 0.05, -0.56), 0.009, 5)
	_flush(v, boom, bb, mats)

	var stick := v._node(boom, ELBOW, Vector3(IDLE_STICK, 0, 0))
	var sb: Dictionary = {}
	_add(sb, "dark", RobotVisual._rbox(Vector3(0.1, 0.12, 0.68), 0.035, 1), Vector3(0, 0, -0.18))
	_add(sb, "dark", _cyl(0.028, 0.028, 0.12, 8), STICK_EAR, Vector3(0, 0, 90))
	# Saw axle through the stick end, hydraulic motor on the inboard side.
	_add(sb, "dark", _cyl(0.032, 0.032, 0.22, 10), SAW_AT + Vector3(0.088, 0, 0), Vector3(0, 0, 90))
	_add(sb, "paint", _cyl(0.06, 0.06, 0.07, 12), SAW_AT + Vector3(0.16, 0, 0), Vector3(0, 0, 90))
	_add_rod(sb, "dark", Vector3(0.055, 0.03, -0.05), SAW_AT + Vector3(0.16, 0.045, 0.03), 0.009, 5)
	_flush(v, stick, sb, mats)

	# Half guard: pale on the kept tiers; on Mk I a bare replacement plate, visibly bent and dented.
	var bent: bool = lk == "salvage"
	var guard := v._node(stick, SAW_AT, Vector3(18, -6, 16) if bent else Vector3.ZERO)
	var gmat: Material = mats["patch"] if bent else paint
	v._mi(guard, _guard_mesh(0.06, SAW_R + 0.025, 0.076), gmat, Vector3(0, -0.02, 0) if bent else Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.82, 1.08) if bent else Vector3.ONE)

	var saw := v._node(stick, SAW_AT)
	var wb2: Dictionary = {}
	_add(wb2, "blade", _cyl(SAW_R, SAW_R, 0.008, 16), Vector3.ZERO, Vector3(0, 0, 90))
	_add(wb2, "dark", _cyl(0.05, 0.05, 0.03, 10), Vector3.ZERO, Vector3(0, 0, 90))
	# Uneven spacing gives the wheel a visible index as it winds up and coasts.
	for a: float in [0.0, 0.34, 0.68, PI]:
		_add(wb2, "dark", ProcMesh.box(Vector3(0.014, 0.064, 0.029)), Vector3(0, cos(a), sin(a)) * 0.128, Vector3(rad_to_deg(a), 0, 0))
	_add(wb2, "blade", _cyl(0.022, 0.022, 0.038, 6), Vector3.ZERO, Vector3(0, 0, 90))
	_flush(v, saw, wb2, mats)

	# Rams: barrel from the foot, rod from the ear; aimed every frame.
	var rams: Array = []
	var rod_mat: Material = Mats.metal("chrome")
	for spec: Array in [[turret, 0.3, 0.3, 0.042], [boom, 0.26, 0.26, 0.036]]:
		var par: Node3D = spec[0]
		var barrel: MeshInstance3D = v._mi(par, _cyl(spec[3], spec[3], spec[1], 10), dark, Vector3.ZERO)
		var rod: MeshInstance3D = v._mi(par, _cyl(spec[3] * 0.5, spec[3] * 0.5, spec[2], 8), rod_mat, Vector3.ZERO)
		rams.append([barrel, rod, spec[1], spec[2]])

	# Sparks: a few tiny warm streaks off the cut, and a dim hot spot where the blade bites.
	var spark_mat: StandardMaterial3D = v._additive(Color(1.0, 0.5, 0.12, 0.85))
	var sparks: Array = []
	for i3: int in SPARKS:
		var s: MeshInstance3D = v._mi(body, ProcMesh.box(Vector3(0.008, 0.008, 0.05)), spark_mat, Vector3.ZERO)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.visible = false
		s.set_meta("life", 0.0)
		s.set_meta("vel", Vector3.ZERO)
		sparks.append(s)
	var hot: MeshInstance3D = v._mi(body, ProcMesh.sphere(0.03, 6, 3), v._additive(Color(1.0, 0.5, 0.15, 0.5)), Vector3.ZERO)
	hot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hot.visible = false

	v.set_meta("sc", {"turret": turret, "boom": boom, "stick": stick, "saw": saw, "rams": rams, "sparks": sparks, "hot": hot, "tracks": tracks,
		"neck": neck, "boom_a": IDLE_BOOM, "stick_a": IDLE_STICK, "spin": 0.0, "emit": 0.0, "work": 0.0})
	_aim_rams(v.get_meta("sc"))
	_aim_neck(v.get_meta("sc"), 1.0, 0.0)
	v.emitter_point = Vector3(0.25, 0.45, -0.76)
	v.nozzle_point = Vector3(-0.3, 0.4, -1.15)
	v.fork_point = Vector3(0, 0.35, -0.8)


## One track shoe, a plate face up, without the two sides nobody sees: the one on the belt and the
## one towards the hull (`out` is the side of the robot it is on).
static func _shoe(w: float, out: float) -> ArrayMesh:
	var arr: Array = MeshData.arrays(ProcMesh.box(Vector3(w + 0.012, SHOE_H, SHOE_D * 0.6)), 0)
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for i: int in range(0, idx.size(), 3):
		var n: Vector3 = nrm[idx[i]]
		if n.y > -0.5 and n.x * out > -0.5:
			keep.append_array(idx.slice(i, i + 3))
	arr[Mesh.ARRAY_INDEX] = keep
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## The track shoes of one straight run, faces up at y = 0. A shift of up to one spacing stays on it.
static func _shoes_mesh(w: float, out: float) -> ArrayMesh:
	var parts: Array = []
	for k: int in 8:
		parts.append(ProcMesh.part(_shoe(w, out), ProcMesh.xf(Vector3(0, -SHOE_H * 0.5, -RUN_L * 0.5 + (k + 0.5) * SHOE_D), Vector3.ZERO, Vector3.ONE)))
	return ProcMesh.merge(parts)


## A soft pool of light: an additive quad with a radial falloff texture (smooth, no ring edges).
static func _pool_mat(v: RobotVisual, col: Color) -> StandardMaterial3D:
	if _pool_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.55))
		g.add_point(0.7, Color(1, 1, 1, 0.12))
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 64
		tex.height = 64
		_pool_tex = tex
	var m: StandardMaterial3D = v._additive(col)
	m.albedo_texture = _pool_tex
	return m


## Turns the neck so the head watches the saw: loosely when folded, closely while cutting.
static func _aim_neck(sc: Dictionary, k: float, e: float) -> void:
	var neck: Node3D = sc["neck"]
	var turret: Node3D = sc["turret"]
	var boom: Node3D = sc["boom"]
	var stick: Node3D = sc["stick"]
	var saw_p: Vector3 = (turret.transform * boom.transform * stick.transform) * SAW_AT
	var d: Vector3 = saw_p - (neck.position + Vector3(0, HEAD_W * 0.38, 0))
	var h: float = Vector2(d.x, d.z).length()
	var w: float = lerpf(0.35, 0.8, e)
	var yaw: float = clampf(atan2(-d.x, -d.z) * w, -0.75, 0.75)
	var pitch: float = clampf(atan2(d.y, h) * w, -0.45, 0.2)
	neck.rotation.y = lerpf(neck.rotation.y, yaw, k)
	neck.rotation.x = lerpf(neck.rotation.x, pitch, k)


static func _aim(mi: MeshInstance3D, a: Vector3, b: Vector3, length: float) -> void:
	var d: Vector3 = b - a
	var l: float = d.length()
	if l < 0.001:
		return
	var y: Vector3 = d / l
	var x: Vector3 = y.cross(Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD).normalized()
	var z: Vector3 = x.cross(y)
	mi.transform = Transform3D(Basis(x, y, z), a + y * length * 0.5)


static func _aim_rams(sc: Dictionary) -> void:
	var boom: Node3D = sc["boom"]
	var stick: Node3D = sc["stick"]
	var rams: Array = sc["rams"]
	# Boom ram (turret frame).
	var ear1: Vector3 = boom.transform * BOOM_EAR
	_aim(rams[0][0], BOOM_FOOT, ear1, rams[0][2])
	_aim(rams[0][1], ear1, BOOM_FOOT, rams[0][3])
	# Stick ram (boom frame).
	var ear2: Vector3 = stick.transform * STICK_EAR
	_aim(rams[1][0], STICK_FOOT, ear2, rams[1][2])
	_aim(rams[1][1], ear2, STICK_FOOT, rams[1][3])


static func animate(v: RobotVisual, speed: float, working: bool, delta: float) -> void:
	if not v.has_meta("sc"):
		return
	var sc: Dictionary = v.get_meta("sc")
	var dt: float = minf(delta, 0.1)
	var t: float = v._t
	# The shoes go round with their own side's sprocket: along the top forwards, along the ground back.
	for tr: Array in sc["tracks"]:
		var o: float = fposmod(-(tr[0] as Node3D).rotation.x * TRACK_R, SHOE_D) - SHOE_D * 0.5
		(tr[1] as Node3D).position.z = -o
		(tr[2] as Node3D).position.z = o
	# Heavy arm: eases between folded and cutting, with a slow feed while it cuts.
	var work: float = move_toward(float(sc["work"]), 1.0 if working else 0.0, dt * 0.7)
	sc["work"] = work
	var e: float = work * work * (3.0 - 2.0 * work)
	var feed: float = sin(t * 0.9) * 3.0 * e
	# Personality. Quirk: the arm raises the saw up beside the head, the saw blips round once
	# (no sparks: it cuts nothing), the head tilts to inspect the edge, and the arm folds back down
	# with a small settle. Hello: the arm lifts the saw a little.
	var q: Vector2 = _quirk(v, speed, working, delta, QUIRK_S)
	var u: float = q.x
	var qt: float = maxf(u, 0.0) * QUIRK_S
	var hl: float = _hello(v, speed, working, delta, HELLO_S)
	var raise: float = _env(u, 0.0, 0.3, 0.62, 0.86)
	if u > 0.86:
		raise -= 0.12 * sin(clampf((u - 0.86) / 0.14, 0.0, 1.0) * PI)
	raise *= q.y
	var blip: float = _env(u, 0.38, 0.42, 0.46, 0.62) * q.y
	var inspect: float = _env(u, 0.3, 0.42, 0.7, 0.84) * q.y
	var wave: float = _env(hl, 0.0, 0.3, 0.5, 1.0)
	var shudder: float = sin(qt * TAU * 16.0) * 0.5 * _env(u, 0.38, 0.41, 0.45, 0.54) * q.y
	var tb: float = lerpf(IDLE_BOOM, WORK_BOOM, e) + feed + 16.0 * raise + shudder + 7.0 * wave
	var ts: float = lerpf(IDLE_STICK, WORK_STICK, e) - feed * 0.6 + 30.0 * raise + 4.0 * wave
	var boom: Node3D = sc["boom"]
	var stick: Node3D = sc["stick"]
	boom.rotation.x = deg_to_rad(tb)
	stick.rotation.x = deg_to_rad(ts)
	var turret: Node3D = sc["turret"]
	turret.rotation.y = lerpf(turret.rotation.y, sin(t * 0.35) * 0.1 * e - 0.4 * maxf(raise, 0.0), clampf(dt * 2.0, 0.0, 1.0))
	_aim_rams(sc)
	_aim_neck(sc, clampf(dt * 2.5, 0.0, 1.0), maxf(e, 0.9 * maxf(raise, 0.0)))
	if v._head != null:
		var rz0: float = float(v._head.get_meta("rz0", v._head.rotation.z))
		v._head.set_meta("rz0", rz0)
		v._head.rotation.z = rz0 + 0.22 * inspect
	# Saw spins up while working, coasts down when not; the quirk's blip is one short spin.
	var target: float = 22.0 if working and work > 0.6 else 0.0
	var spin: float = move_toward(float(sc["spin"]), target, dt * (14.0 if target > 0.0 else 6.0))
	sc["spin"] = spin
	var saw: Node3D = sc["saw"]
	var turn := (spin + 14.0 * blip) * dt
	saw.rotation.x = fmod(saw.rotation.x + turn * (0.24 if Settings.reduced_motion else 1.0), TAU)
	# Sparks off the cut: only while the blade is at speed and down.
	var cutting: bool = working and spin > 16.0 and work > 0.95
	var xf: Transform3D = turret.transform * boom.transform * stick.transform
	var cut: Vector3 = xf * SAW_AT
	cut.y -= SAW_R * 0.95
	var hot: MeshInstance3D = sc["hot"]
	hot.visible = cutting
	if cutting:
		hot.position = cut
		var k: float = 0.9 if Settings.reduced_motion else 0.8 + 0.2 * sin(t * 23.0)
		hot.scale = Vector3.ONE * k
	var emit: float = float(sc["emit"]) + dt if cutting and not Settings.reduced_motion else 0.0
	var sparks: Array = sc["sparks"]
	for s: MeshInstance3D in sparks:
		if Settings.reduced_motion:
			s.visible = false
			s.set_meta("life", 0.0)
			continue
		var life: float = float(s.get_meta("life"))
		if life <= 0.0:
			if emit >= 0.08:
				emit -= 0.08
				life = randf_range(0.22, 0.38)
				s.set_meta("max", life)
				s.position = cut + Vector3(randf_range(-0.01, 0.01), 0.0, randf_range(-0.02, 0.02))
				s.set_meta("vel", Vector3(randf_range(-0.3, 0.3), randf_range(0.35, 0.8), -randf_range(0.6, 1.1)))
				s.visible = true
			else:
				s.visible = false
				continue
		var vel: Vector3 = s.get_meta("vel")
		vel.y -= 4.5 * dt
		s.set_meta("vel", vel)
		s.position += vel * dt
		life -= dt
		s.set_meta("life", life)
		var f: float = clampf(life / float(s.get_meta("max", 0.3)), 0.05, 1.0)
		if vel.length() > 0.01:
			var dir: Vector3 = vel.normalized()
			var up: Vector3 = Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
			s.basis = Basis.looking_at(dir, up).scaled(Vector3(f, f, f))
		if life <= 0.0:
			s.visible = false
	sc["emit"] = minf(emit, 0.16)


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
