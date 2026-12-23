extends Node3D
## Dev: looks at small things of Ochre on a patch of sand, about 10 s a picture, without the game.
## A part's script gives  static func bench(what: String) -> Array[Node3D] ; they stand in a row, a grey
## Lumi-sized box (0.9 m) beside them.
##   flock -o /tmp/gf-bench.lock xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 \
##     --resolution 960x540 res://tools/ochre_fun_bench.tscn -- --no-intro --quality=0 \
##     --bench-part=finds --bench-what=all --bench-out=/abs/x.jpg [--bench-gap=2.5] [--bench-dusk] [--bench-cam=x,y,z] [--bench-at=x,y,z]

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var dusk: bool = DevHooks.has("bench-dusk")
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.16, 0.12, 0.17) if dusk else Color(0.93, 0.72, 0.48)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.4, 0.36, 0.5) if dusk else Color(1.0, 0.88, 0.7)
	env.environment.ambient_light_energy = 0.35 if dusk else 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-14 if dusk else -42, 35, 0)
	sun.light_color = Color(1.0, 0.55, 0.35) if dusk else Color(1.0, 0.94, 0.8)
	sun.light_energy = 0.5 if dusk else 2.2
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	ground.mesh = plane
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color(0.72, 0.5, 0.29)
	sand.roughness = 1.0
	ground.material_override = sand
	add_child(ground)
	var gap: float = DevHooks.get_f("bench-gap", 2.5)
	var things: Array = (load("res://planet/planets/ochre/fun/ochre_fun_%s.gd" % DevHooks.get_s("bench-part", "")) as GDScript).call("bench", DevHooks.get_s("bench-what", "all"))
	var ref := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 0.9, 0.6)
	ref.mesh = box
	things.push_front(ref)
	var w: float = gap * (things.size() - 1)
	for i: int in things.size():
		var n: Node3D = things[i]
		n.position = Vector3(i * gap - w * 0.5, 0.45 if i == 0 else 0.0, 0)
		add_child(n)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 45.0
	cam.look_at_from_position(_vec("bench-cam", Vector3(0, 1.6 + w * 0.22, 4.0 + w * 0.75)), _vec("bench-at", Vector3(0, 0.5, 0)))
	cam.make_current()
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(DevHooks.get_s("bench-out", "/tmp/bench.jpg"))
	print("[bench] %d things, %d draw calls" % [things.size() - 1, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()


func _vec(key: String, or_else: Vector3) -> Vector3:
	var p: PackedFloat64Array = DevHooks.get_s(key, "").split_floats(",", false)
	return Vector3(p[0], p[1], p[2]) if p.size() == 3 else or_else
