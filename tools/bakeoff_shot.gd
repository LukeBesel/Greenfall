extends SceneTree
## Renders any set of .glb models in one identical scene, one picture per model and view.
## godot --path . --resolution 1920x1080 -s tools/bakeoff_shot.gd -- OUTDIR name=/abs/a.glb:height_m ...
## Every model is scaled to the given height and stood on (or floated above) the same ground, so
## only the models differ. Views: hero (3/4), front, back, play (the in-game camera, sphere_cam.gd).
const VIEWS: Array[String] = ["hero", "front", "back", "play"]
var _cam: Camera3D

func _initialize() -> void:
	_run()

func _run() -> void:
	root.msaa_3d = Viewport.MSAA_4X
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0]
	var world := Node3D.new()
	root.add_child(world)
	_stage(world)
	for a: String in args.slice(1):
		var n: String = a.get_slice("=", 0)
		var rest: String = a.get_slice("=", 1)
		var path: String = rest.get_slice(":", 0)
		var h: float = float(rest.get_slice(":", 1))
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(path, st) != OK:
			push_error("cannot load " + path)
			quit(1)
			return
		var m: Node3D = doc.generate_scene(st) as Node3D
		var pivot := Node3D.new()
		world.add_child(pivot)
		pivot.add_child(m)
		await process_frame
		var box: AABB = _bounds(m)
		var s: float = h / box.size.y
		m.scale *= s
		var tris: int = _tris(m)
		m.position = -(box.get_center() * s) + Vector3(0.0, h * 0.5 + 0.05, 0.0)
		print("[bakeoff] %s size %s tris %d" % [n, box.size, tris])
		for v: String in VIEWS:
			_aim(v, h)
			for i: int in 12:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, n, v])
		pivot.queue_free()
		await process_frame
	quit()

func _aim(v: String, h: float) -> void:
	var mid := Vector3(0.0, h * 0.5 + 0.05, 0.0)
	var d: float = h * 2.3
	_cam.fov = 32.0
	match v:
		"hero": _cam.position = mid + Vector3(-0.50, 0.22, -0.84).normalized() * d
		"front": _cam.position = mid + Vector3(0.0, 0.05, -1.0) * d
		"back": _cam.position = mid + Vector3(0.0, 0.12, 1.0) * d
		"play":
			_cam.fov = 70.0
			_cam.position = mid + Vector3(0.0, sin(0.34), cos(0.34)) * 8.6
	_cam.look_at(mid)

func _stage(w: Node3D) -> void:
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.30, 0.40, 0.55)
	sky.sky_horizon_color = Color(0.86, 0.66, 0.48)
	sky.ground_horizon_color = Color(0.45, 0.36, 0.30)
	sky.ground_bottom_color = Color(0.12, 0.11, 0.10)
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.65
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_bloom = 0.0
	var we := WorldEnvironment.new()
	we.environment = e
	w.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.86, 0.70)
	key.light_energy = 0.85
	key.shadow_enabled = true
	w.add_child(key)
	key.look_at_from_position(Vector3(-3.0, 4.0, -3.4), Vector3.ZERO)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.72, 0.84, 1.0)
	rim.light_energy = 0.5
	w.add_child(rim)
	rim.look_at_from_position(Vector3(3.0, 3.0, 4.0), Vector3.ZERO)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4000, 4000)
	g.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.29, 0.27)
	mat.roughness = 0.8
	g.material_override = mat
	w.add_child(g)
	_cam = Camera3D.new()
	w.add_child(_cam)
	_cam.current = true

func _bounds(n: Node) -> AABB:
	var b := AABB()
	var first: bool = true
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi as MeshInstance3D
		var a: AABB = m.global_transform * m.get_aabb()
		b = a if first else b.merge(a)
		first = false
	return b

func _tris(n: Node) -> int:
	var t: int = 0
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for i: int in m.get_surface_count():
			var ar: Array = m.surface_get_arrays(i)
			t += ((ar[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if ar[Mesh.ARRAY_INDEX] != null else (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t
