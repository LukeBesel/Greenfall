extends Node3D
## The town's parked vehicles close up, on High's meshes, without loading a district:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##     --resolution 1280x720 res://tools/car_view.tscn -- --out=/tmp/cars
## Writes <out>_front.png, <out>_back.png and <out>_side.png: a repaired row, a worn row behind it
## (stripped and overturned ones too).

const Parked := preload("res://planet/street_vehicles.gd")
const VIEWS: Dictionary = {
	"front": [Vector3(-4.2, 1.9, 6.0), Vector3(0.0, 0.7, -1.0)],
	"back": [Vector3(-6.6, 2.2, -5.0), Vector3(-0.6, 0.7, -0.6)],
	"side": [Vector3(-9.0, 1.5, 0.6), Vector3(-2.0, 0.7, 0.2)],
}


func _ready() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -38, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.3
	add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_SKY
	we.environment.sky = Sky.new()
	we.environment.sky.sky_material = ProceduralSkyMaterial.new()
	we.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment.tonemap_exposure = 1.3
	add_child(we)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.3, 0.3)
	plane.material = mat
	ground.mesh = plane
	add_child(ground)
	var paints: Array[Color] = [Color("#8e3b2e"), Color("#4d7282"), Color("#d8d2c0")]
	for k: int in 3:
		for row: int in 2:
			var pose := Transform3D(Basis(Vector3.UP, 0.12 * (k - 1)), Vector3((k - 1) * 2.9, 0, -5.6 * row))
			var stripped: bool = row == 1 and k == 1
			if row == 1 and k == 0:
				pose = pose * KitMesh.xf(Vector3(0, Parked.HEIGHT[k] - 0.02, 0), Vector3(0, 0, 180))
			if stripped:
				pose = pose.translated_local(Vector3.DOWN * Parked.STRIPPED_DROP)
			_put(Parked._model(k), pose, Color(paints[k], 1.0 - row))
			for i: int in 4:
				_put(Parked._model(Parked.STRIPPED if stripped else Parked.TYRE), pose * Parked._wheel_pose(k, i), Color(paints[k], 1.0 - row))
	for k: int in 5:
		print("car_view: model %d, %d triangles, far %d" % [k, _tris(Parked._model(k)), _tris(Parked._model(k + Parked.FAR_KIND))])
	var cam := Camera3D.new()
	cam.fov = 42
	add_child(cam)
	for shot: String in VIEWS:
		cam.look_at_from_position(VIEWS[shot][0], VIEWS[shot][1])
		for i: int in 6:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [DevHooks.get_s("out", "/tmp/cars"), shot])
	get_tree().quit()


func _put(mesh: Mesh, at: Transform3D, tint: Color) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, at)
	mm.set_instance_custom_data(0, tint)
	var view := MultiMeshInstance3D.new()
	view.multimesh = mm
	add_child(view)


func _tris(mesh: ArrayMesh) -> int:
	return (mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
