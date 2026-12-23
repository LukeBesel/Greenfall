extends Node3D
## Dev: the spyglass of "The lost ferry" (planet/planets/tidewell/lost_scope.gd) over a stand-in sea
## with a few sea marks, no globe. The whole stage is tilted, so anything that takes the world's Y for
## up shows as a crooked horizon. Plays a wrong take, a right one and leaving with real input events,
## prints `[tw-scope] ok / FAIL` lines, saves pictures and quits:
##   flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##       --rendering-driver opengl3 --resolution 1280x720 res://tools/tw_lost_scope_preview.tscn -- --out=/abs/dir
## --scale=1.5 sets the interface scale.

const Scope := preload("res://planet/planets/tidewell/lost_scope.gd")
const EYE_M: float = 2.4
const START_BEARING: float = 262.0
const RIGHT_BEARING: float = 284.0

## Lumi as far as the spyglass knows him.
class StandIn extends Node3D:
	var model := Node3D.new()
	var input := PlayerInput.new()


var patch := StandIn.new()
var hud := CanvasLayer.new()
var leaked: Array[String] = []      # presses the world got to see
var _stage := Node3D.new()
var _cam := Camera3D.new()
var _out: String = ""
var _events: Array[String] = []


func _ready() -> void:
	_out = DevHooks.get_s("out", "screenshots")
	get_tree().root.content_scale_factor = DevHooks.get_f("scale", 1.0)
	_stage.basis = Basis(Vector3(0.6, 0.2, -0.77).normalized(), 1.1)
	_stage.position = _stage.basis.y * 1000.0
	add_child(_stage)
	_build()
	_run.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	for action: String in ["interact", "pause", "ui_cancel"]:
		if event.is_action_pressed(action):
			leaked.append(action)


## Where a bearing points on the stage: north is its -Z, east its +X.
func _way(bearing: float) -> Vector3:
	var a: float = deg_to_rad(bearing)
	return Vector3(sin(a), 0.0, -cos(a))


func _build() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.30, 0.47, 0.66)
	sky.sky_horizon_color = Color(0.72, 0.79, 0.82)
	sky.ground_horizon_color = Color(0.62, 0.72, 0.76)
	sky.ground_bottom_color = Color(0.10, 0.22, 0.28)
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky_rotation = _stage.basis.get_euler()
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.76, 0.80)
	env.fog_density = 0.0008
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, 60.0, 0.0)
	_stage.add_child(sun)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(9000.0, 9000.0)
	sea.mesh = plane
	var water := ShaderMaterial.new()
	water.shader = Shader.new()
	water.shader.code = """shader_type spatial;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float d = length(at.xz);
	float w = sin(at.x * 0.9 + sin(at.z * 0.31) * 2.0) * sin(at.z * 0.7 + at.x * 0.13) + 0.6 * sin(at.x * 0.23 - at.z * 0.41);
	ALBEDO = mix(vec3(0.05, 0.19, 0.23), vec3(0.12, 0.31, 0.35), 0.5 + 0.3 * w * exp(-d * 0.004));
	ROUGHNESS = 0.35;
}"""
	sea.material_override = water
	_stage.add_child(sea)
	var red := Color(0.68, 0.13, 0.09)
	var white := Color(0.88, 0.87, 0.82)
	_mark(268.0, 150.0, 12.0, [red], "")
	_mark(279.0, 170.0, 13.0, [red, white, red, white, red], "ball")
	_mark(290.0, 140.0, 10.0, [white], "")
	_mark(301.0, 190.0, 15.0, [Color(0.10, 0.33, 0.20)], "cone")
	_mark(251.0, 130.0, 9.0, [Color(0.07, 0.07, 0.08)], "")
	_mark(236.0, 160.0, 12.0, [Color(0.85, 0.62, 0.12)], "ball")
	_mark(318.0, 160.0, 12.0, [red, white, red], "")
	_stage.add_child(_cam)
	_cam.position = Vector3(3.0, 5.0, 4.0)
	_cam.rotation_degrees = Vector3(-8.0, 98.0, 0.0)
	_cam.current = true
	_stage.add_child(patch)
	patch.add_child(patch.model)
	var body := MeshInstance3D.new()
	body.mesh = SphereMesh.new()
	body.position = Vector3(0.0, 2.0, 0.0)
	patch.model.add_child(body)
	hud.layer = 5
	add_child(hud)
	var card: Label = UITheme.label("HUD", 30)
	card.position = Vector2(40.0, 40.0)
	hud.add_child(card)


