extends Node
## The night at the Pan Light (wind_run.gd, part "watch"). Lumi sits by the lamp and the player turns
## it with the walking keys. Four times somebody is still out there in the dark: terns, two Skimmers
## on a raft, a whale with her calf, and last the mail boat, whose lantern answers. A cry or a glimmer
## says where. What the beam finds comes in along it; out of the light it waits and circles. Nothing
## here can be lost: Esc ends the night as if all were in, and a quit goes on with the next group.
##
## The view is a set of its own round the lamp (wind_watch_props.gd). It takes the place of the light's
## plain head, with the spring tide over the flats (wind_tide.gdshader): the open sea is 250 m off, too
## far to see a tern. All of it is local to _set: the lamp's axis, y up, -Z the middle of the arc.
## story/cine.gd holds the camera, the pause and the skip. Numbers: wind_watch.json.
## Saved: run.state["watch"], how many groups are in.

const DIR: String = "res://planet/planets/tidewell/"
const SOUNDS: String = "res://audio/planets/tidewell/"
const Props := preload("res://planet/planets/tidewell/wind_watch_props.gd")
const TERN_SIZE: float = 1.3  # as big as they need to be to be found through the glass
const BEAM_NODES: StringName = &"pan_light_beam"   # another turning light on the same tower: hidden meanwhile
const LAMP_COL := Color(1.0, 0.84, 0.56)
const LINE_WAIT_S: float = 14.0
const LANDING_S: float = 2.6     # one tern's glide to the railing
const HEADS: Array[float] = [-58.0, -37.0, -29.0, -9.0, 9.0, 16.0, 37.0, 60.0]  # their places along it


## Somebody who is still out there, or in.
class Lost:
	var kind: String
	var row: Dictionary
	var node: Node3D
	var herd: MultiMeshInstance3D     # terns in flight, or the whales
	var perched: MultiMeshInstance3D
	var dot: MeshInstance3D
	var out: bool = false             # it is their turn
	var home: bool = false
	var bearing: float
	var off_m: float
	var part: float = 0.0             # of the way in
	var strayed: float = 0.0
	var lit: bool = false
	var lit_s: float = 0.0
	var dark_s: float = 9.0
	var in_s: float = 0.0             # since they are in
	var age: float = 0.0
	var glow: float = 0.0             # 0 in the dark .. 1 in the beam, eased
	var circle: float = 0.0
	var way: float = 0.0              # heading, radians
	var was: Array[Vector3] = []
	var blown: Array[bool] = [false, false]


var run: Node3D
var running: bool = false
var _cfg: Dictionary = {}
var _film: Cine
var _set: Node3D
var _turn: Node3D
var _beam: MeshInstance3D
var _beam_mat: ShaderMaterial
var _spot: SpotLight3D
var _halo: MeshInstance3D
var _tide_mat: ShaderMaterial
var _model: PatchModel
var _voice: AudioStreamPlayer3D
var _hint: PromptLabel
var _hint_layer: CanvasLayer
var _lost: Array[Lost] = []
var _now: Lost
var _plumes: Array[MeshInstance3D] = []
var _hidden: Array[Node3D] = []
var _held_before: bool = false

var _yaw: float = 0.0        # degrees, right is +
var _speed: float = 0.0
var _view: float = 0.0
var _aim_m: float = 110.0
var _free: bool = false      # the player has the light
var _lead: float = 0.0       # where it turns by itself otherwise
var _bright: float = 1.0
var _bright_to: float = 1.0
var _dawn_part: float = 0.0
var _clock: float = 0.0
var _turned: float = 0.0     # degrees the player has turned it: he knows how
var _rest_s: float = 0.0     # seconds without a key
var _sea_r: float = 0.0
var _set_r: float = 0.0
var _wind := Vector2.RIGHT


func _init() -> void:
	name = "WindWatch"
	_cfg = JSON.parse_string(FileAccess.get_file_as_string(DIR + "wind_watch.json"))


func _exit_tree() -> void:
	_strike()


# --- The night ------------------------------------------------------------------------------------

func play() -> void:
	if running or run.light().is_empty() or StoryScene.busy(run.world()):
		return
	running = true
	_film = Cine.new()
	_film.world = run.world()
	add_child(_film)
	_film.begin()
	StoryScene.stand_still(_film.world)
	_held_before = run.lumi().cine_hold
	run.lumi().cine_hold = true
	_dawn_part = 0.0
	Audio.play("tidewell_lamps", 0.9, -8.0)
	_film.fade_to(1.0, 1.0)
	if not await _film.hold(1.1):
		_build()
		await _film.hold(0.4)
		_film.fade_to(0.0, 1.8)
		await _night()
	await _morning()


