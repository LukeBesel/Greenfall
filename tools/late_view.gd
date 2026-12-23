extends Node3D
## Stills of a late work's model in its planet's light, without the game (docs/LATE_WORKS.md, tools/late_view.sh).

const SKIES: Dictionary = {  # planet -> [zenith, horizon, ground, sun colour, ground texture, ground tint]
	"ochre": [Color(0.2, 0.42, 0.8), Color(0.98, 0.76, 0.5), Color(0.72, 0.47, 0.28), Color(1.0, 0.93, 0.8), "terrain_red_01", Color(1.0, 0.84, 0.66)],
	"tidewell": [Color(0.16, 0.42, 0.72), Color(0.75, 0.87, 0.92), Color(0.3, 0.5, 0.55), Color(1.0, 0.96, 0.88), "concrete_floor_worn_001", Color(0.8, 0.86, 0.85)],
	"rime": [Color(0.12, 0.25, 0.5), Color(0.72, 0.84, 0.95), Color(0.8, 0.87, 0.95), Color(0.95, 0.97, 1.0), "concrete_wall_008", Color(0.9, 0.96, 1.05)],
	"anvil": [Color(0.3, 0.33, 0.42), Color(0.85, 0.68, 0.52), Color(0.36, 0.31, 0.3), Color(1.0, 0.88, 0.74), "rubble", Color(0.6, 0.55, 0.52)],
}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var night: float = DevHooks.get_f("night", 0.0)
	_world(SKIES[DevHooks.get_s("planet", "ochre")], night)
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 4000.0
	add_child(cam)
	cam.make_current()
	var script: GDScript = load(DevHooks.get_s("model", ""))
	if script == null or not script.can_instantiate():
		print("[late-view] the script does not compile")
		get_tree().quit(1)
		return
	var fails := 0
	for sf: float in DevHooks.get_s("stages", "1").split_floats(","):
		var t0: int = Time.get_ticks_usec()
		var n: Node3D = script.call("build", int(sf), {"low": DevHooks.get_f("low", 0.0) > 0.0, "seed": 7})
		if n == null:
			fails += 1
			continue
		add_child(n)
		var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
		if n.has_method("set_night"):
			n.call("set_night", night)
		var box: AABB = _box(n)
		print("[late-view] stage %d: built in %.0f ms, box %s, %s" % [int(sf), ms, box, _census(n)])
		for c: String in DevHooks.get_s("cams", "").split(";", false):
			var v: PackedFloat64Array = c.get_slice(":", 1).split_floats(",")
			var at := Vector3(v[3], v[4], v[5]) if v.size() >= 6 else Vector3(0, box.end.y * 0.5, 0)
			var p: float = deg_to_rad(v[1])
			var y: float = deg_to_rad(v[2])
			cam.look_at_from_position(at + Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * v[0], at)
			for i: int in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path: String = "%s/s%d_%s.png" % [DevHooks.get_s("out", "/tmp"), int(sf), c.get_slice(":", 0)]
			get_viewport().get_texture().get_image().save_png(path)
			print("[late-view] %s draws %d prims %dk" % [path, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		n.queue_free()
		await get_tree().process_frame
	get_tree().quit(fails)


static func _box(n: Node3D) -> AABB:
	var out := AABB()
	for m: Node in n.find_children("*", "GeometryInstance3D", true, false):
		var g := m as GeometryInstance3D
		var b: AABB = g.global_transform * g.get_aabb()
		out = b if out.size == Vector3.ZERO else out.merge(b)
	return out


static func _census(n: Node3D) -> String:
	var surfaces := 0
	var tris := 0
	var lights := 0
	for m: Node in n.find_children("*", "", true, false):
		var mesh: Mesh = null
		var times := 1
		if m is MeshInstance3D:
			mesh = (m as MeshInstance3D).mesh
		elif m is MultiMeshInstance3D and (m as MultiMeshInstance3D).multimesh:
			mesh = (m as MultiMeshInstance3D).multimesh.mesh
			times = (m as MultiMeshInstance3D).multimesh.instance_count
		elif m is Light3D:
			lights += 1
		if mesh:
			surfaces += mesh.get_surface_count()
			@warning_ignore("integer_division")
			tris += mesh.get_faces().size() / 3 * times
	return "%d surfaces, %dk triangles, %d lights" % [surfaces, tris / 1000, lights]


func _world(look: Array, night: float) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sm := ProceduralSkyMaterial.new()
	var dark: float = lerpf(1.0, 0.035, night)
	sm.sky_top_color = (look[0] as Color) * dark
	sm.sky_horizon_color = (look[1] as Color) * dark
	sm.ground_horizon_color = (look[1] as Color) * dark
	sm.ground_bottom_color = (look[2] as Color) * dark
	var sky := Sky.new()
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = lerpf(0.8, 1.6, night)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_density = 0.00018
	env.fog_light_color = (look[1] as Color) * dark
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.25
	env.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -34, 0)
	sun.light_color = (look[3] as Color).lerp(Color(0.5, 0.62, 1.0), night)
	sun.light_energy = lerpf(3.0, 0.12, night)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 260.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1600, 1600)
	ground.mesh = pm
	ground.material_override = AssetLib.pbr_material(look[4], 0.16, look[5], true)
	add_child(ground)
