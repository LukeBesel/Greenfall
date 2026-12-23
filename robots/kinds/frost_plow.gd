extends RefCounted
## [planets] Frost Plow (Rime). A low, wide machine on two rubber tracks that pushes a curved
## blade through the frost. The blade's lower edge is a heating element: it glows a dull warm
## orange while the plow works, thawing the trash out of the ice, and the blade settles a few
## degrees onto the ground. Thawed trash goes into the squat hopper behind the cab. The cab is the
## family head (PlanetRobots.face): a big round brick-red shell, dark visor, ember crescent eyes.
## Role colour: brick red over most of the body, pale warm grey fenders, bands and blade lip, dark
## mechanics. The blade is bowed in plan (centre and two angled wings) so it reads head-on.
##   Mk I  salvage   chipped and faded, the right track guard missing, a door panel off another machine.
##   Mk II restored  repainted, both guards on, an amber beacon on the cab.
##   Mk III modern   clean lacquer, a thin warm light strip along the cab.
##   Mk IV hover     two long low hover skids with a soft warm under-glow instead of tracks.
## Faces -Z, ground at y = 0. Signature motion (animate): blade lowers and its edge heats while
## working, lifts and cools when idle; the rams follow the blade; a few frost chips tumble off it.

const ACCENT := Color(0.62, 0.2, 0.15)       # role colour: brick red
const PALE := Color(0.8, 0.77, 0.7)           # pale warm grey panels
const EMBER := Color(1.0, 0.5, 0.2)           # eyes and ear rings
const HEAT := Color(1.0, 0.42, 0.13)
const UNDERGLOW := Color(1.0, 0.52, 0.26)
const TRACK_X: float = 0.385
const TRACK_Y: float = 0.145   # wheel axis height
const TRACK_L: float = 0.78    # axle to axle
const TRACK_R: float = 0.13    # belt outer radius at the ends
const TRACK_W: float = 0.19
const LUG_H: float = 0.014
const BELT_T: float = 0.028
const PIVOT := Vector3(0, 0.17, -0.37)   # blade push-arm pivot (body space)
const BLADE_UP: float = 7.0              # degrees, lifted when idle
const BLADE_DOWN: float = -0.6           # degrees, resting on the ground while working
const HOVER_LIFT: float = 0.07           # Mk IV rides this high over the ice
const BLADE_R: float = 0.2               # moldboard curve radius
const BLADE_SPAN: float = 48.0           # degrees either side of the deepest point
const WING_X: float = 0.24               # blade wings hinge here and angle forward
const WING_DEG: float = 13.0
const WING_W: float = 0.27
const HEAD_W: float = 0.54
const HEAD_AT := Vector3(0, 0.765, -0.1)
const SKID_X: float = 0.455
## Personality: the idle shiver and the hello (seconds).
const QUIRK_S: float = 1.7
const HELLO_S: float = 1.1

static var _ground_tex: GradientTexture2D