func _night() -> void:
	var first: int = int(run.state["watch"])
	if first == 0:
		await _film.hold(1.6)
		await _say(tr("The tide is over the flats. From up here it is all sea."))
		await _say(tr("Anyone who is still out there will look for this light. You turn it, Lumi. I will listen."))
	else:
		await _film.hold(1.2)
		await _say(tr("Still blowing. Somebody is still out there."))
	_free = true
	for k: int in range(first, _lost.size()):
		if k == _lost.size() - 1:
			await _lamps()
		await _bring(_lost[k])
		if _film.skipped:
			return
		run.state["watch"] = k + 1
		run.save()
		await _between(k)
	await _dawn()


## One group, from the first cry until it is in.
func _bring(g: Lost) -> void:
	_now = g
	g.out = true
	var words: Dictionary = _words(g.kind)
	var cue: float = 0.0
	var told: float = -1.6
	var found: bool = false
	var patient: bool = g != _lost[0]
	var step: float = 0.1
	while not g.home and not _film.skipped:
		cue -= step
		told += step
		if cue <= 0.0 and not g.lit:
			cue = float(_cfg["cue_s"])
			_cry(g, -3.0 if g.age > 6.0 else -10.0)
		if told >= 0.0 and g.age < 6.0:
			told = -15.0
			_wren(_side(g, words["left"], words["right"], words["ahead"]))
		elif told >= 0.0 and not g.lit and not _talking():
			told = -13.0
			_wren(_side(g, tr("Further left."), tr("Further right."), tr("You are nearly on them.")))
		if g.lit and not found and g.lit_s > 0.5:
			found = true
			told = -9.0
			Audio.play("chime", 0.75, -14.0)
			_wren(words["found"])
		if found and not patient and g.dark_s > 2.5 and not _talking():
			patient = true
			told = -12.0
			_wren(tr("They are waiting for the light. There is no hurry."))
		_show_hint(g, found)
		await _film.hold(step)
	_hint.set_template("")
	_now = null
	if _film.skipped:
		return
	_arrive(g)
	await _film.hold(3.5 if g.kind != "boat" else 2.0)
	await _say(words["home"])


## The quiet after a group is in.
func _between(k: int) -> void:
	await _film.hold(1.0)
	match k:
		0: await _log(tr("Ruth's log: \"Counted the lights this evening. Eleven boats, all in. I counted twice, because I like the number.\""))
		1: await _log(tr("Ruth's log: \"Bad night. Ten in by one o'clock. The eleventh wanted to finish his soup first.\""))
		2: await _log(tr("Ruth's log: \"They ask why I sit up. I ask them who else would count.\""))
	await _film.hold(1.2)


## What was made fast is holding: the storm lamps on the horizon, in the order they were made ready.
func _lamps() -> void:
	_free = false
	_lead = 0.0
	_bright_to = 0.22
	if await _film.hold(2.4):
		return
	await _say(tr("Lower the light a moment. Look at the horizon."))
	var at: Array = _cfg["lamps_deg"]
	var n: int = run.order().size()
	var far: bool = bool(GameState.flags.get("tw_far_light", false))
	for k: int in mini(n + int(far), at.size()):
		_storm_lamp(float(at[k]), k == n)
		Audio.play("ding", 0.6 + 0.05 * k, -15.0)
		if await _film.hold(float(_cfg["lamp_gap_s"])):
			return
		if k == n - 1:
			await _say(tr("Those are the islands you made ready. Every lamp is still burning."))
			await _film.hold(0.6)
	if far:
		await _say(tr("And one more. The Far Light is with us tonight."))
	await _film.hold(1.5)
	_bright_to = 1.0
	_free = true


## The wind drops, the east turns pale and the lamp has done its work.
func _dawn() -> void:
	if _film.skipped:
		return
	_free = false
	_lead = _east()
	var over: float = float(_cfg["dawn_s"])
	create_tween().tween_property(self, "_dawn_part", 1.0, over).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if await _film.hold(3.0):
		return
	await _say(tr("The wind is going round. That was the worst of it."))
	if await _film.hold(2.0):
		return
	_cry(_lost[0], -9.0)
	await _log(tr("Ruth's log: \"Morning. All in. I am going to bed.\""))
	await _film.hold(1.5)


## Dark, then the day: everything is handed back. Skipped or played, the night ended well.
func _morning() -> void:
	_free = false
	var quick: bool = _film.skipped
	_film.fade_to(1.0, 0.6 if quick else 2.2)
	await _wait(0.7 if quick else 2.4)
	var subs: Subtitles = Subtitles.current
	if is_instance_valid(subs):
		subs.clear()
	_strike()
	run.state["watch"] = (_cfg["groups"] as Array).size()
	run.save()
	run.morning()
	await _wait(0.6)
	_film.end()
	await _film.ended
	_film = null
	running = false


## Waits also when the night was skipped, where _film.hold() is over at once.
func _wait(s: float) -> void:
	var t: float = 0.0
	while t < s:
		await _film.frame
		t += get_process_delta_time()


# --- Words ----------------------------------------------------------------------------------------

