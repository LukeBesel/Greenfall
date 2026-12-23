extends GutTest
## [planet-ochre] Ochre's environment: registry entry, pit shape, junk registration, and a
## headless build + stage switch with no errors.


func test_registry_entry() -> void:
	var k: Dictionary = PlanetEnvs.entry("ochre")
	assert_false(k.is_empty(), "data/planets.json has ochre")
	for key: String in ["id", "name", "world_type", "env", "sky", "fog", "sun", "ambient", "palette", "junk_tint", "music_mood"]:
		assert_true(k.has(key), "ochre has %s" % key)
	assert_true(ResourceLoader.exists(str(k["env"])), "env script exists")
	assert_false(PlanetEnvs.entry("rime").is_empty(), "rime shares the registry")


func test_pit_shape() -> void:
	var pit := OchrePit.new(7)
	# The play field (radius ~55 m round the origin) sits flat on the haul bench.
	for a: float in [0.0, 1.0, 2.0, 3.0, 4.0, 5.0]:
		for r: float in [0.0, 30.0, 58.0]:
			assert_almost_eq(pit.height_at(cos(a) * r, sin(a) * r), 0.0, 0.5, "field bench flat at %.1f, %.0f" % [a, r])
	# Terraces climb to the rim and drop to the floor.
	var floor_p: Vector2 = pit.world_at(1.0, OchrePit.FLOOR_R - 3.0)
	assert_almost_eq(pit.height_at(floor_p.x, floor_p.y), OchrePit.FLOOR_Y, 1.0, "pit floor")
	var rim_p: Vector2 = pit.world_at(-1.0, OchrePit.RIM_RHO + 5.0)
	assert_gt(pit.height_at(rim_p.x, rim_p.y), OchrePit.RIM_Y - 1.0, "rim plateau")
	var last: float = -999.0
	for k: int in OchrePit.N_UP:
		var p: Vector2 = pit.world_at(-2.0, OchrePit.FIELD_OUT + OchrePit.STEP_P * k + OchrePit.WALL_W + 3.0)
		var h: float = float(pit.sample(-2.0, OchrePit.FIELD_OUT + OchrePit.STEP_P * k + OchrePit.WALL_W + 3.0)[0])
		assert_gt(h, last, "bench %d higher than the one below" % k)
		last = h
		assert_true(p.length() > 60.0, "benches lie beyond the field")
	# Each haul ramp climbs one step.
	for r: Dictionary in pit.ramps:
		var y0: float = float(pit.ramp_at(r, float(r["th0"]) + 0.0001)[0])
		var y1: float = float(pit.ramp_at(r, float(r["th1"]) - 0.0001)[0])
		assert_almost_eq(absf(y1 - y0), absf(float(r["y1"]) - float(r["y0"])), 0.5, "ramp spans its step")


func test_prepare_registers_junk() -> void:
	var k: Dictionary = PlanetEnvs.entry("ochre")
	var f := HexField.new(3, 3.2, 5)
	PlanetEnvs.call_env(k, "prepare_field", [f])
	assert_eq(f.biome, str(k["junk_biome"]), "prepare_field sets the junk biome")
	var set: Dictionary = Economy.biome_set(str(k["junk_biome"]))
	assert_false(set.is_empty(), "junk biome set registered")
	for type_id: String in (set["models"] as Dictionary):
		for m: Dictionary in set["models"][type_id]:
			var id: String = str(m["id"])
			assert_true(AssetLib.has_model(id) or AssetLib._meshes.has(id), "model %s exists" % id)
	for id: String in OchreProps.junk_meshes():
		var mesh: Mesh = AssetLib.model_mesh_lite(id, 320)
		assert_gt(mesh.get_surface_count(), 0, "%s has a surface" % id)
		assert_not_null(mesh.surface_get_material(0), "%s has a material" % id)


