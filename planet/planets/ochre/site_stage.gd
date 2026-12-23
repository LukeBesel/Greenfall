extends Node3D
## [planet-ochre] Lightweight render stage for the Ochre site prefabs (no game world, so it fits
## on the shared render box): Ochre's two-sun sky, light and haze, a sand ground and a camera.
## Two-up (the old view): the site twice, ruined left (stage 1) and restored right (stage 5):
##   godot --path . --rendering-driver opengl3 res://planet/planets/ochre/site_stage.tscn -- \
##     --ochre-site=hub_base [--ochre-site-view=0|1|2] --shot=screenshots/x.png --shot-delay=30 --quit-after=34
## Board (one process, many stills; also prints each base's draw calls and triangles):
##   ... site_stage.tscn -- --ochre-board=/abs/dir [--ochre-hubs=0,3,6] [--ochre-stages=1,5]
##       [--ochre-cams=air:72,16,35;play:26,7,200] [--ochre-settle=S seconds per still, default 5]
##   writes <dir>/h<hub>_s<stage>_<cam>.png and one "[ochre-board] ..." line per base, then quits.
##   A cam is name:dist,pitch,yaw[,tx,ty,tz]; with no target it looks at the base's landmark, and
##   a cam named play... counts its yaw from the line landmark -> yard centre (the player's side).

const SEP: float = 56.0


func _ready() -> void:
	var kind: Dictionary = PlanetEnvs.entry("ochre")
	OchreEnv.prepare(kind)
	_environment(kind)
	if DevHooks.has("ochre-board"):
		_ground([Vector2.ZERO])
		_board.call_deferred()
		return
	var id: String = DevHooks.get_s("ochre-site", "hub_base")
	_ground([Vector2(-SEP, 0.0), Vector2(SEP, 0.0)])
	for k: int in 2:
		var holder := Node3D.new()
		holder.position = Vector3(-SEP if k == 0 else SEP, 0.0, 0.0)
		add_child(holder)
		OchreSites.build(id, holder, 1 if k == 0 else 5, 0.0 if k == 0 else 1.0)
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 3000.0
	add_child(cam)
	var pos := Vector3(0.0, 44.0, 92.0)
	var at := Vector3(0.0, -2.0, -2.0)
	match int(DevHooks.get_f("ochre-site-view", 0.0)):
		1:
			pos = Vector3(-SEP, 16.0, 46.0)
			at = Vector3(-SEP, 3.0, 0.0)
		2:
			pos = Vector3(SEP, 16.0, 46.0)
			at = Vector3(SEP, 3.0, 0.0)
	cam.look_at_from_position(pos, at)
	cam.make_current()
	print("[ochre] site stage %s" % id)


## Every asked base at every asked stage from every asked camera, one still each.
func _board() -> void:
	var dir: String = DevHooks.get_s("ochre-board", "screenshots/ochre_board")
	DirAccess.make_dir_recursive_absolute(dir)
	var hubs: PackedFloat64Array = DevHooks.get_s("ochre-hubs", "0,1,2,3,4,5,6,7").split_floats(",")
	var stages: PackedFloat64Array = DevHooks.get_s("ochre-stages", "1,5").split_floats(",")
	var cams: PackedStringArray = DevHooks.get_s("ochre-cams", "air:72,16,35").split(";")
	var settle: float = DevHooks.get_f("ochre-settle", 5.0)
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 3000.0
	add_child(cam)
	cam.make_current()
	for h: float in hubs:
		var hub_i: int = int(h)
		var prefab: String = SiteBuilders.hub_prefab("ochre", hub_i)
		for sf: float in stages:
			var stage: int = int(sf)
			var holder := Node3D.new()
			add_child(holder)
			var t0: int = Time.get_ticks_msec()
			var rest: float = clampf((stage - 1) / 4.0, 0.0, 1.0)
			var site: Node3D = OchreSites.build(prefab, holder, stage, rest, SiteBuilders.site_opts("ochre", prefab, {"hub_index": hub_i, "seed": 4471}))
			var build_ms: int = Time.get_ticks_msec() - t0
			var lm: Dictionary = site.get_meta("landmark", {})
			for c: String in cams:
				var nm: String = c.get_slice(":", 0)
				var v: PackedFloat64Array = c.get_slice(":", 1).split_floats(",")
				var target := Vector3(0, 4, 0)
				if v.size() >= 6:
					target = Vector3(v[3], v[4], v[5])
				elif nm != "air" and lm.has("top"):
					target = Vector3((lm["top"] as Vector3).x, minf((lm["top"] as Vector3).y * 0.45, 9.0), (lm["top"] as Vector3).z)
				var pitch: float = deg_to_rad(v[1])
				var yaw: float = deg_to_rad(v[2])
				if nm.begins_with("play") and lm.has("top"):  # from the yard, looking at the landmark
					yaw += atan2(-target.x, -target.z)
				cam.look_at_from_position(target + Vector3(sin(yaw), 0, cos(yaw)) * cos(pitch) * v[0] + Vector3(0, sin(pitch) * v[0], 0), target)
				var until: int = Time.get_ticks_msec() + int(settle * 1000.0)
				var frames: int = 0
				while Time.get_ticks_msec() < until or frames < 4:
					await get_tree().process_frame
					frames += 1
				await RenderingServer.frame_post_draw
				var path: String = "%s/h%d_s%d_%s.png" % [dir, hub_i, stage, nm]
				get_viewport().get_texture().get_image().save_png(path)
				print("[ochre-board] %s hub %d stage %d cam %s: draws %d, prims %dk, build %d ms, %s -> %s" % [prefab, hub_i, stage, nm,
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, build_ms, _census(site), path])
			holder.queue_free()
			await get_tree().process_frame
	get_tree().quit()


