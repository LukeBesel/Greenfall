extends RefCounted
## [planets] Sand Sifter (Ochre): a slate-blue desert sifter on four fat balloon tyres, pale
## sand-white fenders and panels, dark mechanics. A low lip skims the dune face, an elevator in the
## nose lifts the sand into a long drum screen at the back, the drum turns and the sand trickles back
## out through the mesh; what stays behind (the trash) lands in the small pale hopper on top. The
## family head (big visor, periwinkle crescent eyes) sits in the driver's seat under a pale sun brim.
## Mk I salvage: sun-faded, chipped, a patched tyre, a dented hoop, a scavenged slate brim bolted on
## askew. Mk II restored: repainted. Mk III modern: clean lacquer, a thin periwinkle line along the
## hood. Mk IV hover: four flat thruster pods, warm cores with a periwinkle edge, a warm pool below.
## Signature motion: the drum turns slowly around its long axis, faster while working, with a fine
## trickle of sand falling under it and the sand bed inside riding up the wall.

const SLATE := Color(0.25, 0.38, 0.55)
const SAND := Color(0.78, 0.62, 0.4)
const PALE := Color(0.9, 0.86, 0.78)
const EYE := Color(0.55, 0.66, 1.0)
const HEAD_W: float = 0.54
const DRUM_C := Vector3(0, 0.49, 0.34)
const DRUM_R: float = 0.225
const DRUM_L: float = 0.58
const TYRE_R: float = 0.18
const WHEEL_X: float = 0.355
const WHEEL_Z: float = 0.4
## Personality: the idle drum turn and the hello (seconds).
const QUIRK_S: float = 1.9
const HELLO_S: float = 1.0

static var _grid_tex: ImageTexture
static var _streak_tex: ImageTexture


