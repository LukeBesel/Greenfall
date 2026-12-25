extends CanvasLayer
## The water glass: Lumi leans over the mail boat's side and looks down at the sunken Marigold. A
## hook hangs from the boat: over the marked thing, down until it catches, then up again while the
## swell lifts the boat. Nothing here can fail; leaving and coming back goes on with the next thing.
## Full screen, the tree paused (like ui/document_view.gd); the wreck is a world of its own
## (lost_wreck.gd) that is built on opening and freed on closing. The node itself can be used again.

signal raised(id: String)
signal closed

const Sounds := preload("res://planet/planets/tidewell/lost_sounds.gd")
const Wreck := preload("res://planet/planets/tidewell/lost_wreck.gd")
const GLASS: Shader = preload("res://planet/planets/tidewell/lost_dive_glass.gdshader")

enum { SHUT, DIP, AIM, HAUL, AWAY, REST, LEAVE }

const ORDER: Array[String] = ["net", "bell", "box"]
const SURFACE: float = 15.0        # where the rope goes to, out of the picture
const HOOK_TOP: float = 6.4        # how high the hook waits over the sand
const REACH := Rect2(-4.6, -1.5, 9.4, 11.6)  # x, z the boat's arm covers
const AIM_SPEED: float = 2.7
const LOWER: float = 1.35
const RISE: float = 0.75
const CATCH_M: float = 0.55
const SWELL_S: float = 7.4         # from crest to crest
const HAUL_RATE: float = 0.118     # of the way per second at the swell's fastest
const EASY_AFTER_S: float = 45.0
const RADIUS: float = 0.482        # of the glass, in screen heights
const SUN := Vector3(0.36, 0.88, -0.3)

## Where the eye is for each part: [looks at, distance, pitch, azimuth (0 = from +X, 90 = from the bow)]
const VIEWS: Dictionary = {
	"all": [Vector3(1.3, 0.6, 1.3), 22.5, 42.0, 37.0],
	"last": [Vector3(0.6, 1.3, 2.6), 19.0, 33.0, 53.0],
	"net": [Vector3(0.2, 2.6, 6.0), 11.0, 49.0, 38.0],
	"bell": [Vector3(0.1, 3.2, 3.6), 8.8, 45.0, 40.0],
	"box": [Vector3(0.1, 3.5, 2.1), 7.8, 57.0, 38.0],
}

var is_open: bool = false

var _state: int = SHUT
var _gone: Array = []
var _now: String = ""
var _t: float = 0.0           # seconds since it opened
var _in_state: float = 0.0
var _on_thing: float = 0.0    # seconds spent on the current thing
var _aim: Vector2             # x, z the boat's arm is over
var _at: Vector2              # x, z of the hook, a little behind
var _drift: Vector2           # and how fast it swings
var _hook_y: float = HOOK_TOP
var _won: float = 0.0         # 0..1 of the current thing's way up
var _pull: float = 0.0        # 0 slack .. 1 taut
var _hatch_open: float = 0.0
var _fresh_press: bool = false
var _down: bool = false       # the hook lies on something
var _creaked: bool = false
var _view: Array = []
var _hidden_hud: Array[CanvasLayer] = []
var _mouse_was: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _build: int = 0           # counts openings, so an old build stops

var _root: Control
var _glass: ShaderMaterial
var _line: Label
var _hint: PromptLabel
var _plate: PanelContainer
var _gauge: Control
var _gauge_word: Label
var _port: SubViewport
var _cam: Camera3D
var _mats: Dictionary = {}
var _things: Dictionary = {}
var _hook: Node3D
var _rope: MeshInstance3D
var _lanyard: MeshInstance3D
var _hatch: Node3D
var _mark: MeshInstance3D
var _silt: CPUParticles3D
var _schools: Array[MultiMeshInstance3D] = []
var _water: AudioStreamPlayer  # the sea all round, while he looks down


func _init() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