func _words(kind: String) -> Dictionary:
	match kind:
		"terns": return {
			"left": tr("Listen. Terns, somewhere to the left."), "right": tr("Listen. Terns, somewhere to the right."), "ahead": tr("Listen. Terns, straight ahead."),
			"found": tr("They see it. Keep the light on them and they will follow it in."),
			"home": tr("Eight terns on the railing. They do not look grateful. Terns never do.")}
		"raft": return {
			"left": tr("A small lamp, far to the left. That is no star."), "right": tr("A small lamp, far to the right. That is no star."), "ahead": tr("A small lamp, straight ahead. That is no star."),
			"found": tr("Two Skimmers on a raft. They were told to be home by four."),
			"home": tr("The raft is in. Both of them say this was the plan.")}
		"whales": return {
			"left": tr("Something is breathing, to the left. Slow, and very large."), "right": tr("Something is breathing, to the right. Slow, and very large."), "ahead": tr("Something is breathing, straight ahead. Slow, and very large."),
			"found": tr("A mother and her calf. The calf follows the light, and she follows the calf."),
			"home": tr("They will rest here, out of the wind. Bram once said it was a rock. It was not a rock.")}
	return {
		"left": tr("Wait. Very far out, to the left. Something is blinking."), "right": tr("Wait. Very far out, to the right. Something is blinking."), "ahead": tr("Wait. Very far out, straight ahead. Something is blinking."),
		"found": tr("It answers us. Three short. That is the mail boat's lantern."),
		"home": tr("She slipped her rope, and there is nobody aboard. Olga's lantern still answers this light. She came home by it.")}


func _side(g: Lost, left: String, right: String, ahead: String) -> String:
	var by: float = g.bearing - _yaw
	return ahead if absf(by) < 12.0 else left if by < 0.0 else right


func _talking() -> bool:
	return is_instance_valid(Subtitles.current) and Subtitles.current.is_busy()


func _wren(text: String) -> void:
	if not _film.skipped:
		_film.wren(text)


## A line of its own: after the one before, and read to its end.
func _say(text: String, by_wren: bool = true) -> void:
	await _quiet()
	if _film.skipped:
		return
	if by_wren:
		_film.wren(text)
	else:
		_film.caption(text)
	await _film.hold(0.4)
	await _quiet()


func _log(text: String) -> void:
	await _say(text, false)


func _quiet() -> void:
	var t: float = 0.0
	while _talking() and t < LINE_WAIT_S and not _film.skipped:
		await _film.frame
		t += get_process_delta_time()


## How to turn the light, until the player has, and again when nothing moves for a while.
func _show_hint(g: Lost, found: bool) -> void:
	var how: bool = _turned < 45.0 or (not g.lit and _rest_s > 7.0)
	if found and g.lit and g != _lost[-1]:
		_hint.set_template(tr("Keep the light on them") if g.part < 0.6 else "")
	else:
		_hint.set_template("[k]{move_left}{move_right}[/k][p]{@move}[/p]  " + tr("turn the light") if how else "")


# --- The stage ------------------------------------------------------------------------------------

