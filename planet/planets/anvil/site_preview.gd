class_name AnvilSitePreview
extends Node3D
## [planet-anvil] Light preview of one Anvil site prefab: environment, Anvil sky grade and both suns
## (shared SkyDirector + BinarySun), a dust backdrop and the site, without loading the game world.
##   godot --path . res://planet/planets/anvil/site_preview.tscn -- --anvil-site=id,stage,restoration
##     --planet-view=x,y,z,lx,ly,lz[,fov] --time=0.4 [--quality=1 --shot=... --shot-delay=S --quit-after=S]
## [anvil-looks] More flags: --anvil-hub=<hub id> builds that base as the globe does (its own design
## when it has one; a design's id also works as the site id, e.g. --anvil-site=lantern_court,5,1),
## --anvil-seed=N turns it like a placed base, --anvil-stats prints its cost and what stands in
## the core, --anvil-board=DIR --anvil-list=id,id,.. [--anvil-board-frames=N] saves one picture
## per listed site in a single run (DIR/<id>_s<stage>.png) and quits.
## Properties named like the slice's (_env, _sun, sky_director) so AnvilEnv's sky code works here.

var _env: Environment
var _sun: DirectionalLight3D
var sky_director: SkyDirector
var _kit: AnvilEnv
var _r: float = 0.0


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := PhysicalSkyMaterial.new()
	sm.rayleigh_coefficient = 2.4
	sm.mie_eccentricity = 0.82
	sm.turbidity = 6.0
	sm.sun_disk_scale = 1.2
	sky.sky_material = sm
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.3
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.015
	env.glow_hdr_threshold = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.6
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.4
	env.volumetric_fog_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	env.volumetric_fog_density = 0.004
	env.adjustment_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 140.0
	_sun.light_angular_distance = 0.6
	add_child(_sun)
	Settings.apply_render_quality(env, get_viewport())
	Settings.apply_sun_quality(_sun)
	sky_director = SkyDirector.new()
	add_child(sky_director)
	sky_director.setup(env, _sun)
	sky_director.time_of_day = DevHooks.get_f("time", 0.4)
	sky_director.frozen = true
	var a: PackedStringArray = DevHooks.get_s("anvil-site", "foundry_yard,1,0").split(",")
	var stage: int = int(a[1]) if a.size() > 1 else 1
	_r = clampf(float(a[2]) if a.size() > 2 else 0.0, 0.0, 1.0)
	_r = maxf(_r, AnvilSites.eff(stage, _r))
	# Anvil's sky, suns and night floor through a world-less kit.
	_kit = AnvilEnv.kit()
	_kit.world = self
	add_child(_kit)
	_kit._sky()
	var back := MeshInstance3D.new()
	back.name = "Backdrop"
	var pm := PlaneMesh.new()
	pm.size = Vector2(1600, 1600)
	back.mesh = pm
	back.position.y = -0.22
	back.material_override = _kit.terrain_mat
	add_child(back)
	var site_root := Node3D.new()
	site_root.name = "Site"
	add_child(site_root)
	var opts: Dictionary = {}
	if DevHooks.has("anvil-seed"):
		opts["seed"] = int(DevHooks.get_s("anvil-seed", "0"))
	if DevHooks.has("anvil-hub"):  # [anvil-looks] a base by its hub id, built as the globe builds it
		for i: int in (_kit.entry.get("hubs", []) as Array).size():
			var h: Dictionary = _kit.entry["hubs"][i]
			if str(h.get("id", "")) == DevHooks.get_s("anvil-hub", ""):
				opts["hub"] = h
				a[0] = str(h.get("prefab", a[0]))
	var built: Node3D = AnvilSites.build(site_root, a[0], stage, _r if a.size() > 2 else 0.0, opts)
	if DevHooks.has("anvil-stats"):
		print("[anvil-stats] %s stage %d r %.2f %s" % [a[0], stage, _r, JSON.stringify(stats(built, 12.0, SitePrefab.yard_for(SiteBuilders.find("anvil", a[0])).origin))])
	var v: PackedStringArray = DevHooks.get_s("planet-view", "0,26,48,0,4,-18,60").split(",")
	var cam := Camera3D.new()
	cam.far = 2600.0
	cam.fov = float(v[6]) if v.size() > 6 else 60.0
	add_child(cam)
	cam.global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
	cam.look_at(Vector3(float(v[3]), float(v[4]), float(v[5])))
	cam.current = true
	print("[planet-anvil] site preview %s stage %d restoration %.2f" % [a[0], stage, _r])
	if DevHooks.has("anvil-board"):
		_board(site_root, cam, DevHooks.get_s("anvil-board", ""), a, opts)


