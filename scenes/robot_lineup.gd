extends Node3D
## Robot lineup renderer: all helper variants (Scoopie + Haul Bug x Mk I-IV) in a row on a road,
## with Patch at the end for scale. Saves a wide shot and close shots per tier.
##   godot --path . --rendering-driver vulkan res://scenes/robot_lineup.tscn -- --fresh [--out=screenshots/robots_v2]

const LOOKS: Array[String] = ["salvage", "restored", "modern", "hover"]

var _cam: Camera3D
var _views: Array = []
var _i: int = -1
var _t: float = 0.0
var _out: String
var _visuals: Array[RobotVisual] = []
var _beam_bot: RobotVisual
var _can: Node3D
var _frozen: bool = false
# --life-clip: a short scene filmed frame by frame (run with --fixed-fps 12).
var _clip: bool = false
var _clip_t: float = 0.0
var _clip_n: int = 0
var _clip_bot: RobotVisual
var _clip_life: BotLife
var _clip_mate: RobotVisual
var _clip_lumi: Node3D
var _lumi_prev := Vector3.ZERO


func _ready() -> void:
	_out = DevHooks.get_s("out", "screenshots/robots_v2")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := PhysicalSkyMaterial.new()
	sm.turbidity = 10.0
	sm.mie_coefficient = 0.008
	sm.mie_color = Color(0.86, 0.75, 0.62)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssil_enabled = true
	env.sdfgi_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.8, 0.72, 0.65)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -150, 0)
	sun.light_energy = 2.3
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	pm.material = AssetLib.pbr_material("road_damaged", 8.0)
	ground.mesh = pm
	add_child(ground)

	if DevHooks.has("poses"):
		_build_poses()
		return
	if DevHooks.has("life-clip"):
		_build_clip()
		return
	if DevHooks.has("life"):
		_build_life()
		return
	var x: float = 4.9
	for look: String in LOOKS:
		for type_id: String in ["scoopie", "haulbug"]:
			var holder := Node3D.new()
			holder.position = Vector3(x, 0.05 if look == "hover" else 0.0, 0)
			holder.rotation_degrees.y = -20.0
			add_child(holder)
			var v := RobotVisual.new()
			holder.add_child(v)
			v.build(type_id, look)
			_visuals.append(v)
			if type_id == "haulbug" and look in ["restored", "hover"]:
				_add_bale(holder, v.fork_point)
			elif look == "hover":
				_beam_bot = v
			x -= 1.4
	# The beam target: a rusted can lifted in front of the Mk IV Scoopie.
	if _beam_bot:
		_can = Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = AssetLib.model_mesh("can_rusted")
		_can.add_child(mi)
		_beam_bot.get_parent().add_child(_can)
		_can.position = Vector3(0, 0.35, -1.0)
	# Patch for scale.
	if ResourceLoader.exists("res://player/patch_model.gd"):
		var scr: GDScript = load("res://player/patch_model.gd")
		if scr and scr.can_instantiate():
			var patch: Node3D = scr.new()
			patch.position = Vector3(6.4, 0, 0)
			patch.rotation_degrees.y = -20.0
			add_child(patch)
	for spec: Array in [["old_tyre", Vector3(5.6, 0.08, -1.2)], ["trashbag", Vector3(-6.2, 0, 0.6)], ["plastic_bottle_gallon", Vector3(2.8, 0, -1.0)], ["can_rusted", Vector3(0.0, 0, -1.1)]]:
		var m := MeshInstance3D.new()
		m.mesh = AssetLib.model_mesh(spec[0])
		m.position = spec[1]
		if spec[0] == "old_tyre":
			m.rotation_degrees = Vector3(90, 0, 0)
		add_child(m)
	_cam = Camera3D.new()
	_cam.fov = 45.0
	add_child(_cam)
	_cam.current = true
	_views = [
		["wide", Vector3(-0.2, 2.6, -9.0), Vector3(0.2, 0.5, 0), 45.0],
		["mk1", Vector3(3.2, 1.35, -2.7), Vector3(4.2, 0.55, 0), 40.0],
		["mk2", Vector3(0.4, 1.35, -2.7), Vector3(1.4, 0.55, 0), 40.0],
		["mk3", Vector3(-2.4, 1.35, -2.7), Vector3(-1.4, 0.6, 0), 40.0],
		["mk4", Vector3(-5.2, 1.5, -3.0), Vector3(-4.2, 0.75, 0), 40.0],
		["scale", Vector3(5.0, 1.0, -2.3), Vector3(5.6, 0.45, 0), 42.0],
	]