func _build() -> void:
	var tower: Node3D = null
	for n: Node in (run.purpose().sm.prefab(0) as Node).find_children("*", "HubLandmarkNode", true, false):
		tower = n as Node3D
	var light: Dictionary = run.light()
	var foot: Vector3 = tower.global_position if tower != null else light["pos"]
	var up: Vector3 = foot.normalized()
	var out: Vector3 = (up - (run.mail.hubs[0] as Vector3)).slide(up).normalized().rotated(up, -deg_to_rad(float(_cfg["out_deg"])))
	_set = Node3D.new()
	_set.name = "WatchSet"
	run.add_child(_set)
	_set.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, out), foot + up * float(_cfg["floor_m"]))
	_set_r = _set.global_position.length()
	_sea_r = float(run.work.terrain().R) + float(_cfg["tide_m"])
	var blow: Vector3 = _set.global_basis.inverse() * (run.sky.wind_dir(foot) as Vector3)
	_wind = Vector2(blow.x, blow.z).normalized()
	_hide(tower)
	_hide(run.mail.field_out as Node3D)
	_set.add_child(Props.gallery())
	_turn = Node3D.new()
	_set.add_child(_turn)
	_turn.add_child(Props.lamp())
	_seat_lumi()
	_light_lamp()
	_flood()
	_voice = AudioStreamPlayer3D.new()
	_voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_voice.panning_strength = 1.6
	_voice.bus = "Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else "SFX"
	_set.add_child(_voice)
	_hint_layer = CanvasLayer.new()
	_hint_layer.layer = 41
	add_child(_hint_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme()
	_hint_layer.add_child(root)
	_hint = PromptLabel.new("", 16, Color(0.95, 0.94, 0.9))
	_hint.align_center = true
	_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint.offset_top = 84.0
	_hint.offset_bottom = 112.0
	root.add_child(_hint)
	_yaw = 0.0
	_view = 0.0
	_speed = 0.0
	_bright = 1.0
	_bright_to = 1.0
	_turned = 0.0
	_lost.clear()
	for k: int in (_cfg["groups"] as Array).size():
		_lost.append(_make((_cfg["groups"] as Array)[k], k < int(run.state["watch"])))
	for i: int in 2:
		var plume: MeshInstance3D = _dot(Color(0.75, 0.86, 0.9), 1.0)
		plume.visible = false
		_plumes.append(plume)
	_frame(0.0)


func _hide(n: Node3D) -> void:
	if n != null and n.visible:
		n.visible = false
		_hidden.append(n)


## Lumi himself waits at the light's foot; up here sits his likeness, in the look he wears.
func _seat_lumi() -> void:
	_model = PatchModel.new()
	_model.set_meta("lumi_style", LumiStyle.current())
	_turn.add_child(_model)
	_model.position = Props.BENCH + Vector3(0, 0.05, 0.02)
	_model.set_happy(0.6)


func _light_lamp() -> void:
	var cone := CylinderMesh.new()
	var reach: float = float(_cfg["beam_m"])
	var near: float = 0.3
	var grow: float = tan(deg_to_rad(float(_cfg["half_deg"]) * 0.8))
	cone.height = reach
	cone.top_radius = near + grow * reach
	cone.bottom_radius = near
	cone.radial_segments = 32
	cone.rings = 1
	# Along -Z, its narrow end at the lens.
	var shape := ArrayMesh.new()
	var tool := SurfaceTool.new()
	tool.append_from(cone, 0, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, -reach * 0.5)))
	tool.commit(shape)
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = preload("res://planet/planets/tidewell/wind_beam.gdshader")
	_beam_mat.set_shader_parameter("reach", reach)
	_beam_mat.set_shader_parameter("near_r", near)
	_beam_mat.set_shader_parameter("grow", grow)
	_beam_mat.set_shader_parameter("color", LAMP_COL)
	_beam_mat.set_shader_parameter("still", 1.0 if Settings.reduced_motion else 0.0)
	_beam = MeshInstance3D.new()
	_beam.mesh = shape
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_turn.add_child(_beam)
	_beam.position = Vector3(0, Props.LENS_Y, -0.5)
	_spot = SpotLight3D.new()
	_spot.spot_range = reach * 1.1
	_spot.spot_angle = float(_cfg["half_deg"]) * 1.15
	_spot.spot_angle_attenuation = 0.8
	_spot.spot_attenuation = 0.35
	_spot.light_color = LAMP_COL
	_spot.light_specular = 1.0
	_beam.add_child(_spot)
	var room := OmniLight3D.new()
	room.position = Vector3(0.25, 2.2, 0.75)
	room.light_color = LAMP_COL
	room.light_energy = 1.5
	room.omni_range = 6.5
	_turn.add_child(room)
	_halo = _dot(LAMP_COL, 2.6, _turn)
	_halo.position = Vector3(0, Props.LENS_Y, 0)


func _flood() -> void:
	var sea := MeshInstance3D.new()
	sea.name = "StormTide"
	sea.mesh = Props.tide(float(_cfg["reach_m"]), deg_to_rad(125.0))
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tide_mat = ShaderMaterial.new()
	_tide_mat.shader = preload("res://planet/planets/tidewell/wind_tide.gdshader")
	_tide_mat.set_shader_parameter("sea_r", _sea_r)
	_tide_mat.set_shader_parameter("eye_r", _set_r)
	_tide_mat.set_shader_parameter("wind", _wind)
	_tide_mat.set_shader_parameter("swell_m", float(_cfg["swell_m"]))
	sea.material_override = _tide_mat
	_set.add_child(sea)


func _make(row: Dictionary, already: bool) -> Lost:
	var g := Lost.new()
	g.kind = str(row["kind"])
	g.row = row
	g.node = Node3D.new()
	_set.add_child(g.node)
	match g.kind:
		"terns":
			g.herd = Props.herd(Props.tern(true), int(_cfg["terns"]))
			g.perched = Props.herd(Props.tern(false), int(_cfg["terns"]))
			_set.add_child(g.perched)
			_set.add_child(g.herd)
			for i: int in int(_cfg["terns"]):
				g.was.append(Vector3.ZERO)
			g.dot = _dot(Color(0.8, 0.9, 1.0), 6.0)
		"raft":
			g.node.add_child(Props.raft())
			for v: RobotVisual in Props.crew():
				g.node.add_child(v)
			g.node.scale = Vector3.ONE * 1.6
			g.dot = _dot(Color(1.0, 0.66, 0.3), 6.0)
		"whales":
			g.herd = Props.herd(FaunaModels.mesh("longback"), 2, true)
			_set.add_child(g.herd)
			g.dot = _dot(Color(0.4, 0.95, 0.85), 9.0)
		"boat":
			var boat: Node3D = (load(DIR + "mail_props.gd") as GDScript).boat(true)
			boat.rotation.y = PI
			g.node.add_child(boat)
			g.node.scale = Vector3.ONE * 1.35
			g.dot = _dot(Color(1.0, 0.74, 0.36), 9.0)
	g.bearing = float((row["from"] as Array)[0])
	g.off_m = float((row["from"] as Array)[1])
	if already:
		g.out = true
		g.home = true
		g.part = 1.0
		g.in_s = 60.0
	return g