func _mark(bearing: float, dist: float, tall: float, bands: Array, top: String) -> void:
	var root := Node3D.new()
	_stage.add_child(root)
	root.position = _way(bearing) * dist
	for i: int in bands.size():
		var pole := CylinderMesh.new()
		pole.top_radius = 0.42
		pole.bottom_radius = 0.42
		pole.height = tall / bands.size()
		_part(root, pole, pole.height * (i + 0.5), bands[i])
	if top == "ball":
		var ball := SphereMesh.new()
		ball.radius = 1.3
		ball.height = 2.6
		_part(root, ball, tall + 1.1, bands[0])
	elif top == "cone":
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 1.6
		cone.height = 2.8
		_part(root, cone, tall + 1.3, bands[0])


func _part(root: Node3D, mesh: Mesh, y: float, tint: Color) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position.y = y
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = 0.6
	m.material_override = paint
	root.add_child(m)


func _open(fingers: bool, note: String) -> Node:
	_events.clear()
	var s: Node = Scope.open(self, {"eye": _stage.to_global(Vector3(0.0, EYE_M, 0.0)), "up": _stage.basis.y,
			"ahead": _stage.basis * _way(START_BEARING), "target": _stage.basis * _way(RIGHT_BEARING),
			"north": _stage.basis * _way(0.0), "tolerance_deg": 1.2, "fingers": fingers, "finger_deg": 2.5,
			"note": note, "hide": null})
	s.connect("taken", func(deg: float) -> void: _events.append("taken %.2f" % deg))
	s.connect("closed", func() -> void: _events.append("closed"))
	return s


func _say(what: String, fine: bool) -> void:
	print("[tw-scope] %s  %s" % ["ok  " if fine else "FAIL", what])


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	DevHooks.save_viewport(_out.path_join(file + ".png"))


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _action(action: String, down: bool, strength: float = 1.0) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = down
	ev.strength = strength if down else 0.0
	Input.parse_input_event(ev)


func _tap(action: String) -> void:
	_action(action, true)
	await _frames(2)
	_action(action, false)
	await _frames(1)


