extends GutTest
## [planet-tidewell] Tidewell environment: sea / land hexes, trash rafts keep the junk economy,
## the env builds headless on a small fake district, and its stages follow restoration.

class FakeWorld:
	extends Node3D
	var field: HexField
	var view: FieldView
	var water: Node3D
	var hub: Node = null
	var sky_director: Node = null
	var patch: Node3D = null
	var fleet: Node = null


func _kind() -> Dictionary:
	return (Economy.read_json("res://data/planets.json") as Dictionary).get("tidewell", {})


func _types() -> Array:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	return types


func _field(seed_v: int = 4471) -> HexField:
	var k: Dictionary = _kind()
	TidewellEnv.prepare(k)
	var f := HexField.new(4, 10.0, seed_v, CityLayout.new(seed_v, 150.0, true))
	f.biome = "tidewell"
	f.biome_set = Economy.biome_set("tidewell")
	f.float_mult = 1.0
	f.water_ids = TidewellEnv.field_water(f, k)
	f.generate(_types(), Vector2i(20, 30))
	return f


func test_registered_in_planets_json() -> void:
	var k: Dictionary = _kind()
	assert_eq(str(k.get("world_type", "")), "ocean_world")
	assert_true(ResourceLoader.exists(str(k.get("env", ""))))
	for key: String in ["sky", "fog", "sun", "ambient", "palette", "junk_tint", "music_mood", "district"]:
		assert_true(k.has(key), "planets.json tidewell has " + key)


func test_mostly_ocean_with_islands() -> void:
	var f: HexField = _field()
	var water: int = 0
	var land: int = 0
	for id: int in f.hex_count():
		if f.hex_hub[id] != 0:
			continue
		if f.is_water(id):
			water += 1
		else:
			land += 1
	assert_gt(water, land * 3, "mostly water (%d water, %d land)" % [water, land])
	assert_gt(land, 4, "some dry hexes for planting")
	# Deterministic per seed.
	assert_eq(TidewellEnv.land_hexes(4, 4471), TidewellEnv.land_hexes(4, 4471))


func test_rafts_keep_volumes_and_slots() -> void:
	var f: HexField = _field()
	var vol_before: float = 0.0
	for pid: int in f.piece_count():
		vol_before += f.piece_vol[pid]
	var n: int = f.piece_count()
	TidewellEnv.post_generate(f, _kind())
	var vol_after: float = 0.0
	var moved_out: int = 0
	for pid: int in f.piece_count():
		vol_after += f.piece_vol[pid]
		if f.is_water(f.piece_hex[pid]) and f.hex_at(f.piece_pos[pid]) != f.piece_hex[pid]:
			moved_out += 1
	assert_eq(f.piece_count(), n)
	assert_almost_eq(vol_after, vol_before, 0.001)
	assert_eq(moved_out, 0, "raft pieces stay in their own hex")


func test_env_applies_headless_and_stages() -> void:
	var w := FakeWorld.new()
	add_child_autofree(w)
	w.field = _field()
	TidewellEnv.post_generate(w.field, _kind())
	w.view = FieldView.new()
	w.view.skip_horizon = true  # as the slice does for frontier-style districts
	w.add_child(w.view)
	w.view.setup(w.field)
	w.water = Node3D.new()
	w.add_child(w.water)
	var env: TidewellEnv = TidewellEnv.apply(w, w.field, _kind())
	assert_not_null(env.ocean, "ocean built")
	assert_eq(env.stage, 0, "starts ruined")
	assert_true((env._groups["ruin"] as Node3D).visible)
	assert_false((env._groups["future"] as Node3D).visible)
	# A deep sea offshore, dry land on the islands.
	var deep: float = env.bed_at(900.0, 0.0).x if env.islands.is_empty() else 0.0
	assert_lt(env.bed_at(0.0, env._field_edge + 120.0).x, 1.0)
	assert_lt(deep, 0.5)
	var isle: Dictionary = {}
	for i: Dictionary in env.islands:
		if str(i["kind"]) == "isle":
			isle = i
			break
	assert_false(isle.is_empty())
	assert_gt(env.bed_at((isle["c"] as Vector2).x, (isle["c"] as Vector2).y).x, HexField.WATER_Y)
	# Base level drives the stages.
	env.level = 3
	env._refresh(false)
	assert_eq(env.stage, 1)
	assert_true((env._groups["green"] as Node3D).visible)
	env.level = 5
	env._refresh(false)
	assert_eq(env.stage, 2)
	assert_true((env._groups["future"] as Node3D).visible)
	assert_false((env._groups["ruin"] as Node3D).visible)