## Opens over `world`; `done` are the ids that are up already.
func open(world: Node, done: Array) -> void:
	if is_open:
		return
	if not is_inside_tree():
		world.add_child(self)
	is_open = true
	visible = true
	_build += 1
	_gone = done.duplicate()
	_t = 0.0
	_fresh_press = false
	_hatch_open = 1.0 if _gone.has("bell") else 0.0
	_hidden_hud = HoloFrame.hide_hud(get_tree(), layer)
	get_tree().paused = true
	_mouse_was = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_aim = Vector2(2.6, 8.2)
	_at = _aim
	_drift = Vector2.ZERO
	_hook_y = HOOK_TOP
	_view = VIEWS["all"].duplicate()
	_make_screen()
	_go(DIP)
	_next_thing()
	Sounds.play("dive_in", "whoosh", 0.6, -14.0)
	_make_stage(_build)


## The state the player is in, for test players: {"id", "won", "hauling", "seconds"}.
func progress() -> Dictionary:
	return {"id": _now, "won": _won, "hauling": _state == HAUL, "seconds": _on_thing}


## What a good player would do now: "move" on the screen (right, up), "hold" the interact action.
func want() -> Dictionary:
	if _state == HAUL:
		return {"move": Vector2.ZERO, "hold": _easy() or _lift(_t + 0.1) > 0.08}
	if _state != AIM or _now == "":
		return {"move": Vector2.ZERO, "hold": false}
	var goal: Vector3 = _grab()
	var to := Vector2(goal.x, goal.z) - _aim
	var off: float = (Vector2(goal.x, goal.z) - _at).length()
	var move := Vector2(to.dot(_right()), to.dot(_ahead())) * 1.6
	return {"move": move.limit_length(1.0) if to.length() > 0.08 else Vector2.ZERO, "hold": off < 0.3 and _drift.length() < 0.5}


# --- the parts -------------------------------------------------------------------------------------

func _make_screen() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE  # the mouse's way goes to _unhandled_input
	add_child(_root)
	var pane := ColorRect.new()
	pane.set_anchors_preset(Control.PRESET_FULL_RECT)
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass = ShaderMaterial.new()
	_glass.shader = GLASS
	_glass.set_shader_parameter("radius", RADIUS)
	_glass.set_shader_parameter("still", 1.0 if Settings.reduced_motion else 0.0)
	pane.material = _glass
	_root.add_child(pane)
	_plate = PanelContainer.new()
	_plate.add_theme_stylebox_override("panel", HoloFrame.glass(0.78, 0.4, 14))
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_plate)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	_plate.add_child(rows)
	_line = UITheme.label("", 19)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_line)
	_hint = PromptLabel.new("", 14, Color(0.72, 0.84, 0.87))
	_hint.align_center = true
	rows.add_child(_hint)
	_plate.modulate.a = 0.0
	_gauge = Control.new()
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.custom_minimum_size = Vector2(158, 196)
	_gauge.size = _gauge.custom_minimum_size
	_gauge.draw.connect(_draw_gauge)
	_gauge.modulate.a = 0.0
	_root.add_child(_gauge)
	_gauge_word = UITheme.label("", 14, Color(0.72, 0.84, 0.87))
	_gauge_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gauge_word.position = Vector2(8, 162)
	_gauge_word.size = Vector2(142, 22)
	_gauge.add_child(_gauge_word)