static func build(v: RobotVisual) -> void:
	var lift: float = 0.14 if v.hover else 0.0
	var up := Vector3(0, lift, 0)
	var body: Material  # role colour: most of the robot
	var pale: Material  # sand-white panels
	var dark: Material
	var steel: Material = Mats.metal("steel")
	var tyre: Material
	var hub: Material
	var blade: Material
	var mesh_col: Color
	match v.look:
		"salvage":
			body = v._worn(SLATE.lightened(0.1), 0.76, 0.14, 0.4, 0.45)
			pale = v._worn(PALE.darkened(0.04), 0.8, 0.12, 0.42, 0.3)
			dark = v._worn(Color(0.2, 0.19, 0.18), 0.7, 0.45, 0.5, 0.1)
			tyre = Mats.rubber(Color(0.2, 0.185, 0.165))
			hub = dark
			blade = v._worn(Color(0.5, 0.49, 0.46), 0.55, 0.5, 0.4, 0.1)
			mesh_col = Color(0.36, 0.34, 0.31, 1.0)
		"restored":
			body = v._worn(SLATE.lightened(0.04), 0.97, 0.08, 0.2, 0.0)
			pale = v._worn(PALE, 0.97, 0.08, 0.2, 0.0)
			dark = v._worn(Color(0.14, 0.145, 0.155), 0.95, 0.2, 0.4, 0.0)
			tyre = Mats.rubber(Color(0.11, 0.105, 0.1))
			hub = pale
			blade = v._gloss(Color(0.5, 0.51, 0.52), 0.4, 0.7, 0.0)
			mesh_col = Color(0.26, 0.27, 0.29, 1.0)
		"modern":
			body = v._gloss(SLATE, 0.3, 0.1, 0.6)
			pale = v._gloss(PALE.lightened(0.05), 0.32, 0.0, 0.5)
			dark = v._gloss(Color(0.08, 0.085, 0.095), 0.4, 0.4, 0.2)
			tyre = Mats.rubber(Color(0.09, 0.09, 0.095))
			hub = pale
			blade = v._gloss(Color(0.55, 0.56, 0.58), 0.3, 0.75, 0.2)
			mesh_col = Color(0.22, 0.23, 0.25, 1.0)
		_:
			body = v._gloss(SLATE.lightened(0.04), 0.2, 0.15, 1.0)
			pale = v._gloss(PALE.lightened(0.08), 0.16, 0.1, 1.0)
			dark = v._gloss(Color(0.06, 0.065, 0.075), 0.2, 0.3, 0.8)
			tyre = dark
			hub = pale
			blade = v._gloss(Color(0.58, 0.59, 0.61), 0.25, 0.75, 0.4)
			mesh_col = Color(0.2, 0.21, 0.23, 1.0)
	v.theme_paint(body, pale)
	var body_p: Array = []
	var pale_p: Array = []
	var dark_p: Array = []
	var steel_p: Array = []
	var lip_p: Array = []

	# --- Running gear: balloon tyres (or hover pods) on two side rails and two axles.
	for sx: float in [-1.0, 1.0]:
		dark_p.append(ProcMesh.part(ProcMesh.box(Vector3(0.05, 0.07, 1.2)), ProcMesh.xf(Vector3(sx * 0.2, 0.22, 0.05) + up)))
	if v.hover:
		# Squat thruster pods: a role-colour shroud flaring to a dark rim, a warm core underneath
		# fading out to a periwinkle edge ring. A soft warm light pools on the ground below.
		var core: Material = v._glow(Color(1.0, 0.76, 0.5), 1.4)
		var edge: Material = v._glow(EYE.lerp(Color(1.0, 0.8, 0.6), 0.25), 1.1)
		var core_p: Array = []
		var edge_p: Array = []
		for sz: float in [-1.0, 1.0]:
			for sx2: float in [-1.0, 1.0]:
				var pc := Vector3(sx2 * 0.36, 0.18, sz * WHEEL_Z) + up
				body_p.append(ProcMesh.part(ProcMesh.cyl(0.128, 0.128, 0.06, 16), ProcMesh.xf(pc + Vector3(0, 0.012, 0))))
				pale_p.append(ProcMesh.part(ProcMesh.cyl(0.1, 0.122, 0.012, 16), ProcMesh.xf(pc + Vector3(0, 0.048, 0))))
				dark_p.append(ProcMesh.part(ProcMesh.cyl(0.13, 0.118, 0.03, 16), ProcMesh.xf(pc + Vector3(0, -0.033, 0))))
				dark_p.append(_rodp(pc + Vector3(-sx2 * 0.1, 0.01, 0), Vector3(sx2 * 0.2, 0.22, sz * WHEEL_Z) + up, 0.028))
				core_p.append(ProcMesh.part(ProcMesh.cyl(0.09, 0.09, 0.01, 16), ProcMesh.xf(pc + Vector3(0, -0.046, 0))))
				edge_p.append(ProcMesh.part(ProcMesh.torus(0.104, 0.12, 16, 4), ProcMesh.xf(pc + Vector3(0, -0.05, 0))))
		v._mi(v._body, ProcMesh.merge(core_p), core, Vector3.ZERO)
		v._mi(v._body, ProcMesh.merge(edge_p), edge, Vector3.ZERO)
		var pool := OmniLight3D.new()
		pool.light_color = Color(1.0, 0.78, 0.6)
		pool.light_energy = 0.7
		pool.omni_range = 0.9
		pool.shadow_enabled = false
		pool.position = Vector3(0, 0.16, 0)
		v._body.add_child(pool)
	else:
		for sz2: float in [-1.0, 1.0]:
			dark_p.append(_rodp(Vector3(-WHEEL_X, TYRE_R, sz2 * WHEEL_Z), Vector3(WHEEL_X, TYRE_R, sz2 * WHEEL_Z), 0.022))
			for sx3: float in [-1.0, 1.0]:
				var w := _balloon(v, Vector3(sx3 * WHEEL_X, TYRE_R, sz2 * WHEEL_Z), tyre, hub, dark)
				if v.look == "salvage" and sx3 > 0.0 and sz2 < 0.0:
					# A vulcanised patch on the front right tyre, turning with it.
					v._mi(w, v._rbox(Vector3(0.13, 0.012, 0.075), 0.005, 1), Mats.rubber(Color(0.3, 0.27, 0.23)), Vector3(0, TYRE_R - 0.004, -0.01), Vector3(8, 0, 0))
				# Fender arc over each tyre: a sand guard in the pale panel colour.
				_arc(pale_p, Vector3(sx3 * WHEEL_X, TYRE_R, sz2 * WHEEL_Z), TYRE_R + 0.04, 0.27, deg_to_rad(36.0), deg_to_rad(144.0), 7, 0.022)

	# --- Nose: the role-colour hood over the elevator, a pale front panel, a dark throat, the lip.
	# The nose leans forward into the lip (a shear: the hood falls 12 cm over its length).
	var lean := Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0.18, 1))
	body_p.append(ProcMesh.part(v._rbox(Vector3(0.44, 0.3, 0.64), 0.08, 2), Transform3D(lean, Vector3(0, 0.39, -0.31) + up)))
	# Pale side panels (the two-tone band along the hood flanks).
	for sxp: float in [-1.0, 1.0]:
		pale_p.append(ProcMesh.part(v._rbox(Vector3(0.02, 0.12, 0.46), 0.008, 1), Transform3D(lean, Vector3(sxp * 0.217, 0.37, -0.3) + up)))
	pale_p.append(ProcMesh.part(v._rbox(Vector3(0.3, 0.13, 0.03), 0.02, 1), ProcMesh.xf(Vector3(0, 0.34, -0.635) + up, Vector3(-8, 0, 0))))
	dark_p.append(ProcMesh.part(ProcMesh.box(Vector3(0.36, 0.06, 0.08)), ProcMesh.xf(Vector3(0, 0.2, -0.6) + up)))
	lip_p.append(ProcMesh.part(ProcMesh.box(Vector3(0.78, 0.01, 0.12)), ProcMesh.xf(Vector3(0, 0.105, -0.68) + up, Vector3(-22, 0, 0))))
	for sx4: float in [-1.0, 1.0]:
		body_p.append(ProcMesh.part(v._rbox(Vector3(0.024, 0.07, 0.15), 0.008, 1), ProcMesh.xf(Vector3(sx4 * 0.39, 0.13, -0.67) + up, Vector3(-22, 0, 0))))
	steel_p.append(ProcMesh.part(ProcMesh.box(Vector3(0.78, 0.008, 0.02)), ProcMesh.xf(Vector3(0, 0.084, -0.737) + up, Vector3(-22, 0, 0))))

	# --- Hopper on top, between the head and the drum: where the sifted trash lands.
	var hop := Vector3(0, 0.6, -0.08) + up
	pale_p.append(ProcMesh.part(v._rbox(Vector3(0.38, 0.16, 0.2), 0.03, 2), ProcMesh.xf(hop)))
	dark_p.append(ProcMesh.part(ProcMesh.box(Vector3(0.32, 0.01, 0.15)), ProcMesh.xf(hop + Vector3(0, 0.077, 0))))
	v.hopper_point = hop + Vector3(0, 0.09, 0)

	# --- Drum frame (role colour): a collar where the drum meets the nose, an A-frame and hub at the back.
	var dc: Vector3 = DRUM_C + up
	var z_back: float = dc.z + DRUM_L * 0.5 + 0.03
	body_p.append(ProcMesh.part(ProcMesh.cyl(DRUM_R + 0.035, DRUM_R + 0.035, 0.07, 16), ProcMesh.xf(Vector3(dc.x, dc.y, dc.z - DRUM_L * 0.5 - 0.005), Vector3(90, 0, 0))))
	pale_p.append(ProcMesh.part(ProcMesh.cyl(DRUM_R + 0.012, DRUM_R + 0.012, 0.02, 16), ProcMesh.xf(Vector3(dc.x, dc.y, dc.z - DRUM_L * 0.5 + 0.04), Vector3(90, 0, 0))))
	for sx5: float in [-1.0, 1.0]:
		body_p.append(_rodp(Vector3(sx5 * 0.2, 0.22, z_back) + up, Vector3(sx5 * 0.035, dc.y, z_back), 0.022))
	body_p.append(_rodp(Vector3(-0.2, 0.25, z_back) + up, Vector3(0.2, 0.25, z_back) + up, 0.018))
	dark_p.append(ProcMesh.part(ProcMesh.cyl(0.05, 0.05, 0.07, 12), ProcMesh.xf(Vector3(0, dc.y, z_back), Vector3(90, 0, 0))))
	# Drive: a small motor on the frame, its belt round the rear hoop.
	dark_p.append(ProcMesh.part(ProcMesh.cyl(0.04, 0.04, 0.1, 10), ProcMesh.xf(Vector3(0.2, dc.y - 0.2, z_back - 0.02), Vector3(90, 0, 0))))

	# --- The drum: a turning screen of mesh with hoops and slats.
	var drum := v._node(v._body, dc)
	var grid := CylinderMesh.new()
	grid.top_radius = DRUM_R
	grid.bottom_radius = DRUM_R
	grid.height = DRUM_L
	grid.radial_segments = 16
	grid.rings = 1
	grid.cap_top = false
	grid.cap_bottom = false
	var gm := v._mi(drum, grid, _mesh_mat(mesh_col), Vector3.ZERO, Vector3(90, 0, 0))
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cage: Array = []
	# Two broad painted ribs opposite one another make the speed readable from above.
	# The cream end marks, spokes and dented retention hoop all share the cage draw.
	var graphite := Color("#695a48") if v.look == "salvage" else Color("#40494e")
	var ochre := Color("#c58439") if v.look == "salvage" else Color("#e7a439")
	for i: int in 3:
		var hz: float = (float(i) - 1.0) * (DRUM_L * 0.5 - 0.02)
		var scl := Vector3.ONE
		var rot := Vector3(90, 0, 0)
		var off := Vector3.ZERO
		if v.look == "salvage" and i == 1:
			scl = Vector3(1.04, 1.0, 0.8)  # the dented middle hoop: flattened on one side, skewed
			rot = Vector3(90, 0, 16)
			off = Vector3(0.0, -0.02, 0.025)
		cage.append(ProcMesh.part(ProcMesh.torus(DRUM_R - 0.004, DRUM_R + 0.026, 20, 4), ProcMesh.xf(Vector3(0, 0, hz) + off, rot, scl), ochre if i == 1 else graphite))
	for k: int in 6:
		var a: float = float(k) * TAU / 6.0
		var rib := Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * (DRUM_R + 0.004))
		var marked := k % 3 == 0
		cage.append(ProcMesh.part(ProcMesh.box(Vector3(0.018, 0.054 if marked else 0.034, DRUM_L - 0.03)), rib, ochre if marked else graphite))
		if marked:
			cage.append(ProcMesh.part(ProcMesh.box(Vector3(0.009, 0.054, 0.068)), rib.translated_local(Vector3(0.01, 0, 0.16)), Color("#fff1ca")))
	for k2: int in 3:
		var a2: float = float(k2) * TAU / 3.0 + 0.5
		var spoke := _rodp(Vector3(0, 0, DRUM_L * 0.5 - 0.02), Vector3(cos(a2), sin(a2), 0) * DRUM_R + Vector3(0, 0, DRUM_L * 0.5 - 0.02), 0.012, 6)
		spoke["color"] = graphite
		cage.append(spoke)
	cage.append(ProcMesh.part(ProcMesh.cyl(0.035, 0.035, 0.08, 10), ProcMesh.xf(Vector3(0, 0, DRUM_L * 0.5), Vector3(90, 0, 0)), graphite))
	var cage_mat := v._gloss(Color.WHITE, 0.43, 0.42, 0.2)
	cage_mat.vertex_color_use_as_albedo = true
	cage_mat.vertex_color_is_srgb = true
	v._mi(drum, ProcMesh.merge(cage), cage_mat, Vector3.ZERO).name = "SieveCage"
	# Sand riding in the drum (does not turn; it leans up the wall while the drum works).
	var bed := v._node(v._body, dc)
	var sand_mat := StandardMaterial3D.new()
	sand_mat.albedo_color = SAND.darkened(0.08)
	sand_mat.roughness = 1.0
	v._mi(bed, ProcMesh.cyl(DRUM_R - 0.03, DRUM_R - 0.03, DRUM_L - 0.06, 12), sand_mat, Vector3(0, -0.15, 0), Vector3(90, 0, 0), Vector3(1, 1, 0.3))
	# Trickle of sand falling out through the screen while working.
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tmat.albedo_color = Color(SAND.r * 0.92, SAND.g * 0.9, SAND.b * 0.85, 0.0)
	tmat.albedo_texture = _streak()
	tmat.uv1_scale = Vector3(2, 1, 1)
	var top_y: float = dc.y - DRUM_R + 0.01
	var trickles: Array[Node3D] = []
	for tz: Vector2 in [Vector2(0.05, -0.13), Vector2(-0.06, 0.12)]:
		var tm := ProcMesh.cyl(0.03, 0.055, top_y, 8)
		tm.cap_top = false
		tm.cap_bottom = false
		var t := v._mi(v._body, tm, tmat, Vector3(tz.x, top_y * 0.5, dc.z + tz.y))
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.visible = false
		trickles.append(t)

	# --- The family head, big and round, in the driver's seat over the nose, watching the lip.
	# A pale sun brim rides over the visor (Mk I's is a scavenged slate panel, bolted on askew).
	var hw: float = HEAD_W
	var head_pos := Vector3(0, 0.79, -0.41) + up
	dark_p.append(_rodp(Vector3(0, 0.5, -0.38) + up, head_pos + Vector3(0, -0.1, 0.02), 0.045, 10))
	var mk1: bool = v.look == "salvage"
	var head: Node3D = PlanetRobots.face(v, v._body, head_pos, hw, body, dark, EYE, {"squash": 0.78, "tip": pale, "energy": 0.85})
	var brim_mat: Material = v._worn(SLATE.darkened(0.12), 0.8, 0.25, 0.45, 0.3) if mk1 else pale
	v._mi(head, v._rbox(Vector3(hw * 0.86, 0.018, hw * 0.34), 0.008, 1), brim_mat, Vector3(0, hw * 0.3, -hw * 0.36), Vector3(-12, 0, 4.0 if mk1 else 0.0))
	if mk1:
		# Two bolt heads holding the scavenged brim on.
		for bx: float in [-0.13, 0.13]:
			steel_p.append(ProcMesh.part(ProcMesh.cyl(0.01, 0.01, 0.008, 6), ProcMesh.xf(head_pos + Vector3(bx, hw * 0.3 + 0.012 + bx * 0.07, -hw * 0.28))))

	# --- Light strip (Mk III / IV): a thin periwinkle line along the hood's pale band.
	if v.look in ["modern", "hover"]:
		var strip: Array = []
		for sx6: float in [-1.0, 1.0]:
			strip.append(ProcMesh.part(ProcMesh.box(Vector3(0.006, 0.01, 0.42)), Transform3D(lean, Vector3(sx6 * 0.229, 0.44, -0.3) + up)))
		v._mi(v._body, ProcMesh.merge(strip), v._glow(EYE, 1.6), Vector3.ZERO)
	if v.look in ["salvage", "restored"]:
		v._stencil(v._body, "SFT-%d" % (1 if v.look == "salvage" else 2), Vector3(0.229, 0.37, -0.3) + up, Vector3(0, 90, 0), 26, Color(0.22, 0.24, 0.28, 0.85))

	v._mi(v._body, ProcMesh.merge(body_p), body, Vector3.ZERO)
	v._mi(v._body, ProcMesh.merge(pale_p), pale, Vector3.ZERO)
	v._mi(v._body, ProcMesh.merge(dark_p), dark, Vector3.ZERO)
	v._mi(v._body, ProcMesh.merge(steel_p), steel, Vector3.ZERO)
	v._mi(v._body, ProcMesh.merge(lip_p), blade, Vector3.ZERO)

	v.emitter_point = Vector3(0, 0.12, -0.76) + up
	v.nozzle_point = v.emitter_point
	v.fork_point = Vector3(0, 0.3, -0.8) + up
	v.back_point = Vector3(0, 0.5, z_back + 0.05)
	v._body.set_meta("sf_drum", drum)
	v._body.set_meta("sf_bed", bed)
	v._body.set_meta("sf_trickles", trickles)
	v._body.set_meta("sf_tmat", tmat)
	v._body.set_meta("sf_rate", 0.4)
	v._body.set_meta("sf_sand", 0.0)