func test_grade_blend() -> void:
	var g: Dictionary = TidewellEnv._blend_grade({"fog": [0.0, 0.0, 0.0], "fog_amt": 0.0}, {"fog": [1.0, 1.0, 1.0], "fog_amt": 1.0}, 0.5)
	assert_almost_eq(float(g["fog_amt"]), 0.5, 0.001)
	assert_almost_eq(float((g["fog"] as Array)[1]), 0.5, 0.001)


func test_suns_fallback() -> void:
	var s: Dictionary = BinarySun.suns_for("tidewell")
	assert_true(s.has("a") and s.has("b"))
	assert_gt(float(s["a"]["energy"]), float(s["b"]["energy"]), "the companion is the dimmer star")
	assert_gt(float(s["a"]["size"]), float(s["b"]["size"]))


func test_site_prefabs_build_and_restage() -> void:
	var reg: Dictionary = _kind().get("sites", {})
	for id: String in TideSite.SITES:
		assert_true(reg.has(id), "registry lists " + id)
		var root := Node3D.new()
		add_child_autofree(root)
		root.position = Vector3(500, 30, -200)  # anywhere: sites are local
		var s: TideSite = TideSite.place(id, root, 0, 0.0)
		assert_not_null(s.ocean, id + " has its sea patch")
		assert_true((s._groups["ruin"] as Node3D).visible)
		var live: int = 0
		for mmi: MultiMeshInstance3D in s._junk:
			live += mmi.multimesh.visible_instance_count
		assert_gt(live, 50, id + " is trashed when ruined")
		s.set_state(2, 1.0)
		assert_true((s._groups["future"] as Node3D).visible)
		var left: int = 0
		for mmi: MultiMeshInstance3D in s._junk:
			left += mmi.multimesh.visible_instance_count
		assert_eq(left, 0, id + " junk gone when restored")


func test_reef_pilot_can_leave_the_pad_and_walk_to_the_depot() -> void:
	# Each reef uses a different coral layout. Build the real collision meshes,
	# including the one that used to lift Lumi 64 cm at Kelp Shallows.
	for hub: int in [4, 8]:
		var root := SitePrefab.new()
		add_child_autofree(root)
		root.position = Vector3(200.0 * hub, 30.0, -200.0)
		root.planet_id = "tidewell"
		root.site_id = SiteBuilders.site_for_hub("tidewell", hub)
		var seed_v := int(GlobeSpec.of("tidewell").get("seed", 4471))
		assert_true(SiteBuilders.configure(root, {"hub_index": hub, "seed": seed_v}))
		await root.build()
		await get_tree().physics_frame
		await get_tree().physics_frame
		var space := root.get_world_3d().direct_space_state
		var step := root.anchor_xf("rocket_pad") * Vector3(4.5, 0, 3.0)
		var depot := root.anchor_xf("depot").origin
		var ray := PhysicsRayQueryParameters3D.create(step + Vector3.UP * SiteReach.FLOOR_UP_M, step, PhysLayers.WORLD)
		assert_true(space.intersect_ray(ray).is_empty(), "hub %d has a level exit" % hub)
		var lane := BoxShape3D.new()
		lane.size = SiteReach.BOX + Vector3.BACK * step.distance_to(depot)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = lane
		q.collision_mask = PhysLayers.SOLID
		q.transform = Transform3D(Basis.looking_at(depot - step), (step + depot) * 0.5 + Vector3.UP * SiteReach.BOX_Y)
		assert_true(space.intersect_shape(q, 1).is_empty(), "hub %d leaves the depot route clear" % hub)


