class_name RobotVisual
extends Node3D
## Helper-robot models. Three body types (scoopie, haul bug, skimmer; planters, waterers and
## multibots are scoopie bodies with a job kit), four looks by tier:
##   salvage  (Mk I)  junk: rust through the paint, bare iron panels and tool, a patch plate, a bent
##                    antenna, weak lights.
##   restored (Mk II) patched up: panels and tool painted again, still chipped and stained.
##   modern   (Mk III) clean lacquer, light strips, lit hubs.
##   hover    (Mk IV) the full design: spotless, hover pods instead of wheels.
## The paint colour is the kind's own at every level; only the Locker changes it (RobotDesign).
## [art6] Scoopie and Haul Bug are Blender-built (art/models/robots) in Lumi's family: a pale
## shell with the type's own accent colour (Scoopie yellow, Haul Bug orange), dark mechanics, a
## visor with two eyes and a glow ring that lights the ground. The Skimmer is still procedural.
## Faces -Z.

const WorkerTheme := preload("res://robots/worker_theme.gd")
const WorkerLoad := preload("res://robots/worker_load.gd")

var type_id: String = "scoopie"
var look: String = "salvage"
var theme_id: String = ""
var _theme: Dictionary = {}

var hover: bool = false
## Skimmers float on pontoons: the robot holds its height instead of falling (and bobs).
var floats: bool = false
## Parked with nothing to do: plays a small idle animation.
var idle: bool = false
## Spray origin for waterers (local).
var nozzle_point := Vector3(0, 0.7, -0.55)
var emitter_point := Vector3(0, 0.5, -0.4)
var hopper_point := Vector3(0, 0.6, 0)
var fork_point := Vector3(0, 0.35, -0.7)
## Where a backpack tank hangs (waterer kits).
var back_point := Vector3(0, 0.62, 0.47)

var _body: Node3D
var _arm: Node3D
var _head: Node3D
var _eye: Node3D
var _antenna: Node3D
var _emitter: Node3D
var _wheels: Array[Node3D] = []
var _rings: Array[Node3D] = []
var _floaters: Array[Node3D] = []
var _flames: Array[MeshInstance3D] = []
var _glow_mats: Array[StandardMaterial3D] = []
var _eye_mat: StandardMaterial3D
var _beacon_mat: StandardMaterial3D
var _field_mat: StandardMaterial3D
var _beam: MeshInstance3D
var _beam_mat: ShaderMaterial
var _beam_core_mat: StandardMaterial3D
var _t: float = 0.0
var _idle_t: float = 0.0
var _fill_node: Node3D
var _fill: float = 1.0
var _salvage: WorkerLoad
var _blink_phase: float = 0.0
var worker_id: String = ""
var _finish_rng := RandomNumberGenerator.new()
var _seed: float = 0.0
## [planets] Body script of a later planet's robot (PlanetRobots.body), null for Verdance's crew.
var _kind: Script = null

const AMBER := Color(1.0, 0.55, 0.12)
const WARM := Color(1.0, 0.72, 0.25)
## [a1] docs/ART_DIRECTION.md 4: a worker's running lamps are amber ("you can use this"); green
## means clean land and cyan means Lumi, so no machine carries them. The two newer tiers used to
## glow lime and mint: they keep their names here and are now a brighter and a paler amber (a
## better machine is bigger and cleaner, not a different colour of light).
const LIME := Color(1.0, 0.66, 0.2)
const MINT := Color(1.0, 0.78, 0.42)


## The Locker can preview another unlocked design without writing to the save. A normal
## build always reads the current job, including promotions, fabrications and Mk upgrades.
func build(p_type: String, p_look: String, preview_theme: String = "@worn") -> void:
	_seat_bale()
	var stored := _salvage.fill if _salvage and type_id == p_type else 0.0
	_salvage = null
	type_id = p_type
	look = p_look
	theme_id = RobotDesign.theme_for(type_id)
	if preview_theme != "@worn" and RobotDesign.theme_unlocked(preview_theme):
		theme_id = preview_theme
	if look == "salvage":  # garbage can't be painted: a design waits for the first upgrade
		theme_id = ""
	_theme = PatchModel.VARIANTS.get(theme_id, {})
	hover = look == "hover"
	floats = type_id == "skimmer" or PlanetRobots.floats(type_id)
	_kind = PlanetRobots.body(type_id)  # [planets] a later planet's own robot, or the Keeper
	_fill_node = null
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	_worker = false
	full_body = true
	middle = false
	_mid_parts.clear()
	_base = null
	_far = null
	_bucket = null
	_meter = null
	_ground = null
	_near.clear()
	_paint_mats.clear()
	_rams.clear()
	_clamps.clear()
	_feelers.clear()
	_pods.clear()
	_load_seen = -1
	_wheels.clear()
	_rings.clear()
	_floaters.clear()
	_flames.clear()
	_glow_mats.clear()
	_arm = null
	_head = null
	_eye = null
	_antenna = null
	_emitter = null
	_eye_mat = null
	_beacon_mat = null
	_field_mat = null
	# Wear and the cut of the deck belong to the named worker. Rebuilding its
	# near model restarts only these draws, leaving the live gestures alone.
	_finish_rng.seed = ("%s|%s" % [type_id, worker_id]).hash()
	_seed = _finish_rng.randf() * 10.0
	_blink_phase = randf() * 4.0
	_body = Node3D.new()
	add_child(_body)
	var base_type: String = "scoopie" if type_id in ["seedling", "drip", "multibot", "finder"] else type_id
	if _kind != null:
		_kind.call("build", self)
		RobotFarProxy.build(self)  # [planets] one cheap mesh from FAR_M on, as the workers
		_load_wparts()
		if _wparts.has("%s_scrap_%s" % [type_id, look]):  # a Mk I of the later planets
			_wpart(_body, type_id + "_scrap")
			_wpart(_head, type_id + "_headpatch", Vector3.ZERO, false)
		if type_id == "skimmer":
			_kind.call("fittings", self)
		if not _has_pool():  # its Mk IV brings its own light
			_lay_glow(Vector2(2.8, 3.0), Vector2.ZERO if floats else Vector2(1.4, 1.6))
			_ground.visibility_range_end = FAR_M
			for shade: Node in _ground.get_children():
				(shade as MeshInstance3D).visibility_range_end = FAR_M
			_tint_ground()
	elif base_type == "skimmer":
		_skim()
	else:
		_build_worker(base_type)
	if type_id != base_type and _kind == null:
		_job_kit(type_id)
		var kit: String = "drip_" + look if type_id == "drip" else type_id
		_pair_mids(_body.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return not _near.has(n)),
			(MID_KITS[kit] as Array).map(func(p: String) -> String: return kit + "_" + p))
		for part: Array in _mid_parts:  # an upgrade level's own version of a fitting, as _part_at()
			var own: String = "%s_%s" % [part[1], look]
			if str(part[1]).begins_with(kit) and _wparts.has(own):
				(part[0] as MeshInstance3D).mesh = _wparts[own]
		for n: Node in _body.find_children("*", "GeometryInstance3D", true, false):
			var g: GeometryInstance3D = n
			if g.visibility_range_end <= 0.0:  # the far mesh stands in for the kit too
				g.visibility_range_end = FAR_M
				g.visibility_range_end_margin = 3.0
		# [a1] A job kit (seed drum, water tank, tool rack) is small parts on the body: only its big
		# pieces (25 cm and up) cast a shadow.
		for n: Node in _body.find_children("*", "MeshInstance3D", true, false):
			var km: MeshInstance3D = n
			if _near.has(km) or km.mesh == null or km.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				continue
			var ks: Vector3 = km.get_aabb().size * km.global_basis.get_scale() if km.is_inside_tree() else km.get_aabb().size * km.scale
			if maxf(ks.x, maxf(ks.y, ks.z)) < 0.25:
				km.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _theme.is_empty() and _eye != null and has_meta("face_w"):
		var helmet := _eye.get_parent() as Node3D
		var width := float(get_meta("face_w"))
		var shell := helmet.get_child(0) as MeshInstance3D
		var ears := helmet.get_node_or_null("EarGuards") as MeshInstance3D
		if ears != null:
			WorkerTheme.fit(ears, theme_id, width, shell.scale.y if shell else 0.8 * width)
	_build_beam()
	# A still Locker preview may never tick NearCrew.
	if Settings.quality == Settings.Quality.LOW and _body.has_meta(&"planet_mesh_pairs"):
		show_middle(true)
	if stored > 0.0:
		set_hopper(stored)


## Called for real crew inventory changes. No extra geometry is built for
## an empty machine, a hauler, or a robot in the Locker.
func set_hopper(fraction: float, source: Variant = null) -> void:
	if not _salvage:
		if fraction <= 0.0 or type_id not in WorkerLoad.FIT or _body == null:
			return
		_salvage = WorkerLoad.new(self)
		if not full_body:
			_cut_full_body()
	_salvage.sync(self, fraction, source)


## Job accessories that set planters, waterers and multibots apart from cleaners.
func _job_kit(t: String) -> void:
	var top: Vector3 = hopper_point + Vector3(0, 0.08, 0.12)
	var shiny: bool = look in ["modern", "hover"]
	match t:
		"finder":
			top.z += 0.08  # the scoop's throw passes in front of the mast
			var sensor := top + Vector3(0, 0.35, 0)
			_rod(_body, top, sensor, 0.035, Mats.metal("dark_steel"), 8)
			_mi(_body, ProcMesh.cyl(0.16, 0.09, 0.09, 16), Mats.metal("steel"), sensor)
			_mi(_body, ProcMesh.torus(0.12, 0.16, 20, 6), _glow(Color("#cc80ff"), 2.5), sensor + Vector3.UP * 0.05)
		"seedling":
			# [r3] A pale seed hopper behind the big head, a seedling sprouting from its lit rim (it
			# shows over the head from the front), and the seed chute down the side to the front.
			var pale_c: Color = (WORKER_PAINT["seedling"]["body"] as Array)[1]
			@warning_ignore("incompatible_ternary")
			var pale: Material = _gloss(pale_c, 0.3) if shiny else _worn(pale_c, 0.8, 0.35)
			var leaf_m: Material = _gloss(Color(0.42, 0.7, 0.26), 0.45, 0.0, 0.2)
			var hp: Vector3 = top + Vector3(-0.07, 0.05, 0.1)
			_mi(_body, ProcMesh.cyl(0.115, 0.135, 0.28, 16), pale, hp + Vector3(0, 0.14, 0))
			_mi(_body, ProcMesh.torus(0.1, 0.125, 16, 4), _glow((WORKER_PAINT["seedling"]["eye"] as Color), 1.2), hp + Vector3(0, 0.285, 0))
			_mi(_body, ProcMesh.cyl(0.1, 0.1, 0.02, 14), Mats.metal("dark_steel"), hp + Vector3(0, 0.27, 0))
			_rod(_body, hp + Vector3(0, 0.27, 0), hp + Vector3(0.01, 0.46, 0.0), 0.009, leaf_m, 6)
			for s: float in [-1.0, 1.0]:
				_mi(_body, ProcMesh.sphere(0.06, 10, 5), leaf_m, hp + Vector3(s * 0.06, 0.46 + (0.02 if s > 0.0 else 0.0), 0), Vector3(0, 0, -s * 28.0), Vector3(1.2, 0.28, 0.7))
			_rod(_body, top + Vector3(0.12, 0.0, -0.02), Vector3(0.3, 0.36, -0.31), 0.018, pale)
			_stencil(_body, "SEEDS", hp + Vector3(0, 0.14, 0.137), Vector3.ZERO, 28)
		"drip":
			_drip_kit(top)
		"multibot":
			# [r3] A tool rack on two posts behind the head, high enough to show over the body:
			# seed canister, water capsule and scoop tooth in their crewmates' colours.
			var rack: Material = _worn(Color(0.2, 0.2, 0.22), 0.5, 0.5)
			var rk: Vector3 = top + Vector3(0, 0.15, 0.12)
			for x: float in [-0.13, 0.13]:
				_mi(_body, ProcMesh.cyl(0.015, 0.015, 0.22, 6), rack, rk + Vector3(x, -0.11, 0))
			_mi(_body, _rbox(Vector3(0.6, 0.035, 0.2), 0.012, 2), rack, rk + Vector3(0, 0.0, 0))
			_mi(_body, ProcMesh.cyl(0.055, 0.055, 0.18, 10), _worn((WORKER_PAINT["seedling"]["body"] as Array)[0], 0.8, 0.4), rk + Vector3(-0.22, 0.11, 0))
			_mi(_body, ProcMesh.capsule(0.055, 0.2), _worn((WORKER_PAINT["drip"]["body"] as Array)[0], 0.8, 0.4), rk + Vector3(0.0, 0.075, 0), Vector3(0, 0, 90))
			_mi(_body, _rbox(Vector3(0.11, 0.04, 0.13), 0.012, 2), _worn((WORKER_PAINT["scoopie"]["body"] as Array)[0], 0.8, 0.4), rk + Vector3(0.22, 0.04, 0))
			_mi(_body, ProcMesh.box(Vector3(0.56, 0.012, 0.012)), _glow((WORKER_PAINT["multibot"]["eye"] as Color), 1.0), rk + Vector3(0, 0.0, 0.104))
			_stencil(_body, "MULTI", rk + Vector3(0, -0.035, 0.105), Vector3.ZERO, 24)


## Waterer kit per tier: a strapped plastic drum and garden hose (Mk I), a painted tank with a
## sight glass and spray bar (Mk II), a glossy capsule with a glowing level strip and boom (Mk III),
## a glass orb of glowing water with a ring nozzle (Mk IV). The level gauge follows the tank.
## The hoses and nozzles run low past the shoulders, clear of the lift and the visor.
func _drip_kit(top: Vector3) -> void:
	var _steel: Material = Mats.metal("steel")
	# [r3] The water glows the Drip's own pale blue (its eyes), never cyan; tanks and drums are
	# pale against the blue body; nozzles sit clear of the big head.
	var water: Color = WORKER_PAINT["drip"]["eye"]
	var pale: Color = (WORKER_PAINT["drip"]["body"] as Array)[1]
	var blue: Color = (WORKER_PAINT["drip"]["body"] as Array)[0]
	match look:
		"salvage":
			var drum: Material = _worn(pale, 0.85, 0.2, 0.6)
			_mi(_body, ProcMesh.cyl(0.14, 0.14, 0.42, 18), drum, top + Vector3(0, 0.14, 0.02), Vector3(0, 0, 90))
			for x: float in [-0.15, 0.15]:
				_mi(_body, ProcMesh.torus(0.135, 0.15, 18, 4), Mats.rubber(), top + Vector3(x, 0.14, 0.02), Vector3(0, 0, 90))
			_mi(_body, ProcMesh.cyl(0.04, 0.04, 0.04, 10), _worn(Color(0.9, 0.2, 0.1), 0.8, 0.3), top + Vector3(0.12, 0.29, 0.02))
			# Jam-jar sight glass with the water inside.
			var jar := _mi(_body, ProcMesh.cyl(0.055, 0.055, 0.16, 14), _glass(), top + Vector3(-0.2, 0.33, 0.1))
			jar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_fill_gauge(top + Vector3(-0.2, 0.255, 0.1), ProcMesh.cyl(0.048, 0.048, 0.15, 12), Mats.lamp(water, 1.1), 0.15)
			# Garden hose to a pipe nozzle out front.
			var hose: Material = Mats.rubber(Color(0.15, 0.55, 0.25))
			_cable(_body, top + Vector3(-0.2, 0.04, -0.1), Vector3(-0.3, 0.5, 0.1), Vector3(-0.24, 0.49, -0.41), 0.018, hose)
			_mi(_body, ProcMesh.cyl(0.03, 0.02, 0.08, 10), Mats.metal("brass"), Vector3(-0.24, 0.49, -0.44), Vector3(90, 0, 0))
			nozzle_point = Vector3(-0.24, 0.49, -0.49)
		"restored":
			# Painted backpack tank with a sight glass on top, piped to a chrome spray bar out front.
			var tank: Material = _worn(pale, 0.95, 0.2, 0.3, 0.0)
			var bp := back_point
			_mi(_body, ProcMesh.capsule(0.14, 0.56), tank, bp, Vector3(0, 0, 90))
			for x: float in [-0.18, 0.18]:
				_mi(_body, ProcMesh.torus(0.135, 0.148, 20, 4), _worn(blue, 0.95, 0.1, 0.2, 0.0), bp + Vector3(x, 0, 0), Vector3(0, 0, 90))
			_mi(_body, ProcMesh.box(Vector3(0.24, 0.02, 0.05)), Mats.metal("dark_steel"), bp + Vector3(0, 0.14, 0))
			var gauge := _node(_body, bp + Vector3(-0.11, 0.152, 0))
			_fill_node = gauge
			_mi(gauge, ProcMesh.box(Vector3(0.22, 0.01, 0.03)), Mats.lamp(water, 1.5), Vector3(0.11, 0, 0))
			gauge.set_meta("axis", "x")
			_cable(_body, bp + Vector3(0.24, 0.0, -0.1), Vector3(0.3, 0.6, 0.1), Vector3(0.24, 0.49, -0.41), 0.02, Mats.rubber(Color(0.12, 0.12, 0.13)))
			_mi(_body, ProcMesh.cyl(0.018, 0.018, 0.5, 8), Mats.metal("chrome"), Vector3(0, 0.49, -0.42), Vector3(0, 0, 90))
			for x: float in [-0.14, 0.0, 0.14]:
				_mi(_body, ProcMesh.cyl(0.015, 0.022, 0.05, 8), _glow(water, 1.0), Vector3(x * 1.5, 0.47, -0.44), Vector3(-60, 0, 0))
			_stencil(_body, "H2O", bp + Vector3(0, 0, 0.143), Vector3.ZERO, 30)
			nozzle_point = Vector3(0, 0.47, -0.47)
		"modern":
			# A glossy backpack tank behind the visor head, level strip on top, hose to a front nozzle ring.
			var white: Material = _gloss(Color(0.95, 0.95, 0.94), 0.25, 0.0, 0.6)
			var dk: Material = _gloss(Color(0.07, 0.08, 0.09), 0.3, 0.4, 0.3)
			var bp := back_point + Vector3(0, 0.01, 0)
			_mi(_body, ProcMesh.capsule(0.15, 0.56), white, bp, Vector3(0, 0, 90))
			for x: float in [-0.2, 0.2]:
				_mi(_body, ProcMesh.torus(0.145, 0.16, 20, 4), _gloss(blue, 0.28), bp + Vector3(x, 0, 0), Vector3(0, 0, 90))
			_mi(_body, _rbox(Vector3(0.36, 0.02, 0.06), 0.01, 1), dk, bp + Vector3(0, 0.148, 0))
			var strip := _node(_body, bp + Vector3(-0.16, 0.16, 0))
			_fill_node = strip
			_mi(strip, ProcMesh.box(Vector3(0.32, 0.012, 0.035)), _glow(water, 1.6), Vector3(0.16, 0, 0))
			strip.set_meta("axis", "x")
			_cable(_body, bp + Vector3(0.24, -0.02, -0.08), Vector3(0.3, 0.6, 0.1), Vector3(0.24, 0.49, -0.41), 0.016, dk)
			_mi(_body, ProcMesh.cyl(0.03, 0.03, 0.08, 12), dk, Vector3(0.24, 0.49, -0.44), Vector3(90, 0, 0))
			_mi(_body, ProcMesh.torus(0.025, 0.042, 16, 4), _glow(water, 1.8), Vector3(0.24, 0.49, -0.485), Vector3(90, 0, 0))
			nozzle_point = Vector3(0.24, 0.49, -0.5)
		_:
			# Mk IV: a floating glass orb of glowing water above the crown.
			var orb_c: Vector3 = hopper_point + Vector3(0, 0.42, 0.17)
			var orb := _floater(_body, orb_c, 0.02)
			var glass := _mi(orb, ProcMesh.sphere(0.16, 24, 12), _glass(), Vector3.ZERO)
			glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var inner := _node(orb, Vector3(0, -0.14, 0))
			_mi(inner, ProcMesh.sphere(0.135, 20, 10), _glow(water, 1.4), Vector3(0, 0.14, 0))
			_fill_node = inner
			_mi(orb, ProcMesh.torus(0.16, 0.18, 28, 4), _gloss(Color(1.0, 0.76, 0.35), 0.2, 1.0, 0.0), Vector3.ZERO)
			nozzle_point = emitter_point
	_fill_node_base()