## [art6] --poses[=look]: motion from stills. A Scoopie frozen at four moments of its scoop cycle
## (dip, crowd and curl, the throw over the head, the dump), one braking from speed, and Haul Bugs
## with 0, 3 and 6 bales (the last just landed: the body is at the bottom of its bounce).
## Views: pose_wide, pose_scoop, pose_haul, pose_top (the play camera's height).
func _build_poses() -> void:
	var lk: String = DevHooks.get_s("poses", "salvage")
	if not lk in LOOKS:
		lk = "salvage"
	var x: float = 4.2
	for t: float in [0.2, 0.75, 1.45, 1.85]:
		var v := _pose_bot("scoopie", lk, x)
		var n: int = int(t / 0.02)
		for i: int in n:
			v.animate(0.0, true, 0.02)
		x -= 1.45
	var b := _pose_bot("scoopie", lk, x)
	for i: int in 60:
		b.animate(3.2, false, 0.02)
	for i: int in 7:
		b.animate(0.0, false, 0.02)
	x -= 1.7
	for n: int in [0, 3, 6]:
		var v := _pose_bot("haulbug", lk, x)
		var cargo := Node3D.new()
		cargo.name = "Cargo"
		v.get_parent().add_child(cargo)
		for i: int in 40:
			v.animate(0.0, false, 0.02)
		_fill_cargo(cargo, maxi(n - 1, 0))
		for i: int in 80:
			v.animate(0.0, false, 0.02)
		_fill_cargo(cargo, n)
		for i: int in (7 if n == 6 else 90):
			v.animate(0.0, false, 0.02)
		x -= 1.75
	_frozen = true
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	_views = [
		["pose_wide", Vector3(-0.6, 2.4, -8.6), Vector3(-0.6, 0.5, 0), 45.0],
		["pose_scoop", Vector3(2.6, 1.5, -4.4), Vector3(2.0, 0.6, 0), 42.0],
		["pose_haul", Vector3(-4.2, 1.7, -4.2), Vector3(-4.6, 0.6, 0), 42.0],
		["pose_top", Vector3(-0.6, 6.5, -6.5), Vector3(-0.6, 0.3, 0), 40.0],
	]


## --life[=look]: how a robot carries itself (BotLife), from stills. For the Scoopie, the Haul
## Bug and the Skimmer: ready; looking at Lumi, who stands beside them; resting after a while with no job;
## waiting for something only the player can give. Views: life_scoopie, life_haulbug, life_skimmer, life_look, life_rest (and life_skim_look, life_skim_rest).
func _build_life() -> void:
	var lk: String = DevHooks.get_s("life", "salvage")
	if not lk in LOOKS:
		lk = "salvage"
	var scr: GDScript = load("res://player/patch_model.gd")
	var z: float = 0.0
	for type_id: String in ["scoopie", "haulbug", "skimmer"]:
		var x: float = 3.6
		for state: int in [CrewTalk.MOVE, CrewTalk.IDLE, CrewTalk.IDLE, CrewTalk.HELP]:
			var v := _pose_bot(type_id, lk, x, z)
			var l := BotLife.new()
			add_child(l)
			l.set_temper("Pip")
			var col: int = int(round((3.6 - x) / 2.4))
			var lumi := Vector3.ZERO
			if col == 1:
				var patch: Node3D = scr.new()
				patch.position = Vector3(x + 1.25, 0, z - 0.5)
				patch.rotation_degrees.y = 100.0
				add_child(patch)
				lumi = patch.position + Vector3(0, BotLife.LOOK_UP_M, 0)
			for i: int in (1400 if col == 2 else 150):
				l.tick(v, 0.05, CrewTalk.IDLE if col == 0 else state, 0.0, v.global_position, lumi, 2.0, 0.0)
				v.animate(0.0, false, 0.05)
			x -= 2.4
		z += 12.0
	_frozen = true
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	_views = [
		["life_scoopie", Vector3(0.0, 1.9, -7.2), Vector3(0.0, 0.5, 0), 40.0],
		["life_haulbug", Vector3(0.0, 1.9, 4.8), Vector3(0.0, 0.5, 12.0), 40.0],
		["life_skimmer", Vector3(0.0, 1.9, 17.6), Vector3(0.0, 0.5, 24.0), 40.0],
		["life_skim_look", Vector3(1.9, 1.3, 21.0), Vector3(1.5, 0.6, 24.0), 40.0],
		["life_skim_rest", Vector3(-1.2, 1.2, 21.4), Vector3(-1.2, 0.6, 24.0), 40.0],
		["life_look", Vector3(1.9, 1.3, -3.0), Vector3(1.5, 0.6, 0), 40.0],
		["life_rest", Vector3(-1.2, 1.2, -2.6), Vector3(-1.2, 0.6, 0), 40.0],
	]