func _dot(col: Color, size_m: float, under: Node3D = null) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size_m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.disable_fog = true
	mat.albedo_texture = _soft()
	mat.albedo_color = Color(col, 0.0)
	var out := MeshInstance3D.new()
	out.mesh = quad
	out.material_override = mat
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(under if under != null else _set).add_child(out)
	return out


static var _soft_tex: GradientTexture2D


static func _soft() -> GradientTexture2D:
	if _soft_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.1, 0.28, 0.6, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0.06), Color(1, 1, 1, 0)])
		_soft_tex = GradientTexture2D.new()
		_soft_tex.gradient = g
		_soft_tex.fill = GradientTexture2D.FILL_RADIAL
		_soft_tex.fill_from = Vector2(0.5, 0.5)
		_soft_tex.fill_to = Vector2(1.0, 0.5)
	return _soft_tex


static func _shine(dot: MeshInstance3D, a: float) -> void:
	(dot.material_override as StandardMaterial3D).albedo_color.a = a
	dot.visible = a > 0.004


func _storm_lamp(bearing: float, far: bool) -> void:
	var dot: MeshInstance3D = _dot(Color(1.0, 0.92, 0.75) if far else Color(1.0, 0.7, 0.34), 13.0 if far else 11.0)
	var off: float = float(_cfg["lamps_m"])
	dot.position = _on_sea(bearing, off) + Vector3(0, 4.5, 0)
	dot.set_meta("storm_lamp", true)
	dot.create_tween().tween_method(func(a: float) -> void: _shine(dot, a * (1.0 - _dawn_part)), 0.0, 0.95, 1.6)


## All that was set up for the night is gone and the light's own head stands there again.
func _strike() -> void:
	if is_instance_valid(_set):
		_set.queue_free()
	if is_instance_valid(_hint_layer):
		_hint_layer.queue_free()
	_set = null
	_hint_layer = null
	_now = null
	_lost.clear()
	_plumes.clear()
	for n: Node3D in _hidden:
		if is_instance_valid(n):
			n.visible = true
	_hidden.clear()
	if not running or run == null:
		return
	if is_instance_valid(run.sky):
		run.sky.set("night", 0.0)
	if is_instance_valid(run.world()) and is_instance_valid(run.lumi()):
		run.lumi().cine_hold = _held_before


# --- Every frame ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not running or not is_instance_valid(_set):
		return
	for n: Node in get_tree().get_nodes_in_group(BEAM_NODES):
		_hide(n as Node3D)
	run.sky.set("night", 1.0 - _dawn_part)
	run.sky.set("level", 1.0 - _dawn_part)
	_clock += delta
	_steer(delta)
	for g: Lost in _lost:
		_drift(g, delta)
	_frame(delta)


## The lamp is heavy: it takes a moment to start and to stop, and slows down before its ends.
func _steer(delta: float) -> void:
	var arc: float = float(_cfg["arc_deg"])
	var most: float = float(_cfg["turn_dps"])
	var want_dps: float = 0.0
	if _free:
		var key: float = clampf(Input.get_axis("move_left", "move_right") + Input.get_axis("ui_left", "ui_right"), -1.0, 1.0)
		want_dps = key * most
		_rest_s = 0.0 if absf(key) > 0.1 else _rest_s + delta
	else:
		want_dps = clampf((_lead - _yaw) * 0.7, -most * 0.6, most * 0.6)
	_speed = move_toward(_speed, want_dps, float(_cfg["turn_acc"]) * delta)
	var room: float = maxf(arc - _yaw if _speed > 0.0 else arc + _yaw, 0.0)
	_speed = clampf(_speed, -room * 2.2, room * 2.2)
	_yaw = clampf(_yaw + _speed * delta, -arc, arc)
	if _free:
		_turned += absf(_speed) * delta
	_view = lerpf(_view, _yaw * float(_cfg["follow"]), 1.0 - exp(-2.6 * delta))
	_bright = move_toward(_bright, _bright_to, delta * 0.5)