static func build(v: RobotVisual) -> void:
	# RobotVisual.build() frees the old parts but keeps metas: drop ours (a Mk III rebuilt as Mk IV
	# must not slide the freed treads).
	for key: String in ["fp_blade", "fp_heat", "fp_chips", "fp_rams", "fp_treads", "fp_under", "fp_ground", "fp_qbody"]:
		if v.has_meta(key):
			v.remove_meta(key)
	var lk: String = v.look
	# `body` is the role colour (most of the robot), `pale` the warm grey panels, `trim` dark mechanics.
	var body: Material
	var pale: Material
	var trim: Material
	match lk:
		"salvage":
			body = v._worn(RobotVisual.scrap(ACCENT), 0.51, 1.0, 0.8, 0.15)
			pale = v._worn(RobotVisual.IRON, 0.5, 1.0, 0.8, 0.2)
			trim = v._worn(Color(0.17, 0.17, 0.18), 0.8, 0.5, 0.6, 0.1)
		"restored":
			body = v._worn(ACCENT, 0.56, 0.7, 0.45, 0.05)
			pale = v._worn(PALE, 0.57, 0.7, 0.45, 0.05)
			trim = v._worn(Color(0.15, 0.155, 0.17), 0.95, 0.2, 0.3, 0.0)
		"modern":
			body = v._gloss(ACCENT, 0.3, 0.0, 0.6)
			pale = v._gloss(PALE, 0.35, 0.0, 0.5)
			trim = v._gloss(Color(0.08, 0.085, 0.095), 0.35, 0.4, 0.3)
		_:
			body = v._gloss(ACCENT, 0.2, 0.1, 0.9)
			pale = v._gloss(Color(0.84, 0.82, 0.77), 0.22, 0.05, 0.8)
			trim = v._gloss(Color(0.06, 0.065, 0.075), 0.15, 0.3, 1.0)
	v.theme_paint(body, pale)
	var mech := StandardMaterial3D.new()   # wheels and running gear: vertex-coloured dark metal
	mech.vertex_color_use_as_albedo = true
	mech.metallic = 0.55
	mech.roughness = 0.7 if lk == "salvage" else 0.5
	var b: Node3D = v._body

	# --- Running gear --------------------------------------------------------------------
	if v.hover:
		_skids(v, b, body, trim)
	else:
		var belt_mesh: ArrayMesh = _belt_mesh()
		var road_mesh: ArrayMesh = _road_mesh(lk == "salvage")
		var run_lugs: ArrayMesh = _run_lugs_mesh()
		var rubber: StandardMaterial3D = Mats.rubber(Color(0.07, 0.07, 0.075))
		var treads: Array = []
		v.set_meta("fp_treads", treads)
		for s: float in [-1.0, 1.0]:
			var c := Vector3(TRACK_X * s, TRACK_Y, 0.0)
			v._mi(b, belt_mesh, rubber, c)
			# Tread on the straight runs: the top run slides forward, the bottom run back.
			var top_y: float = TRACK_R
			treads.append([v._mi(b, run_lugs, rubber, c + Vector3(0, top_y, 0)), -1.0, 0.0])
			treads.append([v._mi(b, run_lugs, rubber, c - Vector3(0, top_y, 0), Vector3(180, 0, 0)), 1.0, 0.0])
			v._mi(b, road_mesh, mech, c)
			for zi: float in [-1.0, 1.0]:
				var w := v._node(b, c + Vector3(0, 0, zi * TRACK_L * 0.5))
				w.set_meta("r", TRACK_R)
				v._mi(w, _drive_mesh(zi > 0.0), mech, Vector3.ZERO)
				v._wheels.append(w)
			# Track guard: a fender over the top run with a front lip and a short side skirt.
			# Mk I has lost the right one (the camera side), showing the running gear.
			if not (lk == "salvage" and s > 0.0):
				v._mi(b, _guard_mesh(s), pale, Vector3(TRACK_X * s, 0, 0))

	# --- Hull ----------------------------------------------------------------------------
	v._mi(b, v._rbox(Vector3(0.58, 0.34, 0.92), 0.06, 2), body, Vector3(0, 0.31, 0.03))
	v._mi(b, v._rbox(Vector3(0.596, 0.07, 0.936), 0.02, 1), pale, Vector3(0, 0.205, 0.03))   # pale skirt band
	var tp: Array = [
		_p(ProcMesh.box(Vector3(0.5, 0.08, 0.8)), Vector3(0, 0.12, 0.03)),                  # under-chassis
		_p(ProcMesh.box(Vector3(0.46, 0.12, 0.02)), Vector3(0, 0.24, -0.437)),             # front mount plate
		_p(_cy(0.1, 0.13, 0.1, 12), Vector3(0, 0.52, HEAD_AT.z)),                     # neck collar
		_p(_cy(0.018, 0.018, 0.44, 8), Vector3(0, 0.695, 0.485), Vector3(0, 0, 90)),  # hopper hinge
	]
	for s2: float in [-1.0, 1.0]:
		tp.append(_p(ProcMesh.box(Vector3(0.05, 0.09, 0.1)), Vector3(0.22 * s2, 0.17, -0.4)))   # arm brackets
		tp.append(_p(ProcMesh.box(Vector3(0.05, 0.05, 0.04)), Vector3(0.16 * s2, 0.4, -0.45)))  # ram brackets
		tp.append(_p(ProcMesh.box(Vector3(0.06, 0.03, 0.02)), Vector3(0.19 * s2, 0.31, 0.493)))  # tail lamp housings
		if v.hover:
			for z2: float in [-0.3, 0.3]:
				tp.append(_p(ProcMesh.box(Vector3(0.16, 0.06, 0.08)), Vector3(0.33 * s2, 0.19, z2)))  # skid struts
	v._mi(b, ProcMesh.merge(tp), trim, Vector3.ZERO)
	# Tail lamps: small warm reds at the back, under the hopper.
	var tl: Array = []
	for s3: float in [-1.0, 1.0]:
		tl.append(_p(ProcMesh.box(Vector3(0.045, 0.018, 0.01)), Vector3(0.19 * s3, 0.31, 0.505)))
	v._mi(b, ProcMesh.merge(tl), Mats.lamp(Color(0.9, 0.22, 0.12), 0.8), Vector3.ZERO)

	# --- Hopper behind the cab -----------------------------------------------------------
	var hc := Vector3(0, 0.58, 0.31)
	v._mi(b, v._rbox(Vector3(0.56, 0.22, 0.34), 0.04, 2), body, hc)
	v._mi(b, v._rbox(Vector3(0.578, 0.06, 0.358), 0.02, 1), pale, hc + Vector3(0, 0.02, 0))
	v._mi(b, ProcMesh.box(Vector3(0.47, 0.01, 0.25)), v._gloss(Color(0.035, 0.035, 0.04), 0.9, 0.0, 0.0), hc + Vector3(0, 0.106, 0))
	# A raised lip round the opening, so the dark floor reads as a recess and not a lid.
	var lip: Array = []
	for sz: float in [-1.0, 1.0]:
		lip.append(_p(ProcMesh.box(Vector3(0.5, 0.03, 0.025)), hc + Vector3(0, 0.12, 0.1375 * sz)))
		lip.append(_p(ProcMesh.box(Vector3(0.025, 0.03, 0.3)), hc + Vector3(0.2375 * sz, 0.12, 0)))
	v._mi(b, ProcMesh.merge(lip), body, Vector3.ZERO)
	v.hopper_point = hc + Vector3(0, 0.12, 0)
	var sx: float = 0.2815
	if lk == "salvage":
		# The hopper's right side panel came off another machine: olive, no red band, bolted on.
		var patch: Material = v._worn(Color(0.45, 0.47, 0.37), 0.7, 0.6, 0.7, 0.3)
		v._mi(b, v._rbox(Vector3(0.02, 0.17, 0.26), 0.008, 1), patch, hc + Vector3(0.285, -0.005, 0.0))
		sx = 0.296
	v._stencil(b, "FP-%d" % (1 if lk == "salvage" else 2 if lk == "restored" else 3 if lk == "modern" else 4),
		hc + Vector3(sx, -0.055, 0.0), Vector3(0, 90, 0), 32, Color(0.86, 0.82, 0.74, 0.85))

	# --- Cab / head ----------------------------------------------------------------------
	# The family head where a driver would sit, watching the blade. Mk I lost its antenna; from Mk II
	# the antenna tip is a small ember lamp (the old cab beacon).
	var tip: Material = trim if lk == "salvage" else Mats.lamp(EMBER, 1.1)
	PlanetRobots.face(v, b, HEAD_AT, HEAD_W, body, trim, EMBER,
		{"antenna": lk != "salvage", "tip": tip, "squash": 0.78, "energy": 1.6})
	if lk in ["modern", "hover"]:
		# Mk III/IV: a thin warm light line along each hull flank.
		var st: Array = []
		for s6: float in [-1.0, 1.0]:
			st.append(_p(ProcMesh.box(Vector3(0.006, 0.012, 0.62)), Vector3(0.292 * s6, 0.37, 0.03)))
		v._mi(b, ProcMesh.merge(st), Mats.lamp(Color(1.0, 0.72, 0.48), 1.4), Vector3.ZERO)

	# --- Blade on its push arms ----------------------------------------------------------
	var blade := v._node(b, PIVOT)
	blade.rotation.x = deg_to_rad(BLADE_UP)
	v.set_meta("fp_blade", blade)
	v._mi(blade, _blade_face_mesh(), body, Vector3.ZERO)
	v._mi(blade, _blade_pale_mesh(), pale, Vector3.ZERO)
	var fr: Array = []
	for s7: float in [-1.0, 1.0]:
		fr.append(_seg(Vector3(0.2 * s7, 0, -0.02), Vector3(0.235 * s7, -0.02, -0.165), 0.022, 8))  # push arms
		fr.append(_p(ProcMesh.box(Vector3(0.035, 0.22, 0.04)), Vector3(0.235 * s7, 0.0, -0.168)))    # back ribs
		fr.append(_p(ProcMesh.box(Vector3(0.04, 0.04, 0.04)), Vector3(0.16 * s7, 0.09, -0.165)))    # ram ears
		# Joint ribs where the wings meet the centre: dark strips down the face, following its curve.
		fr.append_array(_arc_strip(Vector3(s7 * WING_X, 0, 0), 0.028, 0.036, Transform3D.IDENTITY))
		# Depth markers stay with the folded wings. Their caps share the heater draw.
		fr.append(ProcMesh.part(_cy(0.013, 0.017, 0.2, 6), _marker(s7, 0.216)))
	fr.append(_p(_cy(0.024, 0.024, 0.5, 8), Vector3(0, 0.0, -0.166), Vector3(0, 0, 90)))  # back tube
	fr.append(_p(_cy(0.02, 0.02, 0.5, 8), Vector3(0, 0, -0.02), Vector3(0, 0, 90)))       # pivot shaft
	v._mi(blade, ProcMesh.merge(fr), trim, Vector3.ZERO)
	# The heating element along the lower edge: dark steel, warms to a dull orange when working.
	var heat := StandardMaterial3D.new()
	heat.albedo_color = Color(0.2, 0.18, 0.17)
	heat.metallic = 0.6
	heat.roughness = 0.45
	heat.emission_enabled = true
	heat.emission = HEAT
	heat.emission_energy_multiplier = 0.0
	v.set_meta("fp_heat", heat)
	var edge_c := _arc_point(-BLADE_SPAN) + Vector3(0, 0.004, -0.012)
	var hp: Array = [_p(_cy(0.016, 0.016, WING_X * 2.0, 8), edge_c, Vector3(0, 0, 90))]
	for s9: float in [-1.0, 1.0]:
		hp.append(ProcMesh.part(_cy(0.016, 0.016, WING_W, 8), _wing_xf(s9) * ProcMesh.xf(edge_c + Vector3(s9 * (WING_X + WING_W * 0.5), 0, 0), Vector3(0, 0, 90))))
		hp.append(ProcMesh.part(_cy(0.024, 0.021, 0.05, 8), _marker(s9, 0.314)))
	v._mi(blade, ProcMesh.merge(hp), heat, Vector3.ZERO)
	# Frost chips knocked off the blade while it works (hidden at rest).
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color(0.74, 0.8, 0.85)
	ice.roughness = 0.6
	ice.metallic = 0.0
	var chips: Array[Node3D] = []
	var fragments := ProcMesh.merge([
		_p(ProcMesh.box(Vector3(0.047, 0.023, 0.029)), Vector3.ZERO, Vector3(8, -16, 21)),
		_p(ProcMesh.box(Vector3(0.022, 0.014, 0.022)), Vector3(-0.036, 0.02, 0.01), Vector3(-6, 12, 8)),
	])
	for cp: Vector3 in [Vector3(-0.33, -0.1, -0.36), Vector3(0.06, -0.07, -0.33), Vector3(0.38, -0.11, -0.37)]:
		var f := v._floater(blade, cp, 0.025)
		v._mi(f, fragments, ice, Vector3.ZERO, Vector3(20, randf() * 90.0, 30))
		f.scale = Vector3.ONE * 0.001
		f.visible = false
		chips.append(f)
	v.set_meta("fp_chips", chips)
	# Rams from the hull face to the blade's ears: re-aimed every frame as the blade moves.
	var rams: Array = []
	for s8: float in [-1.0, 1.0]:
		var foot := Vector3(0.16 * s8, 0.4, -0.47)
		var aim := v._node(b, foot)
		v._mi(aim, _cy(0.021, 0.021, 0.1, 8), trim, Vector3(0, 0.05, 0))
		var rod := v._mi(aim, _cy(0.011, 0.011, 1.0, 6), Mats.metal("chrome"), Vector3.ZERO)
		rams.append([aim, rod, foot, Vector3(0.16 * s8, 0.09, -0.165)])
	v.set_meta("fp_rams", rams)
	_aim_rams(v)

	v._emitter = v._node(b, Vector3(0, 0.4, -0.45))
	v.emitter_point = v._emitter.position
	v.fork_point = Vector3(0, 0.1, -0.72)
	v.nozzle_point = Vector3(0, 0.08, -0.72)
	v.back_point = Vector3(0, 0.6, 0.5)