## Builds the wreck a piece a frame, while the glass is still dark.
func _make_stage(turn: int) -> void:
	_port = SubViewport.new()
	_port.own_world_3d = true
	_port.handle_input_locally = false
	_port.gui_disable_input = true
	_port.scaling_3d_scale = 1.25
	_port.size = Vector2i.ONE * _view_px()
	_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_port)
	_glass.set_shader_parameter("view_tex", _port.get_texture())
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.39, 0.5)  # water_col in lost_dive_water.gdshaderinc
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.66, 0.68)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.02
	env.tonemap_white = 1.6
	var we := WorldEnvironment.new()
	we.environment = env
	_port.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.8)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.86
	sun.shadow_blur = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 34.0
	_port.add_child(sun)
	sun.look_at_from_position(SUN * 10.0, Vector3.ZERO, Vector3.FORWARD)
	_cam = Camera3D.new()
	_cam.fov = 62.0
	_cam.near = 0.3
	_cam.far = 70.0
	_port.add_child(_cam)
	_mats = Wreck.palette()
	var stage: Node3D = Node3D.new()
	_port.add_child(stage)
	var steps: Array[Callable] = [
		func() -> void: Wreck.hull(stage, _mats),
		func() -> void: Wreck.names(stage, _mats),
		func() -> void: Wreck.house(stage, _mats),
		func() -> void: Wreck.fittings(stage, _mats),
		func() -> void: Wreck.ground(stage, _mats),
		func() -> void: Wreck.plants(stage),
		func() -> void: _schools = Wreck.fishes(stage),
		func() -> void: _make_things(stage),
		func() -> void: _make_gear(stage),
	]
	for step: Callable in steps:
		step.call()
		await get_tree().process_frame
		if turn != _build or not is_open:
			return
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("sun_dir", SUN.normalized())
	_place_camera(1.0)
	_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_in_state = 0.0


func _make_things(stage: Node3D) -> void:
	Wreck.gallows(stage, _mats)
	_hatch = Wreck.hatch(stage, _mats)
	if not _gone.has("net"):
		_things["net"] = Wreck.net(stage, _mats)
	if not _gone.has("bell"):
		_things["bell"] = Wreck.bell(stage, _mats)
		_lanyard = Wreck.line(stage, 0.016, Color(0.6, 0.53, 0.38))
	if not _gone.has("box"):
		_things["box"] = Wreck.tin(stage, _mats)


func _make_gear(stage: Node3D) -> void:
	_hook = Wreck.hook(stage, _mats)
	_rope = Wreck.line(stage, 0.03, Color(0.72, 0.62, 0.42))
	_mark = Wreck.light_and_drift(stage, SUN.normalized())
	_silt = CPUParticles3D.new()
	_silt.emitting = false
	_silt.one_shot = true
	_silt.amount = 22
	_silt.lifetime = 2.6
	_silt.explosiveness = 0.9
	_silt.direction = Vector3.UP
	_silt.spread = 80.0
	_silt.gravity = Vector3(0, -0.05, 0)
	_silt.initial_velocity_min = 0.12
	_silt.initial_velocity_max = 0.5
	_silt.damping_min = 0.15
	_silt.damping_max = 0.3
	_silt.scale_amount_min = 0.4
	_silt.scale_amount_max = 1.1
	var fade := Gradient.new()
	fade.set_color(0, Color(0.5, 0.58, 0.48, 0.0))
	fade.add_point(0.15, Color(0.5, 0.58, 0.48, 0.3))
	fade.set_color(fade.get_point_count() - 1, Color(0.4, 0.55, 0.5, 0.0))
	_silt.color_ramp = fade
	var puff := GradientTexture2D.new()
	puff.width = 64
	puff.height = 64
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	puff.gradient = Gradient.new()
	puff.gradient.set_color(0, Color(1, 1, 1, 1))
	puff.gradient.set_color(1, Color(1, 1, 1, 0))
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.albedo_texture = puff
	var quad := QuadMesh.new()
	quad.material = look
	_silt.mesh = quad
	stage.add_child(_silt)


func _built() -> bool:
	return _silt != null


## The picture's side in real pixels: the window may be larger than the layout.
func _view_px() -> int:
	var h: float = get_viewport().get_visible_rect().size.y * get_viewport().get_stretch_transform().get_scale().y
	return clampi(int(h * RADIUS * 2.0), 320, 1200)


# --- play ------------------------------------------------------------------------------------------

func _go(state: int) -> void:
	_state = state
	_in_state = 0.0


func _next_thing() -> void:
	_now = ""
	_won = 0.0
	_pull = 0.0
	_on_thing = 0.0
	_down = false
	for id: String in ORDER:
		if not _gone.has(id):
			_now = id
			return