func _fill_gauge(bottom: Vector3, mesh: Mesh, mat: Material, h: float) -> void:
	_fill_node = _node(_body, bottom)
	_mi(_fill_node, mesh, mat, Vector3(0, h * 0.5, 0))


func _fill_node_base() -> void:
	if _fill_node:
		_fill_node.set_meta("s0", _fill_node.scale)


## Tank level 0..1 for the waterer's gauge.
func set_fill(f: float) -> void:
	_fill = clampf(f, 0.0, 1.0)


func _glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.8, 0.92, 1.0, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic = 0.1
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	return m


# --- Material helpers ------------------------------------------------------------------

## Called by the procedural bodies before their coloured far proxy is baked. Each body
## passes its own two painted materials so shared steel, rubber and glass stay untouched.
func theme_paint(shell: Material, panels: Material, hull: Material = null) -> void:
	if _theme.is_empty():
		return
	WorkerTheme.paint(shell, _theme["paint"], _theme)
	WorkerTheme.paint(panels, WorkerTheme.panels(_theme), _theme)
	if hull != null and hull != shell:
		WorkerTheme.paint(hull, _theme["paint"], _theme)


func _worn(c: Color, cov: float, rust: float, grime: float = 0.4, fade: float = 0.15) -> ShaderMaterial:
	var m: ShaderMaterial = Mats.worn_paint(c, cov, rust, _seed + _finish_rng.randf() * 5.0, grime)
	m.set_shader_parameter("fade", fade)
	return m