## Point on the blade face's arc (blade space) at angle `deg` (-BLADE_SPAN = lower edge, +BLADE_SPAN = top).
static func _arc_point(deg: float) -> Vector3:
	var a: float = deg_to_rad(deg)
	# Centre of curvature in front of the blade; deepest point 0.2 m behind the pivot's front.
	var cz: float = -0.2 - BLADE_R
	return Vector3(0, sin(a) * BLADE_R, cz + cos(a) * BLADE_R)


## Transform that swings a blade wing (side `s`) forward about its hinge line at x = s * WING_X.
static func _wing_xf(s: float) -> Transform3D:
	var h := Vector3(s * WING_X, 0, -0.2)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(s * WING_DEG)), h) * Transform3D(Basis.IDENTITY, -h)


static func _marker(s: float, y: float) -> Transform3D:
	return _wing_xf(s) * ProcMesh.xf(Vector3(s * (WING_X + WING_W + 0.008), y, -0.245))


## Slats of width `w` along the blade's arc at `at` (blade space), concave to the front.
static func _arc_strip(at: Vector3, w: float, thick: float, xf: Transform3D, n: int = 6) -> Array:
	var parts: Array = []
	var span: float = BLADE_SPAN * 2.0
	var seg_l: float = deg_to_rad(span / n) * BLADE_R * 1.06
	for i: int in n:
		var deg: float = -BLADE_SPAN + (i + 0.5) * span / n
		parts.append(ProcMesh.part(ProcMesh.box(Vector3(w, seg_l, thick)), xf * ProcMesh.xf(at + _arc_point(deg), Vector3(-deg, 0, 0))))
	return parts