func _frame(delta: float) -> void:
	_turn.rotation.y = -deg_to_rad(_yaw)
	var eye: Array = _cfg["eye"]
	var view := Basis(Vector3.UP, -deg_to_rad(_view))
	var at := Transform3D(view * Basis(Vector3.RIGHT, deg_to_rad(float(_cfg["eye_pitch_deg"]))), view * Vector3(eye[0], eye[1], eye[2]))
	if _film.cam != null:
		_film.cam.fov = float(_cfg["fov"])
		_film.cam.global_transform = _set.global_transform * at
	# The beam lies on the water where it is looked for.
	var goal: float = _now.off_m if _now != null and _now.lit else 95.0
	_aim_m = lerpf(_aim_m, goal, 1.0 - exp(-1.2 * delta))
	var lift: float = 7.8 if _now != null and _now.kind == "terns" else 1.5
	_beam.rotation.x = atan2(_level(_aim_m) + lift - Props.LENS_Y, _aim_m)
	var on: float = _bright * (1.0 - smoothstep(0.35, 0.95, _dawn_part))
	_beam_mat.set_shader_parameter("energy", float(_cfg["beam"]) * on)
	var flat: Vector3 = _beam.basis.inverse() * Vector3.UP
	_beam_mat.set_shader_parameter("sea", Vector4(flat.x, flat.y, flat.z, Props.LENS_Y - _level(80.0)))
	# Less light on what is near, or on a wet back, or it burns out white.
	var soft: float = 0.55 if _now != null and _now.kind == "whales" else 1.0
	_spot.light_energy = float(_cfg["spot"]) * on * soft * clampf(pow(_aim_m / 110.0, 1.6), 0.08, 1.0)
	_shine(_halo, 0.3 * on)
	_tide_mat.set_shader_parameter("clock", _clock)
	_tide_mat.set_shader_parameter("storm", 1.0 - 0.75 * _dawn_part)
	var sky: SkyDirector = run.world().get("sky_director") as SkyDirector
	if sky != null and sky.env != null:
		var air: Color = sky.env.fog_light_color.srgb_to_linear()
		_tide_mat.set_shader_parameter("sky_col", Vector3(air.r, air.g, air.b))
	var ahead: float = deg_to_rad(_yaw + _speed * 1.2)
	_model.look_toward(_set.to_global(Vector3(sin(ahead) * 30.0, 0.0, -cos(ahead) * 30.0)))


## The calm water's height at a distance, in the set's frame.
func _level(off: float) -> float:
	return sqrt(_sea_r * _sea_r - off * off) - _set_r


## wind_tide.gdshader swell(), its height only.
func _swell(x: float, z: float) -> float:
	var along: float = x * _wind.x + z * _wind.y
	var across: float = -x * _wind.y + z * _wind.x
	var s: float = sin(along * 0.137 + across * 0.031 - _clock * 0.72) * 0.5 \
		+ sin(along * 0.189 - across * 0.078 - _clock * 0.94 + 1.7) * 0.32 \
		+ sin(along * 0.3 + across * 0.139 - _clock * 1.31 + 4.2) * 0.18
	return s * float(_cfg["swell_m"]) * lerpf(1.0, 0.44, _dawn_part)


func _on_sea(bearing: float, off: float) -> Vector3:
	var a: float = deg_to_rad(bearing)
	return Vector3(sin(a) * off, _level(off) + _swell(sin(a) * off, -cos(a) * off), -cos(a) * off)


# --- Those out there ------------------------------------------------------------------------------

## In the beam they come in, a little to one side and the other; out of it they wait and circle.
func _drift(g: Lost, delta: float) -> void:
	var from: Array = g.row["from"]
	var to: Array = g.row["to"]
	if g.out and not g.home:
		g.age += delta
		g.lit = _free and _bright > 0.5 and absf(g.bearing - _yaw) < float(_cfg["half_deg"])
		g.dark_s = 0.0 if g.lit else g.dark_s + delta
		g.lit_s += delta if g.lit else 0.0
		if g.dark_s < float(_cfg["slip_s"]) and g.lit_s > 0.0:
			g.part = minf(1.0, g.part + delta / float(g.row["hold_s"]))
			g.strayed += delta
			g.home = g.part >= 1.0
	elif g.home:
		g.lit = false
		g.in_s += delta
	var way_in: float = g.part * g.part * (3.0 - 2.0 * g.part)
	var stray: float = float(g.row["stray"]) * (sin(g.strayed * 0.43) + 0.35 * sin(g.strayed * 0.97)) * (1.0 - g.part * g.part)
	g.bearing = lerpf(float(from[0]), float(to[0]), way_in) + stray
	g.off_m = lerpf(float(from[1]), float(to[1]), way_in)
	var led: bool = g.home or (g.lit_s > 0.0 and g.dark_s < float(_cfg["slip_s"]))
	g.glow = move_toward(g.glow, 1.0 if led else 0.0, delta * 0.8)
	g.circle += delta * 0.5 * (1.0 - g.glow)
	var turn := Vector3(cos(g.circle), 0.0, sin(g.circle)) * 4.0 * (1.0 - g.part)
	var mid: Vector3 = _on_sea(g.bearing, g.off_m) + turn
	# They look where they go: along the circle, or to the light.
	var ahead: Vector3 = Vector3(-sin(g.circle), 0, cos(g.circle)).lerp(-Vector3(mid.x, 0.0, mid.z).normalized(), g.glow)
	if ahead.length() > 0.05:
		g.way = lerp_angle(g.way, atan2(-ahead.x, -ahead.z), 1.0 - exp(-1.6 * delta))
	match g.kind:
		"terns": _fly(g, mid, delta)
		"whales": _breathe(g, mid)
		_: _float(g, mid)
	if not g.out:
		_shine(g.dot, 0.0)