func _gloss(c: Color, rough: float = 0.22, metal: float = 0.05, coat: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if coat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = coat
		m.clearcoat_roughness = 0.1
	return m


func _glow(c: Color, energy: float = 2.5) -> StandardMaterial3D:
	var m: StandardMaterial3D = Mats.lamp(_theme.get("glow", c), energy)
	_glow_mats.append(m)
	m.set_meta("base", energy)
	return m


func _additive(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true  # added light: thick air would light its whole shape
	m.albedo_color = c
	return m


func _wood(tint: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.3, 0.19).lerp(Color(0.6, 0.5, 0.36), tint)
	m.roughness = 0.92
	return m


# --- Mesh helpers ----------------------------------------------------------------------

## ProcMesh.rounded_box with its triangle winding reversed: the shared builder emits back-facing
## triangles (only the far walls render), so flip each triangle here.
static var _rbox_cache: Dictionary = {}


static func _rbox(size: Vector3, radius: float, seg: int = 4) -> ArrayMesh:
	# [planets] ProcMesh.rounded_box already winds its faces outward; the old extra flip here
	# turned every rounded box inside out (the Skimmer's deck drew black, its hopper hollow).
	var key: String = "%s|%.4f|%d" % [size, radius, seg]
	if not _rbox_cache.has(key):
		_rbox_cache[key] = ProcMesh.rounded_box(size, radius, seg)
	return _rbox_cache[key]


func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation_degrees = rot
	m.scale = scl
	parent.add_child(m)
	return m


func _node(parent: Node3D, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = rot
	parent.add_child(n)
	return n


## Cylinder from a to b.
func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material, segs: int = 8) -> MeshInstance3D:
	var d: Vector3 = b - a
	var l: float = maxf(d.length(), 0.001)
	var y: Vector3 = d / l
	var ref: Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x: Vector3 = y.cross(ref).normalized()
	var z: Vector3 = x.cross(y)
	var m := MeshInstance3D.new()
	m.mesh = ProcMesh.cyl(r, r, l, segs)
	m.material_override = mat
	m.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)
	parent.add_child(m)
	return m


## Sagging cable through three points.
func _cable(parent: Node3D, a: Vector3, mid: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var p: Vector3 = a
	for i: int in range(1, 5):
		var t: float = i / 4.0
		var q: Vector3 = a.lerp(mid, t).lerp(mid.lerp(b, t), t)
		_rod(parent, p, q, r, mat, 6).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p = q


func _wheel(parent: Node3D, pos: Vector3, r: float, w: float, tyre: Material, hub: Material) -> Node3D:
	var n := _node(parent, pos)
	n.set_meta("r", r)
	_mi(n, ProcMesh.cyl(r, r, w, 18), tyre, Vector3.ZERO, Vector3(0, 0, 90))
	_mi(n, ProcMesh.cyl(r * 0.55, r * 0.55, w + 0.01, 10), hub, Vector3.ZERO, Vector3(0, 0, 90))
	_mi(n, ProcMesh.box(Vector3(w + 0.02, r * 0.9, 0.02)), hub, Vector3.ZERO)  # spoke so the spin reads
	_wheels.append(n)
	return n


func _floater(parent: Node3D, pos: Vector3, amp: float = 0.02) -> Node3D:
	var n := _node(parent, pos)
	n.set_meta("base", pos)
	n.set_meta("amp", amp)
	n.set_meta("ph", randf() * TAU)
	_floaters.append(n)
	return n


func _ring(parent: Node3D, pos: Vector3, tilt: Vector3, spd: float) -> Node3D:
	var holder := _node(parent, pos, tilt)
	var spin := _node(holder, Vector3.ZERO)
	spin.set_meta("spd", spd)
	_rings.append(spin)
	return spin


func _stencil(parent: Node3D, text: String, pos: Vector3, rot: Vector3, px: int = 40, col: Color = Color(0.95, 0.92, 0.85, 0.9)) -> void:
	var l: Label3D = Mats.stencil(text, px, col)
	l.position = pos
	l.rotation_degrees = rot
	parent.add_child(l)


func _beacon(parent: Node3D, pos: Vector3, col: Color, stalk: float = 0.12) -> void:
	_beacon_mat = Mats.lamp(col, 1.5)
	_mi(parent, ProcMesh.cyl(0.008, 0.008, stalk, 6), Mats.metal("dark_steel"), pos - Vector3(0, stalk * 0.5, 0))
	_mi(parent, ProcMesh.sphere(0.026, 10, 5), _beacon_mat, pos + Vector3(0, 0.01, 0))


## Single round eye: bezel + glowing lens inside an _eye node (blinks by scaling y).
func _round_eye(parent: Node3D, pos: Vector3, r: float, col: Color, bezel: Material) -> void:
	_mi(parent, ProcMesh.torus(r * 0.9, r * 1.3, 18, 6), bezel, pos, Vector3(90, 0, 0))
	_eye = _node(parent, pos)
	_eye_mat = _glow(col, 3.0)
	_mi(_eye, ProcMesh.cyl(r, r, 0.012, 18), _eye_mat, Vector3.ZERO, Vector3(90, 0, 0))
	_mi(_eye, ProcMesh.cyl(r * 0.35, r * 0.35, 0.014, 12), Mats.lamp(Color(1, 0.95, 0.85), 4.0), Vector3(r * 0.25, r * 0.25, -0.002), Vector3(90, 0, 0))


# --- Workers: Scoopie and Haul Bug -----------------------------------------------------
# [art6] Built in Blender (art/models/robots/build_workers.py -> workers.glb), same maker as Lumi:
# pale chipped shells over dark mechanics, panel grooves, bolts, glow rings, a dark visor with two
# round eyes. One machine per type; the four looks are its life: Mk I salvage (worn through, a side
# cover missing, a patch plate, dim amber), Mk II restored (repainted, ear rings), Mk III modern
# (clean lacquer, light strips, lit hubs), Mk IV hover (hover pods instead of wheels).
# Material slots (glb surface names): paint, accent, bucket, trim, dark, steel, tyre, glass, lamp,
# glow, eye. Colours and wear per look are in WORKER_LOOKS / WORKER_PAINT below.

const WORKERS_PATH := "res://art/models/robots/workers.glb"
## The scrap-built bodies laid over them, part by part under the same names (docs/ART_LOG.md, slots
## 39 and 40): bare metal wears the file's own "Forge" material, the rest the slots above.
const CREW_PATHS: Array[String] = ["res://assets/helpers/scoopie.glb", "res://assets/helpers/haulbug.glb",
	"res://assets/helpers/seedling.glb", "res://assets/helpers/drip.glb", "res://assets/helpers/finder.glb",
	"res://assets/helpers/multibot.glb", "res://assets/helpers/skimmer.glb",
	"res://assets/helpers/worker_junk.glb"]  # the Mk I scrap: art/models/robots/build_robot_junk.py
const HERO_PAINT := preload("res://art/shaders/hero_paint.gdshader")
const WORKER_FAR := preload("res://art/shaders/worker_far.gdshader")
const WORKER_TOOL := preload("res://robots/worker_tool.gdshader")
## Beyond this many metres from the camera a worker is one mesh (a few hundred triangles, one
## draw) and its part animation rests.
const FAR_M: float = 34.0
## The jointed body at middle detail (about 2,400 triangles in place of 11,000): the same parts under
## the same names, put on the same nodes by show_middle(). Read one file at a time after the first
## robot is built (load_next_mid), so nothing waits for them.
const MID_PATHS: Array[String] = ["res://assets/helpers/worker_faces_mid.glb", "res://assets/helpers/worker_eyes_mid.glb",
	"res://assets/helpers/scoopie_mid.glb", "res://assets/helpers/haulbug_mid.glb", "res://assets/helpers/seedling_mid.glb",
	"res://assets/helpers/drip_mid.glb", "res://assets/helpers/finder_mid.glb", "res://assets/helpers/multibot_mid.glb",
	"res://assets/helpers/skimmer_mid.glb", "res://assets/helpers/worker_junk_mid.glb"]
## The job kits' parts in the order _job_kit() makes them.
const MID_KITS := {
	"seedling": ["drum", "rim", "lid", "stem", "leaf_l", "leaf_r", "chute"],
	"finder": ["mast", "dish", "ring"],
	"multibot": ["post_l", "post_r", "tray", "seed", "water", "tooth", "strip"],
	"drip_salvage": ["drum", "strap_l", "strap_r", "cap", "jar", "level", "hose_0", "hose_1", "hose_2", "hose_3", "nozzle"],
	"drip_restored": ["tank", "strap_l", "strap_r", "track", "level", "hose_0", "hose_1", "hose_2", "hose_3", "bar", "jet_l", "jet_c", "jet_r"],
	"drip_modern": ["tank", "strap_l", "strap_r", "track", "level", "hose_0", "hose_1", "hose_2", "hose_3", "nozzle", "rim"],
	"drip_hover": ["orb", "level", "halo"],
}
static var _mids: Dictionary = {}  # part name -> middle mesh
static var _mids_read: int = 0     # how many of MID_PATHS are in _mids
## Wear per look: a worker starts as salvage and each upgrade repairs it (Lucas, 22 Dec: "all bots
## start out as old garbage design and as we upgrade them they get the better looking design").
## Only wear and light strength differ. The colour is the kind's own from Mk II on (WORKER_PAINT); a Mk I is scrap().
## "eye" / "ring": glow energy of the eyes and of the ring and ear rings.
const WORKER_LOOKS := {
	"salvage": {"cover": 0.62, "rust": 1.0, "grime": 1.0, "dust": 0.9, "specks": 1.0, "edge": 1.0, "coat": 0.0, "eye": 0.8, "ring": 0.6},
	"restored": {"cover": 0.66, "rust": 0.6, "grime": 0.8, "dust": 0.55, "specks": 1.0, "edge": 1.0, "coat": 0.1, "eye": 1.05, "ring": 1.4},
	"modern": {"cover": 0.93, "rust": 0.12, "grime": 0.35, "dust": 0.2, "specks": 0.4, "edge": 0.4, "coat": 0.7, "eye": 1.2, "ring": 2.2},
	"hover": {"cover": 0.99, "rust": 0.0, "grime": 0.15, "dust": 0.08, "specks": 0.08, "edge": 0.15, "coat": 1.0, "eye": 1.25, "ring": 2.5},
}
## [r3] The owner's look: "body" is [role colour, second colour], the same from Mk II on
## until the player picks a design for the kind in the Locker (RobotDesign). The role colour paints
## most of the body and the head (Scoopie warm yellow, Haul Bug orange, Seedling leaf green, Drip
## water blue, Multibot graphite); the second paints the panels and trim (the old pale shell;
## Multibot's muted violet). "eye": the
## glow of the eyes and ear rings; "ring": the warm glow under the body; "worked" (optional): the
## booms, bucket, fork and clamps (Multibot's muted violet), else a deeper role colour.
## Seedling, Drip and Multibot are Scoopie bodies in their own paint (by type id, else the base).
const WORKER_PAINT := {
	"scoopie": {"body": [Color(0.95, 0.69, 0.13), Color(0.88, 0.86, 0.8)], "eye": Color(1.0, 0.74, 0.28), "ring": Color(1.0, 0.7, 0.3)},
	"haulbug": {"body": [Color(0.94, 0.41, 0.13), Color(0.88, 0.86, 0.8)], "eye": Color(1.0, 0.55, 0.2), "ring": Color(1.0, 0.58, 0.26)},
	"seedling": {"body": [Color(0.41, 0.62, 0.28), Color(0.88, 0.86, 0.8)], "eye": Color(0.62, 1.0, 0.45), "ring": Color(0.85, 0.9, 0.42)},
	"drip": {"body": [Color(0.36, 0.55, 0.76), Color(0.88, 0.86, 0.8)], "eye": Color(0.66, 0.82, 1.0), "ring": Color(0.9, 0.82, 0.62)},
	"multibot": {"body": [Color(0.39, 0.4, 0.45), Color(0.58, 0.49, 0.7)], "worked": Color(0.52, 0.41, 0.68), "eye": Color(0.8, 0.7, 1.0), "ring": Color(0.95, 0.75, 0.55)},
}
## [a1] A second paint scheme for the owner to compare, OFF by default: the Settler livery of
## docs/ART_DIRECTION.md (the machines the Settlers left share Lumi's warm white shell and wear;
## each kind keeps its role colour as ONE band and on its working tool). The owner's look above
## stands unless he picks this one: nothing in the game turns it on. `--worker-livery` (dev flag)
## builds it for a render. Faces, eyes and lights are the same in both.
const SETTLER_LIVERY: bool = false
const SETTLER_SHELL := {"salvage": Color(0.74, 0.7, 0.6), "restored": Color(0.83, 0.8, 0.73), "modern": Color(0.85, 0.82, 0.765), "hover": Color(0.85, 0.82, 0.765)}


static func scrap(role: Color) -> Color:
	return SCRAP.lerp(role, 0.22)


static func scrap_head(p_type: String) -> Color:
	return SCRAP_HEADS[posmod(Economy.robot_order.find(p_type), SCRAP_HEADS.size())]


static func settler_livery() -> bool:
	return SETTLER_LIVERY or DevHooks.has("worker-livery")


## Pivots and mounting points printed by build_workers.py (robot space, metres).
const SC := {"head": Vector3(0, 0.7, -0.2), "eyes": Vector3(0, 0.839, -0.312), "antenna": Vector3(0.1, 0.925, -0.165), "boom": Vector3(0, 0.53, 0),
	"bucket": Vector3(0, 0.2, -0.535), "ram_foot": Vector3(0.312, 0.25, 0.12), "ram_ear": Vector3(0.312, 0.4, -0.25), "wheel_r": 0.15,
	"wheels": [Vector3(-0.355, 0.15, -0.25), Vector3(0.355, 0.15, -0.25), Vector3(-0.355, 0.15, 0.27), Vector3(0.355, 0.15, 0.27)],
	"pods": [Vector3(-0.3, 0.1, -0.22), Vector3(0.3, 0.1, -0.22), Vector3(-0.3, 0.1, 0.26), Vector3(0.3, 0.1, 0.26)]}
const HB := {"head": Vector3(0, 0.56, -0.4), "eyes": Vector3(0, 0.669, -0.522), "feeler": Vector3(0.11, 0.745, -0.4), "hinge": Vector3(0.465, 0.345, 0.3),
	"fork": Vector3(0, 0.2, -0.6), "meter": Vector3(-0.24, 0.605, -0.005), "bed": Vector3(0, 0.335, 0.3), "wheel_r": 0.13,
	"wheels": [Vector3(-0.4, 0.13, -0.36), Vector3(0.4, 0.13, -0.36), Vector3(-0.4, 0.13, 0.08), Vector3(0.4, 0.13, 0.08), Vector3(-0.4, 0.13, 0.5), Vector3(0.4, 0.13, 0.5)],
	"pods": [Vector3(-0.33, 0.1, -0.3), Vector3(0.33, 0.1, -0.3), Vector3(-0.33, 0.1, 0.14), Vector3(0.33, 0.1, 0.14), Vector3(-0.33, 0.1, 0.52), Vector3(0.33, 0.1, 0.52)]}
## A Mk I's bare panels, and its scoop, arms and forks.
const IRON := Color(0.36, 0.31, 0.27)
## Garbage has no colour of its own kind yet (Lucas, 23 Dec: "their trashy design cant be colored"):
## the shell is bare scrap with a ghost of the old paint, the head comes off another machine. The
## Locker's colours show from Mk II on. Kinds are told apart by shape, tools and eyes.
const SCRAP := Color(0.43, 0.35, 0.28)
const SCRAP_HEADS: Array[Color] = [Color(0.6, 0.56, 0.46), Color(0.33, 0.42, 0.4), Color(0.5, 0.33, 0.24), Color(0.44, 0.45, 0.36), Color(0.42, 0.44, 0.47)]
const ODD_WHEEL: int = 1  # the front right one
const BENT: float = 0.6  # how far its antenna leans (rad)
const IRON_TOOL := Color(0.31, 0.2, 0.14)

## How much of its paint reads as rust in the distance, where chips are too small to draw.
const FAR_RUST := {"salvage": 0.38, "restored": 0.1, "modern": 0.0, "hover": 0.0}
const CLAMP_OPEN: float = -0.5
const CLAMP_SHUT: float = 0.16
const HAUL_FULL: int = 6

static var _wparts: Dictionary = {}
static var _lamp_mat: StandardMaterial3D
static var _visor_mat: StandardMaterial3D


## Headlights and tail lamps of every robot at once, 1 as they are (thick or dark air asks for more).
## Nothing happens until the first robot has loaded its parts.
static func light_lamps(k: float) -> bool:
	if _lamp_mat == null:
		return false
	# Colours go in as sRGB: this gives k times the light.
	_lamp_mat.albedo_color = Color.WHITE if k == 1.0 else Color(k, k, k).linear_to_srgb()
	return true


static var _glow_tex: GradientTexture2D
static var _sun_dir := Vector3(-0.5, 0.6, 0.6)
static var _sun_frame: int = -1000

## True for the Blender-built bodies (Scoopie and Haul Bug bases).
var _worker: bool = false
var _base: Node3D
var _far: MeshInstance3D
var _far_mat: ShaderMaterial
var _near: Array[MeshInstance3D] = []
var _paint_mats: Array[ShaderMaterial] = []
var _mats: Dictionary = {}
var _ring_mat: StandardMaterial3D
var _status_mat: StandardMaterial3D
var _ground: MeshInstance3D
var _ground_mat: StandardMaterial3D
var _bucket: Node3D
var _rams: Array = []          # [barrel node, rod node, foot (body space), ear (arm space)]
var _clamps: Array[Node3D] = []
var _feelers: Array[Node3D] = []
var _meter: Node3D
var _pods: Array[Node3D] = []
var _bed_at := Vector3.ZERO
# Motion with weight (see _animate_worker): everything below rides springs.
var _spd_prev: float = 0.0
var _acc: float = 0.0
var _turn: float = 0.0
var _fwd_prev := Vector3.ZERO
## How fast a planet robot turns now (rad/s, left is +): its two sides' wheels and tracks differ by it.
var turn_rate: float = 0.0
## The floor of the base this robot is on, where that is drawn over the globe's ground: a yard slab
## (OutpostPad), or the meshes of a site's own ground. And how far the robot stands up on it (m).
var _pad: Node3D
var _floors: Array = []
var _floor_t: float = 0.0
var _floor_to: float = 0.0
var _floor_up: float = 0.0
var _floor_n := Vector3.UP  # its slope, in the robot's own frame
var _stood: bool = false
const FLOOR_NAMES: Array[String] = ["Ground", "SiteIce", "Islet"]
const FLOOR_FAR_M: float = 90.0
const FLOOR_MOST_M: float = 7.0
const SITE_NEAR_M: float = 130.0
const PAD_TOP_M: float = 0.077   # the slabs' tops over the yard's ground (OutpostPad draws them, no collider)
const PAD_HALF_M: float = 10.6
## A scoop's bite puffs a little dust, up to this far from the camera.
const BITE_DUST_M: float = 16.0
var _bit: bool = false
var _sq: float = 0.0           # body height on its suspension (m)
var _sq_v: float = 0.0
var _pitch: float = 0.0
var _pitch_v: float = 0.0
var _roll: float = 0.0
var _roll_v: float = 0.0
var _arm_a: float = 0.0
var _arm_v: float = 0.0
var _curl: float = 0.0         # the bucket's tilt in the body's frame
var _curl_v: float = 0.0
var _cycle: float = 0.0
## [quirks] A worker's rare idle quirk: the Scoopie shakes its bucket out and watches it, the Haul
## Bug lifts its forks and taps its clamps. It plays after 10-20 s parked and awake, on a rhythm of
## its own (seeded), and ends with a small satisfied nod. -1 = not playing.
var _qk_u: float = -1.0
var _qk_t: float = -1.0
var _qk_still: float = 0.0
var _qk_n: float = 0.0
var _qk_nodded: bool = false
var _was_working: bool = false
var _head_yaw: float = 0.0
var _head_yaw_v: float = 0.0
var _head_pitch: float = 0.0
var _head_pitch_v: float = 0.0
var _glance: float = 0.0
var _glance_t: float = 2.0
var _whip: float = 0.0
var _whip_v: float = 0.0
var _load: int = 0
var _load_seen: int = -1
const FORK_LIFT_S := 0.16
const BALE_FLIGHT_S := 0.88
const FORK_REACH_S := 0.21
const FORK_SEAT := Vector3(0, -0.007, -1.385)  # far enough out that a big bale clears the visor
const FORK_LONG := 1.761                       # the tines reach under it
## The deepest the Haul Bug's body may drop at its wheels, tilt and all: any more and the tyres come
## up through the deck into the bales. Measured at these distances from the middle (m).
const WHEEL_DROP_M := 0.063
const WHEEL_AT := Vector2(0.44, 0.52)
var _reach_left := 0.0
var _reach_from := Transform3D.IDENTITY
var _reach_side := 0.0
var _lift_time: float = -1.0
var _lift_bale: Node3D
var _lift_strap: Node3D
var _lift_rest := Transform3D.IDENTITY
var _clamp: float = CLAMP_OPEN
var _clamp_v: float = 0.0
var _clamp_kick: float = 0.0
var _bump_t: float = 0.0
var _lod_t: float = 0.0
var _is_far: bool = false
## False while enough other robots are nearer the camera (robots/near_crew.gd): the far mesh shows.
var full_body: bool = true
## The jointed body wears its middle meshes (near_crew.gd: further off, or one of a crowd).
var middle: bool = false
var _mid_parts: Array = []  # [MeshInstance3D, its part's name, its full mesh while the middle one is on]
const NearCrew := preload("res://robots/near_crew.gd")
const NEVER_M: float = 0.01  # a full body that ends here is never seen
var _dumped: bool = false
## Life (set by BotLife on the globe; the defaults change nothing). `attend`: a world point the
## head turns to (ZERO: none). `mood`: 0 at work or ready, 1 resting (head down, lids half shut,
## lights low), 2 waiting for something it cannot get itself (slow looks left and right).
## `pace`: this robot's own tempo for head moves and glances (about 0.85 to 1.2).
const MOOD_READY: int = 0
const MOOD_REST: int = 1
const MOOD_WAIT: int = 2
var attend := Vector3.ZERO
var mood: int = MOOD_READY
var pace: float = 1.0
var salute: float = 0.0       # 0..1 during the Bay's hello, before the first job
var _rest: float = 0.0         # 0 awake .. 1 settled
var _plain_pitch: float = 0.0
var _happy_t: float = 0.0     # [faces] > 0: the family face shows happy eyes (PlanetRobots.feel)


func _enter_tree() -> void:
	NearCrew.add(self)


func _exit_tree() -> void:
	NearCrew.remove(self)


func show_full_body(on: bool) -> void:
	if on == full_body or _far == null:
		return
	full_body = on
	_cut_full_body()
	_far.visibility_range_begin = FAR_M if on else 0.0
	_far.visibility_range_begin_margin = 3.0 if on else 0.0
	_lod_t = 0.0  # the springs start or rest with it


## Middle or full meshes on the same nodes: pose, materials, shadows and expression carry on.
func show_middle(on: bool) -> void:
	var planet: bool = _body != null and _body.has_meta(&"planet_mesh_pairs")
	if planet and Settings.quality == Settings.Quality.LOW:
		on = true
	if on == middle:
		return
	if on and _mids_read < MID_PATHS.size():
		if not planet or Settings.quality != Settings.Quality.LOW:
			return
		# A planet GLB already holds both grades. Only these fittings come
		# from the common shelves. Leave the background reader's place alone.
		if type_id == PlanetRobots.KEEPER:
			if not _mids.has("eye_0500_open"):
				_index_mids(load("res://assets/helpers/worker_eyes_mid.glb") as PackedScene)
		elif look == "salvage" and not _mids.has(type_id + "_scrap_salvage"):
			_index_mids(load("res://assets/helpers/worker_junk_mid.glb") as PackedScene)
	middle = on
	for part: Array in _mid_parts:
		var mi: MeshInstance3D = part[0]
		if mi.name == &"ThemeFitting":  # a hat is one mesh with its ear pair
			continue
		if on:
			part[2] = mi.mesh
			var own: String = "%s_%s" % [part[1], look]  # as _part_at()
			mi.mesh = _mids[own if _mids.has(own) else part[1]]
		else:
			mi.mesh = part[2]
	PlanetRobots.eye_detail(self, _mids if on else {})


## Notes which middle meshes belong on `nodes`, in order ("" keeps the mesh it has).
func _pair_mids(nodes: Array, names: Array) -> void:
	if nodes.size() != names.size():
		push_error("%s/%s: %d parts for %d middle meshes" % [type_id, look, nodes.size(), names.size()])
		return
	for i: int in nodes.size():
		if names[i] != "":
			_mid_parts.append([nodes[i], names[i], null])


## One step of reading the middle meshes in the background (near_crew.gd calls it a few times a second).
static func load_next_mid() -> void:
	if _mids_read >= MID_PATHS.size() or _wparts.is_empty():
		return
	var path: String = MID_PATHS[_mids_read]
	if not BuildBudget.threads_ok():
		_keep_mids(load(path) as PackedScene)
		return
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		ResourceLoader.THREAD_LOAD_LOADED:
			_keep_mids(ResourceLoader.load_threaded_get(path) as PackedScene)
		_:
			if ResourceLoader.load_threaded_request(path) != OK:
				_keep_mids(load(path) as PackedScene)


## All of them now (tests, pictures).
static func load_mids() -> void:
	while _mids_read < MID_PATHS.size():
		_keep_mids(load(MID_PATHS[_mids_read]) as PackedScene)


static func _keep_mids(scene: PackedScene) -> void:
	_mids_read += 1
	_index_mids(scene)


static func _index_mids(scene: PackedScene) -> void:
	var inst: Node = scene.instantiate()
	for n: Node in inst.find_children("*", "MeshInstance3D", true, false):
		_mids[str(n.name)] = (n as MeshInstance3D).mesh
	inst.free()


## Everything on the robot that ends at FAR_M ends at once instead, or is given back.
func _cut_full_body() -> void:
	var was: float = NEVER_M if full_body else FAR_M
	for n: Node in find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n
		if g != _far and is_equal_approx(g.visibility_range_end, was):
			g.visibility_range_end = FAR_M if full_body else NEVER_M
			g.visibility_range_end_margin = 3.0 if full_body else 0.0


## One small nod: a job done, or a hello. The antenna flicks and the springs take it.
func nod(strength: float = 1.0) -> void:
	_head_pitch_v -= 3.2 * strength
	_whip_v += 5.0 * strength
	_sq_v += 0.18 * strength
	_happy_t = PlanetRobots.HAPPY_S


## The light body's bar eyes become the family's rings, open toward the outer top, on the same glass.
static func _far_ring_eyes(mesh: Mesh) -> Mesh:
	var arr: Array = MeshData.arrays(mesh, 0)
	if arr[Mesh.ARRAY_COLOR] == null or arr[Mesh.ARRAY_INDEX] == null:
		return mesh
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	var box: Dictionary = {}  # side: AABB of that eye's bar
	for i: int in range(0, idx.size(), 3):
		var eye := true
		for c: int in 3:
			var p: Vector3 = pos[idx[i + c]]
			eye = eye and col[idx[i + c]].g > 0.95 and p.y > 0.6 and p.z < -0.3 and absf(p.x) < 0.2
		if not eye:
			keep.append_array(idx.slice(i, i + 3))
			continue
		var s: float = signf(pos[idx[i]].x)
		for c: int in 3:
			var p: Vector3 = pos[idx[i + c]]
			box[s] = (box[s] as AABB).expand(p) if box.has(s) else AABB(p, Vector3.ZERO)
	if box.size() != 2:
		return mesh
	arr[Mesh.ARRAY_INDEX] = keep
	var body := ArrayMesh.new()
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var parts: Array = [{"mesh": body, "keep_colors": true}]
	for s: float in box:
		var b: AABB = box[s]
		var r: float = b.size.y * 0.55
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.FORWARD)
		for i: int in 9:  # 270 degrees; the gap is centred on the outer top
			var a0: float = PI * 0.5 + i * PI / 6.0
			for t: Vector2 in [Vector2(a0, 1.0), Vector2(a0 + PI / 6.0, 1.0), Vector2(a0 + PI / 6.0, 0.6), Vector2(a0, 1.0), Vector2(a0 + PI / 6.0, 0.6), Vector2(a0, 0.6)]:
				st.add_vertex(Vector3(s * cos(t.x), sin(t.x), 0.0) * r * t.y)
		# Wind both sides the same way: seen from the front (-Z) the triangles run clockwise.
		var xf := Transform3D(Basis.from_euler(Vector3(0, -s * 0.2, 0)), Vector3(b.get_center().x, b.get_center().y, b.position.z - 0.012))
		var ring: Array = st.commit_to_arrays()
		if s < 0.0:
			var v: PackedVector3Array = ring[Mesh.ARRAY_VERTEX]
			for i: int in range(0, v.size(), 3):
				var k: Vector3 = v[i + 1]
				v[i + 1] = v[i + 2]
				v[i + 2] = k
			ring[Mesh.ARRAY_VERTEX] = v
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ring)
		parts.append(ProcMesh.part(m, xf, Color(1.0, 1.0, 0.0)))
	return ProcMesh.merge(parts)


## Behind the loading screen: every robot's parts, a file at a time. The first robot out of the Bot Bay
## read all of them in its own frame.
static func fetch_parts() -> void:
	for path: String in [WORKERS_PATH] + CREW_PATHS:
		if not _part_files.has(path):
			var held: Resource = await BuildBudget.fetch(path)
			_load_file(path)
			held = null
			await BuildBudget.check("robot parts")


static var _part_files: Dictionary = {}  # path -> read


## Read in one order: a crew file's parts lie over the ones of the same name in WORKERS_PATH.
static func _load_file(path: String) -> void:
	if _part_files.has(path):
		return
	_part_files[path] = true
	var inst: Node = (load(path) as PackedScene).instantiate()
	for n: Node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		var part: String = str(mi.name)
		_wparts[part] = _far_ring_eyes(mi.mesh) if part.contains("_far") and part.left(3) in ["sc_", "hb_"] else mi.mesh
	inst.free()


static func _load_wparts() -> void:
	if _lamp_mat != null:
		return
	for path: String in [WORKERS_PATH] + CREW_PATHS:
		_load_file(path)
	# Fixed lamps (headlights, tail lights): their colour is in the vertex colours.
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp_mat.vertex_color_use_as_albedo = true
	_visor_mat = Mats.glass(Color(0.015, 0.02, 0.028, 1.0), 0.07)
	_visor_mat.clearcoat_enabled = true
	_visor_mat.clearcoat = 0.8
	_glow_tex = pool_texture([[0.0, 1.0], [0.3, 0.55], [0.6, 0.16], [1.0, 0.0]])


## Whether its own build laid a light on the ground.
func _has_pool() -> bool:
	return not find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh is PlaneMesh).is_empty()


## Triangles and draws of a worker body near and far (tests and the art report).
static func worker_cost(base_type: String, p_look: String) -> Dictionary:
	var v := RobotVisual.new()
	v.build(base_type, p_look)
	var near: int = 0
	var draws: int = 1  # the ground glow
	for mi: MeshInstance3D in v._near:
		for s: int in mi.mesh.get_surface_count():
			near += mi.mesh.surface_get_array_index_len(s) / 3
		draws += mi.mesh.get_surface_count()
	var far: int = v._far.mesh.surface_get_array_index_len(0) / 3
	v.free()
	return {"near": near, "far": far, "near_draws": draws, "far_draws": 2}


static var _shade_tx: GradientTexture2D


