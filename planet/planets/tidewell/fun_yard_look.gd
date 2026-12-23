extends Node3D
# temporary: every prop close, a sheet of pictures

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8fa9b5")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#a9c4cf")
	env.environment.ambient_light_energy = 0.3
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 0.65
	sun.light_color = Color(1, 0.93, 0.82)
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	g.mesh = PlaneMesh.new()
	(g.mesh as PlaneMesh).size = Vector2(60, 60)
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color("#6b4f3a")
	sand.roughness = 1.0
	g.material_override = sand
	add_child(g)
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.make_current()
	var all: Array = (load("res://planet/planets/tidewell/fun_yard_props.gd") as GDScript).call("board")
	var only: PackedStringArray = DevHooks.get_s("only", "").split("+", false)
	if not only.is_empty():
		all = all.filter(func(e: Array) -> bool: return str(e[1]).replace(" ", "_") in only)
	var w: int = 640
	var h: int = 360
	var cols: int = 3
	var sheet := Image.create(w * cols, h * ceili(all.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i: int in all.size():
		var n: Node3D = all[i][0]
		add_child(n)
		if n.has_node("Door"):
			(n.get_node("Door") as Node3D).rotation.y = -1.95
			(n.get_node("Lamp") as Node3D).visible = true
		var box := AABB()
		for m: Node in n.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (m as Node3D).global_transform * (m as MeshInstance3D).get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		var mid: Vector3 = box.get_center()
		var turn: float = DevHooks.get_f("turn", 25.0)
		if n.has_meta("look"):
			turn = n.get_meta("look")
		var way := Vector3(0, 0.45, 1).rotated(Vector3.UP, deg_to_rad(turn)).normalized()
		cam.look_at_from_position(mid + way * maxf(box.size.length() * DevHooks.get_f("dist", 1.0), 0.6), mid)
		for k: int in 4:
			await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(w, h, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(i % cols * w, i / cols * h))
		remove_child(n)
	sheet.save_png(DevHooks.get_s("out", "/tmp/yl.png"))
	get_tree().quit()