func _easy() -> bool:
	return Settings.reduced_motion or _on_thing > EASY_AFTER_S


## The boat's height on the swell, -1..1, and how fast it lifts (1 = fastest up).
func _swell(t: float) -> float:
	return sin(t * TAU / SWELL_S)


func _lift(t: float) -> float:
	return cos(t * TAU / SWELL_S)


func _grab() -> Vector3:
	match _now:
		"net": return Wreck.to_world(Wreck.net_grab())
		"bell": return Wreck.bell_rest()
	return Wreck.to_world(Wreck.box_rest())


## The screen's right and up, on the sea floor (x, z).
func _right() -> Vector2:
	var a: float = deg_to_rad(float(_view[3]))
	return Vector2(sin(a), -cos(a))


func _ahead() -> Vector2:
	var a: float = deg_to_rad(float(_view[3]))
	return Vector2(-cos(a), -sin(a))


## The dive stops the game, and Audio.loop() starts nothing while it stands still: the sea has a player of its own.
## It begins once the pause has come through, or it would be held with the world's sounds.
func _hear_water(on: bool) -> void:
	if on and _water == null and Audio.is_world_paused():
		var takes: Array = Audio.streams_of(Sounds.PRE + "under")
		if takes.is_empty():
			return
		_water = AudioStreamPlayer.new()
		_water.stream = takes[0]
		_water.bus = SoundCfg.bus_of(Sounds.PRE + "under")
		add_child(_water)
		_water.play()
	elif not on and _water != null:
		_water.queue_free()
		_water = null


func _process(delta: float) -> void:
	if not is_open:
		return
	_hear_water(_state != LEAVE)
	var dt: float = minf(delta, 0.1)
	_t += dt
	_layout()
	if not _built():
		return
	_in_state += dt
	if not Input.is_action_pressed("interact"):
		_fresh_press = true  # the press that opened it does not lower the hook
	var hold: bool = _fresh_press and Input.is_action_pressed("interact")
	match _state:
		DIP:
			if _in_state > (1.6 if _now != "" else 0.8):
				_go(AIM if _now != "" else REST)
				_say_task()
		AIM:
			_step_aim(dt, hold)
		HAUL:
			_step_haul(dt, hold)
		AWAY:
			_step_away(dt)
		REST:
			if _in_state > 6.5 and not Input.is_action_pressed("interact"):
				close()
		LEAVE:
			if _in_state > 0.45:
				_end()
				return
	_show(dt)


func _step_aim(dt: float, hold: bool) -> void:
	_on_thing += dt
	var stick: Vector2 = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	_shift(stick * AIM_SPEED * dt)
	var goal: Vector3 = _grab()
	var over: float = Vector2(goal.x - _at.x, goal.z - _at.y).length()
	# Close by, the hook is drawn the last hand's breadth to the mark.
	if hold and over < 0.95 and stick.length() < 0.3:
		_aim = _aim.move_toward(Vector2(goal.x, goal.z), 0.7 * dt)
	var left: float = dt
	while left > 0.0:  # the pendulum in small steps, whatever the frame rate
		var h: float = minf(left, 0.02)
		_drift += ((_aim - _at) * 7.5 - _drift * 3.4) * h
		_at += _drift * h
		left -= h
	var ground: float = Wreck.top_at(_at.x, _at.y, _gone) + 0.05
	if not _gone.has("net") and Wreck.NET_AREA.grow(-0.6).has_point(_at):
		ground += 0.12
	if hold:
		if over < CATCH_M:
			ground = maxf(ground, goal.y - 0.02)
		_hook_y = maxf(_hook_y - LOWER * dt, ground)
		var landed: bool = _hook_y <= ground + 0.005
		if over < CATCH_M and _hook_y <= goal.y + 0.06:
			_catch()
		elif landed and not _down:
			Sounds.play("hook_down", "thunk", 0.8, -20.0)
			_puff(Vector3(_at.x, ground, _at.y))
		_down = landed
	else:
		_down = false
		_hook_y = minf(maxf(_hook_y, minf(ground, HOOK_TOP)) + RISE * dt, HOOK_TOP)