## Curved moldboard bowed in plan: a centre section and two wings angled forward, each a run of
## slats along the arc. The change of angle at the joints is what makes it read head-on.
static func _blade_face_mesh() -> ArrayMesh:
	var parts: Array = _arc_strip(Vector3.ZERO, WING_X * 2.0, 0.022, Transform3D.IDENTITY)
	for s: float in [-1.0, 1.0]:
		parts.append_array(_arc_strip(Vector3(s * (WING_X + WING_W * 0.5), 0, 0), WING_W, 0.022, _wing_xf(s)))
	return ProcMesh.merge(parts)


## Pale parts of the blade: the folded top lip that throws the snow forward and the end plates.
static func _blade_pale_mesh() -> ArrayMesh:
	var top: Vector3 = _arc_point(BLADE_SPAN) + Vector3(0, 0.005, -0.02)
	var parts: Array = [_p(ProcMesh.box(Vector3(WING_X * 2.0, 0.026, 0.055)), top, Vector3(-15, 0, 0))]
	for s: float in [-1.0, 1.0]:
		var w: Transform3D = _wing_xf(s)
		parts.append(ProcMesh.part(ProcMesh.box(Vector3(WING_W, 0.026, 0.055)), w * ProcMesh.xf(top + Vector3(s * (WING_X + WING_W * 0.5), 0, 0), Vector3(-15, 0, 0))))
		parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.022, 0.3, 0.1)), w * ProcMesh.xf(Vector3(s * (WING_X + WING_W + 0.008), 0.0, -0.245))))
		for y: float in [0.206, 0.257]:
			parts.append(ProcMesh.part(_cy(0.018, 0.018, 0.022, 6), _marker(s, y)))
	return ProcMesh.merge(parts)


