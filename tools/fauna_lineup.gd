extends Node3D
## [fauna2] Close-up renders of the procedural animals (fauna/fauna_models.gd) on their own, with
## the real fauna shader, for model work without loading a district:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 640x480 res://tools/fauna_lineup.tscn -- \
##     --models=deer,seal,pigeon_fly --out=screenshots/lineup [--yaw=0.7] [--phase=1.2] [--coat=0]
## Writes <out>_<model>.png per model (3/4 front view, framed on the mesh bounds).

var _ids: PackedStringArray
var _i: int = -1
var _wait: int = 0
var _out: String
var _cam: Camera3D
var _cur: Node3D


func _ready() -> void:
	_out = DevHooks.get_s("out", "screenshots/lineup")
	_ids = DevHooks.get_s("models", "cat,deer,deer_stag,seal,fox,rabbit,duck,pigeon,pigeon_fly,sparrow,songbird").split(",")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.45, 0.6, 0.8)
	sm.sky_horizon_color = Color(0.82, 0.8, 0.74)
	sm.ground_horizon_color = Color(0.7, 0.62, 0.52)
	sm.ground_bottom_color = Color(0.45, 0.38, 0.3)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, DevHooks.get_f("sun-yaw", 150.0), 0)
	sun.light_energy = 2.2
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.5, 0.47, 0.4)
	gm.roughness = 0.95
	pm.material = gm
	ground.mesh = pm
	add_child(ground)
	_cam = Camera3D.new()
	_cam.fov = 35.0
	_cam.near = 0.01
	add_child(_cam)
	_cam.current = true


func _process(_delta: float) -> void:
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			var img: Image = get_viewport().get_texture().get_image()
			img.save_png("%s_%s.png" % [_out, _ids[_i]])
			print("[lineup] saved ", _ids[_i])
		return
	_i += 1
	if _i >= _ids.size():
		get_tree().quit()
		return
	if _cur:
		_cur.queue_free()
	var id: String = _ids[_i]
	if id.begins_with("rig:"):
		# rig:MODEL:ACTION:COAT  (skinned model, e.g. rig:cat:Sit:0)
		var bits: PackedStringArray = id.split(":")
		var r: FaunaRig = FaunaRig.make(bits[1])
		add_child(r)
		r.set_coat(FaunaRig.CAT_COATS[int(bits[3]) % FaunaRig.CAT_COATS.size()] if bits.size() > 3 else {})
		r.set_eyes_closed(1.0 if bits[2] == "Sleep" else 0.0)
		r.play(bits[2], 1.0, 0.0)
		r.advance(0.3)
		_cur = r
		var rr: float = DevHooks.get_f("rr", 0.42)
		var rc := Vector3(0, DevHooks.get_f("rcy", 0.2), DevHooks.get_f("rcz", -0.05))
		var ry: float = DevHooks.get_f("yaw", 0.75)
		var rp: float = DevHooks.get_f("pitch", 0.22)
		var rdir := Vector3(sin(ry) * cos(rp), sin(rp), -cos(ry) * cos(rp))
		_cam.global_transform = Transform3D(Basis.looking_at(-rdir, Vector3.UP), rc + rdir * rr / tan(deg_to_rad(_cam.fov * 0.5)))
		_ids[_i] = id.replace(":", "_")
		_wait = 6
		return
	var mesh: Mesh = FaunaModels.mesh(id)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true  # see Fauna._batch: without instance colours COLOR reads black on the Compatibility renderer
	mm.mesh = mesh
	mm.instance_count = 1
	var flying: bool = id.ends_with("_fly")
	var y0: float = 0.6 if flying else 0.0
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(0, y0, 0)))
	if mm.use_colors:
		mm.set_instance_color(0, Color.WHITE)
	mm.set_instance_custom_data(0, Fauna.pack_custom(DevHooks.get_f("phase", 1.2 if flying else 0.0), 0.9 if flying else 0.0, 0.0, 0.0, int(DevHooks.get_f("coat", 0.0)), 0.2))
	_cur = MultiMeshInstance3D.new()
	_cur.multimesh = mm
	if Fauna.is_rigged(mesh):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://art/shaders/fauna.gdshader")
		var sid: String = id.trim_suffix("_fly").trim_suffix("_sit").trim_suffix("_curl").trim_suffix("_stag")
		var coats: Array = FaunaRules.def(sid).get("coats", ["#ffffff"])
		var pal := PackedVector3Array()
		for k: int in 8:
			var c: Color = Color.html(str(coats[k % coats.size()]))
			pal.append(Vector3(c.r, c.g, c.b))
		mat.set_shader_parameter("coats", pal)
		_cur.material_override = mat
	add_child(_cur)
	var bb: AABB = mesh.get_aabb()
	var r: float = bb.size.length() * 0.5
	var ctr: Vector3 = bb.get_center() + Vector3(0, y0, 0)
	var yaw: float = DevHooks.get_f("yaw", 0.75)
	var pitch: float = DevHooks.get_f("pitch", 0.22 if not flying else 0.5)
	var dist: float = r / tan(deg_to_rad(_cam.fov * 0.5)) * 1.05
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	_cam.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), ctr + dir * dist)
	_wait = 4