## The picture of a light lying on the ground: white, and see-through towards the rim. `stops` are [place from
## the middle to the edge, how bright the eye sees it]. It must fade by its alpha. Drawn as white fading to
## black, its square was solid all the same: thick air lit it (Rime, 23 Dec 2026) and a picture with a clear
## background showed it as a black square behind the robot. tests/test_robot_cards.gd, tools/bot_square.gd.
static func pool_texture(stops: Array) -> GradientTexture2D:
	var screen: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var g := Gradient.new()
	var at := PackedFloat32Array()
	var cols := PackedColorArray()
	for k: int in 17:
		var x := k / 16.0
		var i := 0
		while i < stops.size() - 2 and x > float(stops[i + 1][0]):
			i += 1
		var v := remap(x, stops[i][0], stops[i + 1][0], stops[i][1], stops[i + 1][1])
		at.append(x)
		# Alpha is no colour, so it is not decoded. OpenGL adds light in screen colours, where the decoded
		# value left less than half the glow: 1.45 gives it the strength it always had (measured).
		cols.append(Color(1, 1, 1, pow(v, 1.45) if screen else Color(v, v, v).srgb_to_linear().r))
	g.offsets = at
	g.colors = cols
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


static func _shade_tex() -> GradientTexture2D:
	if _shade_tx == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 0.8, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0)])
		_shade_tx = GradientTexture2D.new()
		_shade_tx.gradient = g
		_shade_tx.fill = GradientTexture2D.FILL_RADIAL
		_shade_tx.fill_from = Vector2(0.5, 0.5)
		_shade_tx.fill_to = Vector2(1.0, 0.5)
		_shade_tx.width = 64
		_shade_tx.height = 64
	return _shade_tx


func _hero(c: Color, seed_: float, lk: Dictionary, metal: float = 0.0, rough: float = 0.4, cover_add: float = 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = Mats.worn_paint(c, clampf(float(lk["cover"]) + cover_add, 0.0, 1.0), float(lk["rust"]), _seed + seed_, float(lk["grime"]))
	m.shader = HERO_PAINT
	m.set_shader_parameter("clearcoat", float(lk["coat"]) if metal < 0.5 else 0.0)
	m.set_shader_parameter("paint_roughness", rough)
	m.set_shader_parameter("paint_metallic", metal)
	m.set_shader_parameter("dust", float(lk["dust"]))
	m.set_shader_parameter("specks", float(lk["specks"]))
	m.set_shader_parameter("edge_wear", float(lk["edge"]))
	m.set_shader_parameter("rust_stain", minf(float(lk["rust"]) * 1.2, 1.0))
	m.set_shader_parameter("metallic_bare", 0.3)
	m.set_shader_parameter("rim_strength", 0.06)
	m.set_shader_parameter("fade", 0.3 if look == "salvage" else 0.05)
	m.set_shader_parameter("sun_dir", _sun_dir)
	if type_id in ["scoopie", "haulbug"]:
		# Keep the job colour broad across a worn shell, with light catching the lip of each cover.
		m.set_shader_parameter("stain", lerpf(0.3, 0.6, float(lk["rust"])))
		m.set_shader_parameter("rim_strength", 0.13)
	_paint_mats.append(m)
	return m


func _tool_finish(c: Color, lk: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WORKER_TOOL
	mat.set_shader_parameter("hauler", type_id == "haulbug")
	mat.set_shader_parameter("paint_color", c)
	mat.set_shader_parameter("wear", float(lk["rust"]))
	mat.set_shader_parameter("seed", _seed)
	return mat


## An upgrade level may have its own version of a part: "sc_bucket_salvage" stands in for "sc_bucket"
## on a Mk I. A crew file only has to hold the part under that name.
func _part_at(part: String) -> String:
	var own: String = part + "_" + look
	return own if _wparts.has(own) else part


## A glb part as a MeshInstance3D under `parent`, at `pos`, with this robot's materials on its
## surfaces (by surface material name).
func _wpart(parent: Node3D, part: String, pos: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _wparts[_part_at(part)]
	mi.position = pos
	for i: int in mi.mesh.get_surface_count():
		var src: Material = mi.mesh.surface_get_material(i)
		var key: String = src.resource_name if src else ""
		if _mats.has(key):
			mi.set_surface_override_material(i, _mats[key])
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = FAR_M
	mi.visibility_range_end_margin = 3.0
	parent.add_child(mi)
	_near.append(mi)
	_mid_parts.append([mi, part, null])
	return mi


## The shell of a worker: each job on the Scoopie's chassis has its own, with its fittings on it.
func _shell_part(pre: String) -> String:
	match type_id:
		"seedling", "finder", "multibot":
			return "sc_body_" + type_id
		"drip":
			return "sc_body_drip_" + look
	return pre + "body"


func _build_worker(base_type: String) -> void:
	_load_wparts()
	_worker = true
	var pre: String = "sc_" if base_type == "scoopie" else "hb_"
	var a: Dictionary = SC if base_type == "scoopie" else HB
	var lk: Dictionary = WORKER_LOOKS[look]
	# [r3] Paint by type (Seedling, Drip, Multibot have their own), else the base body's.
	var paint: Dictionary = WORKER_PAINT[type_id] if WORKER_PAINT.has(type_id) else WORKER_PAINT[base_type]
	var cols: Array = paint["body"]
	var eye_c: Color = paint["eye"]
	var glow: Color = paint["ring"]
	var lit: bool = look in ["modern", "hover"]
	_ring_mat = _glow(glow, float(lk["ring"]))
	_beacon_mat = Mats.lamp(AMBER, 1.5)
	_status_mat = Mats.lamp(glow, 1.0)
	# The role colour paints the shell ("paint") and the second colour the panels ("accent"); the
	# booms, clamps, fork and bucket are worked parts in a deeper, more worn role colour.
	var role: Color = cols[0]
	var second: Color = cols[1]
	var worked_c: Color = paint.get("worked", role.darkened(0.06))
	if not _theme.is_empty():
		role = _theme["paint"]
		second = WorkerTheme.panels(_theme)
		worked_c = role.lerp(_theme["accent"], 0.28).darkened(0.06)
		glow = _theme["glow"]
		eye_c = glow
	elif settler_livery():
		# shell and head in Settler white, the kind's own colour on the band plates and the tool
		var band: Color = paint.get("worked", cols[0])
		role = SETTLER_SHELL[look]
		second = band
		worked_c = band.darkened(0.06)
	# A Mk I has no paint left on its panels and tool: bare rusty iron, whatever the kind's colour.
	var junk: bool = look == "salvage"
	var panel: Color = IRON if junk else second
	var tool_c: Color = IRON_TOOL if junk else worked_c
	if junk:
		role = scrap(role)
	_mats = {
		"paint": _hero(role, 3.0, lk, 0.0, 0.36),
		"accent": _hero(panel, 11.0, lk, 0.0, 0.38, -0.02),
		"trim": _hero(Color(0.16, 0.17, 0.19), 7.0, lk, 0.35, 0.42, 0.05),
		"dark": _hero(Color(0.1, 0.105, 0.115), 5.0, lk, 0.85, 0.3, 0.1),
		"steel": Mats.metal("steel"),
		"glass": _visor_mat,
		"lamp": _lamp_mat,
		"glow": _glow(glow, 2.6),
	}
	theme_paint(_mats["paint"], null if junk else _mats["accent"])
	var worked: ShaderMaterial = _tool_finish(tool_c, lk) if type_id == "haulbug" else _hero(tool_c, 13.0, lk, 0.0, 0.4, -0.04)
	if type_id == "scoopie":
		_mats["bucket"] = _tool_finish(tool_c, lk)
	elif base_type == "scoopie":
		_mats["bucket"] = _hero(tool_c.darkened(0.06), 17.0, lk, 0.1, 0.4, -0.08)
		(_mats["bucket"] as ShaderMaterial).set_shader_parameter("edge_wear", 1.0)
	# The mechanics chip to dark steel, not to the shell's warm primer, and rust less.
	for key: String in ["trim", "dark"]:
		var dm: ShaderMaterial = _mats[key]
		dm.set_shader_parameter("chip_color", Color(0.2, 0.19, 0.185))
		dm.set_shader_parameter("rust_amount", float(lk["rust"]) * 0.4)
		dm.set_shader_parameter("paint_coverage", clampf(float(lk["cover"]) + 0.14, 0.0, 0.98))
		dm.set_shader_parameter("dust", float(lk["dust"]) * 0.6)
	# Unsprung: axles and wheels (hover pods hang on the body instead). The body rides above.
	_base = _node(self, Vector3.ZERO)
	move_child(_base, 0)
	if not hover:
		# [a1] Shadow budget (perf track: 6 casters a robot; a crew of 26 had 714): the axle frame and
		# the wheels stand inside the body's own shadow, so they cast none. Body, head shell and the
		# working tool keep theirs.
		_wpart(_base, pre + "base", Vector3.ZERO, false)
		for p: Vector3 in a["wheels"]:
			var w := _node(_base, p)
			w.set_meta("r", float(a["wheel_r"]))
			# A Mk I has one wheel off something else.
			var odd: bool = _wheels.size() == ODD_WHEEL and _wparts.has(pre + "tyre_odd_" + look)
			_wpart(w, pre + ("tyre_odd" if odd else "tyre"), Vector3.ZERO, false)
			if lit:
				_wpart(w, pre + "hub_glow", Vector3.ZERO, false)
			_wheels.append(w)
	else:
		for p: Vector3 in a["pods"]:
			var pod := _node(_body, p)
			_wpart(pod, pre + "pod", Vector3.ZERO, false)
			_wpart(pod, pre + "pod_glow", Vector3.ZERO, false)
			_pods.append(pod)
	# [r3] Two-tone: the body's trim panels in the second (pale) colour over the role colour.
	var dark_trim: Material = _mats["trim"]
	# (Settler livery: the panels stay shell white, so the band plates are the one colour.)
	_mats["trim"] = _hero((role if settler_livery() else panel).darkened(0.04), 19.0, lk, 0.0, 0.4, -0.02)
	_wpart(_body, _shell_part(pre))
	_mats["trim"] = dark_trim
	_wpart(_body, pre + "lamps", Vector3.ZERO, false)
	if lit:
		_wpart(_body, pre + "body_glow", Vector3.ZERO, false)
	if look == "salvage":
		# The patch plate and the loose cable come off another machine: its paint.
		var own: Material = _mats["accent"]
		_mats["accent"] = _hero(Color(0.3, 0.5, 0.5), 23.0, lk, 0.0, 0.5, -0.1)
		_wpart(_body, pre + "patch")
		_wpart(_body, pre + "guts", Vector3.ZERO, false)
		_mats["accent"] = own
	elif look == "restored":
		_wpart(_body, pre + "patch")  # mended, not replaced
	_wpart(_body, pre + "ring", Vector3.ZERO, false).set_surface_override_material(0, _ring_mat)
	_wpart(_body, pre + "status", Vector3.ZERO, false).set_surface_override_material(0, _status_mat)
	# [r3] Head: the family face (PlanetRobots.face: a big round shell in the role colour, a dark
	# glossy visor, two glowing crescent eyes, ear discs with a lit ring) on a short dark neck at
	# the old head pivot. _head stays the neck, so the head nods and glances from below; the face
	# sets _eye / _eye_mat (blink, rest). Its meshes join the near set (far view, budget): the eyes,
	# the ear discs and the ear rings are merged to one mesh each, the shell and discs get vertex
	# colours (soft occlusion, no edges) for the hero paint, all cached with the glb parts.
	var sc: bool = base_type == "scoopie"
	# The loader stands tall over its short wheelbase. The hauler peers out over a low, wide cab.
	var hw: float = 0.52 if sc else 0.56
	var squash: float = 0.8 if sc else 0.64
	_head = _node(_body, a["head"])
	var neck := MeshInstance3D.new()
	if not _wparts.has("r3_neck"):
		var nk := ArrayMesh.new()
		nk.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ProcMesh.cyl(0.085, 0.11, 0.16, 12).surface_get_arrays(0))
		_wparts["r3_neck"] = nk
	neck.mesh = _wparts["r3_neck"]
	neck.position = Vector3(0, 0.05, 0.0)
	neck.material_override = _mats["dark"]
	neck.visibility_range_end = FAR_M
	neck.visibility_range_end_margin = 3.0
	neck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(neck)
	_near.append(neck)
	_mid_parts.append([neck, "r3_neck", null])
	var head_at := Vector3(0, 0.175, -0.01) if sc else Vector3(0, 0.17, -0.02)
	var helmet := _hero(scrap_head(type_id) if junk else role, 29.0, lk, float(_theme.get("metal", 0.0)), 0.34, 0.02)
	helmet.set_shader_parameter("moss", float(_theme.get("moss", 0.0)))
	var face: Node3D = PlanetRobots.face(self, _head, head_at, hw, helmet, _mats["trim"], eye_c,
		{"antenna": false, "squash": squash, "energy": float(lk["eye"])})
	_head = face.get_parent()
	if type_id in ["scoopie", "haulbug"]:  # the job variants carry their fittings on the body
		_wpart(_head, pre + "guard", Vector3.ZERO, false)
	elif _wparts.has(pre + "headpatch_" + look):
		_wpart(_head, pre + "headpatch", Vector3.ZERO, false)
	var vcol := func(m: Mesh, key: String) -> Mesh:
		if not _wparts.has(key):
			var arr: Array = m.surface_get_arrays(0)
			var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var vc := PackedColorArray()
			vc.resize(nrm.size())
			for i: int in nrm.size():
				vc[i] = Color(lerpf(0.55, 1.0, smoothstep(-0.9, 0.25, nrm[i].y)), 0.12, 0.0, 1.0)
			arr[Mesh.ARRAY_COLOR] = vc
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			_wparts[key] = am
		return _wparts[key]
	var groups: Dictionary = {}
	for n: Node in face.find_children("*", "MeshInstance3D", true, false):
		var fm: MeshInstance3D = n
		var gk: String = "%s|%d" % [fm.get_parent().name, fm.material_override.get_instance_id()]
		if not groups.has(gk):
			groups[gk] = []
		(groups[gk] as Array).append(fm)
	var gi: int = 0
	for gk: String in groups:
		var ms: Array = groups[gk]
		var key: String = "r3_face_%.3f_%d" % [hw, gi]
		gi += 1
		# The eyes stay two meshes: the face's expressions swap each eye's shape.
		if ms.size() > 1 and (ms[0] as MeshInstance3D).get_parent() != _eye:
			if not _wparts.has(key):
				var st := SurfaceTool.new()
				for m: MeshInstance3D in ms:
					st.append_from(m.mesh, 0, m.transform)
				_wparts[key] = st.commit()
			(ms[0] as MeshInstance3D).mesh = _wparts[key]
			(ms[0] as MeshInstance3D).transform = Transform3D.IDENTITY
			for m: MeshInstance3D in ms.slice(1):
				m.get_parent().remove_child(m)
				m.free()
			ms = [ms[0]]
		for fm: MeshInstance3D in ms:
			if fm.material_override is ShaderMaterial:
				fm.mesh = vcol.call(fm.mesh, key + "_vc")
			elif not fm.mesh is ArrayMesh:
				if not _wparts.has(key):
					var am := ArrayMesh.new()
					am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fm.mesh.surface_get_arrays(0))
					_wparts[key] = am
				fm.mesh = _wparts[key]
			fm.visibility_range_end = FAR_M
			fm.visibility_range_end_margin = 3.0
			_near.append(fm)
			if fm.get_parent() != _eye:
				_mid_parts.append([fm, (key + ("_vc" if fm.material_override is ShaderMaterial else "")).replace(".", "_"), null])
	# [a1] Of the face only the big shell casts a shadow (visor, eyes, ear discs and rings lie on it).
	var shell_fm: MeshInstance3D = null
	for fn: Node in face.find_children("*", "MeshInstance3D", true, false):
		var fmi: MeshInstance3D = fn
		if shell_fm == null or fmi.get_aabb().get_volume() > shell_fm.get_aabb().get_volume():
			shell_fm = fmi
	for fn: Node in face.find_children("*", "MeshInstance3D", true, false):
		if fn != shell_fm:
			(fn as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var top: Vector3 = head_at + Vector3(0, hw * squash * 0.5, 0)
	if sc:
		# The old whip antenna with its amber beacon, up on the new crown.
		_antenna = _node(_head, top + Vector3(0.11, -0.035, 0.05))
		_antenna.scale = Vector3(2.1, 1.75, 2.1) if type_id == "scoopie" else Vector3.ONE * 1.6
		_wpart(_antenna, pre + "antenna", Vector3.ZERO, false)
		_wpart(_antenna, pre + "beacon", Vector3.ZERO, false).set_surface_override_material(0, _beacon_mat)
		_mats["accent"] = worked
		_arm = _node(_body, a["boom"])
		_wpart(_arm, pre + "boom")
		_bucket = _node(_arm, (a["bucket"] as Vector3) - (a["boom"] as Vector3))
		var shovel: MeshInstance3D = _wpart(_bucket, pre + "bucket")
		if type_id == "scoopie":
			shovel.extra_cull_margin = 0.1  # the tool shader flares the cutting edge by 9 cm per side
		for s: float in [-1.0, 1.0]:
			var foot: Vector3 = (a["ram_foot"] as Vector3) * Vector3(s, 1, 1)
			var ear: Vector3 = ((a["ram_ear"] as Vector3) - (a["boom"] as Vector3)) * Vector3(s, 1, 1)
			var barrel := _node(_body, foot)
			_wpart(barrel, pre + "ram_cyl", Vector3.ZERO, false)
			var rod := _node(_body, foot)
			_wpart(rod, pre + "ram_rod", Vector3.ZERO, false)
			_rams.append([barrel, rod, foot, ear])
		hopper_point = Vector3(0, 0.66, 0.12)
		back_point = Vector3(0, 0.62, 0.62)
		emitter_point = Vector3(0, 0.1, -0.74)
		nozzle_point = Vector3(0, 0.5, -0.5)
		fork_point = Vector3(0, 0.12, -0.72)
		_aim_rams()
	else:
		for s: float in [-1.0, 1.0]:
			# Two feelers up on the crown of the new head.
			var f := _node(_head, top + Vector3(s * 0.12, -0.03, 0.03))
			f.scale = Vector3(s * 2.0, 1.25, 1.7)
			_wpart(f, pre + "feeler", Vector3.ZERO, false)
			if s > 0.0:
				_wpart(f, pre + "beacon", Vector3.ZERO, false).set_surface_override_material(0, _beacon_mat)
			_feelers.append(f)
		_mats["accent"] = worked
		_arm = _node(_body, a["fork"])
		_wpart(_arm, pre + "fork").scale = Vector3(1.08, 1, FORK_LONG)
		for s: float in [-1.0, 1.0]:
			var c := _node(_body, (a["hinge"] as Vector3) * Vector3(s, 1, 1))
			_wpart(c, pre + ("clamp_r" if s > 0.0 else "clamp_l")).scale = Vector3(1, 1.12, 1.16)
			c.set_meta("side", s)
			c.rotation.z = CLAMP_OPEN * s
			_clamps.append(c)
		_meter = _node(_body, a["meter"])
		_wpart(_meter, pre + "meter", Vector3.ZERO, false).set_surface_override_material(0, _status_mat)
		_meter.scale.x = 0.001
		_meter.visible = false
		_bed_at = a["bed"]
		# SphereBales stacks the bales 0.12 m above the hopper point: on the deck.
		hopper_point = _bed_at - Vector3(0, 0.12, 0)
		fork_point = Vector3(0, 0.125, -0.8)
		emitter_point = Vector3(0, 0.45, -0.62)
	# One cheap mesh for the far view.
	_far = MeshInstance3D.new()
	_far.mesh = _wparts[pre + "far"]
	_show_far_load(false)
	_far_mat = ShaderMaterial.new()
	_far_mat.shader = WORKER_FAR
	# [r3] Far away the shell and the worked parts (the far mesh's "accent": booms, bucket, fork)
	# are both the role colour, so a robot is told by its colour across the field.
	# A Mk I is rust and scrap out there too.
	var stain: float = FAR_RUST[look]
	_far_mat.set_shader_parameter("paint", role.lerp(IRON_TOOL, stain))
	_far_mat.set_shader_parameter("accent", tool_c if junk else role.darkened(0.12))
	_far_mat.set_shader_parameter("kit", second.lerp(IRON_TOOL, stain))
	_far_mat.set_shader_parameter("glow", glow)
	_far.material_override = _far_mat
	_far.visibility_range_begin = FAR_M
	_far.visibility_range_begin_margin = 3.0
	add_child(_far)
	# [a1] Wider than the robot: under the chassis the glow is hidden from the play camera, so what
	# reads is the spill round it (it was the robot's own footprint: nothing showed).
	_lay_glow(Vector2(2.9, 3.4) if base_type == "haulbug" else Vector2(2.8, 3.0), Vector2(1.5, 2.1) if base_type == "haulbug" else Vector2(1.4, 1.6))
	_glance_t = randf_range(0.5, 3.0)
	_tint_ground()


## The robot's light on the ground (the owner's world target: a robot's glow on the ground under it; Lucas,
## 26 Dec 2026: "The robots can and should have glow under them"), and the soft shade where it stands.
func _lay_glow(size: Vector2, contact: Vector2) -> void:
	_ground = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = size
	_ground.mesh = q
	_ground_mat = StandardMaterial3D.new()
	_ground_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ground_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ground_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ground_mat.disable_fog = true  # added light: with fog on it a thick air drew the whole square
	_ground_mat.albedo_texture = _glow_tex
	_ground_mat.disable_receive_shadows = true
	_ground.material_override = _ground_mat
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Just under the ring, above the litter and slabs the robot stands among.
	_ground.position = Vector3(0, 0.09, 0.05)
	add_child(_ground)
	if contact == Vector2.ZERO:  # afloat
		return
	# [a1] Contact: a soft dark patch under the chassis, on the same found floor as the glow, so a
	# parked robot does not float at night or in shade (one draw; it rides under the glow plane).
	var shade := MeshInstance3D.new()
	var sq := PlaneMesh.new()
	sq.size = contact
	shade.mesh = sq
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _shade_tex()
	sm.albedo_color = Color(0.03, 0.035, 0.05, 0.42)
	sm.render_priority = -2
	shade.material_override = sm
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.position = Vector3(0, -0.012, -0.05)
	shade.name = "contact"
	_ground.add_child(shade)


## Bales on the Haul Bug's bed. The globe's crew hangs them as a "Cargo" node next to the visual,
## which animate() counts; previews and tests call this.
func set_load(n: int) -> void:
	_load = maxi(n, 0)


## The real load belongs to SphereBales. Animate only its last pair of visual meshes, keeping
## the supplied orientation, size and final stack position. Never create another bale here.
func _seat_bale() -> void:
	if is_instance_valid(_lift_bale):
		_lift_bale.transform = _lift_rest
	if is_instance_valid(_lift_strap):
		_lift_strap.transform = _lift_rest
	release_bale()


## A scale may receive the load while the last bale is still in motion.
## Leave the current pose for the chute animation.
func release_bale() -> void:
	_lift_bale = null
	_lift_strap = null
	_lift_time = -1.0
	_reach_left = 0.0


## A successful pickup is distinct from loading a saved stack. Even at
## the visible cap the latest bale can travel into the top slot.
func lift_bale(cargo: Node3D, source: MeshInstance3D = null) -> void:
	if Settings.reduced_motion or _is_far or _clamps.is_empty():
		return
	_load = cargo.get_child_count() >> 1
	_load_seen = _load
	_lift_bale = cargo.get_child(-2) as Node3D
	_lift_strap = cargo.get_child(-1) as Node3D
	_lift_rest = _lift_bale.transform
	_lift_time = 0.0
	_pitch_v -= 0.35  # the weight first goes onto the nose
	# Don't draw a long pull across the yard if a physics body got nudged
	# away or the drive recovered from a blocked street.
	if source and source.global_position.distance_squared_to(global_position) < 4.0 * 4.0:
		_reach_from = source.global_transform
		_reach_side = -1.1 if cargo.to_local(_reach_from.origin).x < 0.0 else 1.1
		_reach_left = FORK_REACH_S
		_lift_bale.global_transform = _reach_from
		_lift_strap.transform = _lift_bale.transform


## The far mesh of a job robot carries its kit in a few blocks: the scanner, drum, tank or rack is
## what tells it from a Scoopie. Merged into the one mesh, so it is still one draw.
func _far_with_kit(part: String) -> Mesh:
	if type_id not in ["finder", "seedling", "drip", "multibot"]:
		return _wparts[part]
	var key := "%s|%s|%s" % [part, type_id, look]
	if _wparts.has(key):
		return _wparts[key]
	# Vertex colours as worker_far.gdshader reads them: R light, G which paint.
	var pale := Color(1.0, 0.22, 0.0)
	var dark := Color(1.0, 0.66, 0.0)
	var lit := Color(1.0, 1.0, 0.0)
	var shell := Color(1.0, 0.0, 0.0)
	var lying := Vector3(0, 0, 90)
	var top: Vector3 = hopper_point + Vector3(0, 0.08, 0.12)
	var parts: Array = [{"mesh": _wparts[part], "keep_colors": true}]
	match type_id:
		"finder":
			var at := top + Vector3(0, 0.35, 0.08)
			parts.append(ProcMesh.part(ProcMesh.cyl(0.035, 0.035, 0.35, 5), ProcMesh.xf(at - Vector3(0, 0.175, 0)), dark))
			parts.append(ProcMesh.part(ProcMesh.cyl(0.16, 0.09, 0.09, 9), ProcMesh.xf(at), dark))
			parts.append(ProcMesh.part(ProcMesh.cyl(0.15, 0.15, 0.02, 9), ProcMesh.xf(at + Vector3(0, 0.055, 0)), lit))
		"seedling":
			var at := top + Vector3(-0.07, 0.05, 0.1)
			parts.append(ProcMesh.part(ProcMesh.cyl(0.115, 0.135, 0.28, 9), ProcMesh.xf(at + Vector3(0, 0.14, 0)), pale))
			parts.append(ProcMesh.part(ProcMesh.cyl(0.115, 0.115, 0.02, 9), ProcMesh.xf(at + Vector3(0, 0.29, 0)), lit))
			for s: float in [-1.0, 1.0]:
				parts.append(ProcMesh.part(ProcMesh.sphere(0.06, 6, 3), ProcMesh.xf(at + Vector3(s * 0.06, 0.46, 0), Vector3(0, 0, -s * 28.0), Vector3(1.2, 0.4, 0.8)), shell))
			parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.018, 0.18, 0.018)), ProcMesh.xf(at + Vector3(0, 0.37, 0)), shell))
		"drip":
			if hover:
				parts.append(ProcMesh.part(ProcMesh.sphere(0.16, 9, 5), ProcMesh.xf(hopper_point + Vector3(0, 0.42, 0.17)), lit))
			elif look == "salvage":
				parts.append(ProcMesh.part(ProcMesh.cyl(0.14, 0.14, 0.42, 9), ProcMesh.xf(top + Vector3(0, 0.14, 0.02), lying), pale))
			else:
				parts.append(ProcMesh.part(ProcMesh.cyl(0.145, 0.145, 0.42, 9), ProcMesh.xf(back_point, lying), pale))
				for s: float in [-1.0, 1.0]:
					parts.append(ProcMesh.part(ProcMesh.cyl(0.06, 0.145, 0.07, 9), ProcMesh.xf(back_point + Vector3(s * 0.245, 0, 0), Vector3(0, 0, -s * 90.0)), pale))
		"multibot":
			var at := top + Vector3(0, 0.15, 0.12)
			parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.6, 0.035, 0.2)), ProcMesh.xf(at), dark))
			parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.3, 0.22, 0.03)), ProcMesh.xf(at - Vector3(0, 0.11, 0)), dark))
			parts.append(ProcMesh.part(ProcMesh.cyl(0.055, 0.055, 0.18, 7), ProcMesh.xf(at + Vector3(-0.22, 0.11, 0)), pale))
			parts.append(ProcMesh.part(ProcMesh.cyl(0.055, 0.055, 0.2, 7), ProcMesh.xf(at + Vector3(0, 0.075, 0), lying), lit))
			parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.11, 0.06, 0.13)), ProcMesh.xf(at + Vector3(0.22, 0.05, 0)), pale))
	_wparts[key] = ProcMesh.merge(parts)
	return _wparts[key]