## One track belt as a single mesh: two straight runs, two half-round ends and tread lugs.
static func _belt_mesh() -> ArrayMesh:
	var parts: Array = []
	var rm: float = TRACK_R - BELT_T * 0.5
	var l: float = TRACK_L
	parts.append(_p(ProcMesh.box(Vector3(TRACK_W, BELT_T, l)), Vector3(0, rm, 0)))
	parts.append(_p(ProcMesh.box(Vector3(TRACK_W, BELT_T, l)), Vector3(0, -rm, 0)))
	var n: int = 4
	var seg_l: float = PI * rm / n * 1.12
	for e: float in [-1.0, 1.0]:
		for i: int in n:
			var ang: float = (i + 0.5) / n * PI
			var ny: float = cos(ang)
			var nz: float = e * sin(ang)
			parts.append(_p(ProcMesh.box(Vector3(TRACK_W, BELT_T, seg_l)), Vector3(0, ny * rm, e * l * 0.5 + nz * rm), Vector3(rad_to_deg(atan2(nz, ny)), 0, 0)))
	# Lugs round the two ends (static); the straight runs' lugs are separate meshes that slide.
	var lh: float = LUG_H
	var r: float = rm + BELT_T * 0.5 + lh * 0.5
	var d: float = _lug_pitch()
	for e2: float in [-1.0, 1.0]:
		var j: int = 0
		while (j + 0.5) * d / rm < PI:
			var a: float = (j + 0.5) * d / rm
			var ny2: float = cos(a)
			var nz2: float = e2 * sin(a)
			parts.append(_p(ProcMesh.box(Vector3(TRACK_W * 0.94, lh, 0.03)), Vector3(0, ny2 * r, e2 * l * 0.5 + nz2 * r), Vector3(rad_to_deg(atan2(nz2, ny2)), 0, 0)))
			j += 1
	return ProcMesh.merge(parts)


## Spacing of the tread lugs along the belt.
static func _lug_pitch() -> float:
	return (2.0 * TRACK_L + TAU * (TRACK_R - BELT_T * 0.5)) / 18.0


## The lugs of one straight run, facing +Y, spaced so a shift of up to one pitch stays on the run.
static func _run_lugs_mesh() -> ArrayMesh:
	var d: float = _lug_pitch()
	var l: float = TRACK_L
	var parts: Array = []
	var m: int = int(l / d)
	for k: int in m:
		parts.append(_p(ProcMesh.box(Vector3(TRACK_W * 0.94, LUG_H, 0.03)), Vector3(0, LUG_H * 0.5, -l * 0.5 + (k + 1) * d - 0.01)))
	return ProcMesh.merge(parts)


