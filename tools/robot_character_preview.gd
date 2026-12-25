extends Node3D
## Dev: robots and their characters on a flat patch of ground, no globe, about 15 s a picture.
##   REPO=... xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 \
##     --fixed-fps 12 res://tools/robot_character_preview.tscn -- --no-intro --robot-character=sand_sifter:heap --out=/abs/prefix
## --robot-character=MODEL          the model's own habits one after another, Lumi beside it
## --robot-character=MODEL:ACT      one act, or several as ACT+ACT (any of data/robot_character.json "acts")
## --robot-character=MODEL:things   every found thing on that model, in a row
## --robot-character=all:things     one of each model, each with another found thing
## --rc-planet=ochre (default: the model's planet)  --rc-look=salvage|restored|modern|hover  --rc-work (drives slowly at work)
## --rc-every=N  saves every Nth frame (12 a second) as PREFIX_000.jpg...; default 3
## --rc-cam=x,y,z --rc-at=x,y,z  --rc-things=3 (which found thing the first robot of a row wears)
## The same flag in the game itself (with --orbit): tools/robot_character_live.gd.

const GROUND: Dictionary = {"ochre": Color(0.74, 0.55, 0.35), "rime": Color(0.8, 0.86, 0.9), "tidewell": Color(0.42, 0.45, 0.4), "anvil": Color(0.4, 0.29, 0.24), "verdance": Color(0.44, 0.45, 0.36)}
const LOOKS: Array[String] = ["salvage", "restored", "modern", "hover"]

var _out: String
var _planet: String
var _look: String
var _crew: SphereCrew
var _lumi: Node3D
var _cam: Camera3D
var _bot: SphereBot
var _char: BotCharacter
var _mate: BotCharacter  # for "meet"
var _acts: PackedStringArray = []
var _frame: int = 0
var _shot: int = 0
var _act_t: float = 0.0
var _lumi_from := Vector3.ZERO


func _ready() -> void:
	var want: PackedStringArray = DevHooks.get_s("robot-character", "sand_sifter").split(":")
	var model: String = want[0]
	var what: String = want[1] if want.size() > 1 else ""
	_planet = DevHooks.get_s("rc-planet", PlanetRobots.planet_of(model) if model != "all" and PlanetRobots.planet_of(model) != "" else ("ochre" if model == "all" else "verdance"))
	_look = DevHooks.get_s("rc-look", "restored")
	_out = DevHooks.get_s("out", "/tmp/rc")
	_stage()
	_crew = SphereCrew.new()
	_crew.planet_id = _planet
	_crew.surface = SphereSurface.new(4000.0, Vector3(0, -4000, 0))
	_crew.set_process(false)
	add_child(_crew)
	_lumi = (load("res://player/patch_model.gd") as GDScript).new()
	add_child(_lumi)
	_crew.focus = _lumi
	if what == "things":
		_row(model)
		return
	_bot = _robot(model, "Preview", Vector3.ZERO)
	_char = _bot.get_node("Character")
	_lumi_from = Vector3(2.3, 0, 0.5)
	if what != "":
		_acts = what.split("+")
	else:
		for h: Dictionary in ((BotCharacterBook.of(_planet)["models"] as Dictionary)[model] as Dictionary)["habits"]:
			if not _acts.has(str(h["act"])):
				_acts.append(str(h["act"]))
	if _acts.has("meet"):
		_mate = _robot(model, "Mate", Vector3(-1.9, 0, -0.6)).get_node("Character")
	# From Lumi's side, as in play; for a walk from the other side, or he would roll into the camera.
	var walk: bool = _acts.has("follow") or _acts.has("drum_twirl")
	_view(Vector3(-2.3, 2.1, -4.3) if walk else Vector3(3.3, 2.3, -3.9), Vector3(0.1, 0.45, 0) if walk else Vector3(0.35, 0.4, 0.2))