## Far away the one mesh shows an empty bed or a full one.
func _show_far_load(loaded: bool) -> void:
	var part := ("sc_far" if _bucket != null else ("hb_far_carry" if loaded else "hb_far_open"))
	if hover:
		part = "sc_far_hover" if _bucket != null else ("hb_far_hover_carry" if loaded else "hb_far_hover")
	_far.mesh = _far_with_kit(part)


func _bed_impulse(loading: bool) -> void:
	_sq_v += -0.55 if loading else 0.4
	# Positive pitch lowers the back of a machine facing -Z.
	_pitch_v += 0.62 if loading else -0.38
	_clamp_kick = 0.31


func _haul_load(cargo: Node3D, delta: float) -> void:
	if cargo != null:
		_load = cargo.get_child_count() >> 1
	elif get_parent() is SphereBot:
		_load = 0
	if _load != _load_seen:
		_seat_bale()
		# The first frame after streaming in or restoring a save already has a seated load.
		if _load_seen >= 0:
			if _load > _load_seen and cargo != null and not Settings.reduced_motion:
				lift_bale(cargo)
			else:
				_bed_impulse(_load > _load_seen)
		_load_seen = _load
	if _lift_time < 0.0:
		return
	if Settings.reduced_motion or not is_instance_valid(_lift_bale) or not is_instance_valid(_lift_strap):
		_seat_bale()
		return
	if _reach_left > 0.0:
		# The world-space reach needs this frame's suspension pose.
		return
	_lift_time += delta
	if _lift_time >= FORK_LIFT_S + BALE_FLIGHT_S:
		_seat_bale()
		_bed_impulse(true)
		return
	# In deck space the tips are 23 cm below the bed. The fork snaps up, then the bale clears
	# the low cab and falls into its own slot. Keep the arc low as the stack gets taller.
	var lift: float = smoothstep(0.0, FORK_LIFT_S, _lift_time)
	var u: float = maxf(0.0, (_lift_time - FORK_LIFT_S) / BALE_FLIGHT_S)
	var arc: float = 4.0 * u * (1.0 - u)
	var start := FORK_SEAT + Vector3.UP * (0.14 * lift)
	var target: Vector3 = _lift_rest.origin
	var pos: Vector3 = start.lerp(target, smoothstep(0.0, 1.0, u))
	pos.y = lerpf(start.y, target.y, u) + arc * (1.25 - 0.3 * target.y)
	var turn := Basis(Vector3.RIGHT, 0.25 * arc)
	_lift_bale.transform = Transform3D(turn * _lift_rest.basis, pos)
	_lift_strap.transform = _lift_bale.transform


## A hauler already turning towards its next job must still pick
## up from the old world point. Lead side loads around the cab.
func _reach_bale(cargo: Node3D, delta: float) -> void:
	_reach_left = maxf(0.0, _reach_left - delta)
	var t := 1.0 - smoothstep(0.0, FORK_REACH_S, _reach_left)
	var from := cargo.global_transform.affine_inverse() * _reach_from
	var pose := from.interpolate_with(Transform3D(_lift_rest.basis, FORK_SEAT), t)
	var arc := 4.0 * t * (1.0 - t)
	var behind := smoothstep(-1.2, 0.3, from.origin.z)
	pose.origin.x += arc * behind * _reach_side
	pose.origin.y += arc * (0.22 + 0.42 * behind)
	pose.origin.z -= 0.55 * arc * t * behind
	_lift_bale.transform = pose
	_lift_strap.transform = pose


## The rams between the tub and the booms: each barrel looks at its boom ear, each rod back.
func _aim_rams() -> void:
	if _arm == null:
		return
	for r: Array in _rams:
		var foot: Vector3 = r[2]
		var ear: Vector3 = _arm.transform * (r[3] as Vector3)
		var d: Vector3 = ear - foot
		if d.length_squared() < 0.0001:
			continue
		(r[0] as Node3D).transform = Transform3D(Basis.looking_at(d, Vector3.UP), foot)
		(r[1] as Node3D).transform = Transform3D(Basis.looking_at(-d, Vector3.UP), ear)


func _tint_ground() -> void:
	if _ground_mat == null or (_ring_mat == null and _worker):
		return
	var c: Color = _ring_mat.emission if _worker else _theme.get("glow", WARM)
	var k: float = 0.62 + 0.14 * float(_ring_mat.get_meta("base")) if _worker else 0.9
	_ground_mat.albedo_color = Color(c.r * k, c.g * k, c.b * k, 1.0)
	if _far_mat != null:
		_far_mat.set_shader_parameter("glow", c)


## A base's floor is drawn and solid higher than the globe's own ground, which is all the crew's way-
## finding knows: the yard slabs by 8 cm, Ochre's sand by up to 90, Rime's snow by over 2 m. The wheels
## sat that deep in it (on Rime the whole robot drove under the snow). The whole robot stands up on whatever is drawn there.
func _stand_on_floor(delta: float) -> void:
	_floor_t -= delta
	var look_now: bool = _floor_t <= 0.0
	if look_now:
		_floor_t = 0.5
		_find_floor()
	if not full_body and not look_now and _floor_up == _floor_to:
		return
	if full_body or look_now:  # one drawn as its far mesh asks twice a second
		_floor_to = _floor_height()
	# On a drift's side it leans with the slope, or the uphill wheels dig in and the others hang.
	var lean := Quaternion(Vector3.UP, _floor_n)
	if not quaternion.is_equal_approx(lean):
		quaternion = quaternion.slerp(lean, clampf(delta * 8.0, 0.0, 1.0)) if _stood else lean
	var up: float = move_toward(_floor_up, _floor_to, delta * 6.0) if _stood else _floor_to
	_stood = true
	if up == _floor_up:
		return
	var badge: Node3D = get_parent().get_node_or_null("Badge") as Node3D
	if badge != null:
		badge.position.y += up - _floor_up
	_floor_up = up
	position.y = up


func _find_floor() -> void:
	_pad = null
	_floors = []
	var bot: SphereBot = get_parent() as SphereBot
	if bot == null or not is_inside_tree():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) > FLOOR_FAR_M * FLOOR_FAR_M:
		return
	for n: Node in get_tree().get_nodes_in_group(OutpostPad.GROUP):
		if (n as Node3D).global_position.distance_squared_to(global_position) < 400.0:
			_pad = n
			return
	var u: Vector3 = bot.dir
	var at: Vector3 = bot.global_position
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + u * FLOOR_MOST_M, at - u * 0.3, PhysLayers.WORLD))
	if hit.is_empty():
		return
	var body: Node = hit["collider"]
	if not body.has_meta("floors"):  # once a site: the mesh its ground is
		var found: Array = []
		if body.get_parent() is Node3D:
			for k: String in FLOOR_NAMES:
				found.append_array(body.get_parent().find_children(k, "MeshInstance3D", true, false))
		body.set_meta("floors", found)
	_floors = body.get_meta("floors")
	if _floors.is_empty():
		_floors = _site_floors(body)


## A site's low ground has no body of its own (Anvil's yards): the ray went through to the globe.
## The site itself is asked then; what it drew last is remembered with it.
func _site_floors(body: Node) -> Array:
	var found: Array = []
	var globe: Node = body.get_parent()
	while globe != null and not globe.has_node(^"Sites"):
		globe = globe.get_parent()
	if globe == null:
		return found
	for place: Node in globe.get_node(^"Sites").get_children():
		for s: Node in place.get_children():
			var site: SitePrefab = s as SitePrefab
			if site == null or not is_instance_valid(site.content) or site.global_position.distance_squared_to(global_position) > SITE_NEAR_M * SITE_NEAR_M:
				continue
			if not site.content.has_meta("floors"):
				if not site.is_built:
					continue
				var its: Array = []
				for k: String in FLOOR_NAMES:
					its.append_array(site.content.find_children(k, "MeshInstance3D", true, false))
				site.content.set_meta("floors", its)
			found.append_array(site.content.get_meta("floors"))
	return found