## Drive sprocket (rear) or idler (front): a dark disc with a steel hub and three bars across its
## face so the spin reads. The sprocket carries teeth round its rim.
static func _drive_mesh(sprocket: bool) -> ArrayMesh:
	var dark := Color(0.13, 0.13, 0.14)
	var steel := Color(0.42, 0.42, 0.44)
	var r: float = TRACK_R - BELT_T - 0.006
	var parts: Array = [
		_p(_cy(r, r, TRACK_W * 0.78, 10), Vector3.ZERO, Vector3(0, 0, 90), dark),
		_p(_cy(0.04, 0.04, TRACK_W * 0.9, 8), Vector3.ZERO, Vector3(0, 0, 90), steel),
	]
	for k: int in 3:
		parts.append(_p(ProcMesh.box(Vector3(TRACK_W * 0.82, 0.018, r * 1.75)), Vector3.ZERO, Vector3(k * 60.0, 0, 0), Color(0.26, 0.26, 0.27)))
	if sprocket:
		for k2: int in 6:
			var a: float = k2 * TAU / 6.0
			parts.append(_p(ProcMesh.box(Vector3(0.05, 0.02, 0.022)), Vector3(0, cos(a), sin(a)) * (r + 0.002), Vector3(rad_to_deg(a), 0, 0), steel))
	return ProcMesh.merge(parts)


## Road wheels along the bottom run and the track frame between the end wheels (static).
static func _road_mesh(worn: bool) -> ArrayMesh:
	var dark := Color(0.12, 0.12, 0.13)
	var hub := Color(0.36, 0.33, 0.3) if worn else Color(0.4, 0.4, 0.42)
	var rr: float = 0.052
	var y: float = -(TRACK_R - BELT_T) + rr
	var parts: Array = [_p(ProcMesh.box(Vector3(0.07, 0.06, TRACK_L * 0.86)), Vector3(0, 0.0, 0), Vector3.ZERO, Color(0.16, 0.16, 0.17))]
	for z: float in [-0.2, 0.0, 0.2]:
		parts.append(_p(_cy(rr, rr, TRACK_W * 0.74, 8), Vector3(0, y, z), Vector3(0, 0, 90), dark))
		parts.append(_p(_cy(0.022, 0.022, TRACK_W * 0.82, 6), Vector3(0, y, z), Vector3(0, 0, 90), hub))
	return ProcMesh.merge(parts)


## Fender over a track: top plate, front lip angled down, a short skirt over the upper outer side.
static func _guard_mesh(side: float) -> ArrayMesh:
	var top_y: float = TRACK_Y + TRACK_R + 0.03
	var parts: Array = [
		_p(ProcMesh.box(Vector3(0.23, 0.022, 0.94)), Vector3(0.01 * side, top_y, 0.02)),
		_p(ProcMesh.box(Vector3(0.23, 0.022, 0.13)), Vector3(0.01 * side, top_y - 0.036, -0.505), Vector3(-34, 0, 0)),
		_p(ProcMesh.box(Vector3(0.016, 0.075, 0.6)), Vector3(0.122 * side, top_y - 0.045, 0.02)),
	]
	return ProcMesh.merge(parts)


## Mk IV: two long low skids on struts with a warm glow strip underneath and its light on the ground.
static func _skids(v: RobotVisual, b: Node3D, shell: Material, trim: Material) -> void:
	var glow: StandardMaterial3D = Mats.lamp(UNDERGLOW, 1.8)
	v.set_meta("fp_under", glow)
	if _ground_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.45))
		_ground_tex = GradientTexture2D.new()
		_ground_tex.gradient = g
		_ground_tex.fill = GradientTexture2D.FILL_RADIAL
		_ground_tex.fill_from = Vector2(0.5, 0.5)
		_ground_tex.fill_to = Vector2(1.0, 0.5)
		_ground_tex.width = 64
		_ground_tex.height = 64
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_texture = _ground_tex
	gm.albedo_color = Color(1.0, 0.46, 0.2, 0.6)
	gm.disable_receive_shadows = true
	v.set_meta("fp_ground", gm)
	for s: float in [-1.0, 1.0]:
		# Out past the blade ends so the pods still show from the front.
		var c := Vector3(SKID_X * s, 0.17, 0.0)
		v._mi(b, v._rbox(Vector3(0.21, 0.12, 1.06), 0.055, 2), shell, c)
		v._mi(b, v._rbox(Vector3(0.215, 0.03, 1.0), 0.012, 1), trim, c + Vector3(0, -0.055, 0))
		v._mi(b, ProcMesh.box(Vector3(0.12, 0.008, 0.86)), glow, c + Vector3(0, -0.072, 0))
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.7, 1.6)
		q.mesh = pm
		q.material_override = gm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = Vector3(SKID_X * s, 0.012, 0.0)
		v.add_child(q)


static func _p(mesh: Mesh, pos: Vector3, rot: Vector3 = Vector3.ZERO, col: Color = Color.WHITE) -> Dictionary:
	return ProcMesh.part(mesh, ProcMesh.xf(pos, rot), col)