func _shift(by: Vector2) -> void:
	_aim += _right() * by.x + _ahead() * by.y
	_aim = _aim.clamp(REACH.position, REACH.end)


func _catch() -> void:
	_go(HAUL)
	_won = 0.0
	_creaked = false
	Sounds.play("hook_catch", "click", 0.75, -8.0)
	Audio.play("clunk", 1.15, -17.0)
	_puff(_grab())
	if _easy():
		_say(tr("It has caught. Haul away."), tr("{interact}  hold to haul     {ui_cancel}  leave"))
	else:
		_say(tr("It has caught. Haul while the swell lifts the boat, rest while it drops."), tr("{interact}  hold to haul     {ui_cancel}  leave"))


func _step_haul(dt: float, hold: bool) -> void:
	var was_easy: bool = _easy()
	_on_thing += dt
	if _easy() and not was_easy:
		_say(tr("The sea has gone calm. Just haul."), tr("{interact}  hold to haul     {ui_cancel}  leave"))
	var lift: float = _lift(_t)
	var gain: float = 0.0
	if hold:
		gain = HAUL_RATE * 0.62 if _easy() else HAUL_RATE * clampf(lift * 1.25, 0.0, 1.0)
	_pull = move_toward(_pull, 1.0 if gain > 0.012 else (0.45 if hold else 0.2), dt * 2.4)
	if hold and gain <= 0.0 and not _creaked:
		_creaked = true
		Sounds.play("wreck_creak", "hull_flex", 1.5, -24.0)
	elif gain > 0.0 and _creaked:
		_creaked = false
	var before: float = _won
	_won = minf(_won + gain * dt, 1.0)
	if int(before * 9.0) != int(_won * 9.0):  # the winch's pawl
		Sounds.play("winch", "tick", 0.7 + _won * 0.2, -17.0)
	if _now == "bell" and before < 0.2 and _won >= 0.2:
		Sounds.play("bell_under", "tidewell_bell", 1.3, -19.0)
	if _now == "bell" and before < 0.34 and _won >= 0.34:
		Sounds.play("hatch", "clunk", 0.7, -13.0)
		_puff(Wreck.to_world(Wreck.hatch_hinge() + Vector3(0, 0, 0.8)))
	if _won >= 1.0:
		_go(AWAY)
		_say("", "")
		Sounds.play("find_up", "lake_lap", 1.1, -12.0)


func _step_away(dt: float) -> void:
	_pull = move_toward(_pull, 1.0, dt * 3.0)
	if _in_state < 2.0:
		return
	var id: String = _now
	_gone.append(id)
	(_things[id] as Node3D).visible = false
	if _lanyard and id == "bell":
		_lanyard.visible = false
	Audio.play("tidewell_bell" if id == "bell" else "chime", 0.95, -14.0)
	_hook_y = HOOK_TOP
	var up: Vector3 = _thing_at()
	_next_thing()
	_fresh_press = false  # still hauling? let go first, then the hook goes down again
	_aim = Vector2(up.x, up.z)
	_at = _aim
	_drift = Vector2.ZERO
	if _now == "":
		_go(REST)
		_say(tr("Everything is up. She can rest now."), "")
	else:
		_go(AIM)
		_say_task()
	raised.emit(id)


func _say_task() -> void:
	var how: String = tr("{@move}  move the hook     {interact}  hold to lower     {ui_cancel}  leave")
	match _now:
		"net": _say(tr("Hook the old net and pull it clear."), how)
		"bell": _say(tr("There is her bell. Hook it and bring it up."), how)
		"box": _say(tr("The bell's rope pulled the hatch open. Down there: the purser's tin box."), how)
		_: _say(tr("Nothing left to fetch. She can rest now."), "")


func _say(line: String, hint: String) -> void:
	if line != "":
		_line.text = line
		_hint.set_template(hint)
		_hint.visible = hint != ""
	var tw: Tween = create_tween()
	tw.tween_property(_plate, "modulate:a", 1.0 if line != "" else 0.0, 0.35)
	_plate.reset_size()


