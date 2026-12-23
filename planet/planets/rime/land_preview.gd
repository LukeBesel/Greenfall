extends Node3D
## [rime] Dev: the things of rime_land.gd by themselves, in a row on snow, one picture each.
##   godot --path . res://planet/planets/rime/land_preview.tscn -- --land-out=/tmp/land [--land-only=CragA,Dome]
##     [--land-yaw=35] [--land-back=2.4] [--land-warm]   (warm: as on clean ground)

const Outskirts := preload("res://planet/planets/rime/rime_outskirts.gd")


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.3, 0.45)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.72, 0.92)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.tonemap_exposure = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, 40, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	ground.material_override = KitMat.snow()
	add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	var n: Node3D = Outskirts.new()
	n.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(n)
	n.set("R", 1.0)
	n.call("_queue_meshes")
	var names: PackedStringArray = n.get("NAMES")
	var first: int = names.find("CragA")
	var only: String = DevHooks.get_s("land-only", "")
	var out: String = DevHooks.get_s("land-out", "/tmp/land")
	var yaw: float = deg_to_rad(DevHooks.get_f("land-yaw", 35.0))
	for k: int in range(first, names.size()):
		if only != "" and not only.split(",").has(names[k]):
			continue
		var t0: int = Time.get_ticks_msec()
		n.call("_m_land", k)
		var ms: int = Time.get_ticks_msec() - t0
		var mi: MultiMeshInstance3D = (n.get("_mm") as Array)[k]
		var far: Dictionary = n.get("_far")
		var show: MultiMeshInstance3D = far[k] if DevHooks.has("land-far") and far.has(k) else mi
		var mm: MultiMesh = show.multimesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		if mm.use_custom_data:
			mm.set_instance_color(0, Color.WHITE)
			mm.set_instance_custom_data(0, Color(1.0 if DevHooks.has("land-warm") else 0.0, 0, 0, 0))
		show.visible = true
		show.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var box: AABB = mm.mesh.get_aabb()
		var size: float = maxf(box.size.y, maxf(box.size.x, box.size.z) * 0.6)
		var back: float = size * DevHooks.get_f("land-back", 1.9)
		var mid := Vector3(0, maxf(box.end.y * 0.42, 0.5), 0)
		cam.position = mid + Vector3(sin(yaw), 0, cos(yaw)) * back
		cam.position.y = maxf(1.7, mid.y * 0.6)
		cam.look_at(mid)
		for i: int in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, names[k]])
		var tris: int = _tris(mi.multimesh.mesh)
		print("[land] %s: %d triangles, far %d, %d surfaces, %d ms, solids %s" % [names[k], tris, _tris((far[k] as MultiMeshInstance3D).multimesh.mesh) if far.has(k) else 0, mm.mesh.get_surface_count(), ms, (n.get("_col") as Dictionary).get(k, []).size()])
		show.visible = false
	get_tree().quit()


func _tris(m: Mesh) -> int:
	var t: int = 0
	for s: int in m.get_surface_count():
		t += AutoLod.triangles(m.surface_get_arrays(s))
	return t
