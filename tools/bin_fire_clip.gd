extends Node3D
## The trash bin's fire on a test floor: Lumi powers a new bin up, then three bales go in.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 640x480 \
##     --write-movie OUT.avi --fixed-fps 15 res://tools/bin_fire_clip.tscn -- --fire-level=5 [--night]
## It quits by itself after about 8 s of film.

const BALES_AT: Array[float] = [4.0, 4.8, 5.6]
const END_S: float = 8.0


class Stand extends Node3D:
	var model: PatchModel


var _t: float = 0.0
var _depot: Depot
var _sent: int = 0


func _ready() -> void:
	var night: bool = DevHooks.has("night")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.07) if night else Color(0.55, 0.62, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.78, 0.9)
	env.ambient_light_energy = 0.25 if night else 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 0.15 if night else 2.2
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	ground.material_override = AssetLib.pbr_material("concrete_floor_worn_001", 0.3, Color(0.6, 0.6, 0.6), true)
	add_child(ground)
	var lumi := Stand.new()
	lumi.model = PatchModel.new()
	lumi.add_child(lumi.model)
	add_child(lumi)
	lumi.position = Vector3(1.45, 0, -1.35)
	lumi.look_at(Vector3(0.75, 0, -3.1))
	_depot = Depot.new()
	_depot.patch = lumi
	add_child(_depot)
	_depot._build_body(int(DevHooks.get_f("fire-level", 1.0)))
	_depot.power_up(0.8)
	var cam := Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	cam.position = Vector3(-1.5, 2.25, 1.9)
	cam.look_at(Vector3(0.3, 0.95, -2.5))
	cam.current = true


func _process(delta: float) -> void:
	_t += delta
	if _sent < BALES_AT.size() and _t >= BALES_AT[_sent]:
		_sent += 1
		var bale: JunkCube = JunkCube.create(BigNum.from_float(5.0), {"contents": {"can": 6, "bottle": 4}})
		add_child(bale)
		bale.global_position = Vector3(0.1, 0.35, -0.3)
		_depot._swallow(bale)
	if _t > END_S:
		get_tree().quit()