## --life-clip=PREFIX: a 20 s scene, every frame saved as PREFIX_0000.png (run with --fixed-fps 12).
## Lumi walks up to a parked Scoopie (it looks at her and nods hello), walks off; a Haul Bug rolls
## past (a glance); left alone the Scoopie settles and dozes; Lumi comes back and wakes it.
const CLIP_S: float = 20.0
const CLIP_WARM: int = 24
## Lumi's way: [time s, x, z]; she stands where two keys share a place.
const CLIP_LUMI: Array = [[0.0, 5.5, 0.6], [2.6, 1.7, -0.9], [5.0, 1.7, -0.9], [7.6, 8.0, 0.4],
	[14.6, 8.0, 0.4], [17.2, 1.6, -1.1], [20.0, 1.6, -1.1]]


func _build_clip() -> void:
	_clip = true
	_out = DevHooks.get_s("life-clip", "screenshots/clip/f")
	_clip_bot = _pose_bot("scoopie", "salvage", 0.0)
	(_clip_bot.get_parent() as Node3D).rotation_degrees.y = 0.0
	_clip_life = BotLife.new()
	add_child(_clip_life)
	_clip_life.set_temper("Pip")
	_clip_life.set("_rest_after_s", 999.0)  # set short at 11 s: the film can't wait half a minute
	_clip_mate = _pose_bot("haulbug", "salvage", 7.0, 3.2)
	(_clip_mate.get_parent() as Node3D).rotation_degrees.y = 90.0  # nose to -x, the way it drives
	var scr: GDScript = load("res://player/patch_model.gd")
	_clip_lumi = scr.new()
	add_child(_clip_lumi)
	_clip_lumi.position = Vector3(CLIP_LUMI[0][1], 0, CLIP_LUMI[0][2])
	_lumi_prev = _clip_lumi.position
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	_cam.fov = 35.0
	_cam.position = Vector3(-1.9, 1.75, -3.1)
	_cam.look_at(Vector3(0.55, 0.45, 0.4), Vector3.UP)
	# A hazy sky colour: the physical sky renders black in the Compatibility renderer.
	for we: Node in find_children("*", "WorldEnvironment", false, false):
		var env: Environment = (we as WorldEnvironment).environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.36, 0.33, 0.3)


func _clip_lumi_at(t: float) -> Vector3:
	var a: Array = CLIP_LUMI[0]
	for k: Array in CLIP_LUMI:
		if t <= float(k[0]):
			var u: float = smoothstep(0.0, 1.0, (t - float(a[0])) / maxf(float(k[0]) - float(a[0]), 0.001))
			return Vector3(lerpf(float(a[1]), float(k[1]), u), 0.0, lerpf(float(a[2]), float(k[2]), u))
		a = k
	return Vector3(float(a[1]), 0.0, float(a[2]))


func _clip_step(delta: float) -> void:
	_clip_t += delta
	var t: float = maxf(_clip_t - CLIP_WARM / 12.0, 0.0)
	# Lumi: along her way, turned to where she walks, facing the Scoopie when she stands.
	var p: Vector3 = _clip_lumi_at(t)
	var v: Vector3 = (p - _lumi_prev) / maxf(delta, 0.001)
	_lumi_prev = p
	_clip_lumi.position = p
	var face: Vector3 = v if v.length() > 0.2 else (_clip_bot.global_position - p)
	var want: float = atan2(-face.x, -face.z)
	_clip_lumi.rotation.y = lerp_angle(_clip_lumi.rotation.y, want, clampf(delta * 6.0, 0.0, 1.0))
	if _clip_lumi.has_method("set_motion"):
		_clip_lumi.call("set_motion", v.length(), clampf(v.length() / 3.0, 0.0, 1.0), Vector2.ZERO, delta)
	# The Haul Bug rolls past behind, from right to left, between 8.5 s and 13 s.
	var mk: float = clampf((t - 8.5) / 4.5, 0.0, 1.0)
	var mate_pos := Vector3(lerpf(7.0, -7.0, mk), 0.0, 2.6)
	var mate_speed: float = 14.0 / 4.5 if mk > 0.0 and mk < 1.0 else 0.0
	(_clip_mate.get_parent() as Node3D).position = mate_pos
	_clip_mate.animate(mate_speed, false, delta)
	var mate := mate_pos + Vector3(0, 0.5, 0) if mate_speed > 0.0 and absf(mate_pos.x) < 6.5 else Vector3.ZERO
	if t >= 11.0:
		_clip_life.set("_rest_after_s", 0.1)
	var lumi_eye: Vector3 = p + Vector3(0, BotLife.LOOK_UP_M, 0)
	_clip_life.tick(_clip_bot, delta, CrewTalk.IDLE, 0.0, _clip_bot.global_position, lumi_eye, v.length(), 0.0, mate)
	_clip_bot.animate(0.0, false, delta)
	if _clip_t * 12.0 >= CLIP_WARM:
		DevHooks.save_viewport("%s_%04d.png" % [_out, _clip_n])
		_clip_n += 1
	if t >= CLIP_S:
		get_tree().quit()