func _puff(at: Vector3) -> void:
	_silt.position = at
	_silt.restart()


# --- what is seen ---------------------------------------------------------------------------------

## The current thing's hook point on its way up.
func _thing_at() -> Vector3:
	var p: Vector3 = _grab()
	var up: float = smoothstep(0.0, 0.16, _won) * 0.5 + _won * (5.4 if _now == "net" else 4.6)
	if _state == AWAY:
		up += 5.5 * _in_state * _in_state / 4.0 * (1.35 if _now == "net" else 0.8)
	var free: float = smoothstep(0.05, 0.4, _won)
	var calm: float = 0.25 if Settings.reduced_motion else 1.0
	var sway := Vector2(sin(_t * 0.9), cos(_t * 0.7)) * 0.16 * free * calm
	return Vector3(p.x + sway.x, p.y + up + 0.12 * _swell(_t) * free * _pull * calm, p.z + sway.y)


func _show(dt: float) -> void:
	_place_camera(1.0 - exp(-dt * 0.85))
	Wreck.swim(_schools, _t)
	var up: Vector3 = Vector3(_at.x, _hook_y, _at.y)
	var tilt := Vector2(_aim.x - _at.x, _aim.y - _at.y) * 0.22
	var busy: bool = _state == HAUL or _state == AWAY
	if busy:
		up = _thing_at()
		tilt = Vector2.ZERO
		_move_thing(up)
	_hook.visible = _state != REST
	_rope.visible = _hook.visible
	_hook.transform = Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, tilt.y) * Basis(Vector3.BACK, -tilt.x), up)
	var eye: Vector3 = _hook.transform * Vector3(0, 1.2, 0)
	var slack: float = (1.0 - _pull) * 0.5 if busy else 0.1 + (0.35 if _down else 0.0)
	var line: ShaderMaterial = _rope.material_override
	line.set_shader_parameter("line_a", eye)
	line.set_shader_parameter("line_b", Vector3(_aim.x if not busy else up.x, SURFACE, _aim.y if not busy else up.z))
	line.set_shader_parameter("line_sag", Vector3(slack * 0.75, 0, slack * 0.4))
	_show_hatch()
	var plumb: float = clampf(_in_state * 1.5, 0.0, 1.0) if _state == AIM else 0.0
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("hook_at", Vector4(_at.x, _hook_y, _at.y, plumb))
	_mark.visible = _state == AIM or (_state == DIP and _now != "" and _in_state > 1.0)
	if _mark.visible:
		_mark.position = _grab() + Vector3(0, 0.02, 0)
	_glass.set_shader_parameter("open", 1.0 if _state != DIP else clampf(_in_state / 1.5, 0.0, 1.0))
	_glass.set_shader_parameter("dark", 1.0 - clampf(_in_state / 0.6, 0.0, 1.0) if _state == DIP else (clampf(_in_state / 0.4, 0.0, 1.0) if _state == LEAVE else 0.0))
	var calm: float = 0.0 if Settings.reduced_motion else 1.0
	_glass.set_shader_parameter("tilt", Vector2(sin(_t * 0.6), _swell(_t)) * 0.09 * calm)
	var gauge: float = 1.0 if _state == HAUL else (0.55 if _state == AIM else 0.0)
	_gauge.modulate.a = move_toward(_gauge.modulate.a, gauge, dt * 2.0)
	var rising: bool = _lift(_t) > 0.0 or _easy()
	_gauge_word.text = tr("Calm: haul") if _easy() else (tr("Lifting: haul") if rising else tr("Dropping: rest"))
	_gauge_word.modulate = Color(0.75, 1.0, 1.0) if rising else Color(1, 1, 1, 0.62)
	_gauge.queue_redraw()


