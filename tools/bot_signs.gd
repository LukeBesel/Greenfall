extends SceneTree
## Dev, drawn: the dot over every type of robot (at work, waiting, calling for help), close by and from the
## player's distance, and whether the edge of its card shows ([signs] lines).
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/bot_signs.gd -- --fresh --signs-out=DIR

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for k: int in 3:
		await process_frame
	var out: String = root.get_node("DevHooks").call("get_s", "signs-out", "/tmp/signs")
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(1680, 420)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.36, 0.40, 0.42)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.8)
	env.fog_enabled = true
	env.fog_density = 0.01
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 160, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 14.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 2.6, -11.5), Vector3(0, 0.85, 0))
	var visual: GDScript = load("res://robots/robot_visual.gd")
	var badge: GDScript = load("res://robots/sphere/bot_badge.gd")
	var badges: Array = []
	var kinds := ["scoopie", "haulbug", "finder", "seedling", "drip", "skimmer", "multibot"]
	for i: int in kinds.size():
		var at := Node3D.new()
		at.position.x = (3 - i) * -1.55 * -1.0
		at.rotation.y = 0.35
		vp.add_child(at)
		var v: Node3D = visual.new()
		v.set("_lod_t", INF)
		at.add_child(v)
		v.call("build", kinds[i], "restored")
		v.process_mode = Node.PROCESS_MODE_DISABLED
		var b: Node3D = badge.new()
		at.add_child(b)
		b.call("setup", "clean", badge.call("top_of", v) + 0.22, 1, kinds[i])
		badges.append(b)
	for state: Array in [["work", 0], ["waits", 3], ["help", 4]]:
		for b: Node3D in badges:
			b.call("set_state", state[1])
			b.get("_lamp").call("step", 100.0)
		for k: int in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var with := vp.get_texture().get_image()
		with.save_png("%s/%s.png" % [out, state[0]])
		for b: Node3D in badges:
			b.get("_lamp").set("visible", false)
		for k: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var bare := vp.get_texture().get_image()
		var worst := 0
		for b: Node3D in badges:
			var lamp: Node3D = b.get("_lamp")
			lamp.set("visible", true)
			var half: float = 0.179 * lamp.scale.x
			for k: int in 80:
				var s := -1.0 + 2.0 * float(k % 20) / 19.0
				var p: Vector2 = [Vector2(s, 1), Vector2(s, -1), Vector2(1, s), Vector2(-1, s)][k / 20] * half
				var q := Vector2i(cam.unproject_position(lamp.global_position + cam.global_basis.x * p.x + cam.global_basis.y * p.y))
				var a := with.get_pixelv(q)
				var c := bare.get_pixelv(q)
				worst = maxi(worst, int(maxf(absf(a.r - c.r), maxf(absf(a.g - c.g), absf(a.b - c.b))) * 255.0))
		print("[signs] %s: %d of 255 at the edge of a card%s" % [state[0], worst, "  SQUARE" if worst > 3 else ""])
	quit()