func _float(g: Lost, mid: Vector3) -> void:
	g.node.visible = g.out
	var lean := Vector3(_swell(mid.x + 2.0, mid.z) - _swell(mid.x - 2.0, mid.z), 0.0, _swell(mid.x, mid.z + 2.0) - _swell(mid.x, mid.z - 2.0)) / 4.0
	var up: Vector3 = Vector3(-lean.x, 1.0, -lean.z).normalized()
	var on: Basis = Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, g.way)
	g.node.transform = Transform3D(on.scaled_local(Vector3.ONE * (1.6 if g.kind == "raft" else 1.35)), mid + Vector3(0, 0.1, 0))
	g.dot.position = mid + on * (Vector3(0, 3.9, 0.9) if g.kind == "raft" else Vector3(0, 5.2, -2.6))
	if g.kind == "raft":
		_shine(g.dot, _glimmer(g) * lerpf(1.0, 0.75, g.glow))
	else:
		_shine(g.dot, _answer(g))


## Faint at first, clearer after a while, always slow.
func _glimmer(g: Lost) -> float:
	var clear: float = lerpf(0.3, 0.85, smoothstep(4.0, 9.0, g.age + g.in_s))
	if Settings.calm_light():
		return clear
	return clear * lerpf(0.75 + 0.25 * sin(g.age * 1.6), 1.0, g.glow)


## The mail boat's lantern: a slow blink in the dark, three short ones back when the beam is on her,
## and a steady light once she is near.
func _answer(g: Lost) -> float:
	if g.home:
		return 0.9
	if Settings.calm_light():
		# Keep the boat visible. The lamp brightens once as the beam finds it.
		return lerpf(0.65, 0.9, g.glow)
	var alone: float = lerpf(0.35, 0.8, smoothstep(4.0, 9.0, g.age)) * pow(0.5 + 0.5 * sin(g.age * 1.9), 1.5)
	var beat: float = fmod(g.lit_s, 5.4)
	var three: float = 0.12 + 0.88 * (pow(sin(PI * beat / 1.1), 2.0) if beat < 3.3 else 0.0)
	return lerpf(alone, lerpf(three, 0.9, smoothstep(0.72, 0.95, g.part)), g.glow)


func _fly(g: Lost, mid: Vector3, delta: float) -> void:
	g.herd.visible = g.out and g.in_s < LANDING_S + g.was.size() * 0.45
	g.perched.visible = g.home
	var centre: Vector3 = mid + Vector3(0, lerpf(8.0, 7.5, g.part), 0)
	g.dot.position = centre
	_shine(g.dot, _glimmer(g) * 0.55 * (1.0 - g.glow))
	var size: float = lerpf(0.95, 2.6, clampf(g.off_m / 105.0, 0.0, 1.0))
	for i: int in g.was.size():
		var t: float = _clock * (0.55 + 0.05 * (i % 3)) + i * 2.4
		var wide: float = lerpf(1.6, 5.0, clampf(g.off_m / 105.0, 0.0, 1.0)) * (0.7 + 0.12 * (i % 4))
		var p: Vector3 = centre + Vector3(cos(t) * wide, sin(t * 1.7) * 0.9 + 0.4 * (i % 3), sin(t) * wide * 0.8)
		var a: float = deg_to_rad(HEADS[i % HEADS.size()])
		var spot := Vector3(sin(a) * Props.RAIL_R, Props.RAIL_Y + 0.04, -cos(a) * Props.RAIL_R)
		var down: float = clampf((g.in_s - i * 0.45) / LANDING_S, 0.0, 1.0)
		down = down * down * (3.0 - 2.0 * down)
		p = p.lerp(spot + Vector3(0, sin(PI * down) * 0.5, 0), down)
		var went: Vector3 = p - g.was[i]
		g.was[i] = p
		if down >= 1.0:
			Props.pose(g.herd, i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), spot), 0.0, 0.0)
			# Beak to the wind, a look over the shoulder now and then.
			var face: float = atan2(_wind.x, _wind.y) + 0.35 * sin(i * 3.1)
			Props.pose(g.perched, i, Transform3D(Basis(Vector3.UP, face).scaled(Vector3.ONE * TERN_SIZE), spot), 0.0, 0.0, 0.7 * sin(_clock * 0.35 + i * 1.9) * absf(sin(_clock * 0.21 + i)))
		elif went.length() > 0.0001:
			var on: Basis = Basis.looking_at(Vector3(went.x, went.y * 0.4, went.z).normalized(), Vector3.UP)
			var beat: float = _clock * 8.5 + i * 1.7
			Props.pose(g.herd, i, Transform3D(on.scaled(Vector3.ONE * lerpf(size * TERN_SIZE, TERN_SIZE, down)), p), beat, 0.55 + 0.35 * sin(_clock * 0.8 + i))