func _move_thing(up: Vector3) -> void:
	if _now == "net":
		(_mats["net"] as ShaderMaterial).set_shader_parameter("grab_now", up)
		return
	var thing: Node3D = _things[_now]
	thing.position = up
	var free: float = smoothstep(0.05, 0.4, _won)
	var rest: Basis = Wreck.SHIP.basis * (Basis(Vector3.UP, 0.42) if _now == "box" else Basis())
	var hang := Basis(Vector3.UP, (0.42 if _now == "box" else 0.0) + 0.5 * free * sin(_t * 0.5)) * Basis(Vector3.BACK, 0.1 * free * sin(_t * 1.1))
	thing.basis = rest.slerp(hang, free)


## The bell's rope is still tied to the wheelhouse hatch: as the bell goes up, the lid goes over.
func _show_hatch() -> void:
	if _now == "bell" and (_state == HAUL or _state == AWAY):
		_hatch_open = maxf(_hatch_open, smoothstep(0.1, 0.4, _won))
	var lid: Transform3D = Wreck.SHIP * Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(168.0) * _hatch_open), Wreck.hatch_hinge())
	_hatch.transform = lid
	if _lanyard == null or not _lanyard.visible:
		return
	var from: Vector3 = (_things["bell"] as Node3D).global_transform * Vector3(0.03, -0.86, 0)
	var to: Vector3 = lid * Vector3(0, 0.2, Wreck.HATCH.size.y + 0.08)
	var let_go: float = smoothstep(0.4, 0.5, _won) if _now == "bell" else 0.0
	to = to.lerp(from + Vector3(0.12 * sin(_t * 1.3), -1.5, 0.1), let_go)
	var line: ShaderMaterial = _lanyard.material_override
	line.set_shader_parameter("line_a", from)
	line.set_shader_parameter("line_b", to)
	line.set_shader_parameter("line_sag", Vector3(0, -0.45 * (1.0 - smoothstep(0.0, 0.1, _won if _now == "bell" else 0.0)), 0))


func _place_camera(k: float) -> void:
	var want_view: Array = VIEWS["all"]
	if _now != "" and (_state != DIP or _in_state > 1.2):
		want_view = VIEWS[_now]
	elif _state == REST or (_state == LEAVE and _gone.size() == ORDER.size()):
		want_view = VIEWS["last"]
	for i: int in 4:
		_view[i] = lerp(_view[i], want_view[i], k)
	var calm: float = 0.12 if Settings.reduced_motion else 1.0
	var look: Vector3 = _view[0]
	if _state == AIM or _state == HAUL:
		look += Vector3(_at.x - look.x, 0, _at.y - look.z) * 0.1
	var pitch: float = deg_to_rad(float(_view[2]))
	var a: float = deg_to_rad(float(_view[3]))
	var back := Vector3(cos(a) * cos(pitch), sin(pitch), sin(a) * cos(pitch))
	var from: Vector3 = look + back * float(_view[1])
	from += Vector3(0.14 * sin(_t * 0.37), 0.22 * _swell(_t), 0.12 * cos(_t * 0.31)) * calm
	_cam.look_at_from_position(from, look, Vector3.UP)
	_cam.rotate_object_local(Vector3.BACK, 0.016 * sin(_t * 0.53) * calm)


func _layout() -> void:
	var size: Vector2 = _root.size
	_glass.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	_plate.position = Vector2((size.x - _plate.size.x) * 0.5, size.y - _plate.size.y - 18.0)
	_gauge.position = Vector2(size.x - _gauge.size.x - 24.0, (size.y - _gauge.size.y) * 0.5)
	if _port and _port.size.x != _view_px():
		_port.size = Vector2i.ONE * _view_px()


