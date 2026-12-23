extends Node3D
## Dev tool: one hub landmark waking up (HubLandmarkNode's wake), for a short clip.
## Render as a PNG sequence with Godot's movie writer, then turn it into a GIF:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 640x360 \
##     --fixed-fps 15 --write-movie /tmp/clip/f.png res://tools/landmark_wake_clip.tscn -- --kind=windpump
##   --kind=K       a landmark kind (data/landmarks.json); default windpump
##   --dusk         low warm sun, so the work lamps read (default); --day for full daylight
##   --site=N       that Verdance base's landmark with its wake moment (planet/sites/wake_moments.gd), seen from
##                  where the player stands at the console; --at=a,b,c saves pictures at those seconds after the
##                  wake (to --out=PREFIX) instead of a clip; --settled starts awake; --eye=x,y,z --look=x,y,z
##   --wake-at=S    seconds asleep before the hub wakes (default 1.2); the clip ends 3 s after the wake

var _lm: HubLandmarkNode
var _t: float = 0.0
var _wake_at: float = 1.2
var _woke: bool = false
var _cam: Camera3D
var _orbit: float = 0.0
var _moment: WakeMoments
var _shots: PackedStringArray = []


func _ready() -> void:
	var site: int = int(DevHooks.get_f("site", -1.0))
	var kind: String = DevHooks.get_s("kind", "windpump")
	if site > 0:
		kind = str((HubPlan.entry("verdance", site)["landmark"] as Dictionary)["kind"])
	_wake_at = DevHooks.get_f("wake-at", 1.2)
	var day: bool = DevHooks.has("day")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.42, 0.58, 0.82) if day else Color(0.16, 0.2, 0.32)
	sm.sky_horizon_color = Color(0.85, 0.8, 0.72) if day else Color(0.78, 0.52, 0.36)
	sm.ground_horizon_color = Color(0.5, 0.42, 0.36)
	sm.ground_bottom_color = Color(0.2, 0.18, 0.16)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0 if day else 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0) if day else Vector3(-9, -70, 0)
	sun.light_energy = 2.4 if day else 0.9
	sun.light_color = Color(1.0, 0.93, 0.82) if day else Color(1.0, 0.62, 0.38)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	ground.material_override = AssetLib.pbr_material("dirty_concrete", 0.25, Color(0.7, 0.62, 0.52), true)
	add_child(ground)
	_lm = HubLandmarks.create(kind, 2 if DevHooks.has("settled") else 1, 1, "verdance")
	add_child(_lm)
	if site > 0:
		_moment = WakeMoments.attach(_lm, site)
		_shots = DevHooks.get_s("at", "").split(",", false)
	var top: float = _lm.data.top.y
	_cam = Camera3D.new()
	_cam.fov = 50.0
	add_child(_cam)
	_orbit = deg_to_rad(28.0)
	_place_cam(top)


func _place_cam(top: float) -> void:
	if _moment:
		var k: Vector3 = _lm.data.kiosk
		_cam.fov = 60.0
		_cam.position = _vec("eye", Vector3(k.x * 0.8, 3.0, k.z + 6.2))
		_cam.look_at(_vec("look", Vector3(k.x * 0.45, 2.4, 0)))
		return
	var d: float = maxf(16.0, top * 1.35)
	_cam.position = Vector3(sin(_orbit) * d, top * 0.42, cos(_orbit) * d)
	_cam.look_at(Vector3(0, top * 0.48, 0))


func _process(delta: float) -> void:
	_t += delta
	_orbit += delta * 0.035  # a slow drift, so the clip has depth
	_place_cam(_lm.data.top.y)
	if not _woke and _t >= _wake_at:
		_woke = true
		_lm.set_level(2)
		if _moment:
			_moment.on_woke(int(_moment.get_meta("site")))
	if not _shots.is_empty() and _t >= _wake_at + float(_shots[0]):
		var pic: Image = get_viewport().get_texture().get_image()
		pic.save_png("%s_%s.png" % [DevHooks.get_s("out", "/tmp/wake"), _shots[0]])
		_shots.remove_at(0)
		if _shots.is_empty():
			get_tree().quit()
	if _moment:
		if _t >= _wake_at + _moment.seconds() + 1.5 and _shots.is_empty():
			get_tree().quit()
		return
	if _t >= _wake_at + HubLandmarkNode.WAKE_S + 2.6:
		get_tree().quit()


static func _vec(flag: String, fallback: Vector3) -> Vector3:
	var a: PackedStringArray = DevHooks.get_s(flag, "").split(",", false)
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a.size() == 3 else fallback