func test_apply_headless_and_stages() -> void:
	var world := Node3D.new()
	add_child_autofree(world)
	var field := HexField.new(4, 3.2, 11)
	OchreEnv.apply(world, field, PlanetEnvs.entry("ochre"))
	var env: OchreEnv = world.get_node_or_null("OchreEnv")
	assert_not_null(env, "env node added")
	assert_gt(env.find_children("Pit*", "MeshInstance3D", true, false).size(), 8, "pit terrain sectors")
	assert_not_null(env.find_child("Mesas", true, false), "mesas")
	env.set_level(1, false)
	assert_true((env._groups["ruin"] as Node3D).visible, "ruin layer at base 1")
	assert_false((env._groups["future"] as Node3D).visible, "no future layer at base 1")
	env.set_level(5, false)
	assert_false((env._groups["ruin"] as Node3D).visible, "ruin layer gone at base 5")
	assert_true((env._groups["future"] as Node3D).visible, "future layer at base 5")
	# Plants climb the terraces with restoration.
	env.restore_shown = 0.0
	env._update_plants()
	var shown0: int = 0
	for p: Array in env._plants:
		shown0 += (p[0] as MultiMesh).visible_instance_count
	env.restore_shown = 1.0
	env._update_plants()
	var shown1: int = 0
	var total: int = 0
	for p: Array in env._plants:
		shown1 += (p[0] as MultiMesh).visible_instance_count
		total += (p[0] as MultiMesh).instance_count
	assert_eq(shown0, 0, "no plants while ruined")
	assert_eq(shown1, total, "every plant once restored")
	assert_gt(total, 500, "plenty of plants")
	# Junk covers the pit while ruined and clears as it is restored.
	env.restore_shown = 0.0
	env._update_junk()
	var junk0: int = 0
	for p: Array in env._junk:
		junk0 += (p[0] as MultiMesh).visible_instance_count
	env.restore_shown = 1.0
	env._update_junk()
	var junk1: int = 0
	for p: Array in env._junk:
		junk1 += (p[0] as MultiMesh).visible_instance_count
	assert_gt(junk0, 3000, "the pit is trashed")
	assert_eq(junk1, 0, "restored pit is clean")


func test_site_prefabs_build_local() -> void:
	var sites: Dictionary = (PlanetEnvs.entry("ochre").get("sites", {}) as Dictionary).get("list", {})
	assert_eq(sites.size(), OchreSites.SITES.size(), "registry lists every site")
	for id: String in OchreSites.SITES:
		assert_true(sites.has(id), "%s in registry" % id)
		for stage: int in [1, 5]:
			var root := Node3D.new()
			add_child_autofree(root)
			root.position = Vector3(500, 40, -300)  # anywhere: sites are local
			var site: Node3D = OchreSites.build(id, root, stage, 0.0 if stage == 1 else 1.0)
			var geo: Array = site.find_children("*", "GeometryInstance3D", true, false)
			assert_gt(geo.size(), 3, "%s stage %d has geometry" % [id, stage])
			var r: float = 0.0
			for g: Node in geo:
				var gi: GeometryInstance3D = g
				var aabb: AABB = gi.get_aabb()
				var c: Vector3 = root.to_local(gi.global_transform * aabb.get_center())
				r = maxf(r, Vector2(c.x, c.z).length())
			assert_lt(r, 60.0, "%s stays within its patch" % id)


func _workyard(holder: Node3D, stage: int, _restoration: float) -> void:
	for i: int in 5:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(2 + i, 2, 2)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = Vector3(i * 10, 1, 0)
		if stage > 1:
			match i:
				0:  # The office moves but keeps its geometry.
					mi.position.z = 7.0
					mi.rotation.y = 0.8
					if stage == 3:
						mesh.subdivide_width = 1  # same bounds, different faces
				1: mesh.size.x = 5.5  # the workbench widens
				2: mi.visible = false
				3: mi.set_meta("no_collide", true)
				4: mesh.size.y = 0.2
		holder.add_child(mi)


