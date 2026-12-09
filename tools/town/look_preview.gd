extends Node3D
## [a2] A small look rig for the town track's materials (no globe: renders in seconds).
## godot --path . --rendering-driver opengl3 res://tools/town/look_preview.tscn -- --out=PNG [--what=litter,ivy,road] [--sun=35] [--cam=x,y,z]
## Lays a ground plane with each named sample on it and saves one frame.

func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.get_slice("=", 1)
	return def


func _ready() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.25, 0.4, 0.7)
	psm.sky_horizon_color = Color(0.75, 0.7, 0.62)
	psm.ground_horizon_color = Color(0.4, 0.38, 0.35)
	sky.sky_material = psm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-float(_arg("sun", "35")), -40.0, 0.0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	var cp: PackedStringArray = _arg("cam", "0,2.6,5.5").split(",")
	cam.position = Vector3(float(cp[0]), float(cp[1]), float(cp[2]))
	add_child(cam)
	cam.look_at(Vector3(0, 0.6, 0))
	cam.current = true
	var what: PackedStringArray = _arg("what", "litter,ivy,road").split(",")
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.16, 0.15, 0.14)
	gm.roughness = 0.9
	ground.material_override = gm
	add_child(ground)
	if "road" in what:
		var mi := MeshInstance3D.new()
		mi.mesh = TownRoad.strip_mesh(Vector2(9.4, 24.0))
		mi.material_override = TownRoad.material(null, 512)
		mi.position = Vector3(0, 0.03, -4)
		add_child(mi)
	if "litter" in what:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = SphereLitter.sheet_mesh()
		mm.instance_count = 220
		for i: int in mm.instance_count:
			var kind: int = rng.randi() % 16
			var kd: Array = SphereLitter.KINDS[kind]
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(float(kd[0]), 0.3, float(kd[1])))
			mm.set_instance_transform(i, Transform3D(b, Vector3(rng.randf_range(-4, 4), 0.05 + 0.0002 * i, rng.randf_range(-3, 3))))
			var v: float = rng.randf_range(0.62, 1.0)
			mm.set_instance_color(i, Color(v, v, v, (float(kind) + 0.5) / 16.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = SphereLitter.litter_material_for(60.0)
		add_child(mmi)
	if "ivy" in what:
		var wall := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(12, 9, 0.4)
		wall.mesh = bm
		wall.position = Vector3(0, 4.5, -3.2)
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.45, 0.27, 0.2)
		wall.material_override = wm
		add_child(wall)
		var iv := MeshInstance3D.new()
		iv.mesh = BuildingDetail.ivy_card(Vector3(-6, 0, -3.0), Vector3.RIGHT, Vector3.BACK, 12.0, 9.0, 77)
		iv.material_override = BuildingDetail.ivy_material()
		add_child(iv)
	if _arg("globe", "0") != "0":  # as on the globe: far from the origin, "up" is not +Y
		var d := Vector3(1301.337, 286.4048, -1267.683)
		transform = Transform3D(SphereGrid.frame(d.normalized()), d)
	for k: int in 12:
		await get_tree().process_frame
	var out: String = _arg("out", "screenshots/look_preview.png")
	get_viewport().get_texture().get_image().save_png(out)
	print("[look] saved ", out)
	get_tree().quit()
