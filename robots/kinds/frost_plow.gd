extends RefCounted
## [planets] Frost Plow (Rime). A low, wide machine on two rubber tracks that pushes a curved
## blade through the frost. The blade's lower edge is a heating element: it glows a dull warm
## orange while the plow works, thawing the trash out of the ice, and the blade settles a few
## degrees onto the ground. Thawed trash goes into the squat hopper behind the cab. The cab is the
## family head: pale shell, dark visor, two eyes. Accent: muted brick red on the blade and the
## hopper band.
##   Mk I  salvage   chipped and faded, the right track guard missing, a door panel off another machine.
##   Mk II restored  repainted, both guards on, an amber beacon on the cab.
##   Mk III modern   clean lacquer, a thin warm light strip along the cab.
##   Mk IV hover     two long low hover skids with a soft warm under-glow instead of tracks.
## Faces -Z, ground at y = 0. Signature motion (animate): blade lowers and its edge heats while
## working, lifts and cools when idle; the rams follow the blade; a few frost chips tumble off it.

const ACCENT := Color(0.62, 0.2, 0.15)
const HEAT := Color(1.0, 0.42, 0.13)
const UNDERGLOW := Color(1.0, 0.6, 0.32)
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

static var _ground_tex: GradientTexture2D


static func build(v: RobotVisual) -> void:
	# RobotVisual.build() frees the old parts but keeps metas: drop ours (a Mk III rebuilt as Mk IV
	# must not slide the freed treads).
	for key: String in ["fp_blade", "fp_heat", "fp_chips", "fp_rams", "fp_treads", "fp_under", "fp_ground"]:
		if v.has_meta(key):
			v.remove_meta(key)
	var lk: String = v.look
	var shell: Material
	var accent: Material
	var trim: Material
	match lk:
		"salvage":
			shell = v._worn(Color(0.79, 0.75, 0.66), 0.82, 0.5, 0.55, 0.35)
			accent = v._worn(Color(0.55, 0.22, 0.16), 0.64, 0.65, 0.55, 0.35)
			trim = v._worn(Color(0.17, 0.17, 0.18), 0.8, 0.5, 0.6, 0.1)
		"restored":
			shell = v._worn(Color(0.86, 0.83, 0.76), 0.96, 0.15, 0.3, 0.0)
			accent = v._worn(ACCENT, 0.95, 0.2, 0.3, 0.0)
			trim = v._worn(Color(0.15, 0.155, 0.17), 0.95, 0.2, 0.3, 0.0)
		"modern":
			shell = v._gloss(Color(0.9, 0.89, 0.86), 0.3, 0.0, 0.5)
			accent = v._gloss(ACCENT, 0.3, 0.0, 0.5)
			trim = v._gloss(Color(0.08, 0.085, 0.095), 0.35, 0.4, 0.3)
		_:
			shell = v._gloss(Color(0.93, 0.92, 0.9), 0.18, 0.1, 0.9)
			accent = v._gloss(Color(0.64, 0.21, 0.16), 0.2, 0.1, 0.9)
			trim = v._gloss(Color(0.06, 0.065, 0.075), 0.15, 0.3, 1.0)
	var mech := StandardMaterial3D.new()   # wheels and running gear: vertex-coloured dark metal
	mech.vertex_color_use_as_albedo = true
	mech.metallic = 0.55
	mech.roughness = 0.7 if lk == "salvage" else 0.5
	var b: Node3D = v._body

	# --- Running gear --------------------------------------------------------------------
	if v.hover:
		_skids(v, b, shell, trim)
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
			treads.append([v._mi(b, run_lugs, rubber, c + Vector3(0, top_y, 0)), -1.0])
			treads.append([v._mi(b, run_lugs, rubber, c - Vector3(0, top_y, 0), Vector3(180, 0, 0)), 1.0])
			v._mi(b, road_mesh, mech, c)
			for zi: float in [-1.0, 1.0]:
				var w := v._node(b, c + Vector3(0, 0, zi * TRACK_L * 0.5))
				w.set_meta("r", TRACK_R)
				v._mi(w, _drive_mesh(zi > 0.0), mech, Vector3.ZERO)
				v._wheels.append(w)
			# Track guard: a fender over the top run with a front lip and a short side skirt.
			# Mk I has lost the right one (the camera side), showing the running gear.
			if not (lk == "salvage" and s > 0.0):
				v._mi(b, _guard_mesh(s), shell, Vector3(TRACK_X * s, 0, 0))

	# --- Hull ----------------------------------------------------------------------------
	v._mi(b, _rb(Vector3(0.58, 0.34, 0.92), 0.06, 2), shell, Vector3(0, 0.31, 0.03))
	var tp: Array = [
		_p(ProcMesh.box(Vector3(0.5, 0.08, 0.8)), Vector3(0, 0.12, 0.03)),                  # under-chassis
		_p(ProcMesh.box(Vector3(0.46, 0.12, 0.02)), Vector3(0, 0.24, -0.437)),             # front mount plate
		_p(_cy(0.035, 0.045, 0.04, 10), Vector3(0, 0.495, -0.16)),                      # neck
		_p(_cy(0.018, 0.018, 0.44, 8), Vector3(0, 0.695, 0.445), Vector3(0, 0, 90)),  # hopper hinge
	]
	for s2: float in [-1.0, 1.0]:
		tp.append(_p(ProcMesh.box(Vector3(0.05, 0.09, 0.1)), Vector3(0.22 * s2, 0.17, -0.4)))   # arm brackets
		tp.append(_p(ProcMesh.box(Vector3(0.05, 0.05, 0.04)), Vector3(0.16 * s2, 0.4, -0.45)))  # ram brackets
		tp.append(_p(ProcMesh.box(Vector3(0.06, 0.03, 0.02)), Vector3(0.19 * s2, 0.31, 0.493)))  # tail lamp housings
		if v.hover:
			for z2: float in [-0.3, 0.3]:
				tp.append(_p(ProcMesh.box(Vector3(0.12, 0.06, 0.08)), Vector3(0.31 * s2, 0.19, z2)))  # skid struts
	v._mi(b, ProcMesh.merge(tp), trim, Vector3.ZERO)
	# Tail lamps: small warm reds at the back, under the hopper.
	var tl: Array = []
	for s3: float in [-1.0, 1.0]:
		tl.append(_p(ProcMesh.box(Vector3(0.045, 0.018, 0.01)), Vector3(0.19 * s3, 0.31, 0.505)))
	v._mi(b, ProcMesh.merge(tl), Mats.lamp(Color(0.9, 0.22, 0.12), 0.8), Vector3.ZERO)

	# --- Hopper behind the cab -----------------------------------------------------------
	var hc := Vector3(0, 0.58, 0.245)
	v._mi(b, _rb(Vector3(0.56, 0.22, 0.4), 0.04, 2), shell, hc)
	v._mi(b, _rb(Vector3(0.578, 0.06, 0.418), 0.02, 1), accent, hc + Vector3(0, 0.02, 0))
	v._mi(b, ProcMesh.box(Vector3(0.47, 0.01, 0.31)), v._gloss(Color(0.035, 0.035, 0.04), 0.9, 0.0, 0.0), hc + Vector3(0, 0.106, 0))
	# A raised lip round the opening, so the dark floor reads as a recess and not a lid.
	var lip: Array = []
	for sz: float in [-1.0, 1.0]:
		lip.append(_p(ProcMesh.box(Vector3(0.5, 0.03, 0.025)), hc + Vector3(0, 0.12, 0.1675 * sz)))
		lip.append(_p(ProcMesh.box(Vector3(0.025, 0.03, 0.36)), hc + Vector3(0.2375 * sz, 0.12, 0)))
	v._mi(b, ProcMesh.merge(lip), shell, Vector3.ZERO)
	v.hopper_point = hc + Vector3(0, 0.12, 0)
	var sx: float = 0.2815
	if lk == "salvage":
		# The hopper's right side panel came off another machine: olive, no red band, bolted on.
		var patch: Material = v._worn(Color(0.45, 0.47, 0.37), 0.7, 0.6, 0.7, 0.3)
		v._mi(b, _rb(Vector3(0.02, 0.17, 0.32), 0.008, 1), patch, hc + Vector3(0.285, -0.005, 0.0))
		sx = 0.296
	v._stencil(b, "FP-%d" % (1 if lk == "salvage" else 2 if lk == "restored" else 3 if lk == "modern" else 4),
		hc + Vector3(sx, -0.055, 0.0), Vector3(0, 90, 0), 32, Color(0.18, 0.17, 0.16, 0.8))

	# --- Cab / head ----------------------------------------------------------------------
	v._head = v._node(b, Vector3(0, 0.6, -0.2))
	v._mi(v._head, _rb(Vector3(0.36, 0.2, 0.27), 0.07, 2), shell, Vector3.ZERO)
	var visor := Mats.glass(Color(0.015, 0.02, 0.028, 1.0), 0.07)
	visor.clearcoat_enabled = true
	visor.clearcoat = 0.8
	v._mi(v._head, _rb(Vector3(0.29, 0.1, 0.04), 0.03, 1), visor, Vector3(0, -0.005, -0.125))
	var ears: Array = []
	for s4: float in [-1.0, 1.0]:
		ears.append(_p(_cy(0.035, 0.035, 0.03, 10), Vector3(0.185 * s4, 0, 0), Vector3(0, 0, 90)))
	v._mi(v._head, ProcMesh.merge(ears), trim, Vector3.ZERO)
	var eye_col: Color = RobotVisual.AMBER if lk == "salvage" else RobotVisual.WARM if lk in ["restored", "modern"] else Color(1.0, 0.82, 0.55)
	v._eye = v._node(v._head, Vector3(0, -0.005, -0.147))
	v._eye_mat = v._glow(eye_col, 1.3 if lk == "salvage" else 2.6)
	var eyes: Array = []
	for s5: float in [-1.0, 1.0]:
		eyes.append(_p(_cy(0.027, 0.027, 0.01, 12), Vector3(0.068 * s5, 0, 0), Vector3(90, 0, 0)))
	v._mi(v._eye, ProcMesh.merge(eyes), v._eye_mat, Vector3.ZERO)
	if lk in ["restored", "modern"]:
		v._antenna = v._node(v._head, Vector3(0.12, 0.1, 0.07))
		v._beacon(v._antenna, Vector3(0, 0.05, 0), RobotVisual.AMBER, 0.05)
	if lk in ["modern", "hover"]:
		# A thin warm light strip along the cab's flanks and brow.
		var st: Array = []
		for s6: float in [-1.0, 1.0]:
			st.append(_p(ProcMesh.box(Vector3(0.006, 0.01, 0.2)), Vector3(0.181 * s6, -0.055, 0.0)))
		v._mi(v._head, ProcMesh.merge(st), Mats.lamp(Color(1.0, 0.84, 0.6), 1.6), Vector3.ZERO)

	# --- Blade on its push arms ----------------------------------------------------------
	var blade := v._node(b, PIVOT)
	blade.rotation.x = deg_to_rad(BLADE_UP)
	v.set_meta("fp_blade", blade)
	v._mi(blade, _blade_face_mesh(), accent, Vector3.ZERO)
	var fr: Array = []
	for s7: float in [-1.0, 1.0]:
		fr.append(_seg(Vector3(0.22 * s7, 0, -0.02), Vector3(0.3 * s7, -0.02, -0.165), 0.022, 8))  # push arms
		fr.append(_p(ProcMesh.box(Vector3(0.035, 0.22, 0.04)), Vector3(0.3 * s7, 0.0, -0.168)))    # back ribs
		fr.append(_p(ProcMesh.box(Vector3(0.02, 0.29, 0.09)), Vector3(0.505 * s7, 0.0, -0.24)))     # end plates
		fr.append(_p(ProcMesh.box(Vector3(0.04, 0.04, 0.04)), Vector3(0.16 * s7, 0.09, -0.165)))    # ram ears
	fr.append(_p(_cy(0.024, 0.024, 0.62, 8), Vector3(0, 0.0, -0.166), Vector3(0, 0, 90)))  # back tube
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
	v._mi(blade, _cy(0.015, 0.015, 0.98, 8), heat, edge_c, Vector3(0, 0, 90))
	# Frost chips knocked off the blade while it works (hidden at rest).
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color(0.74, 0.8, 0.85)
	ice.roughness = 0.6
	ice.metallic = 0.0
	var chips: Array[Node3D] = []
	for cp: Vector3 in [Vector3(-0.33, -0.1, -0.33), Vector3(0.06, -0.07, -0.31), Vector3(0.38, -0.11, -0.34)]:
		var f := v._floater(blade, cp, 0.025)
		v._mi(f, ProcMesh.box(Vector3(0.024, 0.014, 0.02)), ice, Vector3.ZERO, Vector3(20, randf() * 90.0, 30))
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


