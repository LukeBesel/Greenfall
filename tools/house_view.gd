extends Node3D
## Dev tool: the country houses between Verdance's towns (planet/sites/hinter_houses.gd) in a row,
## near and far versions, without the globe (seconds).
## The field landmarks (hinter_landmarks.gd) stand to the right. --mended: as on clean ground.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tools/house_view.tscn -- --out=PREFIX

var _cam: Camera3D


func _ready() -> void:
	var out: String = "screenshots/houses"
	var mended: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		mended = mended or a == "--mended"
	var mat: ShaderMaterial = TownOutskirts.material()
	for k: int in 21:
		var a: Array = Hinterland.ARCH[int(k / 4.0) % 2]
		var g := BuildingDetail.Geo.new()
		if k < 16:
			HinterHouses.build(g, a[1], a[2], a[3], k % 4, k < 8)
		else:
			a = [HinterLandmarks.KINDS.keys()[k - 16]]
			HinterLandmarks.build(g, a[0])
		var mi := MeshInstance3D.new()
		mi.mesh = g.mesh()
		mi.material_override = mat
		mi.position = Vector3((k % 4) * 12.0 - 18.0, 0.0, -int(k / 4.0) * 40.0) if k < 16 else Vector3((k - 16) * 16.0 + 90.0, 0.0, 0.0)
		if mended:  # drawn as the game does, with the first custom number at 1
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = mi.mesh
			mm.instance_count = 1
			mm.set_instance_transform(0, mi.transform)
			mm.set_instance_color(0, Color.WHITE)
			mm.set_instance_custom_data(0, Color(1, 0, 0, 0))
			var one := MultiMeshInstance3D.new()
			one.multimesh = mm
			one.material_override = mat
			add_child(one)
			mi.free()
		else:
			add_child(mi)
		print("[houses] %d %s: %d triangles" % [k, str(a[0]) + (" far" if k > 7 and k < 16 else ""), g.tri_count()])
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(400, 400)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.24, 0.2, 0.16)
	ground.material_override = gm
	add_child(ground)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.5, 0.62, 0.8)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.6, 0.66, 0.75)
	we.environment.ambient_light_energy = 0.7
	add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 55.0
	add_child(_cam)
	_cam.make_current()
	for s: Array in [["low", Vector3(0, 4, 24), Vector3(0, 2.5, 0)], ["low_close", Vector3(-22, 1.7, 12), Vector3(-17, 2.4, 0)], ["low_close2", Vector3(3, 1.7, 13), Vector3(8, 2.6, 0)],
			["low_side", Vector3(29, 2.2, 6), Vector3(18, 3, 0)], ["low_back", Vector3(-26, 2.2, -14), Vector3(-14, 3, 0)], ["high", Vector3(0, 5, -14), Vector3(0, 4, -40)], ["high_close", Vector3(-12, 1.7, -28), Vector3(-7, 4, -40)],
			["far_low", Vector3(0, 4, -56), Vector3(0, 2.5, -80)], ["field", Vector3(118, 5, 34), Vector3(122, 6, 0)], ["field_close", Vector3(98, 1.7, 15), Vector3(96, 4, 0)], ["station", Vector3(148, 1.7, 14), Vector3(154, 3, 0)], ["far_high", Vector3(0, 5, -94), Vector3(0, 4, -120)]]:
		_cam.look_at_from_position(s[1], s[2], Vector3.UP)
		for k: int in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, s[0]])
	get_tree().quit()