## The swell to come runs in from the right; the small boat rides on it. Where the line is bright
## the boat lifts. The upright bar is how far the thing has come up.
func _draw_gauge() -> void:
	var all := Rect2(Vector2.ZERO, _gauge.size)
	_gauge.draw_style_box(HoloFrame.glass(0.7, 0.4, 0), all)
	const LEFT: float = 14.0
	const WIDE: float = 112.0
	const MID: float = 92.0
	const HIGH: float = 30.0
	const NOW_X: float = 42.0
	var per_px: float = 6.4 / WIDE
	var cyan := Color(0.45, 0.9, 1.0)
	var easy: bool = _easy()
	var high: float = HIGH * (0.18 if easy else 1.0)
	var fill := PackedVector2Array()
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for k: int in 57:
		var x: float = k * 2.0
		var t: float = _t + (x - NOW_X) * per_px
		var p := Vector2(LEFT + x, MID - _swell(t) * high)
		var up: float = 1.0 if easy else smoothstep(-0.12, 0.2, _lift(t))
		pts.append(p)
		cols.append(Color(cyan, lerpf(0.26, 1.0, up) * (0.45 if x < NOW_X - 14.0 else 1.0)))
		fill.append(p)
	fill.append(Vector2(LEFT + WIDE, 152))
	fill.append(Vector2(LEFT, 152))
	_gauge.draw_colored_polygon(fill, Color(0.1, 0.42, 0.5, 0.28))
	_gauge.draw_polyline_colors(pts, cols, 2.6, true)
	# The boat.
	var slope: float = 0.0 if easy else -_lift(_t) * TAU / SWELL_S / per_px * HIGH
	_gauge.draw_set_transform(Vector2(LEFT + NOW_X, MID - _swell(_t) * high - 1.0), atan(slope) * 0.32, Vector2.ONE)
	var cream := Color(0.95, 0.92, 0.84)
	_gauge.draw_colored_polygon(PackedVector2Array([Vector2(-15, -7), Vector2(17, -8), Vector2(11, 2), Vector2(-11, 2)]), Color(0.78, 0.27, 0.2))
	_gauge.draw_line(Vector2(-15.5, -7.5), Vector2(17.5, -8.5), cream, 2.0, true)
	_gauge.draw_rect(Rect2(-6, -16, 10, 8), cream)
	_gauge.draw_line(Vector2(0, -16), Vector2(0, -26), cream, 1.5, true)
	_gauge.draw_colored_polygon(PackedVector2Array([Vector2(0.5, -26), Vector2(9, -23), Vector2(0.5, -20)]), Color(0.95, 0.7, 0.25))
	_gauge.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The way up.
	var bar := Rect2(139, 26, 4, 124)
	_gauge.draw_rect(bar, Color(1, 1, 1, 0.14))
	if _state == HAUL:
		var h: float = bar.size.y * _won
		_gauge.draw_rect(Rect2(bar.position.x, bar.end.y - h, 4, h), cyan)
		_gauge.draw_circle(Vector2(141, bar.end.y - h), 4.5, cream)


# --- the way out ----------------------------------------------------------------------------------

func close() -> void:
	if not is_open or _state == LEAVE or _state == AWAY:  # what is up on the hook comes aboard first
		return
	if not _built():
		_end()
		return
	_go(LEAVE)
	Sounds.play("dive_out", "whoosh", 0.8, -16.0)
	var tw: Tween = create_tween()
	tw.tween_property(_plate, "modulate:a", 0.0, 0.25)


func _end() -> void:
	_release()
	closed.emit()


## Gives back the game and frees the whole stage.
func _release() -> void:
	is_open = false
	visible = false
	_state = SHUT
	_build += 1
	if _port:
		_port.queue_free()
	if _root:
		_root.queue_free()
	_port = null
	_root = null
	_glass = null
	_cam = null
	_hook = null
	_rope = null
	_lanyard = null
	_hatch = null
	_mark = null
	_silt = null
	_things.clear()
	_mats.clear()
	_schools.clear()
	HoloFrame.show_hud(_hidden_hud)
	Input.mouse_mode = _mouse_was
	_hear_water(false)
	get_tree().paused = false


func _exit_tree() -> void:
	if is_open:
		_release()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		if _state == AIM:
			var by: Vector2 = (event as InputEventMouseMotion).relative
			_shift(Vector2(by.x, -by.y) * 0.011)
	elif event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") or MouseClose.leaves(event):
		close()
	get_viewport().set_input_as_handled()