## Curved moldboard: six slats along an arc, concave to the front.
static func _blade_face_mesh() -> ArrayMesh:
	var parts: Array = []
	var n: int = 6
	var span: float = BLADE_SPAN * 2.0
	var seg_l: float = deg_to_rad(span / n) * BLADE_R * 1.06
	for i: int in n:
		var deg: float = -BLADE_SPAN + (i + 0.5) * span / n
		parts.append(_p(ProcMesh.box(Vector3(1.0, seg_l, 0.022)), _arc_point(deg), Vector3(-deg, 0, 0)))
	# A folded top lip that throws the snow forward.
	var top: Vector3 = _arc_point(BLADE_SPAN)
	parts.append(_p(ProcMesh.box(Vector3(1.0, 0.022, 0.05)), top + Vector3(0, 0.005, -0.02), Vector3(-15, 0, 0)))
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
	var glow: StandardMaterial3D = Mats.lamp(UNDERGLOW, 1.4)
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
	gm.albedo_color = Color(1.0, 0.62, 0.36, 0.42)
	gm.disable_receive_shadows = true
	v.set_meta("fp_ground", gm)
	for s: float in [-1.0, 1.0]:
		var c := Vector3(TRACK_X * s, 0.17, 0.0)
		v._mi(b, _rb(Vector3(0.2, 0.1, 1.06), 0.045, 2), shell, c)
		v._mi(b, _rb(Vector3(0.205, 0.03, 1.0), 0.012, 1), trim, c + Vector3(0, -0.045, 0))
		v._mi(b, ProcMesh.box(Vector3(0.11, 0.008, 0.84)), glow, c + Vector3(0, -0.062, 0))
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.7, 1.6)
		q.mesh = pm
		q.material_override = gm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = Vector3(TRACK_X * s, 0.012, 0.0)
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
	var blade: Node3D = v.get_meta("fp_blade")
	var load_: float = sin(t * 1.3) * 0.25 + sin(t * 0.47) * 0.15  # the blade riding the ice
	blade.rotation.x = deg_to_rad(lerpf(BLADE_UP + sin(t * 0.6) * 0.3, BLADE_DOWN + load_ * 0.6, e))
	_aim_rams(v)
	var heat: StandardMaterial3D = v.get_meta("fp_heat")
	heat.emission_energy_multiplier = 0.55 * e * (0.93 + 0.07 * sin(t * 1.1))
	heat.albedo_color = Color(0.2, 0.18, 0.17).lerp(Color(0.36, 0.19, 0.12), e)
	for f: Node3D in v.get_meta("fp_chips"):
		f.visible = e > 0.03
		f.scale = Vector3.ONE * maxf(e, 0.001)
		f.rotate_object_local(Vector3(0.3, 1, 0.2).normalized(), delta * 0.9)
	if v.has_meta("fp_treads"):
		var d: float = _lug_pitch()
		var o: float = fposmod(float(v.get_meta("fp_tread_o", 0.0)) + speed * delta, d)
		v.set_meta("fp_tread_o", o)
		for tr: Array in v.get_meta("fp_treads"):
			var mi: MeshInstance3D = tr[0]
			mi.position.z = float(tr[1]) * o
	var b: Node3D = v._body
	if v.hover:
		# Settle the generic hover bob to a slow, heavy float.
		b.position.y = HOVER_LIFT + sin(t * 1.1 + v._seed) * 0.012
		b.rotation.z = sin(t * 0.7 + v._seed) * 0.006
		var under: StandardMaterial3D = v.get_meta("fp_under")
		under.emission_energy_multiplier = 1.4 * (0.92 + 0.08 * sin(t * 1.1 + v._seed)) + e * 0.2
		var gm: StandardMaterial3D = v.get_meta("fp_ground")
		gm.albedo_color.a = 0.42 - (b.position.y - HOVER_LIFT) * 4.0
	else:
		# A low diesel-free hum through the tracks: no hop, no rattle; leans into the blade at work.
		b.position.y = sin(t * 17.0) * 0.0006 * (0.4 + minf(speed, 1.5))
		var pitch: float = -0.012 * e - clampf(speed * 0.006, 0.0, 0.01)
		b.rotation.x = lerpf(b.rotation.x, pitch, clampf(delta * 2.0, 0.0, 1.0))


## Rounded box with outward winding. ProcMesh.rounded_box already winds clockwise from outside
## ([world2]); RobotVisual._rbox flips it again, which renders the far walls only.
static var _rb_cache: Dictionary = {}


static func _rb(size: Vector3, radius: float, seg: int = 2) -> ArrayMesh:
	var key: String = "%s|%.4f|%d" % [size, radius, seg]
	if not _rb_cache.has(key):
		_rb_cache[key] = ProcMesh.rounded_box(size, radius, seg)
	return _rb_cache[key]


## ProcMesh.cyl with a single side band (rings 0): a third fewer triangles.
static func _cy(r_top: float, r_bot: float, h: float, segs: int = 8) -> CylinderMesh:
	var m: CylinderMesh = ProcMesh.cyl(r_top, r_bot, h, segs)
	m.rings = 0
	return m
