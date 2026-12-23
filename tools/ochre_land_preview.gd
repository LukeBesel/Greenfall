extends Node3D
## [ochre-land] The props of the land between Ochre's bases (OchreHinterProps) without the globe:
## each kind ruined (front row) and tidy (back row) on a patch of sand, a few to a picture.
##   flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 \
##     --resolution 960x540 res://tools/ochre_land_preview.tscn -- --out=/abs/prefix [--kinds=shack_a,shed] [--per=3] [--close]
##     [--far | --far=tidy] (back row: the far mesh of the front row's look) [--lumi] (Lumi beside each, for scale) [--dist=M] (camera that far) [--swap] (tidy in front) [--yaw=DEG] (turn every prop)
## Writes <out>_<n>.png. Headless: builds every mesh and prints its triangles and surfaces.

var _groups: Array = []
var _i: int = -1
var _wait: int = 0
var _out: String
var _cam: Camera3D


func _ready() -> void:
	_out = DevHooks.get_s("out", "screenshots/ochre_land")
	var kinds: PackedStringArray = DevHooks.get_s("kinds", ",".join(OchreHinterProps.KINDS.keys())).split(",")
	var per: int = int(DevHooks.get_f("per", 3.0))
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.5, 0.74)
	sm.sky_horizon_color = Color(0.96, 0.72, 0.46)
	sm.ground_horizon_color = Color(0.8, 0.6, 0.42)
	sm.ground_bottom_color = Color(0.5, 0.36, 0.26)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_color = Color(1.0, 0.94, 0.8)
	sun.light_energy = 2.2
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 200)
	ground.mesh = pm
	ground.material_override = OchreHinterProps.sand_mat()
	add_child(ground)
	var x: float = 0.0
	var group: Array = []
	var x0: float = 0.0
	for k: String in kinds:
		if not OchreHinterProps.KINDS.has(k) and not k.begins_with("wire"):
			continue
		var fp: Vector2 = OchreHinterProps.footprint(k) if OchreHinterProps.KINDS.has(k) else Vector2(8, 1)
		var w: float = maxf(fp.x, 2.0) + 2.5
		var far_row: bool = DevHooks.has("far")  # back row: the far mesh of the ruined look, not the tidy one
		var far_tidy: bool = DevHooks.get_s("far", "") == "tidy"
		for tidy: bool in [false, true]:
			var t0: int = Time.get_ticks_usec()
			var m: ArrayMesh = OchreHinterProps.mesh(k, tidy)
			if far_row:
				m = OchreHinterProps.mesh_far(k, far_tidy) if tidy else OchreHinterProps.mesh(k, far_tidy)
			elif OchreHinterProps.KINDS.has(k):
				var fm: ArrayMesh = OchreHinterProps.mesh_far(k, tidy)
				print("[ochre-land] %s %s far: %d tris, shown past %.0f m" % [k, "tidy" if tidy else "ruined", int(fm.surface_get_array_index_len(0) / 3.0) if fm.get_surface_count() > 0 else 0, OchreHinterProps.lod_m(k)])
			var tris: int = 0
			for s: int in m.get_surface_count():
				tris += int(m.surface_get_array_index_len(s) / 3.0)
			print("[ochre-land] %s %s: %d tris, %d surfaces, %.1f ms" % [k, "tidy" if tidy else "ruined", tris, m.get_surface_count(), (Time.get_ticks_usec() - t0) / 1000.0])
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = m
			mm.instance_count = 1
			var info: Array = OchreHinterProps.KINDS.get(k, [0, 0, 0, 0, 0.0, 0.0])
			var back: bool = tidy != DevHooks.has("swap")  # --swap: the tidy look in the front row
			var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(DevHooks.get_f("yaw", 0.0))), Vector3(x + w * 0.5, 0, -maxf(fp.y, 3.0) - 6.0 if back else 0.0))
			if k.begins_with("wire"):
				xf = Transform3D(Basis(Vector3.RIGHT, Vector3.UP * 0.4, Vector3.BACK * 12.0), xf.origin)
			elif not tidy or far_row and not far_tidy:
				xf = xf * Transform3D(Basis(Vector3(0.6, 0, 0.8).normalized(), deg_to_rad(float(info[4]))), Vector3(0, -float(info[5]), 0))
			mm.set_instance_transform(0, xf)
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			add_child(mi)
		if DevHooks.has("lumi"):  # Lumi beside it, for scale
			var lumi := PatchModel.new()
			add_child(lumi)
			lumi.position = Vector3(x + w * 0.5 + fp.x * 0.5 + 0.9, 0, 1.2)
			lumi.rotation.y = 0.5
		group.append(k)
		x += w + (1.6 if DevHooks.has("lumi") else 0.0)
		if group.size() >= per or k == kinds[kinds.size() - 1]:
			_groups.append([x0, x, group.duplicate()])
			group.clear()
			x0 = x
	_cam = Camera3D.new()
	_cam.fov = 45.0
	add_child(_cam)
	if DisplayServer.get_name() == "headless":
		get_tree().quit()


func _process(_d: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	if _i >= 0:
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png("%s_%d.png" % [_out, _i])
		print("[ochre-land] saved %s_%d.png %s" % [_out, _i, str(_groups[_i][2])])
	_i += 1
	if _i >= _groups.size():
		get_tree().quit()
		return
	var g: Array = _groups[_i]
	var mid: float = (float(g[0]) + float(g[1])) * 0.5
	var span: float = float(g[1]) - float(g[0])
	var close: bool = DevHooks.has("close")
	var dist: float = maxf(span * (0.62 if close else 0.95), 6.0)
	if DevHooks.has("dist"):
		dist = DevHooks.get_f("dist", dist)
	_cam.position = Vector3(mid + dist * 0.25, dist * (0.3 if close else 0.42), dist * (0.8 if close else 1.0))
	_cam.look_at(Vector3(mid, 1.2, -4.0 if not close else 0.0))
	_wait = 12