func test_ochre_reuses_only_exact_shapes_for_one_yard_update() -> void:
	var p := SitePrefab.new()
	p.planet_id = "ochre"
	p.builder = _workyard
	add_child_autofree(p)
	p.build()
	assert_eq(p.body.get_child_count(), 5)
	var office: Shape3D = p.body.get_child(0).shape
	var bench: WeakRef = weakref(p.body.get_child(1).shape)
	watch_signals(p)
	p.set_stage(2)
	assert_signal_emit_count(p, "rebuilt", 1)
	assert_true(p.is_built)
	assert_eq(p.body.get_child_count(), 2, "invisible, excluded and low meshes leave no stale colliders")
	assert_same(p.body.get_child(0).shape, office, "identical local triangles retain their cooked shape")
	assert_null(bench.get_ref(), "the previous workbench is released with the old yard")
	for i: int in 2:
		var cs: CollisionShape3D = p.body.get_child(i)
		var mi: MeshInstance3D = p.content.get_child(i)
		assert_true(cs.global_transform.is_equal_approx(mi.global_transform))
		assert_eq((cs.shape as ConcavePolygonShape3D).get_faces(), mi.mesh.get_faces(),
			"the live collision matches the rebuilt geometry")
	await get_tree().physics_frame
	var space := p.get_world_3d().direct_space_state
	for at: Vector3 in [Vector3(0, 3, 0), Vector3(0, 3, 7), Vector3(12.5, 3, 0)]:
		var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 5.0, 1)
		assert_eq(space.intersect_ray(ray).get("collider"), null if at.x == 0 and at.z == 0 else p.body,
			"the old route clears and both new footprints stop a ground ray")
	p.set_stage(3)
	assert_not_same(p.body.get_child(0).shape, office, "bounds alone cannot identify an unchanged mesh")
	var other := SitePrefab.new()
	other.planet_id = "ochre"
	other.builder = _workyard
	other.stage = 2
	add_child_autofree(other)
	other.build()
	assert_not_same(other.body.get_child(0).shape, office, "a later world owns its own collision")


func test_depot_arrival_keeps_lumi_and_follow_camera_clear() -> void:
	var definition := SiteBuilders.find("ochre", "hub_base")
	var pad := SitePrefab.default_pad(float(definition.get("clear_core_m", 12.0)))
	var step := SitePrefab.yard_for(definition) * (pad + HubHop.STEP_OFF)
	for variant: String in ["bench", "mirrors", "slag", ""]:
		for stage: int in [1, 2, 5]:
			var root := Node3D.new()
			add_child(root)
			var site := OchreSites.build("hub_base", root, stage, float(stage == 5), {"hub": {"variant": variant}})
			var blocked: Array[String] = []
			for mi: MeshInstance3D in site.find_children("*", "MeshInstance3D", true, false):
				if not mi.mesh:
					continue
				var foot := mi.to_local(step + Vector3.UP * 0.35)
				var eye := mi.to_local(step + Vector3.UP * 1.45)
				var lens := mi.to_local(step + Vector3(0, 3, 5))
				var bounds := mi.get_aabb()
				if not bounds.intersects_segment(foot, eye) and not bounds.intersects_segment(eye, lens):
					continue
				var mesh := mi.mesh.generate_triangle_mesh()
				if mesh and (not mesh.intersect_segment(foot, eye).is_empty() or not mesh.intersect_segment(eye, lens).is_empty()):
					blocked.append(str(mi.name))
			assert_eq(blocked, [] as Array[String], "%s stage %d arrival" % [variant, stage])
			root.free()


