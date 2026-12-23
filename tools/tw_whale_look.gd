extends SceneTree
## Dev: the whale (planet/planets/tidewell/whale.gd) and its props on a flat sea, one picture a pose.
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 20 \
##       -s tools/tw_whale_look.gd -- DIR [names, comma separated]

var _dir: String
var _only: PackedStringArray = []
var _cam: Camera3D
var _whale: Node3D


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_dir = args[0]
	if args.size() > 1:
		_only = args[1].split(",")
	var w := Node3D.new()
	root.add_child(w)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.55, 0.68, 0.74)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.7, 0.78, 0.84)
	e.environment.ambient_light_energy = 0.6
	e.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w.add_child(e)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 40, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	sea.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.26, 0.33)
	m.roughness = 0.25
	sea.material_override = m
	w.add_child(sea)
	_cam = Camera3D.new()
	_cam.fov = 45.0
	w.add_child(_cam)
	_cam.current = true
	_whale = (load("res://planet/planets/tidewell/whale.gd") as GDScript).new()
	w.add_child(_whale)
	_whale.call("setup", 16.0)
	var tris: int = 0
	for n: Node in _whale.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).mesh is ArrayMesh:
			tris += (n as MeshInstance3D).mesh.surface_get_array_index_len(0) / 3
			print("[look] %s %d triangles" % [n.name, (n as MeshInstance3D).mesh.surface_get_array_index_len(0) / 3])
	print("[look] %d in all (its body counts twice: once as the shadow)" % tris)
	# In the air first, to see all of it.
	sea.visible = false
	_whale.call("swim", 4.0)
	await _shot("side", Vector3(21, 2, 1), Vector3(0, -0.5, 0))
	await _shot("low", Vector3(13, -7, 14), Vector3(0, -1, 2))
	await _shot("front", Vector3(3.5, 1.2, 17), Vector3(0, -1.0, 4))
	await _shot("top", Vector3(0.1, 24, -1), Vector3(0, 0, -0.9))
	_whale.call("set_nets", 4)
	await _shot("nets", Vector3(15, 8, 9), Vector3(0, -0.8, 0))
	await _shot("nets_back", Vector3(-12, 7, -12), Vector3(0, -0.8, -1))
	sea.visible = true
	await _shot("sea_nets", Vector3(17, 7, 13), Vector3(0, 0, 0))
	_whale.call("set_nets", 0)
	_whale.call("blow")
	await _shot("sea_blow", Vector3(20, 6, 14), Vector3(0, 1.5, 0), 14)
	_whale.call("dive", 0.5)
	await _wait(45)
	await _shot("sea_half", Vector3(16, 10, 12), Vector3(0, 0, 0))
	_whale.call("dive", 1.0)
	await _wait(60)
	await _shot("sea_under", Vector3(16, 14, 12), Vector3(0, 0, 0))
	_whale.call("dive", 0.0)
	await _wait(70)
	_whale.call("breach")
	for k: int in 7:
		await _shot("breach%d" % k, Vector3(34, 6, 16), Vector3(0, 3, 0), 10 if k > 0 else 18)
	_whale.visible = false
	var P: GDScript = load("res://planet/planets/tidewell/song_props.gd")
	var buoy: Node3D = P.call("song_buoy")
	w.add_child(buoy)
	P.call("set_loud", buoy, 0.7)
	for k: int in 2:
		var cork: Node3D = P.call("net_float", k == 1)
		cork.position = Vector3(-5.0 + k * 9.5, 0, 0)
		w.add_child(cork)
	var ring: Node3D = P.call("ring", 14.0)
	ring.position = Vector3(0, 0, -7)
	w.add_child(ring)
	await _shot("props", Vector3(2, 4.5, 11), Vector3(0, 0.8, -1), 24)
	quit()


func _wait(frames: int) -> void:
	RenderingServer.render_loop_enabled = false
	for k: int in frames:
		await process_frame
	RenderingServer.render_loop_enabled = true


func _shot(name_: String, from: Vector3, to: Vector3, frames: int = 3) -> void:
	await _wait(maxi(frames - 2, 0))
	if not _only.is_empty() and not _only.has(name_):
		await _wait(2)
		return
	_cam.look_at_from_position(from, to)
	for k: int in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, name_])