static func animate(v: RobotVisual, speed: float, working: bool, delta: float) -> void:
	if v._body == null or not v._body.has_meta("sf_drum"):
		return
	var b: Node3D = v._body
	# The hovering hull gets a fresh roll each frame. On wheels, undo our previous lean.
	if not v.hover:
		b.rotation.z -= float(b.get_meta("sf_qroll", 0.0))
	# Personality. Quirk: the head looks back over its shoulder, the drum gives a quick half turn
	# (the hull rocks against it), a little puff of sand drops out and the head tips to watch it.
	# Hello: the drum ticks round a notch.
	var q: Vector2 = _quirk(v, speed, working, delta, QUIRK_S)
	var u: float = q.x
	var hl: float = _hello(v, speed, working, delta, HELLO_S)
	var side: float = 1.0 if _h01(7.0, v._seed) > 0.5 else -1.0
	var look: float = _env(u, 0.0, 0.2, 0.8, 1.0) * q.y
	var tip: float = _env(u, 0.34, 0.48, 0.7, 0.9) * q.y
	_head_bias(v, -0.2 * look - 0.12 * tip, side * 1.0 * look, delta)
	if v._head != null:
		var rz0: float = float(v._head.get_meta("rz0", v._head.rotation.z))
		v._head.set_meta("rz0", rz0)
		v._head.rotation.z = rz0 + side * 0.17 * tip
	# The extra drum turn is put on as a change, so it stays turned when the quirk ends.
	var extra: float = -1.0
	if u >= 0.0:
		var settle: float = sin(clampf((u - 0.46) / 0.16, 0.0, 1.0) * PI) * 0.07
		extra = PI * smoothstep(0.14, 0.46, u) + settle
	elif hl >= 0.0:
		extra = PI / 5.0 * smoothstep(0.12, 0.34, hl) + sin(clampf((hl - 0.34) / 0.2, 0.0, 1.0) * PI) * 0.04
	var prev: float = float(b.get_meta("sf_qdrum", 0.0))
	var push: float = 0.0
	if extra >= 0.0:
		push = extra - prev
		b.set_meta("sf_qdrum", extra)
	else:
		b.set_meta("sf_qdrum", 0.0)
	var drum: Node3D = b.get_meta("sf_drum")
	var rate: float = float(b.get_meta("sf_rate"))
	var target: float = 2.2 if working else 0.35 + minf(speed, 1.5) * 0.25
	rate = lerpf(rate, target, clampf(delta * 0.8, 0.0, 1.0))
	b.set_meta("sf_rate", rate)
	drum.rotation.z = fmod(drum.rotation.z + rate * delta + push, TAU)
	# The hull rocks against the drum as it speeds up and slows down.
	var roll: float = -0.013 * sin(clampf((u - 0.14) / 0.34, 0.0, 1.0) * TAU) * q.y if u >= 0.0 else 0.0
	if not Settings.reduced_motion:
		roll -= clampf((target - rate) * 0.021, -0.035, 0.035)
	b.rotation.z += roll
	b.set_meta("sf_qroll", roll)
	var puff: float = _env(u, 0.3, 0.38, 0.5, 0.74) * q.y
	var sand: float = move_toward(float(v._body.get_meta("sf_sand")), 1.0 if working else 0.0, delta * 0.9)
	v._body.set_meta("sf_sand", sand)
	var bed: Node3D = v._body.get_meta("sf_bed")
	bed.rotation.z = lerpf(bed.rotation.z, rate * 0.16, clampf(delta * 2.0, 0.0, 1.0))
	var tmat: StandardMaterial3D = v._body.get_meta("sf_tmat")
	tmat.albedo_color.a = maxf(0.55 * sand, 0.95 * puff)
	tmat.uv1_offset.y = fmod(tmat.uv1_offset.y - delta * (0.9 + 1.6 * puff), 1.0)
	# The puff drops out of the screen: the streaks grow down from the drum, then thin away.
	var reach: float = 1.0 if sand > 0.02 else smoothstep(0.3, 0.44, u)
	for t: Node3D in v._body.get_meta("sf_trickles"):
		t.visible = sand > 0.02 or puff > 0.02
		if not t.has_meta("y0"):
			t.set_meta("y0", t.position.y)
		var y0: float = float(t.get_meta("y0"))
		t.scale = Vector3(1.0 + 0.9 * puff, maxf(reach, 0.02), 1.0 + 0.9 * puff)
		t.position.y = y0 * (2.0 - t.scale.y)


