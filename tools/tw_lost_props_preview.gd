extends Node3D
## Dev: pictures of the lost ferry's props (planet/planets/tidewell/lost_props.gd) without the globe.
##   godot --path . res://tools/tw_lost_props_preview.tscn -- --lost-dir=/abs/dir [--lost-only=desk,marks]
## Saves one PNG a view and sheet.png with all of them, prints how long each thing took to build, quits.

const Props := preload("res://planet/planets/tidewell/lost_props.gd")
const MailProps := preload("res://planet/planets/tidewell/mail_props.gd")
const KINDS: PackedStringArray = ["red_ball", "red_plain", "green_cone", "white_post", "black_post", "lean_mast", "barrel", "cross"]
const EYE_M: float = 1.0          # Lumi's eyes; the robot is 1.2 m tall
const TILE := Vector2i(640, 360)

var _cam: Camera3D
var _stage: Node3D
var _ground: MeshInstance3D
var _dir: String
var _tiles: Array[Image] = []


func _ready() -> void:
	_dir = DevHooks.get_s("lost-dir", "/tmp/w/props")
	DirAccess.make_dir_recursive_absolute(_dir)
	_light()
	_cam = Camera3D.new()
	_cam.far = 2000.0
	add_child(_cam)
	_cam.current = true
	_go.call_deferred()


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var look := PhysicalSkyMaterial.new()
	look.rayleigh_color = Color(0.2, 0.46, 1.0)
	look.turbidity = 2.6
	look.mie_coefficient = 0.002
	look.ground_color = Color(0.2, 0.32, 0.38)
	sky.sky_material = look
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.72, 0.85)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	env.fog_enabled = true
	env.fog_density = 0.0006
	env.fog_light_color = Color(0.7, 0.84, 0.98)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 32, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	_ground = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000, 3000)
	_ground.mesh = plane
	add_child(_ground)


func _floor(sea: bool, y: float = 0.0) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.25, 0.3) if sea else Color(0.62, 0.55, 0.42)
	m.roughness = 0.25 if sea else 1.0
	_ground.material_override = m
	_ground.position.y = y


func _lumi(at: Vector3, yaw: float = 180.0) -> void:
	var model := PatchModel.new()
	_stage.add_child(model)
	model.position = at
	model.rotation_degrees.y = yaw


func _put(what: Callable, at: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> Node3D:
	var t0: int = Time.get_ticks_usec()
	var n: Node3D = what.call()
	print("[lost-props] %s%s: %.1f ms" % [what.get_method(), what.get_bound_arguments(), (Time.get_ticks_usec() - t0) / 1000.0])
	_stage.add_child(n)
	n.position = at
	n.rotation_degrees.y = yaw
	return n


func _shot(id: String, from: Vector3, to: Vector3, fov: float = 45.0) -> void:
	_cam.fov = fov
	_cam.look_at_from_position(from, to)
	for k: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_dir, id])
	img.convert(Image.FORMAT_RGB8)
	img.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	_tiles.append(img)


func _fresh() -> void:
	if _stage != null:
		_stage.free()
	_stage = Node3D.new()
	add_child(_stage)


func _go() -> void:
	var only: PackedStringArray = DevHooks.get_s("lost-only", "desk,lookout,marks,sounding,boat,bell").split(",")
	for part: String in only:
		_fresh()
		await call("_" + part)
	var rows: int = ceili(_tiles.size() / 3.0)
	var sheet := Image.create(TILE.x * 3, TILE.y * rows, false, Image.FORMAT_RGB8)
	for k: int in _tiles.size():
		sheet.blit_rect(_tiles[k], Rect2i(Vector2i.ZERO, TILE), Vector2i((k % 3) * TILE.x, floori(k / 3.0) * TILE.y))
	sheet.save_png("%s/sheet.png" % _dir)
	get_tree().quit()


