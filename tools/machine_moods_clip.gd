extends Node3D
## One of the yard machines' reactions (story/machine_moods.gd) on a test floor, as a film:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 640x400 \
##     --write-movie OUT.png --fixed-fps 12 res://tools/machine_moods_clip.tscn -- --mood=burp [--bin=1] [--secs=5]
## --mood takes several, joined by +, one after another.

var _t: float = 0.0
var _left: PackedStringArray
var _next: float = 0.6
var _moods: Clip
var _depot: Depot
var _bench: Node3D
var _bay: BotBay
var _cam := Camera3D.new()


class Clip extends MachineMoods:
	func in_view() -> bool:
		return false


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.78, 0.9)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 2.2
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	ground.material_override = AssetLib.pbr_material("concrete_floor_worn_001", 0.3, Color(0.6, 0.6, 0.6), true)
	add_child(ground)
	add_child(_cam)
	_cam.fov = 45.0
	_moods = Clip.new()
	add_child(_moods)
	_left = DevHooks.get_s("mood", "burp").split("+", false)
	_depot = Depot.new()
	add_child(_depot)
	_depot._build_body(int(DevHooks.get_f("bin", 1.0)))
	_bench = Node3D.new()
	_bench.position = Vector3(12, 0, 0)
	add_child(_bench)
	_bench.add_child(MeshInstance3D.new())
	await YardArt.dress_bench(_bench)
	YardArt.bench_state(_bench, true, false)
	_bay = BotBay.new()
	_bay.world = self
	add_child(_bay)
	_bay._shell = YardModels.bot_bay(_bay)[0]
	_bay.set_process(false)
	_bay.position = Vector3(24, 0, 0)
	_look(_left[0])


func _look(id: String) -> void:
	var from := Vector3(-1.6, 2.4, 2.4)
	var at := Vector3(0.4, 0.95, -2.2)
	if id in ["drawer", "gnome", "duck", "spanner"]:
		from = Vector3(11.6, 1.9, 3.4)
		at = Vector3(11.8, 0.8, 0)
	elif id in ["knock", "claw"]:
		from = Vector3(23.0, 2.2, 6.4)
		at = Vector3(24, 1.5, 0)
	_cam.look_at_from_position(from, at)


func _process(delta: float) -> void:
	_t += delta
	if _bay == null:
		return
	if _t >= _next and not _left.is_empty():
		var id: String = _left[0]
		_left.remove_at(0)
		_look(id)
		_moods.react(id, _bench if id in ["drawer", "gnome", "duck", "spanner"] else (_bay if id in ["knock", "claw"] else _depot))
		_next = _t + DevHooks.get_f("secs", 5.0)
	elif _t >= _next:
		get_tree().quit()