## A fat low-pressure tyre: a torus bulged wide, a pale hub with a dark bar so the turn reads.
static func _balloon(v: RobotVisual, pos: Vector3, tyre: Material, hub: Material, dark: Material) -> Node3D:
	var n := v._node(v._body, pos)
	n.set_meta("r", TYRE_R)
	v._mi(n, ProcMesh.torus(0.06, TYRE_R, 16, 8), tyre, Vector3.ZERO, Vector3(0, 0, 90), Vector3(1.0, 2.0, 1.0))
	v._mi(n, ProcMesh.cyl(0.072, 0.072, 0.2, 12), hub, Vector3.ZERO, Vector3(0, 0, 90))
	v._mi(n, ProcMesh.box(Vector3(0.205, 0.1, 0.022)), dark, Vector3.ZERO)
	v._wheels.append(n)
	return n


## Arc of box segments in the YZ plane around c (angles from +Z towards +Y), for fenders.
static func _arc(parts: Array, c: Vector3, r: float, w: float, a0: float, a1: float, n: int, th: float) -> void:
	for i: int in n:
		var t0: float = lerpf(a0, a1, float(i) / n)
		var t1: float = lerpf(a0, a1, float(i + 1) / n)
		var tm: float = (t0 + t1) * 0.5
		var seg: float = 2.0 * r * sin((t1 - t0) * 0.5) * 1.06
		var p: Vector3 = c + Vector3(0, sin(tm), cos(tm)) * r
		parts.append(ProcMesh.part(ProcMesh.box(Vector3(w, th, seg)), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - tm), p)))


