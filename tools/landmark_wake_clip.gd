extends Node3D
## Dev tool: one hub landmark waking up (HubLandmarkNode's wake), for a short clip.
## Render as a PNG sequence with Godot's movie writer, then turn it into a GIF:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 640x360 \
##     --fixed-fps 15 --write-movie /tmp/clip/f.png res://tools/landmark_wake_clip.tscn -- --kind=windpump
##   --kind=K       a landmark kind (data/landmarks.json); default windpump
##   --dusk         low warm sun, so the work lamps read (default); --day for full daylight
##   --wake-at=S    seconds asleep before the hub wakes (default 1.2); the clip ends 3 s after the wake

var _lm: HubLandmarkNode
var _t: float = 0.0
var _wake_at: float = 1.2
var _woke: bool = false
var _cam: Camera3D
var _orbit: float = 0.0


func _ready() -> void:
	var kind: String = DevHooks.get_s("kind", "windpump")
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
	_lm = HubLandmarks.create(kind, 1, 1, "verdance")
	add_child(_lm)
	var top: float = _lm.data.top.y
	_cam = Camera3D.new()
	_cam.fov = 50.0
	add_child(_cam)
	_orbit = deg_to_rad(28.0)
	_place_cam(top)


func _place_cam(top: float) -> void:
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
	if _t >= _wake_at + HubLandmarkNode.WAKE_S + 2.6:
		get_tree().quit()