func _mouse(by: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.relative = by
	ev.screen_relative = by
	Input.parse_input_event(ev)


## Frames until `what` holds; false when it never does.
func _until(what: Callable, most: int = 900) -> bool:
	for i: int in most:
		if what.call():
			return true
		await get_tree().process_frame
	return false


func _looking(s: Node) -> bool:
	return await _until(func() -> bool: return s.get("_phase") == Scope.Phase.LOOK)


func _closed(s: Node) -> bool:
	for i: int in 900:
		if not is_instance_valid(s):
			return true
		await get_tree().process_frame
	return false


## Turns by the look stick until the hair line is within `near` degrees.
func _find(s: Node, near: float) -> bool:
	return await _until(func() -> bool:
		var off: float = s.call("aim_error_deg")
		_action("look_right", off > near, clampf(absf(off) / 6.0, 0.3, 1.0))
		_action("look_left", off < -near, clampf(absf(off) / 6.0, 0.3, 1.0))
		return absf(off) <= near and absf((s.get("_hand") as Vector2).x - float(s.get("_yaw"))) < 0.2)


func _run() -> void:
	await _frames(4)
	await _shot("0_before")
	# The plain glass: opening, a look round by keys and mouse, a wrong take, the hint, the right take.
	var s: Node = _open(false, "Fog like porridge. Saw her lamp once, half way between the red-and-white pole with the ball and the plain white post. Then nothing.")
	_say("is_open at once", s.get("is_open"))
	await _until(func() -> bool: return s.get("_phase") == Scope.Phase.OPENING and float(s.get("_t")) > 0.33)
	await _shot("1_opening")
	await _looking(s)
	_say("Lumi's controls are taken", not patch.input.enabled)
	_say("Lumi and the HUD are out of the picture", not patch.model.visible and not hud.visible)
	var lens: Camera3D = get_viewport().get_camera_3d()
	_say("the horizon is level", lens != _cam and absf(lens.global_basis.x.dot(_stage.basis.y)) < 0.0005)
	_say("starts at the bearing ahead", absf(float(s.call("bearing_deg")) - START_BEARING) < 0.01)
	_say("the way to go is to the right", absf(float(s.call("aim_error_deg")) - 22.0) < 0.01)
	await _frames(3)
	await _shot("2_plain")
	var was: float = s.call("bearing_deg")
	_mouse(Vector2(120.0, 0.0))
	await _frames(40)
	_say("the mouse turns it right (%.1f degrees)" % (float(s.call("bearing_deg")) - was), float(s.call("bearing_deg")) > was + 1.0)
	was = s.call("bearing_deg")
	_action("move_left", true)
	await _frames(20)
	_action("move_left", false)
	await _frames(20)
	_say("a move key turns it left (%.1f degrees)" % (float(s.call("bearing_deg")) - was), float(s.call("bearing_deg")) < was - 0.2)
	for i: int in 3:
		await _tap("interact")
		if i == 0:
			await _frames(4)
			await _shot("3_wrong")
	_say("three misses, still looking", s.get("tries") == 3 and s.get("_phase") == Scope.Phase.LOOK and _events.is_empty())
	_say("the hint says right", "right" in (s.get("_hint") as Label).text)
	await _frames(4)
	await _shot("4_hint")
	_say("found by the look stick", await _find(s, 0.9))
	await _shot("5_on_it")
	await _tap("interact")
	await _until(func() -> bool: return s.get("_phase") == Scope.Phase.READ and float(s.get("_t")) > 0.5)
	_say("settled on the exact bearing", absf(float(s.call("aim_error_deg"))) < 0.001)
	await _shot("6_settled")
	_say("closes by itself", await _closed(s))
	_say("taken, then closed: %s" % str(_events), _events == ["taken 284.00", "closed"])
	_given_back()
	await _shot("7_after")
	# The finger scale, and leaving with Esc.
	s = _open(true, "Her lamp stood two fingers left of the plain white post, low on the water. I waved. Silly, in that fog.")
	await _looking(s)
	await _find(s, 0.4)
	await _shot("8_fingers")
	await _tap("pause")
	_say("Lumi's controls stay away while it closes", not patch.input.enabled)
	_say("leaving by pause closes it", await _closed(s))
	_say("closed only: %s" % str(_events), _events == ["closed"])
	_given_back()
	# Leaving at once, before the iris is open.
	s = _open(false, "")
	await _frames(2)
	await _tap("ui_cancel")
	_say("leaving while it opens", await _closed(s) and _events == ["closed"])
	_given_back()
	# The ends of the turn, and the world taking the node away.
	Settings.reduced_motion = true
	s = _open(false, "I had the watch until midnight and saw nothing but my own hand. Then her lamp, just once, between the thin red pole and the pole with the ball, rather nearer to the ball. I wrote down the time and made tea. She must have come in by the other side, I thought.")
	await _looking(s)
	_mouse(Vector2(9000.0, -9000.0))
	await _until(func() -> bool: return absf(float(s.get("_yaw")) - 75.0) < 0.05)
	_say("stops at 75 and 10 degrees", absf(float(s.get("_yaw")) - 75.0) < 0.1 and absf(float(s.get("_pitch")) - 10.0) < 0.1)
	await _shot("9_far_right")
	s.free()
	_given_back()
	_say("the world saw no press: %s" % str(leaked), leaked.is_empty())
	get_tree().quit()


func _given_back() -> void:
	_say("camera, HUD, Lumi and his controls are back", get_viewport().get_camera_3d() == _cam and hud.visible and patch.model.visible and patch.input.enabled)