## How far it is drawn over its own ground now (m).
func floor_up() -> float:
	return _floor_up


## How far the floor lies over the robot's own ground (m).
func _floor_height() -> float:
	var bot: SphereBot = get_parent() as SphereBot
	if bot == null:
		return 0.0
	var at: Vector3 = bot.global_position - bot.dir * bot.hover
	# The robot itself only leans seven tenths of a slope: its back wheels hung 10 cm over a hillside.
	_floor_n = Vector3.UP if hover or floats else (bot.global_basis.inverse() * bot._normal).normalized()
	if is_instance_valid(_pad) and _pad.is_inside_tree():
		var l: Vector3 = _pad.global_transform.affine_inverse() * at
		var edge: float = PAD_HALF_M - maxf(absf(l.x), absf(l.z))
		return clampf(PAD_TOP_M - l.y, 0.0, 0.12) * smoothstep(-0.35, 0.25, edge)
	var up: float = 0.0
	for f: Variant in _floors:
		if not is_instance_valid(f) or not (f as Node3D).is_visible_in_tree():
			continue
		var mi: MeshInstance3D = f
		var inv: Transform3D = mi.global_transform.affine_inverse()
		var tm: TriangleMesh = mi.mesh.generate_triangle_mesh() if mi.mesh != null else null
		var hit: Dictionary = tm.intersect_ray(inv * (at + bot.dir * FLOOR_MOST_M), (inv.basis * -bot.dir).normalized()) if tm != null else {}
		if not hit.is_empty():
			var over: float = (mi.global_transform * (hit["position"] as Vector3) - at).dot(bot.dir)
			if over > up:
				up = over
				var n: Vector3 = (bot.global_basis.inverse() * (mi.global_basis * (hit["normal"] as Vector3))).normalized()
				n = n if n.y > 0.0 else -n
				_floor_n = n if n.y > 0.7 else _floor_n
	return maxf(up, _deck_height(bot, at)) if not bot.hull.is_empty() else up


## Steel decks, slabs and steps up to DECK_M high have a body and no name of their own: robots drove
## through them up to the axles. The nose is asked too, so it climbs before it is at the edge.
const DECK_M: float = 0.7
static var _deck_ray: PhysicsRayQueryParameters3D


func _deck_height(bot: SphereBot, at: Vector3) -> float:
	if _deck_ray == null:
		_deck_ray = PhysicsRayQueryParameters3D.new()
		_deck_ray.collision_mask = PhysLayers.WORLD
	var space := get_world_3d().direct_space_state
	var out: float = 0.0
	for ahead: float in [0.0, float(bot.hull[1])]:
		var foot: Vector3 = at + bot.heading * ahead
		_deck_ray.from = foot + bot.dir * (DECK_M + 0.05)
		_deck_ray.to = foot
		var hit: Dictionary = space.intersect_ray(_deck_ray)
		if not hit.is_empty() and absf((hit["normal"] as Vector3).dot(bot.dir)) > 0.8:
			out = maxf(out, ((hit["position"] as Vector3) - at).dot(bot.dir))
	return out if out > 0.06 else 0.0


## A few times a second: near or far, the glow on the ground (the Locker can recolour the lights),
## the sun for the paint's rim.
func _slow_tick() -> void:
	_tint_ground()
	if not _clamps.is_empty():
		var cargo: Node = get_parent().get_node_or_null("Cargo") if get_parent() != null else null
		# Up close the bales on the bed are the real ones, whichever body shows.
		_show_far_load(full_body and (cargo.get_child_count() > 0 if cargo != null else _load > 0 and not get_parent() is SphereBot))
	if not is_inside_tree():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var away: bool = cam != null and cam.global_position.distance_squared_to(global_position) > (FAR_M + 2.0) * (FAR_M + 2.0)
	_is_far = away or not full_body
	if not away:
		_seat_glow()
	var f: int = Engine.get_process_frames()
	if f - _sun_frame > 240:
		_sun_frame = f
		for n: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
			var sun: DirectionalLight3D = n
			if sun.visible and sun.light_energy > 0.05:
				_sun_dir = sun.global_transform.basis.z.normalized()
				break
	for m: ShaderMaterial in _paint_mats:
		m.set_shader_parameter("sun_dir", _sun_dir)


## [a1] The glow lies on the floor that is really under the robot (a pad deck, a street slab):
## one ray down, a few times a second. It sat at a fixed 9 cm over the robot's origin, which on
## the globe is under the drawn ground almost everywhere, so it never showed there.
func _seat_glow() -> void:
	if _ground == null or floats:
		return
	var up: Vector3 = global_basis.y.normalized()
	var q := PhysicsRayQueryParameters3D.create(global_position + up * 0.35, global_position - up * 1.5)
	q.collide_with_areas = false
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var gy: float = 0.0
	if not hit.is_empty():
		gy = ((hit["position"] as Vector3) - global_position).dot(up)
		if _floor_up > 0.0:
			gy = maxf(gy, 0.0)  # it stands on the floor already
	_ground.position.y = clampf(gy, -0.5, 0.3) + 0.04


## Scoop cycle: [until phase, boom angle, bucket tilt (body frame), body pitch]. Dip and tip the
## lip down (anticipation), crowd in and curl, throw the booms over the head, flick the bucket
## into the hopper, hang a beat, come back down.
const SCOOP_KEYS: Array = [
	[0.1, -0.03, -0.12, 0.035],
	[0.3, -0.03, 0.55, -0.05],
	[0.56, 2.12, 0.75, 0.03],
	[0.7, 2.12, 2.75, 0.05],
	[0.78, 2.0, 2.5, 0.0],
	[1.0, 0.0, 0.1, 0.0],
]
const SCOOP_S: float = 2.7


## The bucket's lip goes in: one small puff off the ground, only close to the camera.
func _bite_dust() -> void:
	if hover or not full_body or Settings.reduced_motion or not get_parent() is SphereBot:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) > BITE_DUST_M * BITE_DUST_M:
		return
	Vfx.burst("dust", to_global(Vector3(0, 0.06, -0.95)), FxPalette.dust(0.35), 0.4)