func _desk() -> void:
	_floor(false)
	_put(Props.dock_desk.bind(false))
	_put(Props.dock_desk.bind(true), Vector3(2.2, 0, 0))
	await _shot("desk_eye", Vector3(0.35, EYE_M + 0.45, 1.35), Vector3(0, 0.95, -0.1))
	_lumi(Vector3(-0.1, 0, 0.95))
	await _shot("desk_far", Vector3(2.6, 1.9, 3.6), Vector3(0.9, 0.7, 0))


func _lookout() -> void:
	_floor(false)
	for k: int in 3:
		_put(Props.lookout.bind(k, k != 1), Vector3(k * 5.0, 0, 0))
	_lumi(Vector3(0, Props.DECK_M, -0.35), 180.0)
	await _shot("lookouts", Vector3(5.0, 3.2, -10.5), Vector3(5.0, 1.3, 0), 50)
	await _shot("lookout_front", Vector3(-3.0, 1.8, 4.6), Vector3(0, 1.6, 0), 50)
	await _shot("lookout_eye", Vector3(5.25, Props.DECK_M + EYE_M + 0.35, -0.75), Vector3(4.75, 1.45, 0.9), 60)
	await _shot("lookout_side", Vector3(13.6, 1.9, -3.4), Vector3(10.0, 1.3, 0), 45)


func _marks() -> void:
	_floor(true)
	for k: int in KINDS.size():
		_put(Props.sea_mark.bind(KINDS[k]), Vector3((k - 3.5) * 11.0, 0, 0))
	await _shot("marks_180", Vector3(0, 1.9, 180), Vector3(0, 7, 0), 20)
	for k: int in 4:
		await _shot("marks_close_%d" % k, Vector3((k * 2 - 3.0) * 11.0, 2.4, 24), Vector3((k * 2 - 3.0) * 11.0, 6.6, 0), 42)


func _sounding() -> void:
	_floor(true)
	for k: int in 6:
		_put(Props.sounding_flag.bind([38, 31, 24, 17, 9, 6][k], k / 5.0), Vector3((k - 2.5) * 1.5, 0, 0), 8.0 * (k - 2.5))
	var cork := MeshInstance3D.new()
	cork.mesh = Props.ring_float_mesh()
	_stage.add_child(cork)
	cork.position = Vector3(-1.0, 0, 2.6)
	_put(Props.sounding_lead, Vector3(0.6, 1.35, 3.6))
	await _shot("sounding", Vector3(0, 1.6, 7.0), Vector3(0, 0.8, 0), 55)
	await _shot("sounding_close", Vector3(0.0, 1.45, 5.0), Vector3(-0.1, 0.75, 2.6), 40)


func _boat() -> void:
	_floor(true)
	_put(MailProps.boat.bind(true))
	_put(Props.boat_kit.bind(true))
	_lumi(Vector3(0, 0.7, -1.75), 0.0)
	await _shot("boat_behind", Vector3(-3.2, 3.0, -8.2), Vector3(0, 1.0, -1.5), 50)
	await _shot("boat_deck", Vector3(0.5, 2.0, -5.2), Vector3(-0.3, 1.0, -3.0), 45)


func _bell() -> void:
	_floor(false)
	_put(Props.ferry_bell.bind(true), Vector3(-0.35, 0.6, 0))
	_put(Props.ferry_bell.bind(false), Vector3(0.35, 0.6, 0))
	await _shot("bells", Vector3(0, 1.05, 1.6), Vector3(0, 0.86, 0), 45)
	_fresh()
	_floor(true)
	_put(MailProps.landing.bind(false))
	_put(Props.bell_frame.bind(true), Vector3(1.2, 0.505, -1.1))
	_put(Props.dock_desk.bind(true), Vector3(-1.45, 0.505, -1.1))
	_lumi(Vector3(1.0, 0.505, 0.6), 180.0)
	await _shot("dock", Vector3(-0.6, 2.2, 5.2), Vector3(0, 1.3, -0.8), 50)
	_fresh()
	_floor(false)
	_put(Props.bell_frame.bind(false), Vector3(1.1, 0, 0))
	_put(Props.bell_frame.bind(true), Vector3(-1.1, 0, 0))
	await _shot("frames", Vector3(0, EYE_M + 0.3, 3.6), Vector3(0, 1.25, 0), 50)