func _robot(model: String, robot_name: String, at: Vector3) -> SphereBot:
	var b := SphereBot.new()
	_crew.add_child(b)
	b.setup(_crew.surface, _crew.surface.up_at(at), Vector3(-0.25, 0, -1).normalized())
	b.add_visual(model, _look)
	b.speed = 0.5
	var u: Dictionary = {"name": robot_name, "type": model, "role": str(Economy.robots[model]["role"]), "mode": "work" if DevHooks.has("rc-work") else "idle", "idle": "", "carry": [], "log": {}, "bot": b, "tier": 1}
	for k: String in SphereCrew.LOG_KEYS:
		u["log"][k] = 0.0
	b.working = DevHooks.has("rc-work")
	if b.working:
		b.go_to_point(at + Vector3(-2.5, 0, -10))
	var c := BotCharacter.new()
	c.name = "Character"
	b.add_child(c)
	c.setup(_crew, u)
	c._due.fill(1.0e6)
	c._wait = 1.0e6  # it plays what this scene asks for
	return b


func _row(model: String) -> void:
	var book: Dictionary = BotCharacterBook.of(_planet)
	var things: Array = (book["keepsakes"] as Dictionary).keys()
	var models: Array = (book["models"] as Dictionary).keys() if model == "all" else [model]
	var n: int = maxi(things.size(), models.size()) if model == "all" else things.size()
	var per: int = ceili(n / 2.0)
	for i: int in n:
		var m: String = str(models[i % models.size()])
		var b := _robot(m, "R%d" % i, Vector3((i % per - (per - 1) * 0.5) * 1.5, 0, (i / per) * 1.9))
		BotKeepsakes.wear(b.visual as RobotVisual, str(things[(i + int(DevHooks.get_f("rc-things", 0.0))) % things.size()]), _planet)
	_lumi.position = Vector3(-per * 0.75 - 0.5, 0, 0)
	_view(Vector3(0, 2.7, -4.4 - 0.3 * per), Vector3(0, 0.6, 0.6))


func _process(delta: float) -> void:
	_frame += 1
	var t: float = _frame * delta
	if _char == null:
		if _frame == 14:
			_save("")
			get_tree().quit()
		return
	# Lumi rolls up beside it, and for "follow" goes for a walk.
	var act_n: String = _acts[0]
	var at: Vector3 = _lumi_from
	if act_n == "follow" or act_n == "drum_twirl":
		at += Vector3(-0.35, 0, -1.0) * clampf(_act_t - 0.4, 0.0, 4.2) * 0.95
	var move: Vector3 = at - _lumi.position
	_lumi.position = at
	var face: Vector3 = move if move.length() > 0.01 else _bot.global_position - at
	_lumi.rotation.y = lerp_angle(_lumi.rotation.y, atan2(-face.x, -face.z), 0.3)
	if _lumi.has_method("set_motion"):
		_lumi.call("set_motion", move.length() / delta, clampf(move.length() / delta / 3.0, 0.0, 1.0), Vector2.ZERO, delta)
	if t < 1.0:
		return
	if _char.playing() == "" and _act_t > 0.0:
		_acts.remove_at(0)
		_act_t = 0.0
		if _acts.is_empty():
			print("[character] done")
			get_tree().quit()
		return
	if _act_t == 0.0:
		BotCharacter._next_ms = 0
		if _acts[0] == "meet":
			_char._mate = _mate
		print("[character] %s %s: %s" % [_bot.visual.get("type_id"), _acts[0], _char.play(_acts[0])])
	_act_t += delta
	if _frame % int(DevHooks.get_f("rc-every", 3.0)) == 0:
		_save("_%03d_%s" % [_shot, _acts[0]])
		_shot += 1


func _save(tail: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(_out + tail + ".jpg", 0.9)


func _stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = (GROUND[_planet] as Color).lightened(0.35)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1.0, 0.92, 0.8)
	env.environment.ambient_light_energy = 0.25 if _planet == "rime" else 0.45  # snow burns out
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment.tonemap_exposure = 0.72
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 152, 0)
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	ground.mesh = plane
	var m := StandardMaterial3D.new()
	m.albedo_color = GROUND[_planet]
	m.roughness = 1.0
	ground.material_override = m
	add_child(ground)


func _view(eye: Vector3, at: Vector3) -> void:
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.fov = 40.0
	_cam.look_at_from_position(_vec("rc-cam", eye), _vec("rc-at", at))
	_cam.make_current()


func _vec(key: String, or_else: Vector3) -> Vector3:
	var p: PackedFloat64Array = DevHooks.get_s(key, "").split_floats(",", false)
	return Vector3(p[0], p[1], p[2]) if p.size() == 3 else or_else