func _animate_worker(speed: float, working: bool, delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	# Level of detail: far away the single mesh shows and the springs rest.
	_lod_t -= delta
	if _lod_t <= 0.0:
		_lod_t = 0.4 + fmod(_seed, 0.2)
		_slow_tick()
	if _is_far:
		if _lift_time >= 0.0:
			_seat_bale()
		_load_seen = -1
		_fwd_prev = Vector3.ZERO
		_spd_prev = speed
		return
	# What the body feels: acceleration along its way and its turn rate.
	_acc = lerpf(_acc, clampf((speed - _spd_prev) / maxf(delta, 0.001), -8.0, 8.0), clampf(delta * 9.0, 0.0, 1.0))
	_spd_prev = speed
	var rate: float = 0.0
	if is_inside_tree():
		var f: Vector3 = -global_basis.z
		if _fwd_prev != Vector3.ZERO and delta > 0.0001:
			rate = clampf(_fwd_prev.signed_angle_to(f, global_basis.y.normalized()) / delta, -5.0, 5.0)
		_fwd_prev = f
		_turn = lerpf(_turn, rate, clampf(delta * 7.0, 0.0, 1.0))
	# The outside tyres cover more ground. On the spot the two sides counter-rotate.
	for w: Node3D in _wheels:
		w.rotation.x = wrapf(w.rotation.x - (speed + rate * w.position.x) * delta / float(w.get_meta("r", 0.12)), -PI, PI)  # [O060]
	# The Haul Bug's load: the crew's Cargo node (two meshes a bale) sits on the bed and rides the body.
	var cargo: Node3D = null
	if not _clamps.is_empty():
		var par: Node = get_parent()
		cargo = par.get_node_or_null("Cargo") as Node3D if par != null else null
		if cargo != null and cargo.is_queued_for_deletion():
			cargo = null
		_haul_load(cargo, delta)
	var seated := float(_load - 1 if _lift_time >= 0.0 else _load)
	if _salvage and _salvage.pile.visible and not Settings.reduced_motion:
		seated += 2.4 * _salvage.fill
	var heavy: float = 1.0 + 0.2 * minf(seated, 8.0)
	_rest = move_toward(_rest, 1.0 if mood == MOOD_REST and speed < 0.15 and not working else 0.0, delta * (0.5 if mood == MOOD_REST else 2.5))
	_worker_quirk(speed, working, delta)
	var qk: float = _qk_u
	var sag: float = -0.0065 * minf(seated, 8.0) - 0.014 * _rest
	# Road: small knocks through the suspension while it rolls (the worn Mk I rattles more).
	_bump_t -= delta * minf(speed, 3.5)
	if _bump_t <= 0.0 and speed > 0.2 and not hover:
		_bump_t = randf_range(0.5, 1.4)
		var k: float = 1.5 if look == "salvage" else 1.0
		_sq_v += randf_range(-0.16, 0.1) * k / heavy
		_roll_v += randf_range(-0.35, 0.35) * k / heavy
	# Targets for the tool.
	var arm_to: float = 0.0
	var curl_to: float = 0.06
	var lunge: float = 0.0
	var loader: bool = type_id == "scoopie" and not Settings.reduced_motion
	var lifting: bool = _lift_time >= 0.0
	var fork_lift: float = _qk_env(_lift_time, 0.0, FORK_LIFT_S, 0.22, 0.43) if lifting else 0.0
	if _bucket != null:
		# If a sweep finished the hex, let that last scoop clear the cab.
		working = working or (_salvage != null and _salvage.lifting())
		if working:
			if not _was_working:
				_cycle = 0.0
			_cycle = fmod(_cycle + delta / SCOOP_S, 1.0)
			var from: Array = [0.0, 0.0, 0.1, 0.0]
			for key: Array in SCOOP_KEYS:
				if _cycle <= float(key[0]):
					var u: float = smoothstep(0.0, 1.0, (_cycle - float(from[0])) / maxf(float(key[0]) - float(from[0]), 0.001))
					arm_to = lerpf(float(from[1]), float(key[1]), u)
					curl_to = lerpf(float(from[2]), float(key[2]), u)
					lunge = lerpf(float(from[3]), float(key[3]), u)
					break
				from = key
			if loader:
				# Push into the cut and compress the front springs as the bucket curls up.
				var bite: float = _qk_env(_cycle, 0.14, 0.29, 0.34, 0.52)
				sag -= 0.016 * bite
				lunge -= 0.035 * bite
			# The load leaves the bucket: the body rocks back and the suspension takes it.
			if _cycle < 0.14 or _cycle > 0.4:
				_bit = false
			elif _cycle > 0.2 and not _bit:
				_bit = true
				_bite_dust()
			if _cycle > 0.62 and not _dumped:
				_dumped = true
				_sq_v -= 0.3
				_pitch_v += 0.6
			elif _cycle < 0.3:
				_dumped = false
		else:
			_cycle = 0.0
			_dumped = false
			# Under way the bucket is carried a hand off the ground, tipped back.
			var carry: float = clampf(speed * 0.6, 0.0, 1.0)
			arm_to = lerpf(0.0, 0.23 if loader else 0.16, carry) + sin(_t * 0.8 + _seed) * 0.008
			curl_to = lerpf(0.06, 0.42, carry)
			if loader:
				# Let the scoop trail the chassis through a stop, then ease back to travel height.
				arm_to -= clampf(_acc * 0.012 + _sq_v * 0.26, -0.08, 0.08) * carry
				curl_to -= _pitch * 0.8
				# Tip the empty scoop in greeting as the machine turns to Lumi.
				arm_to += 0.46 * salute
				curl_to += 0.32 * salute
			if qk >= 0.0:
				# [quirks] Lift the bucket a little and shake the last grit out of it.
				arm_to += 0.32 * _qk_env(qk, 0.0, 0.2, 0.72, 0.95)
				curl_to += sin(qk * PI * 7.0) * 0.24 * _qk_env(qk, 0.18, 0.28, 0.58, 0.72)
	elif _arm != null:
		# Haul Bug: the fork rides a little up under way and works up and down when it loads.
		arm_to = (0.045 + 0.04 * sin(_t * 3.0)) if working else (0.03 if speed > 0.3 else 0.0)
		if lifting:
			arm_to = 0.15 * fork_lift
		if qk >= 0.0:
			arm_to += 0.11 * _qk_env(qk, 0.0, 0.22, 0.7, 0.9)  # [quirks] forks up for a look
	_was_working = working
	# Springs. Suspension (softer and slower under load), pitch from acceleration, roll from turns.
	_sq_v += (-(170.0 / heavy) * (_sq - sag) - (10.0 / sqrt(heavy)) * _sq_v) * dt
	_sq = clampf(_sq + _sq_v * dt, -0.09, 0.05)
	var inertia: float = 1.0 if Settings.reduced_motion else sqrt(heavy)
	var pitch_to: float = clampf(_acc * 0.013, -0.085, 0.085) + lunge + 0.065 * (inertia - 1.0)
	_pitch_v += ((pitch_to - _pitch) * 95.0 / inertia - _pitch_v * 7.5) * dt
	_pitch = clampf(_pitch + _pitch_v * dt, -0.16, 0.16)
	var roll_to: float = clampf(-_turn * speed * 0.016 * inertia, -0.085, 0.085)
	_roll_v += ((roll_to - _roll) * 85.0 / inertia - _roll_v * 8.0) * dt
	_roll = clampf(_roll + _roll_v * dt, -0.12, 0.12)
	var bob: float = sin(_t * 2.2 + _seed) * 0.03 if hover else 0.0
	var held: float = 1.0
	if not _clamps.is_empty() and not hover:
		held = WHEEL_DROP_M / maxf(WHEEL_DROP_M, sin(absf(_pitch)) * WHEEL_AT.y + sin(absf(_roll)) * WHEEL_AT.x - _sq)
	_body.position = Vector3(0, _sq * held + bob, lunge * 0.5)
	_body.rotation = Vector3(_pitch * held - (clampf(speed * 0.03, 0.0, 0.08) if hover else 0.0),
		0.0,
		_roll * held + (sin(_t * 1.3 + _seed) * 0.02 if hover else 0.0))
	if cargo != null:
		cargo.transform = transform * _body.transform * Transform3D(Basis.IDENTITY, _bed_at + Vector3(0, 0.005, 0))
		if _reach_left > 0.0:
			_reach_bale(cargo, delta)
	# Booms and bucket: springs chase the keys, so the throw overshoots and the bucket follows through.
	if _bucket != null:
		_arm_v += ((arm_to - _arm_a) * 130.0 - _arm_v * 13.0) * dt
		_arm_a = clampf(_arm_a + _arm_v * dt, -0.14, 2.3)
		_curl_v += ((curl_to - _curl) * 210.0 - _curl_v * 14.0 - _arm_v * 3.0) * dt
		_curl = clampf(_curl + _curl_v * dt, -0.6, 3.1)
		_arm.rotation.x = _arm_a
		# Up to the top the bucket is held level against the boom's swing; then it tips over.
		_bucket.rotation.x = clampf(_curl - _arm_a, -1.7, 1.0)
		_aim_rams()
	elif _arm != null:
		_arm_v += ((arm_to - _arm_a) * 120.0 - _arm_v * 11.0) * dt
		_arm_a = clampf(_arm_a + _arm_v * dt, -0.02, 0.16)
		_arm.position.y = (HB["fork"] as Vector3).y + _arm_a
		_arm.rotation.x = fork_lift * 0.19
	# Clamps: open wide when empty, shut on a load; they let go and take hold again when it changes.
	if not _clamps.is_empty():
		_clamp_kick = maxf(0.0, _clamp_kick - delta)
		var c_to: float = CLAMP_OPEN if _load <= 0 or lifting else (CLAMP_OPEN * 0.6 if _clamp_kick > 0.2 else CLAMP_SHUT)
		if qk >= 0.0:
			# [quirks] Two taps of the clamps, as if testing them.
			var tap: float = _qk_env(qk, 0.3, 0.36, 0.4, 0.46) + _qk_env(qk, 0.48, 0.54, 0.58, 0.64)
			c_to = lerpf(c_to, CLAMP_SHUT, clampf(tap, 0.0, 1.0))
		_clamp_v += ((c_to - _clamp) * 140.0 - _clamp_v * 11.0) * dt
		_clamp = clampf(_clamp + _clamp_v * dt, -0.8, 0.22)
		for c: Node3D in _clamps:
			c.rotation.z = _clamp * float(c.get_meta("side", 1.0))
		if _meter != null:
			var want: float = clampf(seated / float(HAUL_FULL), 0.0, 1.0)
			_meter.visible = want > 0.0
			_meter.scale.x = lerpf(_meter.scale.x, maxf(want, 0.001), clampf(delta * 6.0, 0.0, 1.0))
	# Head: watches the work (down at the dig, up after the throw), leads a turn, glances about.
	if _head != null:
		_glance_t -= delta * pace
		if _glance_t <= 0.0:
			var still: bool = speed < 0.15 and not working
			var wide: float = 1.35 if mood == MOOD_WAIT else 1.0
			_glance = 0.0 if (_glance != 0.0 or not still or _rest > 0.3) else randf_range(0.3, 0.75) * wide * (1.0 if randf() < 0.5 else -1.0)
			_glance_t = randf_range(0.7, 1.8) * wide if _glance != 0.0 else randf_range(2.2, 5.5) / wide
		if speed > 0.15 or working:
			_glance = 0.0
		var yaw_to: float = _glance + clampf(_turn * 0.16, -0.4, 0.4) + (sin(_t * 0.9 + _seed) * 0.25 if idle else 0.0)
		var pit_to: float = -_pitch * 0.9 - _sq * 2.0 - 0.2 * _rest
		if attend != Vector3.ZERO and not working and is_inside_tree():
			# Something worth a look (Lumi): the head turns to it as far as the neck goes.
			var l: Vector3 = (_body.global_transform * Transform3D(Basis.IDENTITY, _head.position)).affine_inverse() * attend
			var flat: float = Vector2(l.x, l.z).length()
			if flat > 0.2:
				yaw_to = clampf(atan2(-l.x, -l.z), -1.0, 1.0) + clampf(_turn * 0.16, -0.4, 0.4)
				pit_to += clampf(atan2(l.y, flat), -0.3, 0.45)
		# [r3] The big head ducks into its collar while the booms throw the bucket over it (and
		# peeks up at it), then pops back up when they come down.
		var duck: float = smoothstep(0.3, 0.9, _arm_a) if _bucket != null else 0.0
		if working and _bucket != null:
			pit_to += lerpf(-0.42, 0.3, smoothstep(0.3, 1.6, _arm_a)) - 0.12 * duck
		elif lifting:
			# Look down to fetch, then follow the bale up and over the cab.
			pit_to += lerpf(-0.32, 0.28, smoothstep(0.1, 0.4, _lift_time)) * (1.0 - smoothstep(0.5, 0.85, _lift_time))
		elif working:
			pit_to -= 0.2
		if qk >= 0.0:
			# [quirks] Watches its own tool do it: down at the bucket, or down and round at the forks.
			var look_k: float = _qk_env(qk, 0.04, 0.2, 0.78, 0.96)
			pit_to -= (0.34 if _bucket != null else 0.3) * look_k
			if _bucket == null:
				yaw_to += 0.35 * _qk_env(qk, 0.1, 0.28, 0.6, 0.8) * (1.0 if fmod(_seed, 2.0) < 1.0 else -1.0)
		_head_yaw_v += ((yaw_to - _head_yaw) * 75.0 * pace - _head_yaw_v * 10.5) * dt
		_head_yaw = clampf(_head_yaw + _head_yaw_v * dt, -1.0, 1.0)
		_head_pitch_v += ((pit_to - _head_pitch) * 60.0 - _head_pitch_v * 8.0) * dt
		_head_pitch = clampf(_head_pitch + _head_pitch_v * dt, -0.6, 0.5)
		_head.rotation = Vector3(_head_pitch, _head_yaw, -_roll * 0.6 + 0.12 * salute)
		if _bucket != null:
			_head.position = (SC["head"] as Vector3) + Vector3(0, -0.15, 0.07) * duck
	# Antenna and feelers whip against the motion.
	_whip_v += ((-_acc * 0.035 - _sq_v * 0.5 - _whip) * 90.0 - _whip_v * 4.5) * dt
	_whip = clampf(_whip + _whip_v * dt, -0.6, 0.6)
	if _antenna != null:
		# Fold the tall whip under the passing bucket, then let it stand up again.
		var fold: float = smoothstep(0.4, 1.2, _arm_a) * 1.15 if loader else 0.0
		_antenna.rotation = Vector3(fold + _whip + cos(_t * 5.3) * 0.02, 0, (BENT if look == "salvage" else 0.0) + _roll * 2.0 + sin(_t * 7.0) * 0.02 * minf(speed, 1.5))
	for i: int in _feelers.size():
		var spread: float = _qk_env(_lift_time, 0.0, 0.16, 0.55, 0.86) * 0.35 if lifting else 0.0
		var side: float = -1.0 if i == 0 else 1.0
		var sweep: float = sin(_t * 1.1 + i * 2.0) * 0.06 - spread
		_feelers[i].rotation = Vector3(_whip * 0.9 + sin(_t * 1.7 + i * 1.3 + _seed) * 0.05, 0, (BENT if look == "salvage" and i == 0 else 0.0) + _roll * 2.0 + side * sweep)
	# Lights: eyes blink and brighten at work; the ring breathes; the status light tells the job.
	if _eye != null and _eye_mat != null:
		var cyc: float = fmod(_t + _blink_phase, 4.2)
		var blink: bool = cyc < 0.12 or (cyc > 0.3 and cyc < 0.4 and int(_blink_phase * 10.0) % 2 == 0)
		_eye.scale.y = lerpf(_eye.scale.y, 0.1 if blink else lerpf(1.0, 0.42, _rest), clampf(delta * 30.0, 0.0, 1.0))
		var e: float = float(_eye_mat.get_meta("base"))
		var sputter: bool = look == "salvage" and eye_sputters(_t, _blink_phase, 0.3, Settings.calm_light())
		_eye_mat.emission_energy_multiplier = e * (0.3 if sputter else (1.2 if working else lerpf(1.0, 0.5, _rest)))
	var pulse: float = 0.88 + 0.12 * sin(_t * 2.6 + _seed)
	for m: StandardMaterial3D in _glow_mats:
		if m != _eye_mat:
			m.emission_energy_multiplier = float(m.get_meta("base")) * pulse * (1.25 if working and m == _ring_mat else 1.0)
	if _status_mat != null:
		# Working: a quick amber beat. Rolling or loaded: steady. Parked: a slow breath.
		if working:
			_status_mat.emission = AMBER
			_status_mat.emission_energy_multiplier = work_light(_t, Settings.calm_light())
		else:
			_status_mat.emission = _ring_mat.emission
			_status_mat.emission_energy_multiplier = 1.8 if speed > 0.15 or _load > 0 else (0.9 + 0.5 * sin(_t * 1.4 + _seed)) * lerpf(1.0, 0.45, _rest)
			if mood == MOOD_WAIT and speed < 0.15:
				# Waiting on the player: amber like work, but a slow even swell, not the work beat.
				_status_mat.emission = AMBER
				_status_mat.emission_energy_multiplier = 1.1 + 0.9 * sin(_t * 2.1)
	if _beacon_mat != null:
		_beacon_mat.emission_energy_multiplier = 0.8 + 2.4 * beacon_blink(_t + _seed, Settings.calm_light())
	if _beam and _beam.visible:
		_beam_core_mat.albedo_color.a = beam_core(_t, Settings.calm_light())


# --- The lights that blink, at second `t` (`calm`: Less flashing, they hold) ---

static func eye_sputters(t: float, phase: float, length: float, calm: bool) -> bool:
	return not calm and fmod(t * 1.7 + phase, 5.0) < length and sin(t * 60.0) > 0.0


static func work_light(t: float, calm: bool) -> float:
	return 1.8 if calm else 0.6 + 2.4 * (1.0 if fmod(t, 0.5) < 0.25 else 0.0)


static func beacon_blink(t: float, calm: bool) -> float:
	return 0.35 if calm else (1.0 if fmod(t, 1.4) < 0.15 else 0.0)


static func beam_core(t: float, calm: bool) -> float:
	return 0.3 if calm else 0.3 + 0.1 * sin(t * 40.0)


## [quirks] Advances the worker's idle quirk (sets _qk_u: 0..1 while it plays, -1 otherwise).
func _worker_quirk(speed: float, working: bool, delta: float) -> void:
	var calm: bool = speed < 0.1 and not working and _rest < 0.5 and attend == Vector3.ZERO and _load <= 0
	var length: float = 2.0 if _bucket != null else 1.8
	if _qk_t >= 0.0:
		_qk_t += delta
		if not calm or _qk_t >= length:
			_qk_t = -1.0
		elif _qk_t / length > 0.84 and not _qk_nodded:
			_qk_nodded = true
			nod(0.35)  # done: a small satisfied nod (the eyes go happy)
			if _clamps.size() > 0:
				_whip_v += 2.5  # the feelers flick
	elif calm:
		_qk_still += delta
		if _qk_still >= _qk_wait():
			_qk_t = 0.0
			_qk_still = 0.0
			_qk_n += 1.0
			_qk_nodded = false
	else:
		_qk_still = 0.0
	_qk_u = _qk_t / length if _qk_t >= 0.0 else -1.0


## Seconds parked before the next quirk: 10-20, a stable sequence of its own per robot.
func _qk_wait() -> float:
	if DevHooks.has("quirk-now"):
		return maxf(DevHooks.get_f("quirk-now", 3.0), 0.5) if _qk_n < 1.0 else 6.0
	var x: float = sin(_qk_n * 12.9898 + _seed * 78.233) * 43758.5453
	return 10.0 + 10.0 * (x - floorf(x))


## 0 -> 1 over u in [a, b], back to 0 over [c, d].
static func _qk_env(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


func _head_restored(pos: Vector3, paint: Material, trim: Material, accent: Material) -> void:
	_mi(_body, ProcMesh.cyl(0.035, 0.045, pos.y - 0.62, 12), trim, Vector3(pos.x, (pos.y + 0.62) * 0.5, pos.z + 0.04))
	_head = _node(_body, pos)
	_mi(_head, _rbox(Vector3(0.24, 0.16, 0.19), 0.05, 2), paint, Vector3.ZERO)
	_mi(_head, _rbox(Vector3(0.26, 0.02, 0.1), 0.008, 1), accent, Vector3(0, 0.085, -0.08), Vector3(-10, 0, 0))
	_round_eye(_head, Vector3(0, -0.005, -0.1), 0.048, WARM, trim)
	for x: float in [-0.125, 0.125]:
		_mi(_head, ProcMesh.cyl(0.03, 0.03, 0.03, 12), trim, Vector3(x, 0, 0), Vector3(0, 0, 90))
	_antenna = _node(_head, Vector3(0.08, 0.08, 0.05))
	_beacon(_antenna, Vector3(0, 0.12, 0), AMBER, 0.12)


func _thruster(parent: Node3D, pos: Vector3, r: float, shell: Material) -> void:
	_mi(parent, ProcMesh.cyl(r * 0.75, r, r * 0.9, 18), shell, pos)
	_mi(parent, ProcMesh.cyl(r * 0.7, r * 0.7, 0.012, 18), _glow(MINT, 4.0), pos - Vector3(0, r * 0.46, 0))
	var flame := _mi(parent, ProcMesh.cyl(r * 0.65, 0.01, r * 3.0, 14), _additive(Color(0.25, 0.9, 0.8, 0.35)), pos - Vector3(0, r * 0.46 + r * 1.5, 0))
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.set_meta("base_y", flame.position.y)
	flame.set_meta("h", r * 3.0)
	_flames.append(flame)


# --- Skimmer ---------------------------------------------------------------------------

## Lake bot on twin pontoons with a net basket on deck, a fan at the back and a boom net out
## front. Mk I floats on two odd plastic drums with a plank deck (and a rubber duck mascot);
## Mk II on painted pontoons with a periscope head; Mk III on glossy hulls with light strips and
## a visor head; Mk IV levitates on two glowing pods with a floating hoop and a tractor beam.
func _skim() -> void:
	var dark: Material = Mats.metal("dark_steel")
	var steel: Material = Mats.metal("steel")
	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_color = Color(0.2, 0.32, 0.25, 0.55)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	net_mat.roughness = 0.9
	var hull: Material
	var trim: Material
	var accent: Material
	var hoop_mat: Material = steel
	match look:
		"salvage":
			hull = _worn(Color(0.2, 0.45, 0.8), 0.8, 0.3, 0.6)
			trim = _wood(0.4)
			accent = _worn(Color(1.0, 0.5, 0.1), 0.75, 0.4, 0.5)
		"restored":
			hull = _worn(Color(0.15, 0.62, 0.62), 0.95, 0.2, 0.3, 0.0)
			trim = _worn(Color(0.15, 0.16, 0.18), 0.95, 0.2, 0.3, 0.0)
			accent = _worn(Color(0.95, 0.2, 0.12), 0.95, 0.2, 0.3, 0.0)
			hoop_mat = Mats.metal("chrome")
		"modern":
			hull = _gloss(Color(0.95, 0.95, 0.93), 0.3, 0.0, 0.5)
			trim = _gloss(Color(0.07, 0.08, 0.09), 0.35, 0.4, 0.3)
			accent = _gloss(Color(1.0, 0.38, 0.26), 0.28)
			hoop_mat = _glow(LIME, 2.5)
		_:
			hull = _gloss(Color(0.97, 0.96, 0.94), 0.14, 0.15, 1.0)
			trim = _gloss(Color(0.05, 0.06, 0.08), 0.12, 0.3, 1.0)
			accent = _gloss(Color(1.0, 0.48, 0.12), 0.2, 0.15, 1.0)
			hoop_mat = _glow(MINT, 3.0)
	var lift: float = 0.22 if hover else 0.0
	# Pontoons.
	for x: float in [-0.34, 0.34]:
		var pc := Vector3(x, 0.13 + lift, 0.02)
		match look:
			"salvage":
				var drum: Material = hull if x < 0.0 else _worn(Color(0.85, 0.85, 0.82), 0.7, 0.3, 0.7)
				_mi(_body, ProcMesh.cyl(0.13, 0.13, 0.82, 16), drum, pc, Vector3(90, 0, 0))
				for z: float in [-0.25, 0.25]:
					_mi(_body, ProcMesh.torus(0.125, 0.14, 16, 4), Mats.rubber(), pc + Vector3(0, 0, z), Vector3(90, 0, 0))
			"restored":
				_mi(_body, ProcMesh.capsule(0.13, 0.9), hull, pc, Vector3(90, 0, 0))
				_mi(_body, ProcMesh.torus(0.128, 0.138, 18, 4), _worn(Color(0.95, 0.95, 0.92), 0.95, 0.1, 0.2, 0.0), pc + Vector3(0, 0, -0.18), Vector3(90, 0, 0))
				_mi(_body, ProcMesh.torus(0.128, 0.138, 18, 4), accent, pc + Vector3(0, 0, 0.2), Vector3(90, 0, 0))
			"modern":
				_mi(_body, ProcMesh.capsule(0.13, 0.94), hull, pc, Vector3(90, 0, 0), Vector3(1.0, 1.0, 0.8))
				_mi(_body, ProcMesh.box(Vector3(0.006, 0.02, 0.5)), _glow(LIME, 2.5), pc + Vector3(x * 0.38, 0.02, 0))
				_mi(_body, ProcMesh.box(Vector3(0.262, 0.03, 0.62)), accent, pc + Vector3(0, -0.035, 0))
			_:
				var pod := _floater(_body, pc, 0.025)
				_mi(pod, ProcMesh.sphere(0.13, 20, 10), hull, Vector3.ZERO, Vector3.ZERO, Vector3(0.9, 0.7, 3.0))
				_mi(pod, ProcMesh.sphere(0.12, 16, 8), _glow(MINT, 2.5), Vector3(0, -0.04, 0), Vector3.ZERO, Vector3(0.7, 0.3, 2.6))
				_thruster(pod, Vector3(0, -0.1, 0.2), 0.05, trim)
	# Deck across the pontoons.
	var deck_y: float = 0.29 + lift
	if look == "salvage":
		for i: int in 5:
			var plank := _wood(_finish_rng.randf())
			var offset := _finish_rng.randf_range(-0.02, 0.02)
			var yaw := _finish_rng.randf_range(-3.0, 3.0)
			_mi(_body, ProcMesh.box(Vector3(0.84, 0.035, 0.12)), plank, Vector3(offset, deck_y, -0.28 + i * 0.14), Vector3(0, yaw, 0))
		_mi(_body, ProcMesh.box(Vector3(0.04, 0.05, 0.7)), dark, Vector3(-0.2, deck_y - 0.04, 0))
		_mi(_body, ProcMesh.box(Vector3(0.04, 0.05, 0.7)), dark, Vector3(0.2, deck_y - 0.04, 0))
	else:
		_mi(_body, _rbox(Vector3(0.82, 0.06, 0.72), 0.025, 2), hull if hover else trim, Vector3(0, deck_y, 0))
		if look != "restored":
			_mi(_body, ProcMesh.box(Vector3(0.6, 0.012, 0.006)), _glow(LIME if look == "modern" else MINT, 2.5), Vector3(0, deck_y, -0.363))
	# Net basket: where the catch goes.
	var bc := Vector3(0, deck_y + 0.16, 0.06)
	if look == "salvage":
		var crate: Material = _worn(Color(0.95, 0.75, 0.15), 0.8, 0.3, 0.5)
		for x2: float in [-0.19, 0.19]:
			for y2: float in [-0.08, 0.04]:
				_mi(_body, ProcMesh.box(Vector3(0.025, 0.06, 0.34)), crate, bc + Vector3(x2, y2, 0))
		for z2: float in [-0.17, 0.17]:
			for y2: float in [-0.08, 0.04]:
				_mi(_body, ProcMesh.box(Vector3(0.4, 0.06, 0.025)), crate, bc + Vector3(0, y2, z2))
	elif hover:
		_mi(_body, ProcMesh.cyl(0.2, 0.15, 0.22, 24), hull, bc)
		_mi(_body, ProcMesh.torus(0.18, 0.21, 28, 5), accent, bc + Vector3(0, 0.11, 0))
		_mi(_body, ProcMesh.cyl(0.18, 0.18, 0.01, 24), _glow(MINT, 2.5), bc + Vector3(0, 0.1, 0))
	else:
		_mi(_body, _rbox(Vector3(0.42, 0.22, 0.38), 0.04, 2), hull if look == "modern" else accent, bc)
		_mi(_body, _rbox(Vector3(0.36, 0.02, 0.32), 0.01, 1), _gloss(Color(0.03, 0.03, 0.035), 0.9, 0.0, 0.0), bc + Vector3(0, 0.105, 0))
	var catch_ := _mi(_body, ProcMesh.hemisphere(0.17, 16, 6), net_mat, bc + Vector3(0, 0.07, 0), Vector3(180, 0, 0), Vector3(1.0, 0.6, 0.9))
	catch_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hopper_point = bc + Vector3(0, 0.12, 0)
	# Fan at the back: a duct with spinning blades (spins faster when working).
	var fan_c := Vector3(0, deck_y + 0.24, 0.42)
	_mi(_body, ProcMesh.torus(0.15, 0.18, 24, 5), dark if look == "salvage" else hull, fan_c, Vector3(90, 0, 0))
	_rod(_body, Vector3(0, deck_y, 0.36), fan_c + Vector3(0, -0.15, 0), 0.02, dark)
	var blades := _ring(_body, fan_c, Vector3(90, 0, 0), 6.0)
	for k: int in 3:
		_mi(blades, ProcMesh.box(Vector3(0.05, 0.01, 0.14)), accent, Vector3(sin(k * TAU / 3.0), 0, cos(k * TAU / 3.0)) * 0.07, Vector3(0, k * 120.0, 0))
	_mi(blades, ProcMesh.sphere(0.03, 10, 5), steel, Vector3.ZERO)
	# Head on a mast behind the basket.
	match look:
		"salvage":
			_rod(_body, Vector3(-0.26, deck_y, 0.24), Vector3(-0.24, deck_y + 0.5, 0.2), 0.02, _worn(Color(0.5, 0.5, 0.48), 0.2, 0.9, 0.6))
			_head = _node(_body, Vector3(-0.24, deck_y + 0.56, 0.18), Vector3(0, 0, -8))
			_mi(_head, ProcMesh.cyl(0.07, 0.07, 0.14, 16), _worn(Color(0.2, 0.6, 0.55), 0.6, 0.7), Vector3.ZERO, Vector3(90, 0, 0))
			_mi(_head, ProcMesh.torus(0.065, 0.075, 16, 4), steel, Vector3(0, 0, 0.04), Vector3(90, 0, 0))
			_round_eye(_head, Vector3(0, 0, -0.072), 0.042, AMBER, Mats.metal("chrome"))
			_antenna = _node(_head, Vector3(0.03, 0.065, 0.03))
			_rod(_antenna, Vector3.ZERO, Vector3(0.0, 0.12, 0.02), 0.004, steel, 5)
			_mi(_antenna, ProcMesh.sphere(0.016, 8, 4), _worn(Color(0.9, 0.15, 0.1), 0.8, 0.3), Vector3(0.0, 0.125, 0.02))
			# Rubber duck mascot riding up front.
			var duck := _node(_body, Vector3(0.27, deck_y + 0.02, -0.26), Vector3(0, 20, 0))
			var yel: Material = _gloss(Color(1.0, 0.82, 0.1), 0.35, 0.0, 0.3)
			_mi(duck, ProcMesh.sphere(0.05, 12, 6), yel, Vector3(0, 0.04, 0), Vector3.ZERO, Vector3(1.0, 0.8, 1.25))
			_mi(duck, ProcMesh.sphere(0.032, 10, 5), yel, Vector3(0, 0.1, -0.035))
			_mi(duck, ProcMesh.box(Vector3(0.025, 0.01, 0.025)), _gloss(Color(1.0, 0.45, 0.05), 0.4, 0.0, 0.0), Vector3(0, 0.097, -0.068))
		"restored":
			_rod(_body, Vector3(-0.22, deck_y, 0.24), Vector3(-0.22, 0.64, 0.24), 0.03, trim)
			_head_restored(Vector3(-0.22, deck_y + 0.62, 0.2), hull, trim, accent)
		"modern":
			_mi(_body, ProcMesh.cyl(0.04, 0.05, 0.12, 14), trim, Vector3(-0.22, deck_y + 0.08, 0.22))
			_mi(_body, ProcMesh.torus(0.045, 0.065, 18, 4), _glow(LIME, 3.0), Vector3(-0.22, deck_y + 0.15, 0.22))
			var hf := _floater(_body, Vector3(-0.22, deck_y + 0.3, 0.2), 0.012)
			_head = _node(hf, Vector3.ZERO)
			_mi(_head, _rbox(Vector3(0.26, 0.15, 0.2), 0.065, 3), hull, Vector3.ZERO)
			_mi(_head, _rbox(Vector3(0.265, 0.05, 0.205), 0.02, 2), accent, Vector3(0, 0.05, 0))
			_mi(_head, _rbox(Vector3(0.2, 0.07, 0.03), 0.025, 2), _gloss(Color(0.02, 0.03, 0.04), 0.05, 0.3, 1.0), Vector3(0, -0.005, -0.095))
			_eye = _node(_head, Vector3(0, -0.005, -0.112))
			_eye_mat = _glow(LIME, 3.5)
			_mi(_eye, _rbox(Vector3(0.13, 0.03, 0.006), 0.01, 1), _eye_mat, Vector3.ZERO)
		_:
			var hc := Vector3(-0.2, deck_y + 0.36, 0.2)
			var hf2 := _floater(_body, hc, 0.02)
			_head = _node(hf2, Vector3.ZERO)
			_mi(_head, ProcMesh.sphere(0.12, 24, 12), hull, Vector3.ZERO, Vector3.ZERO, Vector3(1.15, 0.85, 1.0))
			_mi(_head, ProcMesh.torus(0.11, 0.14, 28, 5), trim, Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1.0, 0.6, 1.0))
			_eye = _node(_head, Vector3(0, 0.0, -0.13))
			_eye_mat = _glow(MINT, 4.0)
			_mi(_eye, ProcMesh.box(Vector3(0.1, 0.025, 0.025)), _eye_mat, Vector3.ZERO)
			var r1 := _ring(_body, hc, Vector3(15, 0, 8), 1.1)
			_mi(r1, ProcMesh.torus(0.19, 0.205, 32, 4), _gloss(Color(1.0, 0.76, 0.35), 0.2, 1.0, 0.0), Vector3.ZERO)
	if look in ["salvage", "restored"]:
		_stencil(_body, "SKM-%d" % (1 if look == "salvage" else 2), Vector3(0.48, 0.14 + lift, 0.0), Vector3(0, 90, 0), 40, Color(0.95, 0.95, 0.9, 0.85))
	# Net arm: a boom out front with a hoop net that dips into the water.
	_arm = _node(_body, Vector3(0, deck_y + 0.12, -0.3))
	var boom: Material = _worn(Color(0.5, 0.5, 0.48), 0.2, 0.9, 0.6) if look == "salvage" else trim
	if hover:
		var hoop_f := _floater(_arm, Vector3(0, -0.12, -0.42), 0.03)
		_mi(hoop_f, ProcMesh.torus(0.15, 0.175, 28, 5), hoop_mat, Vector3.ZERO, Vector3(-20, 0, 0))
		var hn := _mi(hoop_f, ProcMesh.hemisphere(0.15, 16, 6), net_mat, Vector3(0, -0.01, 0), Vector3(160, 0, 0), Vector3(1.0, 0.8, 1.0))
		hn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_emitter = _node(_body, Vector3(0, deck_y + 0.02, -0.34), Vector3(-55, 0, 0))
		_mi(_emitter, ProcMesh.cyl(0.04, 0.07, 0.06, 18), trim, Vector3.ZERO, Vector3(180, 0, 0))
		_mi(_emitter, ProcMesh.cyl(0.045, 0.045, 0.01, 18), _glow(MINT, 4.0), Vector3(0, -0.035, 0))
		emitter_point = _emitter.position
	else:
		_mi(_arm, ProcMesh.cyl(0.03, 0.03, 0.2, 10), dark, Vector3.ZERO, Vector3(0, 0, 90))
		var tip := Vector3(0, -0.2, -0.42)
		if look == "restored":
			for x3: float in [-0.06, 0.06]:
				_rod(_arm, Vector3(x3, 0, 0), tip + Vector3(x3, 0.06, 0.1), 0.016, boom)
		else:
			_rod(_arm, Vector3.ZERO, tip + Vector3(0, 0.06, 0.1), 0.022 if look == "salvage" else 0.026, boom)
		if look == "modern":
			_mi(_arm, ProcMesh.torus(0.025, 0.04, 14, 4), _glow(LIME, 3.0), tip + Vector3(0, 0.06, 0.1), Vector3(-60, 0, 0))
		_mi(_arm, ProcMesh.torus(0.15, 0.17, 28, 5), hoop_mat, tip, Vector3(-25, 0, 0))
		var an := _mi(_arm, ProcMesh.hemisphere(0.15, 16, 6), net_mat, tip + Vector3(0, -0.01, 0), Vector3(155, 0, 0), Vector3(1.0, 0.8, 1.0))
		an.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		emitter_point = _arm.position + tip
	nozzle_point = emitter_point


# --- Tractor beam ----------------------------------------------------------------------

func _build_beam() -> void:
	_beam = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.05
	cone.bottom_radius = 0.3
	cone.height = 1.0
	cone.radial_segments = 24
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	_beam.mesh = cone
	# Same tractor_beam shader as Patch's claw, lighter (no swirl, dimmer) so it stays a helper.
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = preload("res://art/shaders/tractor_beam.gdshader")
	_beam_mat.set_shader_parameter("beam_color", MINT)
	_beam_mat.set_shader_parameter("intensity", 0.55)
	_beam_mat.set_shader_parameter("swirl", 0.35)
	_beam_mat.set_shader_parameter("ring_spacing", 0.16)
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.visible = false
	add_child(_beam)
	var core := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.09
	cm.height = 1.0
	cm.radial_segments = 12
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	core.mesh = cm
	_beam_core_mat = _additive(Color(0.6, 1.0, 0.9, 0.35))
	core.material_override = _beam_core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.add_child(core)


## Points the tractor beam from the emitter to a world position (hover tier). null hides it.
func beam_to(world_pos: Variant) -> void:
	if _beam == null:
		return
	if world_pos == null or not (hover or look == "modern"):
		_beam.visible = false
		return
	var a: Vector3 = _emitter.global_position if _emitter else to_global(emitter_point)
	var b: Vector3 = world_pos
	var len_: float = maxf(a.distance_to(b), 0.05)
	_beam.visible = true
	var up: Vector3 = (a - b).normalized()
	var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var w: float = 1.0 if hover else 0.45  # Mk III: a slim beam from the arm emitter
	_beam.global_transform = Transform3D(Basis(side * w, up * len_, side.cross(up) * w), (a + b) * 0.5)
	_beam_mat.set_shader_parameter("beam_length", len_)


## The job kits' moving bits on any body: the waterer's level gauge.
func _animate_kit_bits(delta: float) -> void:
	if _fill_node:
		var s0: Vector3 = _fill_node.get_meta("s0", Vector3.ONE)
		var k: float = maxf(_fill, 0.03)
		if str(_fill_node.get_meta("axis", "y")) == "x":
			_fill_node.scale.x = lerpf(_fill_node.scale.x, s0.x * k, clampf(delta * 4.0, 0.0, 1.0))
		else:
			_fill_node.scale.y = lerpf(_fill_node.scale.y, s0.y * k, clampf(delta * 4.0, 0.0, 1.0))


# --- Idle life -------------------------------------------------------------------------

func animate(speed: float, working: bool, delta: float) -> void:
	_t += delta
	NearCrew.tick()
	_stand_on_floor(delta)
	if _worker and _body != null:
		_animate_worker(speed, working, delta)
		if _salvage:
			_salvage.step(self, delta)
		_animate_kit_bits(delta)
		if has_meta("face_eyes"):  # [faces] the family face's eyes show how it feels
			PlanetRobots.feel(self, working, delta)
		return
	_lod_t -= delta
	if _lod_t <= 0.0 and _ground != null and is_inside_tree():
		_lod_t = 0.5
		_tint_ground()
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null and cam.global_position.distance_squared_to(global_position) < FAR_M * FAR_M:
			_seat_glow()
	if not _wheels.is_empty() and is_inside_tree():
		var f: Vector3 = -global_basis.z
		turn_rate = 0.0
		if _fwd_prev != Vector3.ZERO and delta > 0.0001:
			turn_rate = clampf(_fwd_prev.signed_angle_to(f, global_basis.y.normalized()) / delta, -5.0, 5.0)
		_fwd_prev = f
	for w: Node3D in _wheels:  # the outer side covers more ground in a turn (as _animate_worker)
		w.rotation.x = wrapf(w.rotation.x - (speed + turn_rate * w.position.x) * delta / float(w.get_meta("r", 0.12)), -PI, PI)  # [O060]
	if hover and _body:
		_body.position.y = sin(_t * 2.2) * 0.035
		_body.rotation.z = sin(_t * 1.3) * 0.03
		_body.rotation.x = lerpf(_body.rotation.x, -clampf(speed * 0.08, 0.0, 0.15), clampf(delta * 3.0, 0.0, 1.0))
	elif _body and floats:
		# Pontoons bob and roll a little on the water.
		_body.position.y = sin(_t * 1.8 + _seed) * 0.02
		_body.rotation.z = sin(_t * 1.2 + _seed) * 0.04
		_body.rotation.x = sin(_t * 1.5) * 0.025 - clampf(speed * 0.04, 0.0, 0.08)
	elif _body:
		# Wheeled units idle-rumble; the salvage ones rattle a bit more.
		var rattle: float = 0.004 if look == "salvage" else 0.0015
		_body.position.y = absf(sin(_t * (14.0 if look == "salvage" else 9.0))) * rattle * (1.0 + speed)
	# Idle: parked with nothing to do. A slow look-around sway and a happy little hop now and then.
	if _body:
		if idle:
			_idle_t += delta
			_body.rotation.y = sin(_idle_t * 0.9 + _seed) * 0.18
			var ph: float = fmod(_idle_t + _seed, 5.5)
			if ph < 0.45:
				_body.position.y += sin(ph / 0.45 * PI) * 0.07
		else:
			_idle_t = 0.0
			_body.rotation.y = lerpf(_body.rotation.y, 0.0, clampf(delta * 5.0, 0.0, 1.0))
	_animate_kit_bits(delta)
	if _kind != null:
		_kind.call("animate", self, speed, working, delta)
	for r: Node3D in _rings:
		r.rotate_object_local(Vector3.UP, float(r.get_meta("spd", 1.0)) * delta * (2.5 if working else 1.0))
	for f: Node3D in _floaters:
		var base: Vector3 = f.get_meta("base")
		var amp: float = f.get_meta("amp")
		var ph: float = f.get_meta("ph")
		f.position = base + Vector3(sin(_t * 1.1 + ph) * amp * 0.6, sin(_t * 1.9 + ph) * amp, cos(_t * 0.9 + ph) * amp * 0.5)
	for fl: MeshInstance3D in _flames:
		var k: float = 0.85 + 0.15 * sin(_t * 31.0 + float(fl.get_instance_id() % 97)) + speed * 0.15
		fl.scale.y = k
		fl.position.y = float(fl.get_meta("base_y")) + float(fl.get_meta("h")) * (1.0 - k) * 0.5
	for m: StandardMaterial3D in _glow_mats:
		if m == _eye_mat:
			continue
		m.emission_energy_multiplier = float(m.get_meta("base")) * (0.85 + 0.15 * sin(_t * 3.0))
	if _eye and _eye_mat:
		var cycle: float = fmod(_t + _blink_phase, 4.2)
		var blink: bool = cycle < 0.12 or (cycle > 0.3 and cycle < 0.4 and int(_blink_phase * 10.0) % 2 == 0)
		_eye.scale.y = lerpf(_eye.scale.y, 0.12 if blink else lerpf(1.0, 0.42, _rest), clampf(delta * 30.0, 0.0, 1.0))
		var e: float = float(_eye_mat.get_meta("base")) * lerpf(1.0, 0.5, _rest)
		if look == "salvage":
			# Loose wire: the old eye sputters now and then.
			var sputter: bool = eye_sputters(_t, _blink_phase, 0.35, Settings.calm_light())
			_eye_mat.emission_energy_multiplier = e * (0.25 if sputter else 1.0)
		else:
			_eye_mat.emission_energy_multiplier = e * (1.15 if working else 1.0) * (0.92 + 0.08 * sin(_t * 5.0))
	if _head:
		# The bodies without the worker rig (the Skimmer) take the same life: rest, a look, a nod.
		_rest = move_toward(_rest, 1.0 if mood == MOOD_REST and speed < 0.15 and not working else 0.0, delta * (0.5 if mood == MOOD_REST else 2.5))
		var look_y: float = (sin(_t * 0.55 * pace + _blink_phase) * 0.35 * (1.35 if mood == MOOD_WAIT else 1.0) + sin(_t * 1.7) * 0.05) * (1.0 - _rest)
		var look_x: float = -0.2 * _rest
		var quick: float = 3.0
		if attend != Vector3.ZERO and not working and is_inside_tree():
			var l: Vector3 = ((_head.get_parent() as Node3D).global_transform * Transform3D(Basis.IDENTITY, _head.position)).affine_inverse() * attend
			var flat: float = Vector2(l.x, l.z).length()
			if flat > 0.2:
				look_y = clampf(atan2(-l.x, -l.z), -1.0, 1.0)
				look_x += clampf(atan2(l.y, flat), -0.3, 0.45)
				quick = 6.0 * pace
		var dt: float = minf(delta, 0.05)
		_head_pitch_v += (-_head_pitch * 60.0 - _head_pitch_v * 8.0) * dt
		_head_pitch = clampf(_head_pitch + _head_pitch_v * dt, -0.6, 0.5)
		_head_yaw = lerpf(_head_yaw, 0.0 if working else look_y, clampf(delta * quick, 0.0, 1.0))
		_plain_pitch = lerpf(_plain_pitch, -0.25 if working else look_x, clampf(delta * 3.0, 0.0, 1.0))
		_head.rotation.y = _head_yaw
		_head.rotation.x = _plain_pitch + _head_pitch
	if _antenna:
		_antenna.rotation.z = sin(_t * 7.0) * (0.05 + 0.1 * minf(speed, 1.5))
		_antenna.rotation.x = cos(_t * 5.3) * 0.04
	if _arm and not hover:
		_arm.rotation.x = (sin(_t * 9.0) * 0.4 - 0.2) if working else lerpf(_arm.rotation.x, sin(_t * 0.8) * 0.03, clampf(delta * 4.0, 0.0, 1.0))  # [v7play] unclamped, a long frame (delta > 0.5 s) overshot and diverged to NaN
	if _field_mat:
		_field_mat.albedo_color.a = 0.07 + 0.03 * sin(_t * 4.0) + (0.05 if working else 0.0)
	if _beam and _beam.visible:
		_beam_core_mat.albedo_color.a = beam_core(_t, Settings.calm_light())
	if _beacon_mat:
		_beacon_mat.emission_energy_multiplier = 1.0 + 2.0 * beacon_blink(_t, Settings.calm_light())
	if has_meta("face_eyes"):  # [faces] the family face's eyes show how it feels
		PlanetRobots.feel(self, working, delta)