func _breathe(g: Lost, mid: Vector3) -> void:
	g.herd.visible = g.out
	_shine(g.dot, _glimmer(g) * 0.45 * (1.0 - g.glow))
	g.dot.position = mid + Vector3(0, 0.6, 0)
	# They come in at a slant: head-on a whale is only a round thing in the water.
	var on := Basis(Vector3.UP, g.way + 0.85 * g.glow)
	for i: int in 2:
		var size: float = 2.1 if i == 0 else 1.15
		var at: Vector3 = mid + on * (Vector3.ZERO if i == 0 else Vector3(5.0, 0.0, -5.0))
		at.y = _level(Vector2(at.x, at.z).length()) + _swell(at.x, at.z)
		var roll: float = _clock * (0.52 if i == 0 else 0.71) + i * 1.3
		var up: float = smoothstep(-0.75, 0.1, sin(roll))
		at.y += lerpf(-1.5, 0.32, up) * size
		Props.pose(g.herd, i, Transform3D((on * Basis(Vector3.RIGHT, 0.07 * cos(roll))).scaled(Vector3.ONE * size), at), _clock * 0.9 + i, 0.12)
		if up > 0.85 and not g.blown[i]:
			g.blown[i] = true
			if g.out:
				_blow(_plumes[i] if i < _plumes.size() else null, at + on * Vector3(0, 0.5 * size, -2.6 * size), size)
		elif up < 0.3:
			g.blown[i] = false


## A whale's breath stands over the water for a moment.
func _blow(plume: MeshInstance3D, at: Vector3, size: float) -> void:
	if plume == null:
		return
	plume.position = at + Vector3(0, 0.6 * size, 0)
	plume.scale = Vector3(0.7, 1.2, 0.7) * size
	var t: Tween = plume.create_tween()
	t.tween_method(func(a: float) -> void: _shine(plume, a), 0.0, 0.42, 0.5).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(plume, "scale", Vector3(1.5, 3.2, 1.5) * size, 2.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.parallel().tween_property(plume, "position", at + Vector3(_wind.x, 2.0, _wind.y) * size, 2.6)
	t.parallel().tween_method(func(a: float) -> void: _shine(plume, a), 0.42, 0.0, 2.0).set_delay(0.6)
	Audio.play_at("steam_breath", _set.to_global(at), 0.62 if size > 1.5 else 0.85, -13.0, 0.03, "", 60.0)


## Their own sound, from where they are.
func _cry(g: Lost, db: float) -> void:
	var stream: AudioStream = null
	var pitch: float = randf_range(0.95, 1.05)
	match g.kind:
		"terns": stream = load(SOUNDS + ["tern.ogg", "tern_2.ogg", "tern_3.ogg"][randi() % 3])
		"raft":
			stream = load(SOUNDS + "bell.ogg")
			pitch *= 1.5
		"boat": stream = load(SOUNDS + "bell.ogg")
		"whales":
			var takes: Array = Audio.streams_of("steam_breath")
			stream = takes[0] if not takes.is_empty() else null
			pitch *= 0.6
	if stream == null or not is_instance_valid(_voice):
		return
	_voice.position = Vector3(0, 2.0, 0) + Vector3(sin(deg_to_rad(g.bearing)), 0.0, -cos(deg_to_rad(g.bearing))) * 20.0
	_voice.stream = stream
	_voice.pitch_scale = pitch
	_voice.volume_db = db
	_voice.play()


func _arrive(g: Lost) -> void:
	match g.kind:
		"terns": _cry(g, -4.0)
		"raft": Audio.play("thunk", 0.7, -10.0)
		"boat":
			Audio.play("tidewell_bell", 1.0, -5.0)
			_model.set_happy(1.0)
	if not Settings.calm_light(): _model.flash()


## The bearing of the first light, as near as the lamp turns to it.
func _east() -> float:
	var at: Vector3 = _set.global_position
	var to: Vector3 = _set.global_basis.inverse() * Vector3.UP.cross(at.normalized())
	var arc: float = float(_cfg["arc_deg"]) * 0.8
	return clampf(rad_to_deg(atan2(to.x, -to.z)), -arc, arc)


# --- For the test player --------------------------------------------------------------------------

func want() -> float:
	if not _free or _now == null:
		return 0.0
	var by: float = _now.bearing - _yaw - _speed * 0.4
	return clampf(by / 6.0, -1.0, 1.0) if absf(by) > 0.8 else 0.0
