extends RefCounted
## [planets] Sand Sifter (Ochre): a desert sifter on four fat balloon tyres. A low wide lip skims
## the dune face, an elevator in the pale nose lifts the sand into a long drum screen at the back,
## the drum turns and the sand trickles back out through the mesh; what stays behind (the trash)
## is carried forward into the small slate hopper on top. A head with a sun brim rides up front.
## Mk I salvage: sun-faded, sand-scoured, a patched tyre, a dented hoop. Mk II restored: repainted.
## Mk III modern: clean lacquer, a thin warm light strip. Mk IV hover: four squat warm-lit pods.
## Signature motion: the drum turns slowly around its long axis, faster while working, with a fine
## trickle of sand falling under it and the sand bed inside riding up the wall.

const SLATE := Color(0.25, 0.38, 0.55)
const SAND := Color(0.78, 0.62, 0.4)
const DRUM_C := Vector3(0, 0.49, 0.34)
const DRUM_R: float = 0.225
const DRUM_L: float = 0.58
const TYRE_R: float = 0.18
const WHEEL_X: float = 0.355
const WHEEL_Z: float = 0.4

static var _grid_tex: ImageTexture
static var _streak_tex: ImageTexture


static func build(v: RobotVisual) -> void:
	var lift: float = 0.14 if v.hover else 0.0
	var up := Vector3(0, lift, 0)
	var shell: Material
	var accent: Material
	var dark: Material
	var steel: Material = Mats.metal("steel")
	var tyre: Material
	var hub: Material
	var visor: Material
	var eye_col: Color
	var mesh_col: Color
	match v.look:
		"salvage":
			shell = v._worn(Color(0.82, 0.78, 0.7), 0.93, 0.12, 0.35, 0.4)
			accent = v._worn(Color(0.4, 0.48, 0.56), 0.8, 0.3, 0.5, 0.45)
			dark = v._worn(Color(0.2, 0.19, 0.18), 0.7, 0.45, 0.6, 0.1)
			tyre = Mats.rubber(Color(0.2, 0.185, 0.165))
			hub = dark
			visor = v._gloss(Color(0.06, 0.055, 0.05), 0.5, 0.2, 0.0)
			eye_col = RobotVisual.AMBER
			mesh_col = Color(0.36, 0.34, 0.31, 1.0)
		"restored":
			shell = v._worn(Color(0.89, 0.87, 0.82), 0.96, 0.1, 0.3, 0.0)
			accent = v._worn(SLATE, 0.95, 0.12, 0.3, 0.0)
			dark = v._worn(Color(0.14, 0.145, 0.155), 0.95, 0.2, 0.45, 0.0)
			tyre = Mats.rubber(Color(0.11, 0.105, 0.1))
			hub = shell
			visor = v._gloss(Color(0.03, 0.035, 0.04), 0.15, 0.3, 0.6)
			eye_col = RobotVisual.WARM
			mesh_col = Color(0.26, 0.27, 0.29, 1.0)
		"modern":
			shell = v._gloss(Color(0.94, 0.93, 0.9), 0.32, 0.0, 0.5)
			accent = v._gloss(SLATE, 0.3, 0.1, 0.6)
			dark = v._gloss(Color(0.08, 0.085, 0.095), 0.4, 0.4, 0.2)
			tyre = Mats.rubber(Color(0.09, 0.09, 0.095))
			hub = shell
			visor = v._gloss(Color(0.02, 0.025, 0.03), 0.06, 0.3, 1.0)
			eye_col = Color(1.0, 0.82, 0.55)
			mesh_col = Color(0.22, 0.23, 0.25, 1.0)
		_:
			shell = v._gloss(Color(0.95, 0.94, 0.92), 0.16, 0.1, 1.0)
			accent = v._gloss(SLATE.lightened(0.04), 0.2, 0.15, 1.0)
			dark = v._gloss(Color(0.06, 0.065, 0.075), 0.2, 0.3, 0.8)
			tyre = dark
			hub = shell
			visor = v._gloss(Color(0.02, 0.025, 0.03), 0.05, 0.3, 1.0)
			eye_col = RobotVisual.WARM
			mesh_col = Color(0.2, 0.21, 0.23, 1.0)
	var shell_p: Array = []
	var accent_p: Array = []
	var dark_p: Array = []
	var steel_p: Array = []
	var lip_p: Array = []

	# --- Running gear: balloon tyres (or hover pods) on two side rails and two axles.
	for sx: float in [-1.0, 1.0]:
		dark_p.append(ProcMesh.part(ProcMesh.box(Vector3(0.05, 0.07, 1.2)), ProcMesh.xf(Vector3(sx * 0.2, 0.22, 0.05) + up)))
	if v.hover:
		var pod_glow: Material = v._glow(Color(1.0, 0.64, 0.32), 1.3)
		var glow_p: Array = []
		for sz: float in [-1.0, 1.0]:
			for sx2: float in [-1.0, 1.0]:
				var pc := Vector3(sx2 * 0.33, 0.19, sz * WHEEL_Z) + up
				shell_p.append(ProcMesh.part(ProcMesh.sphere(0.13, 12, 6), ProcMesh.xf(pc, Vector3.ZERO, Vector3(0.95, 0.72, 1.2))))
				glow_p.append(ProcMesh.part(ProcMesh.torus(0.108, 0.136, 14, 4), ProcMesh.xf(pc + Vector3(0, -0.045, 0), Vector3.ZERO, Vector3(0.95, 1.0, 1.2))))
				dark_p.append(_rodp(pc + Vector3(-sx2 * 0.06, 0.04, 0), Vector3(sx2 * 0.2, 0.22, sz * WHEEL_Z) + up, 0.024))
				glow_p.append(ProcMesh.part(ProcMesh.cyl(0.08, 0.08, 0.01, 12), ProcMesh.xf(pc + Vector3(0, -0.088, 0), Vector3.ZERO, Vector3(0.95, 1.0, 1.2))))
		v._mi(v._body, ProcMesh.merge(glow_p), pod_glow, Vector3.ZERO)
	else:
		for sz2: float in [-1.0, 1.0]:
			dark_p.append(_rodp(Vector3(-WHEEL_X, TYRE_R, sz2 * WHEEL_Z), Vector3(WHEEL_X, TYRE_R, sz2 * WHEEL_Z), 0.022))
			for sx3: float in [-1.0, 1.0]:
				var w := _balloon(v, Vector3(sx3 * WHEEL_X, TYRE_R, sz2 * WHEEL_Z), tyre, hub, dark)
				if v.look == "salvage" and sx3 > 0.0 and sz2 < 0.0:
					# A vulcanised patch on the front right tyre, turning with it.
					v._mi(w, v._rbox(Vector3(0.13, 0.012, 0.075), 0.005, 1), Mats.rubber(Color(0.3, 0.27, 0.23)), Vector3(0, TYRE_R - 0.004, -0.01), Vector3(8, 0, 0))
				# Fender arc over each tyre: sand guard in shell paint.
				_arc(shell_p, Vector3(sx3 * WHEEL_X, TYRE_R, sz2 * WHEEL_Z), TYRE_R + 0.04, 0.27, deg_to_rad(36.0), deg_to_rad(144.0), 7, 0.022)

	# --- Nose: the pale shell over the elevator, a dark throat, the skimming lip.
	# The nose leans forward into the lip (a shear: the hood falls 12 cm over its length).
	var lean := Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0.18, 1))
	shell_p.append(ProcMesh.part(v._rbox(Vector3(0.44, 0.3, 0.64), 0.08, 2), Transform3D(lean, Vector3(0, 0.39, -0.31) + up)))
	dark_p.append(ProcMesh.part(ProcMesh.box(Vector3(0.38, 0.08, 0.08)), ProcMesh.xf(Vector3(0, 0.2, -0.6) + up)))
	lip_p.append(ProcMesh.part(ProcMesh.box(Vector3(0.84, 0.016, 0.15)), ProcMesh.xf(Vector3(0, 0.1, -0.68) + up, Vector3(-22, 0, 0))))
	for sx4: float in [-1.0, 1.0]:
		lip_p.append(ProcMesh.part(ProcMesh.box(Vector3(0.02, 0.06, 0.15)), ProcMesh.xf(Vector3(sx4 * 0.41, 0.125, -0.67) + up, Vector3(-22, 0, 0))))
	steel_p.append(ProcMesh.part(ProcMesh.box(Vector3(0.84, 0.01, 0.026)), ProcMesh.xf(Vector3(0, 0.073, -0.748) + up, Vector3(-22, 0, 0))))

	# --- Hopper on top, behind the head: where the sifted trash lands.
	var hop := Vector3(0, 0.6, -0.14) + up
	accent_p.append(ProcMesh.part(v._rbox(Vector3(0.4, 0.17, 0.27), 0.03, 2), ProcMesh.xf(hop)))
	dark_p.append(ProcMesh.part(ProcMesh.box(Vector3(0.34, 0.01, 0.21)), ProcMesh.xf(hop + Vector3(0, 0.082, 0))))
	v.hopper_point = hop + Vector3(0, 0.09, 0)

	# --- Drum frame (slate): a collar where the drum meets the nose, an A-frame and hub at the back.
	var dc: Vector3 = DRUM_C + up
	var z_back: float = dc.z + DRUM_L * 0.5 + 0.03
	accent_p.append(ProcMesh.part(ProcMesh.cyl(DRUM_R + 0.035, DRUM_R + 0.035, 0.07, 16), ProcMesh.xf(Vector3(dc.x, dc.y, dc.z - DRUM_L * 0.5 - 0.005), Vector3(90, 0, 0))))
	shell_p.append(ProcMesh.part(ProcMesh.cyl(DRUM_R + 0.012, DRUM_R + 0.012, 0.02, 16), ProcMesh.xf(Vector3(dc.x, dc.y, dc.z - DRUM_L * 0.5 - 0.035), Vector3(90, 0, 0))))
	for sx5: float in [-1.0, 1.0]:
		accent_p.append(_rodp(Vector3(sx5 * 0.2, 0.22, z_back) + up, Vector3(sx5 * 0.035, dc.y, z_back), 0.022))
	accent_p.append(_rodp(Vector3(-0.2, 0.25, z_back) + up, Vector3(0.2, 0.25, z_back) + up, 0.018))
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
	for i: int in 3:
		var hz: float = (float(i) - 1.0) * (DRUM_L * 0.5 - 0.02)
		var scl := Vector3.ONE
		var rot := Vector3(90, 0, 0)
		if v.look == "salvage" and i == 1:
			scl = Vector3(1.0, 0.9, 1.0)  # the dented middle hoop
			rot = Vector3(90, 0, 8)
		cage.append(ProcMesh.part(ProcMesh.torus(DRUM_R - 0.004, DRUM_R + 0.026, 20, 4), ProcMesh.xf(Vector3(0, 0, hz), rot, scl)))
	for k: int in 6:
		var a: float = float(k) * TAU / 6.0
		cage.append(ProcMesh.part(ProcMesh.box(Vector3(0.018, 0.034, DRUM_L - 0.03)), Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * (DRUM_R + 0.004))))
	for k2: int in 3:
		var a2: float = float(k2) * TAU / 3.0 + 0.5
		cage.append(_rodp(Vector3(0, 0, DRUM_L * 0.5 - 0.02), Vector3(cos(a2), sin(a2), 0) * DRUM_R + Vector3(0, 0, DRUM_L * 0.5 - 0.02), 0.012, 6))
	cage.append(ProcMesh.part(ProcMesh.cyl(0.035, 0.035, 0.08, 10), ProcMesh.xf(Vector3(0, 0, DRUM_L * 0.5), Vector3(90, 0, 0))))
	v._mi(drum, ProcMesh.merge(cage), dark if v.look != "salvage" else Mats.metal("dark_steel"), Vector3.ZERO)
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

	# --- Head with a visor, two eyes and a sun brim, on a short neck at the front.
	var head_pos := Vector3(0, 0.71, -0.46) + up
	shell_p.append(_rodp(Vector3(0, 0.52, -0.4) + up, head_pos + Vector3(0, -0.02, 0.05), 0.034, 10))
	v._head = v._node(v._body, head_pos)
	v._mi(v._head, v._rbox(Vector3(0.27, 0.14, 0.18), 0.05, 2), shell, Vector3.ZERO)
	v._mi(v._head, v._rbox(Vector3(0.22, 0.072, 0.03), 0.014, 1), visor, Vector3(0, -0.008, -0.083))
	# Sun brim. Mk I's is a scavenged slate panel, bolted on a little askew.
	var mk1: bool = v.look == "salvage"
	v._mi(v._head, v._rbox(Vector3(0.33, 0.016, 0.14), 0.007, 1), accent if mk1 else shell, Vector3(0, 0.077, -0.055), Vector3(-9, 0, 4.0 if mk1 else 0.0))
	v._eye = v._node(v._head, Vector3(0, -0.008, -0.1))
	v._eye_mat = v._glow(eye_col, 3.0)
	var eyes: Array = []
	for ex: float in [-0.05, 0.05]:
		eyes.append(ProcMesh.part(ProcMesh.cyl(0.019, 0.019, 0.008, 12), ProcMesh.xf(Vector3(ex, 0, 0), Vector3(90, 0, 0))))
	v._mi(v._eye, ProcMesh.merge(eyes), v._eye_mat, Vector3.ZERO)

	# --- Light strip (Mk III / IV): a thin warm line along the nose sides.
	if v.look in ["modern", "hover"]:
		var strip: Array = []
		for sx6: float in [-1.0, 1.0]:
			strip.append(ProcMesh.part(ProcMesh.box(Vector3(0.006, 0.012, 0.4)), Transform3D(lean, Vector3(sx6 * 0.221, 0.45, -0.31) + up)))
		v._mi(v._body, ProcMesh.merge(strip), v._glow(Color(1.0, 0.8, 0.52), 2.2), Vector3.ZERO)
	if v.look in ["salvage", "restored"]:
		v._stencil(v._body, "SFT-%d" % (1 if v.look == "salvage" else 2), Vector3(0.222, 0.42, -0.31) + up, Vector3(0, 90, 0), 26, Color(0.22, 0.24, 0.27, 0.8))

	v._mi(v._body, ProcMesh.merge(shell_p), shell, Vector3.ZERO)
	v._mi(v._body, ProcMesh.merge(accent_p), accent, Vector3.ZERO)
	v._mi(v._body, ProcMesh.merge(dark_p), dark, Vector3.ZERO)
	v._mi(v._body, ProcMesh.merge(steel_p), steel, Vector3.ZERO)
	v._mi(v._body, ProcMesh.merge(lip_p), dark if v.look in ["salvage", "restored"] else v._gloss(Color(0.3, 0.305, 0.31), 0.35, 0.6, 0.2), Vector3.ZERO)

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
	var drum: Node3D = v._body.get_meta("sf_drum")
	var rate: float = float(v._body.get_meta("sf_rate"))
	var target: float = 2.2 if working else 0.35 + minf(speed, 1.5) * 0.25
	rate = lerpf(rate, target, clampf(delta * 0.8, 0.0, 1.0))
	v._body.set_meta("sf_rate", rate)
	drum.rotation.z = fmod(drum.rotation.z + rate * delta, TAU)
	var sand: float = move_toward(float(v._body.get_meta("sf_sand")), 1.0 if working else 0.0, delta * 0.9)
	v._body.set_meta("sf_sand", sand)
	var bed: Node3D = v._body.get_meta("sf_bed")
	bed.rotation.z = lerpf(bed.rotation.z, rate * 0.16, clampf(delta * 2.0, 0.0, 1.0))
	var tmat: StandardMaterial3D = v._body.get_meta("sf_tmat")
	tmat.albedo_color.a = 0.55 * sand
	tmat.uv1_offset.y = fmod(tmat.uv1_offset.y - delta * 0.9, 1.0)
	for t: Node3D in v._body.get_meta("sf_trickles"):
		t.visible = sand > 0.02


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