## [anvil-looks] --anvil-board=DIR --anvil-list=id,id,...: one run, one picture per site (the
## site of --anvil-site first, then each listed id at the same stage and restoration), saved as
## DIR/<id>_s<stage>.png. Then quits. [anvil-old] An entry may name its own stage (id@1), and
## --anvil-views="x,y,z,lx,ly,lz,fov;..." takes every site from each of these cameras instead
## (DIR/<id>_s<stage>_v0.png, _v1.png, ...).
func _board(site_root: Node3D, cam: Camera3D, dir: String, a: PackedStringArray, opts: Dictionary) -> void:
	var ids: PackedStringArray = DevHooks.get_s("anvil-list", a[0]).split(",")
	var stage0: int = int(a[1]) if a.size() > 1 else 1
	var views: PackedStringArray = DevHooks.get_s("anvil-views", "").split(";", false)
	var wait: int = int(DevHooks.get_f("anvil-board-frames", 90.0))
	DirAccess.make_dir_recursive_absolute(dir)
	for entry: String in ids:
		var id: String = entry.get_slice("@", 0)
		var stage: int = int(entry.get_slice("@", 1)) if entry.contains("@") else stage0
		if entry.contains("@"):
			_r = 1.0 if stage >= 4 else AnvilSites.eff(stage, 0.0)
		for c: Node in site_root.get_children():
			c.free()
		var built: Node3D = AnvilSites.build(site_root, id, stage, _r if a.size() > 2 or entry.contains("@") else 0.0, opts)
		print("[anvil-stats] %s stage %d r %.2f %s" % [id, stage, _r, JSON.stringify(stats(built))])
		for n: int in maxi(views.size(), 1):
			if not views.is_empty():
				var v: PackedFloat64Array = views[n].split_floats(",")
				cam.fov = v[6] if v.size() > 6 else 55.0
				cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
			for k: int in wait:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path: String = "%s/%s_s%d%s.png" % [dir, id, stage, "" if views.is_empty() else "_v%d" % n]
			get_viewport().get_texture().get_image().save_png(path)
			print("[anvil-board] saved " + path)
	get_tree().quit()


func _process(_delta: float) -> void:
	# After SkyDirector (tree order): Anvil's grade for this restoration, its suns and night floor.
	sky_director.grade = _kit.sky_grade(_r)
	sky_director.grade_amt = 1.0
	sky_director.clear_bonus = 0.85 * _r
	_kit._update_suns()
	# The physical preview lacks the globe sky shader’s diffuse fill.
	# Retain skylight, with a little reflected ground light on shaded facades.
	var daylight := smoothstep(-0.05, 0.2, _sun.global_basis.z.y)
	_env.ambient_light_sky_contribution = lerpf(1.0, 0.72, daylight)
	_env.ambient_light_color = Color(0.63, 0.54, 0.48).lerp(Color(0.52, 0.59, 0.68), _r)
	var sk: Dictionary = _kit.entry.get("sky", {})
	(_env.sky.sky_material as PhysicalSkyMaterial).rayleigh_coefficient = lerpf(float(sk.get("rayleigh_coef", 1.4)), float((_kit.entry.get("restored", {}) as Dictionary).get("rayleigh_coef", 2.6)), smoothstep(0.1, 0.95, _r))


## [anvil-bases] What a built site costs to draw: visible meshes, surfaces (draw calls before
## shadows), triangles (MultiMesh instances counted), lights; and what stands in the clear core
## (vertices of collidable meshes above 0.3 m within core_r of `core`, the middle of the clear
## yard: SitePrefab.yard_for of the site's entry; the landmark sites keep theirs off the origin).
static func stats(root: Node3D, core_r: float = 12.0, core: Vector3 = Vector3.ZERO) -> Dictionary:
	var out: Dictionary = {"meshes": 0, "multimeshes": 0, "surfaces": 0, "tris": 0, "mm_tris": 0, "lights": 0, "core_hits": 0}
	var hits: Array = []
	for n: Node in root.find_children("*", "", true, false):
		if n is OmniLight3D or n is SpotLight3D:
			out["lights"] += 1
		var gi: GeometryInstance3D = n as GeometryInstance3D
		if gi == null or not gi.is_visible_in_tree():
			continue
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var m: Mesh = (n as MeshInstance3D).mesh
			out["meshes"] += 1
			out["surfaces"] += m.get_surface_count()
			var xf: Transform3D = root.global_transform.affine_inverse() * gi.global_transform
			var collide: bool = m.get_aabb().size.y >= 0.9 and not n.has_meta("no_collide")
			for s: int in m.get_surface_count():
				var arr: Array = m.surface_get_arrays(s)
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				out["tris"] += (idx.size() if idx.size() > 0 else vs.size()) / 3
				if collide and String(n.name) != "Ground":
					for v: Vector3 in vs:
						var w: Vector3 = xf * v
						if w.y > 0.3 and Vector2(w.x - core.x, w.z - core.z).length() < core_r:
							out["core_hits"] += 1
							if hits.size() < 6:
								hits.append("%s(%.1f,%.1f,%.1f)" % [n.name, w.x, w.y, w.z])
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			if mm.mesh == null:
				continue
			out["multimeshes"] += 1
			out["surfaces"] += mm.mesh.get_surface_count()
			var vis: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			var per: int = 0
			for s: int in mm.mesh.get_surface_count():
				var arr2: Array = mm.mesh.surface_get_arrays(s)
				var idx2: Variant = arr2[Mesh.ARRAY_INDEX]
				per += ((idx2 as PackedInt32Array).size() if idx2 != null else (arr2[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			out["mm_tris"] += per * vis
	out["core_where"] = hits
	return out