## A cylinder from a to b as a merge part.
static func _seg(a: Vector3, b: Vector3, r: float, segs: int, col: Color = Color.WHITE) -> Dictionary:
	var d: Vector3 = b - a
	var l: float = maxf(d.length(), 0.001)
	return ProcMesh.part(_cy(r, r, l, segs), Transform3D(_axis_basis(d / l), (a + b) * 0.5), col)


static func _axis_basis(y: Vector3) -> Basis:
	var ref: Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x: Vector3 = y.cross(ref).normalized()
	return Basis(x, y, x.cross(y))


static func _aim_rams(v: RobotVisual) -> void:
	if not v.has_meta("fp_rams"):
		return
	var blade: Node3D = v.get_meta("fp_blade")
	for r: Array in v.get_meta("fp_rams"):
		var aim: Node3D = r[0]
		var rod: MeshInstance3D = r[1]
		var foot: Vector3 = r[2]
		var ear: Vector3 = blade.transform * (r[3] as Vector3)
		var d: Vector3 = ear - foot
		var l: float = maxf(d.length(), 0.05)
		aim.transform = Transform3D(_axis_basis(d / l), foot)
		rod.position = Vector3(0, (0.04 + l) * 0.5, 0)
		rod.scale = Vector3(1, l - 0.04, 1)