## What a base is made of: mesh instances, their surfaces (one draw each), triangles, batches, lights.
func _census(site: Node3D) -> String:
	var meshes: int = 0
	var surfaces: int = 0
	var tris: int = 0
	var batches: int = 0
	var lights: int = 0
	for n: Node in site.find_children("*", "", true, false):
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			meshes += 1
			var m: Mesh = (n as MeshInstance3D).mesh
			surfaces += m.get_surface_count()
			for si: int in m.get_surface_count():
				var arr: Array = m.surface_get_arrays(si)
				var idx: Variant = arr[Mesh.ARRAY_INDEX]
				@warning_ignore("integer_division")
				tris += (idx as PackedInt32Array).size() / 3 if idx != null and not (idx as PackedInt32Array).is_empty() else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		elif n is MultiMeshInstance3D:
			batches += 1
		elif n is Light3D:
			lights += 1
	return "%d meshes, %d surfaces, %dk tris, %d batches, %d lights" % [meshes, surfaces, tris / 1000, batches, lights]


func _environment(kind: Dictionary) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://planet/planets/ochre/ochre_sky.gdshader")
	var a := Basis.from_euler(Vector3(deg_to_rad(-48.0), deg_to_rad(-22.0), 0.0)).z.normalized()
	var suns: Dictionary = SolarSystem.suns_for("ochre", a)
	var b: Vector3 = suns["b"]["dir"]
	var sk: Dictionary = kind.get("sky", {})
	var c := func(key: String, fb: Color) -> Vector3:
		var v: Variant = sk.get(key, [])
		var col: Color = Color(float(v[0]), float(v[1]), float(v[2])) if v is Array and (v as Array).size() >= 3 else fb
		return Vector3(col.r, col.g, col.b)
	sm.set_shader_parameter("sun_a_dir", a)
	sm.set_shader_parameter("sun_b_dir", b)
	sm.set_shader_parameter("sun_a_size", float(suns["a"]["size"]) * OchreEnv.SUN_DEG)
	sm.set_shader_parameter("sun_b_size", float(suns["b"]["size"]) * OchreEnv.SUN_DEG)
	sm.set_shader_parameter("horizon", c.call("horizon_restored", Color(0.95, 0.82, 0.62)))
	sm.set_shader_parameter("zenith", c.call("zenith_restored", Color(0.2, 0.42, 0.8)))
	sm.set_shader_parameter("haze", c.call("haze", Color(0.95, 0.66, 0.4)))
	sm.set_shader_parameter("dust", 0.12)
	sm.set_shader_parameter("energy", float(sk.get("energy", 0.75)))
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_intensity = 1.8
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_density = 0.00016
	env.fog_light_color = Color(0.95, 0.72, 0.48)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.35
	env.adjustment_contrast = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.look_at_from_position(Vector3.ZERO, -a, Vector3.UP)
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.light_energy = 3.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)
	var sun_b := DirectionalLight3D.new()
	sun_b.look_at_from_position(Vector3.ZERO, -b, Vector3.UP)
	sun_b.light_color = Color(1.0, 0.6, 0.36)
	sun_b.light_energy = 0.9
	add_child(sun_b)


## Sand round the sites, with smooth round holes where they sit (a pit site digs below it).
func _ground(holes: Array[Vector2]) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hr: float = 47.0
	var n := 160
	var half := 400.0
	var cell: float = half * 2.0 / n
	for i: int in n:
		for j: int in n:
			var q: Array = []
			for v: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var p := Vector2(-half + v.x * cell, -half + v.y * cell)
				for c: Vector2 in holes:
					if p.distance_to(c) < hr:
						p = c + (p - c).normalized() * hr
				q.append(p)
			for k: int in [0, 1, 2, 0, 2, 3]:
				var p: Vector2 = q[k]
				st.set_color(Color(0.3, 1.0, 0.5, 0.0))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(p.x, -0.05, p.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var gm: ShaderMaterial = OchreSites.terrain_mat(0.0, 1)
	gm.set_shader_parameter("pan_amt", 0.3)
	mi.material_override = gm
	add_child(mi)