func _pose_bot(type_id: String, lk: String, x: float, z: float = 0.0) -> RobotVisual:
	var holder := Node3D.new()
	holder.position = Vector3(x, 0.05 if lk == "hover" else 0.0, z)
	holder.rotation_degrees.y = -35.0
	add_child(holder)
	var v := RobotVisual.new()
	holder.add_child(v)
	v.build(type_id, lk)
	_visuals.append(v)
	return v


func _fill_cargo(cargo: Node3D, n: int) -> void:
	for ch: Node in cargo.get_children():
		cargo.remove_child(ch)
		ch.free()
	for k: int in n:
		for part: int in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = JunkCube.bale_mesh() if part == 0 else JunkCube.strap_mesh()
			mi.material_override = Mats.worn_paint(Color(0.45, 0.42, 0.38), 0.45, 0.85, 3.0, 0.7) if part == 0 else Mats.metal("dark_steel")
			mi.scale = Vector3.ONE * 0.38
			mi.position = Vector3((float(k % 2) - 0.5) * 0.4 if n > 1 else 0.0, 0.2 + floorf(k / 2.0) * 0.38, 0)
			cargo.add_child(mi)


func _add_bale(holder: Node3D, at: Vector3) -> void:
	var b := Node3D.new()
	b.position = at + Vector3(0, 0.25, 0)
	holder.add_child(b)
	var body := MeshInstance3D.new()
	body.mesh = ProcMesh.box(Vector3(0.5, 0.5, 0.5))
	body.material_override = Mats.worn_paint(Color(0.45, 0.42, 0.38), 0.45, 0.85, 3.0, 0.7)
	b.add_child(body)
	# Crushed bits poking out of the faces.
	var cols: Array[Color] = [Color(0.2, 0.4, 0.8), Color(0.85, 0.2, 0.15), Color(0.9, 0.88, 0.8), Color(0.2, 0.6, 0.3), Color(0.95, 0.7, 0.1)]
	for i: int in 14:
		var bit := MeshInstance3D.new()
		bit.mesh = ProcMesh.box(Vector3(randf_range(0.06, 0.16), randf_range(0.03, 0.08), 0.02))
		bit.material_override = Mats.worn_paint(cols[i % cols.size()], 0.8, 0.5, float(i), 0.5)
		var face: int = i % 4
		var off := Vector3(randf_range(-0.18, 0.18), randf_range(-0.18, 0.18), 0.25)
		bit.position = off.rotated(Vector3.UP, face * PI * 0.5)
		bit.rotation = Vector3(0, face * PI * 0.5, randf_range(-0.6, 0.6))
		b.add_child(bit)
	for y: float in [-0.13, 0.13]:
		var s := MeshInstance3D.new()
		s.mesh = ProcMesh.box(Vector3(0.515, 0.025, 0.515))
		s.material_override = Mats.rubber(Color(0.1, 0.1, 0.11))
		s.position = Vector3(0, y, 0)
		b.add_child(s)


func _process(delta: float) -> void:
	if _clip:
		_clip_step(delta)
		return
	for v: RobotVisual in _visuals:
		if not _frozen:
			v.animate(0.0, false, delta)
	if _beam_bot and _can:
		_can.rotation += Vector3(0.6, 0.9, 0.3) * delta
		_can.position.y = 0.35 + sin(Time.get_ticks_msec() * 0.002) * 0.05
		_beam_bot.beam_to(_can.global_position)
	_t += delta
	if _i < 0:
		if _t < 6.0:
			_set_view(0)
			return
		_i = 0
		_t = 0.0
	if _i >= _views.size():
		get_tree().quit()
		return
	_set_view(_i)
	if _t > 1.2:
		DevHooks.save_viewport("%s_%s.png" % [_out, _views[_i][0]])
		_i += 1
		_t = 0.0


func _set_view(i: int) -> void:
	var v: Array = _views[i]
	_cam.fov = v[3]
	_cam.position = v[1]
	_cam.look_at(v[2], Vector3.UP)