static func _rodp(a: Vector3, b: Vector3, r: float, segs: int = 8) -> Dictionary:
	var d: Vector3 = b - a
	var l: float = maxf(d.length(), 0.001)
	var y: Vector3 = d / l
	var ref: Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x: Vector3 = y.cross(ref).normalized()
	var z: Vector3 = x.cross(y)
	return ProcMesh.part(ProcMesh.cyl(r, r, l, segs), Transform3D(Basis(x, y, z), (a + b) * 0.5))


## Woven screen: opaque wires on a faint tint, double-sided so the far wall shows through.
static func _mesh_mat(col: Color) -> StandardMaterial3D:
	if _grid_tex == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y: int in 16:
			for x: int in 16:
				var wire: bool = x < 3 or y < 3
				img.set_pixel(x, y, Color(1, 1, 1, 1.0) if wire else Color(1, 1, 1, 0.1))
		img.generate_mipmaps()
		_grid_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = _grid_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.metallic = 0.5
	m.roughness = 0.55
	m.uv1_scale = Vector3(26, 10, 1)
	return m


## Falling-grain streaks: broken vertical dashes, scrolled down in animate().
static func _streak() -> ImageTexture:
	if _streak_tex == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var img := Image.create(16, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 0))
		for x: int in 16:
			var y: int = rng.randi_range(0, 63)
			while y < 128:
				var len_: int = rng.randi_range(3, 9)
				for k: int in len_:
					img.set_pixel(x, (y + k) % 64, Color(1, 1, 1, rng.randf_range(0.5, 1.0)))
				y += len_ + rng.randi_range(4, 14)
		img.generate_mipmaps()
		_streak_tex = ImageTexture.create_from_image(img)
	return _streak_tex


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