func test_rocket_berths_support_the_gear_and_the_way_out() -> void:
	var x := 240.0
	for id: String in ["hub_raft", "hub_stilts", "wreck", "buoy_field"]:
		var root := Node3D.new()
		add_child_autofree(root)
		root.position = Vector3(x, 30.0, -200.0)
		x += 180.0
		var site := TideSite.place(id, root)
		var info: Array = site.anchors().get("rocket_pad", [])
		assert_eq(info.size(), 2, id + " has a designated berth")
		if info.is_empty():
			continue
		await get_tree().physics_frame
		await get_tree().physics_frame
		var space: PhysicsDirectSpaceState3D = site.get_world_3d().direct_space_state
		var pad := site.global_transform * Transform3D(Basis(Vector3.UP, info[1]), info[0])
		# The floats and cleats have no collider. Check the rendered
		# planks where the long nose gear rests and Lumi walks out.
		var berth := site.get_node("Always/RocketBerth") as MeshInstance3D
		var to_pad := pad.affine_inverse() * berth.global_transform
		var top := -INF
		for surface: int in berth.mesh.get_surface_count():
			var vertices: PackedVector3Array = berth.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for v: Vector3 in vertices:
				var local := to_pad * v
				if absf(local.x) < 1.6 and local.z > 3.5 and local.z < 7.0:
					top = maxf(top, local.y)
		assert_almost_eq(top, 0.0, 0.04, id + " no pontoon or cleat through the gear or ramp")
		# Probe the center, the four corners, and the actual climb-out.
		for at: Vector3 in [Vector3.ZERO, Vector3(-5, 0, -5), Vector3(5, 0, -5), Vector3(5, 0, 5), Vector3(-5, 0, 5), Vector3(4.5, 0, 3)]:
			var p: Vector3 = pad * at
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 40.0, p + Vector3.DOWN * 2.0, PhysLayers.SOLID)
			var hit := space.intersect_ray(q)
			assert_false(hit.is_empty(), id + " has a solid deck")
			if not hit.is_empty():
				assert_almost_eq((hit.position as Vector3).y, p.y, 0.03, id + " has clear sky above the deck")
		# The path off the deck can be stepped both ways without a jump.
		var last := pad.origin.y
		for i in 10:
			var p: Vector3 = pad * Vector3(0, 0, 6.0 + 0.5 * i)
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN * 2.0, PhysLayers.WORLD)
			var hit := space.intersect_ray(q)
			assert_false(hit.is_empty(), id + " has a continuous exit")
			if not hit.is_empty():
				var y := (hit.position as Vector3).y
				assert_lt(absf(y - last), SiteReach.STEP_UP_M, id + " no cliff at the seam")
				last = y
		if id != "hub_raft":
			assert_lt(last - site.global_position.y, SiteReach.STEP_UP_M, id + " can be boarded again")
		var sides: Array[float] = []
		if id in ["hub_stilts", "wreck", "buoy_field"]:
			sides.append(0.0)
		if id == "buoy_field":
			sides.append_array([PI, PI * 0.5])
		for angle in sides:
			var ramp := pad * Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO)
			for lane: float in [-3.0, 0.0, 3.0]:
				last = pad.origin.y
				for i in 10:
					var p: Vector3 = ramp * Vector3(6.0 + 0.5 * i, 0, lane)
					var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN * 2.0, PhysLayers.WORLD)
					var hit := space.intersect_ray(q)
					assert_false(hit.is_empty(), id + " continuous side approach")
					if not hit.is_empty():
						var y := (hit.position as Vector3).y
						assert_lt(absf(y - last), SiteReach.STEP_UP_M, id + " no cliff on side approach")
						last = y
				assert_lt(last - site.global_position.y, SiteReach.STEP_UP_M, "side ramp reaches water")
		if id == "hub_raft":
			var raft := site.global_transform * Transform3D(Basis(Vector3.UP, 0.3), Vector3.ZERO)
			for foot: Vector3 in [Vector3(-14, 0, 7.5), Vector3(1.5, 0, -21), Vector3(-8.65, 0, -7)]:
				last = pad.origin.y
				for i in 10:
					var p := raft * (foot + Vector3(0, 1, signf(foot.z) * (i * 0.45 - 0.4)))
					var probe := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 2.0, PhysLayers.WORLD)
					var hit := space.intersect_ray(probe)
					assert_false(hit.is_empty(), "no gap between the raft and the water at " + str(foot))
					if not hit.is_empty():
						var y := (hit.position as Vector3).y
						assert_lt(absf(y - last), SiteReach.STEP_UP_M, "walkable ramp seam")
						last = y
				assert_lt(last - site.global_position.y, SiteReach.STEP_UP_M, "ramp reaches water")
