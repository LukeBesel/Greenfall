extends Node3D
## Looks at a yard model file without loading the game: the near, Low and Far meshes of its parts
## side by side under the yard lineup's light (docs/ART_PIPELINE.md).
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tools/machine_view.tscn -- \
##     --glb=res://assets/yard/locker.glb --out=screenshots/machines/locker [--parts=A,B] [--size=2.6] [--off]
## Writes <out>_front.png, _back.png, _lods.png. --parts: the parts to stand together (default: all).
## --at=Part:x,y,z moves a part. --off shows the lamps without power.

var _shots: Array = []
var _i: int = -1
var _wait: int = 0
var _out: String
var _cam: Camera3D


func _arg(key: String, def: String = "") -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.substr(key.length() + 3)
	return def


func _ready() -> void:
	_out = _arg("out", "screenshots/machines/view")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + _out.get_base_dir()))
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.42, 0.58, 0.82)
	sm.sky_horizon_color = Color(0.85, 0.8, 0.72)
	sm.ground_horizon_color = Color(0.6, 0.55, 0.48)
	sm.ground_bottom_color = Color(0.4, 0.35, 0.3)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.2
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 2.4
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	ground.material_override = AssetLib.pbr_material("concrete_floor_worn_001", 0.3, Color(0.85, 0.83, 0.8), true)
	add_child(ground)
	var size: float = float(_arg("size", "2.6"))
	var moves: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			var bits := a.substr(5).split(":")
			var v := bits[1].split_floats(",")
			moves[bits[0]] = Vector3(v[0], v[1], v[2])
	var scene: Node = (load(_arg("glb")) as PackedScene).instantiate()
	var want: PackedStringArray = _arg("parts").split(",", false)
	var gap: float = size * 1.5
	for n: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var nm: String = str(n.name)
		if nm == "MatFlags":
			continue
		var col: int = 2 if nm.ends_with("Far") else (1 if nm.ends_with("Low") else 0)
		var base: String = nm.trim_suffix("Far").trim_suffix("Low")
		if not want.is_empty() and not want.has(base):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = (n as MeshInstance3D).mesh
		mi.position = Vector3(col * gap, 0, 0) + (moves.get(base, Vector3.ZERO) as Vector3)
		if OS.get_cmdline_user_args().has("--off"):
			for s: int in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
				if m.resource_name in ["Lamp", "Pilot"]:
					var d := m.duplicate() as BaseMaterial3D
					d.emission_enabled = false
					d.albedo_color = Color(0.25, 0.25, 0.25)
					mi.set_surface_override_material(s, d)
		add_child(mi)
	scene.free()
	var c := Vector3(0, size * 0.45, 0)
	_shots = [
		["front", c + Vector3(size * 1.05, size * 0.45, size * 1.9), c],
		["back", c + Vector3(-size * 1.3, size * 0.5, -size * 1.7), c],
		["side", c + Vector3(-size * 1.9, size * 0.25, size * 0.9), c],
		["game", c + Vector3(0, 4.6, 7.9), c],
		["lods", Vector3(gap, size * 0.9, size * 3.4), Vector3(gap, size * 0.42, 0)],
	]
	_cam = Camera3D.new()
	_cam.fov = 40.0
	add_child(_cam)
	_cam.current = true


func _process(_d: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	if _i >= 0:
		get_viewport().get_texture().get_image().save_png("res://%s_%s.png" % [_out, _shots[_i][0]])
	_i += 1
	if _i >= _shots.size():
		get_tree().quit()
		return
	_cam.look_at_from_position(_shots[_i][1], _shots[_i][2])
	_cam.fov = 62.0 if _shots[_i][0] == "game" else 40.0
	_wait = 6