func test_slag_slopes_share_one_indexed_surface_and_settle_after_restoration() -> void:
	var ruined_height := 0.0
	for stage: int in [1, 5]:
		var site := Node3D.new()
		add_child_autofree(site)
		var rng := RandomNumberGenerator.new()
		rng.seed = 47
		var previous := OchreSites._avoid.size()
		OchreHubs.slag_heaps(site, stage, rng)
		OchreSites._avoid.resize(previous)
		assert_eq(site.get_child_count(), 1)
		var mesh := (site.get_child(0) as MeshInstance3D).mesh
		assert_eq(mesh.get_surface_count(), 1)
		var data := mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		assert_lt(vertices.size(), 4100)
		assert_gt(indices.size(), vertices.size())
		assert_lte(indices.size(), 24000)
		var lowest_up := 1.0
		for normal: Vector3 in data[Mesh.ARRAY_NORMAL]:
			lowest_up = minf(lowest_up, normal.y)
		assert_gt(lowest_up, 0.0, "all open slopes face the sky")
		var bounds := mesh.get_aabb()
		assert_lt(bounds.position.y, 0.0, "skirts reach below the yard")
		if stage == 1:
			ruined_height = bounds.end.y
		else:
			assert_lt(bounds.end.y, ruined_height)


func test_tailings_have_no_open_seams_and_fit_field_budget() -> void:
	for id: String in ["ochre_tailings", "ochre_tailings_b"]:
		var mesh: Mesh = OchreProps.junk_meshes()[id]
		var faces := mesh.get_faces()
		assert_lte(faces.size(), 320 * 3, id)
		# Every edge of a closed rock has a reverse edge on its neighbour.
		var unmatched := {}
		for t: int in range(0, faces.size(), 3):
			for i: int in 3:
				var a := faces[t + i]
				var b := faces[t + (i + 1) % 3]
				if not unmatched.erase([b, a]):
					unmatched[[a, b]] = true
		assert_eq(unmatched.size(), 0, id)


func test_field_cases_have_a_real_cavity_and_stay_within_lite_budget() -> void:
	var junk := OchreProps.junk_meshes()
	for id: String in ["ochre_crate_open", "ochre_crate", "ochre_ore_sack"]:
		var mesh: Mesh = junk[id]
		assert_eq(mesh.get_surface_count(), 1, id)
		assert_lte(mesh.get_faces().size(), 320 * 3, id)
		assert_almost_eq(mesh.get_aabb().position.y, 0.0, 0.001, id)
		if id == "ochre_ore_sack":
			continue
		var triangles := mesh.generate_triangle_mesh()
		var hit := triangles.intersect_segment(Vector3.UP * 1.5, Vector3.ZERO)
		assert_true(hit.has("position"), id)
		if hit.has("position"):
			var height := (hit.position as Vector3).y
			if id == "ochre_crate_open":
				assert_lt(height, 0.1, "the opening reaches the floor of the case")
			else:
				assert_gt(height, 0.61, "the closed lid covers the opening")


func test_base_sand_covers_the_globes_ground() -> void:
	# The globe is level at 0 under a base. Sand at or under that lets it show through in patches.
	for h: Dictionary in [{"id": "hub_base", "r": 46.0}, {"id": "toppled_excavator", "r": 48.0}, {"id": "oasis", "r": 40.0}]:
		var root := Node3D.new()
		add_child_autofree(root)
		OchreSites.build(str(h["id"]), root, 1, 0.0)
		var low: float = INF
		for i: int in 40:
			for k: int in 1 + i:
				var p: Vector2 = Vector2.from_angle(TAU * k / (1 + i) + 0.01) * (float(h["r"]) * 0.8 * i / 39.0)
				low = minf(low, OchreSites.ground_y(p.x, p.y))
		assert_gt(low, 0.008, "%s: the sand stays above the globe's own ground" % h["id"])


func test_terrace_stones_stay_inside_the_wall_walks_were_tested_on() -> void:
	for stage: int in [1, 3]:
		for i: int in 12:
			var b := OchreProps.Batch.new()
			OchreSites._terrace_wall(b, Transform3D.IDENTITY, 3.0, 1.7, 2, stage, i)
			var root := Node3D.new()
			add_child_autofree(root)
			var box: AABB = b.flush(root)[0].mesh.get_aabb()
			assert_lt(maxf(-box.position.z, box.end.z), 0.35, "no block sticks out into the path")
			assert_lt(maxf(-box.position.x, box.end.x), 1.53, "no block reaches into a gate")
			assert_lt(box.end.y, 1.71, "no higher than the wall")