static func animate(v: RobotVisual, speed: float, working: bool, delta: float) -> void:
	if not v.has_meta("fp_blade"):
		return
	var t: float = v._t
	# Work level eases in and out over about a second: a heavy machine, nothing snaps.
	var wk: float = move_toward(float(v.get_meta("fp_work", 0.0)), 1.0 if working else 0.0, delta * 1.1)
	v.set_meta("fp_work", wk)
	var e: float = smoothstep(0.0, 1.0, wk)
	var b: Node3D = v._body
	# Quirk offsets on the body come off first, so the eases below never fold them in.
	var bo: Vector3 = v.get_meta("fp_qbody", Vector3.ZERO)
	b.rotation.x -= bo.x
	b.rotation.z -= bo.z
	# Personality. Quirk: a shiver that runs from the hopper forward, through the head, into the
	# blade, which rattles, lifts a hair and drops back with a clunk; a few frost flakes fall off
	# it and the head looks down after them. Hello: the blade lifts a little.
	var q: Vector2 = _quirk(v, speed, working, delta, QUIRK_S)
	var u: float = q.x
	var qt: float = maxf(u, 0.0) * QUIRK_S
	var hl: float = _hello(v, speed, working, delta, HELLO_S)
	var hull_sh: float = _env(u, 0.0, 0.07, 0.2, 0.36) * q.y
	var head_sh: float = _env(u, 0.18, 0.28, 0.4, 0.54) * q.y
	var blade_sh: float = _env(u, 0.38, 0.46, 0.56, 0.66) * q.y
	var clunk: float = 0.0
	if u >= 0.6:
		var s2: float = (u - 0.6) * QUIRK_S
		clunk = exp(-s2 * 7.0) * sin(s2 * 30.0) * q.y
	var lift_deg: float = 2.2 * _env(u, 0.36, 0.52, 0.55, 0.6) * q.y - 0.9 * clunk + 3.0 * _env(hl, 0.0, 0.3, 0.5, 1.0)
	lift_deg += sin(qt * TAU * 13.0) * 1.1 * blade_sh
	var blade: Node3D = v.get_meta("fp_blade")
	var load_: float = sin(t * 1.3) * 0.25 + sin(t * 0.47) * 0.15  # the blade riding the ice
	blade.rotation.x = deg_to_rad(lerpf(BLADE_UP + sin(t * 0.6) * 0.3 + lift_deg, BLADE_DOWN + load_ * 0.6, e))
	_aim_rams(v)
	if v._head != null:
		var rz0: float = float(v._head.get_meta("rz0", v._head.rotation.z))
		v._head.set_meta("rz0", rz0)
		v._head.rotation.z = rz0 + sin(qt * TAU * 9.0) * 0.07 * head_sh
	_head_bias(v, -0.2 * _env(u, 0.56, 0.7, 0.86, 1.0) * q.y, 0.0, delta)
	var heat: StandardMaterial3D = v.get_meta("fp_heat")
	heat.emission_energy_multiplier = 0.9 * e * (1.0 if Settings.reduced_motion else 0.93 + 0.07 * sin(t * 1.1))
	heat.albedo_color = Color(0.2, 0.18, 0.17).lerp(Color(0.36, 0.19, 0.12), e)
	var chips: Array = v.get_meta("fp_chips")
	for i: int in chips.size():
		var f: Node3D = chips[i]
		if not f.has_meta("base0"):
			f.set_meta("base0", f.get_meta("base"))
		var base: Vector3 = f.get_meta("base0")
		var qs: float = 0.0
		var spray: float = 0.0
		if u >= 0.0:
			# Shaken loose off the top lip one after another; they drop to the ice ahead of the
			# blade, lie there a moment and are gone.
			var ur: float = 0.58 + 0.05 * float(i)
			var tau: float = maxf(u - ur, 0.0) * QUIRK_S
			var floor_y: float = -0.2 - (HOVER_LIFT if v.hover else 0.0)
			base = Vector3(base.x * 0.85, maxf(0.17 - 3.6 * tau * tau, floor_y), -0.3 - 0.2 * minf(tau, 0.4))
			qs = smoothstep(ur - 0.07, ur, u) * (1.0 - smoothstep(0.86, 1.0, u)) * q.y * 2.0
		elif e > 0.03 and not Settings.reduced_motion:
			# The curved blade flings ice up and out to either side in staggered arcs.
			var flight := fposmod(t * 1.4 + float(i) / 3.0, 1.0)
			base = Vector3(base.x * (1.0 + 0.3 * flight), -0.11 + 0.72 * flight * (1.0 - flight), base.z - 0.14 * flight)
			spray = e * smoothstep(0.0, 0.08, flight) * (1.0 - smoothstep(0.72, 1.0, flight))
		f.set_meta("base", base)
		f.visible = (spray > 0.03 or qs > 0.01) and not Settings.reduced_motion
		f.scale = Vector3.ONE * maxf(maxf(spray, qs), 0.001)
		if f.visible:
			f.rotate_object_local(Vector3(0.3, 1, 0.2).normalized(), delta * (0.9 + 5.0 * maxf(qs, spray)))
	if v.has_meta("fp_treads"):
		var d: float = _lug_pitch()
		for tr: Array in v.get_meta("fp_treads"):
			var mi: MeshInstance3D = tr[0]
			# Each side at its own pace: in a turn the outer track covers more ground.
			tr[2] = fposmod(float(tr[2]) + (speed + v.turn_rate * mi.position.x) * delta, d)
			mi.position.z = float(tr[1]) * float(tr[2])
	if v.hover:
		# Settle the generic hover bob to a slow, heavy float.
		b.position.y = HOVER_LIFT + sin(t * 1.1 + v._seed) * 0.012
		b.rotation.z = sin(t * 0.7 + v._seed) * 0.006
		var under: StandardMaterial3D = v.get_meta("fp_under")
		under.emission_energy_multiplier = 1.8 * (0.92 + 0.08 * sin(t * 1.1 + v._seed)) + e * 0.2
		var gm: StandardMaterial3D = v.get_meta("fp_ground")
		gm.albedo_color.a = 0.6 - (b.position.y - HOVER_LIFT) * 4.0
	else:
		# A low diesel-free hum through the tracks: no hop, no rattle; leans into the blade at work.
		b.position.y = sin(t * 17.0) * 0.0006 * (0.4 + minf(speed, 1.5))
		var pitch: float = -0.012 * e - clampf(speed * 0.006, 0.0, 0.01)
		b.rotation.x = lerpf(b.rotation.x, pitch, clampf(delta * 2.0, 0.0, 1.0))
	# The shiver through the hull (the tail lifts a touch), and the clunk as the blade drops.
	bo = Vector3(-0.006 * hull_sh, 0.0, sin(qt * TAU * 11.0) * 0.011 * hull_sh)
	b.rotation.x += bo.x
	b.rotation.z += bo.z
	b.position.y -= 0.004 * maxf(clunk, 0.0)
	v.set_meta("fp_qbody", bo)


## ProcMesh.cyl with a single side band (rings 0): a third fewer triangles.
static func _cy(r_top: float, r_bot: float, h: float, segs: int = 8) -> CylinderMesh:
	var m: CylinderMesh = ProcMesh.cyl(r_top, r_bot, h, segs)
	m.rings = 0
	return m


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


## Adds a pitch and yaw (rad) to RobotVisual's own head look for this frame. RobotVisual eases
## _plain_pitch and _head_yaw toward its targets after the body's animate() (rate 3/s): the bias
## is put in ahead of that ease, so what shows is its look plus ours, and taking it off is exact.
static func _head_bias(v: RobotVisual, pitch: float, yaw: float, delta: float) -> void:
	var k: float = clampf(delta * 3.0, 0.0, 0.9)
	var prev: Vector2 = v.get_meta("qk_head", Vector2.ZERO)
	v._plain_pitch += pitch / (1.0 - k) - prev.x
	v._head_yaw += yaw / (1.0 - k) - prev.y
	v.set_meta("qk_head", Vector2(pitch, yaw))
