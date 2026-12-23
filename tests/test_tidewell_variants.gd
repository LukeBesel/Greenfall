extends GutTest
## [tw-sites] Tidewell's twelve bases: data/planets.json hubs[].variant reaches TideSite and makes
## each base its own place (TideSiteLooks), in every stage, with the yard left empty for the player.


func _hubs() -> Array:
	return TidewellEnv.entry().get("hubs", [])


func _place(hub: Dictionary, stage: int = 0, restore: float = 0.0) -> TideSite:
	var root := Node3D.new()
	add_child_autofree(root)
	root.position = Vector3(300, 20, -150)
	return TideSite.place(str(hub["prefab"]), root, stage, restore, {"hub": hub})


func test_every_variant_in_the_data_is_known_and_matches_its_prefab() -> void:
	var seen: Dictionary = {}
	for hub: Dictionary in _hubs():
		var v: String = str(hub.get("variant", ""))
		var key: String = "%s/%s" % [hub["prefab"], v]
		assert_false(seen.has(key), "%s is the only %s" % [hub["id"], key])
		seen[key] = true
		if v != "":
			assert_true(TideSiteLooks.LOOKS.has(v), "variant %s has a look" % v)
			assert_eq(str(TideSiteLooks.LOOKS[v]["prefab"]), str(hub["prefab"]), "variant %s dresses %s" % [v, hub["prefab"]])
	assert_eq(seen.size(), 12, "twelve bases, twelve looks")


const PARTS: Dictionary = {"home": "SaltWorks", "hill": "PimsHill", "quay": "Quay", "ferry": "Ferry", "pier": "SunkPier", "far": "FarRig", "kelp": "KelpFarm", "rocks": "TernRocks"}


func test_each_base_builds_its_own_look_in_every_stage() -> void:
	for hub: Dictionary in _hubs():
		var s: TideSite = _place(hub)
		var v: String = str(hub.get("variant", ""))
		assert_eq(s.variant, v, "%s reads its variant" % hub["id"])
		assert_not_null(s.get_node_or_null("Always/NameBoard"), "%s has its name board" % hub["id"])
		var label: Label3D = s.get_node_or_null("Always/NameBoardText1") as Label3D
		assert_not_null(label, "%s has its name on the board" % hub["id"])
		if label:
			assert_eq(label.text, tr(str(hub["name"])).to_upper())
		if v != "":
			var part: String = PARTS[v]
			assert_not_null(s.get_node_or_null("Always/" + part), "%s: %s stands in every stage" % [v, part])
			for g: String in ["Ruin", "Green", "Future"]:
				assert_not_null(s.get_node_or_null("%s/%s%s" % [g, part, g]), "%s has its own %s dressing" % [v, g.to_lower()])
		for st: int in 3:
			s.set_state(st, st * 0.5)
			assert_eq((s._groups["ruin"] as Node3D).visible, st == 0)
			assert_eq((s._groups["green"] as Node3D).visible, st >= 1)
			assert_eq((s._groups["future"] as Node3D).visible, st == 2)


func test_a_variant_costs_a_handful_of_draws() -> void:
	for hub: Dictionary in _hubs():
		if str(hub.get("variant", "")) == "":
			continue
		var plain: TideSite = _place({"prefab": hub["prefab"], "name": hub["name"]})
		var own: TideSite = _place(hub)
		var extra: int = own.find_children("*", "GeometryInstance3D", true, false).size() - plain.find_children("*", "GeometryInstance3D", true, false).size()
		assert_lt(extra, 16, "%s adds %d drawn nodes over its prefab" % [hub["variant"], extra])


func test_prefabs_place_no_machines() -> void:
	# The player builds every bin, bench and bay: a prefab is scenery, colliders and lamps only.
	for hub: Dictionary in _hubs():
		var s: TideSite = _place(hub, 1, 1.0)
		for n: Node in s.find_children("*", "", true, false):
			if n is HubLandmarkNode:  # the base's landmark (shared code): woken, not built
				continue
			assert_null(n.get_script(), "%s: %s is plain scenery" % [hub["id"], n.name])
			assert_false(n is Area3D, "%s: %s offers nothing to press E on" % [hub["id"], n.name])
			assert_false(n.is_in_group("interactable") or n.is_in_group("stations"), "%s: %s is no station" % [hub["id"], n.name])


func test_stilt_yards_stand_dry_inside_their_bund() -> void:
	for hub: Dictionary in _hubs():
		if str(hub["prefab"]) != "hub_stilts":
			continue
		var s: TideSite = _place(hub)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var id: String = str(hub["id"])
		# No sea over the yard, no land poking through it.
		var faces: PackedVector3Array = s.ocean.mesh.get_faces()
		var wet: int = 0
		for i: int in range(0, faces.size(), 3):
			var c: Vector3 = (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
			if TideSiteLooks.pan_d(s.land, c.x, c.z) < -0.5:
				wet += 1
		assert_eq(wet, 0, id + ": the sea is cut away over the yard")
		var islet: MeshInstance3D = s.get_node("Always/Islet")
		var high: int = 0
		for v: Vector3 in islet.mesh.get_faces():
			if TideSiteLooks.pan_d(s.land, v.x, v.z) < -1.5 and v.y > -0.2:
				high += 1
		assert_eq(high, 0, id + ": the yard is the planet's own ground")
		# The bund stands over the water all the way round, and is ground Lumi can cross.
		var c2: Vector2 = s.land["c"]
		var space: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
		var low: float = INF
		var missed: int = 0
		for k: int in 72:
			var dir := Vector2(cos(TAU * k / 72.0), sin(TAU * k / 72.0))
			var p := Vector2.ZERO
			for step: int in 400:  # walk out to the crest
				p = c2 + dir * step * 0.1
				if TideSiteLooks.pan_d(s.land, p.x, p.y) >= 1.6:
					break
			var h: float = s.bed_at(p.x, p.y).x
			low = minf(low, h)
			var at: Vector3 = s.global_transform * Vector3(p.x, 0, p.y)
			at.y = s.global_position.y + h + 0.3  # from under any deck that stands over the bund
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 2.0, PhysLayers.WORLD))
			if hit.is_empty() or absf((hit.position as Vector3).y - s.global_position.y - h) > 0.3:
				missed += 1
		assert_gt(low, TidewellEnv.SEA_Y + 0.15, id + ": the bund's crest clears the swell")
		assert_lt(low, SiteReach.STEP_UP_M, id + ": Lumi steps over the bund")
		assert_eq(missed, 0, id + ": the bund is solid ground all the way round")
		# The yard's pad is free of the prefab's colliders: every machine spot is the player's.
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(21.0, 1.6, 16.0)  # the pad south of the berth's ramp
		q.shape = box
		q.collision_mask = PhysLayers.SOLID
		q.transform = Transform3D(Basis(), s.global_transform * Vector3(0, 1.0, 2.5))
		var hits: Array[Dictionary] = space.intersect_shape(q, 8)
		assert_eq(hits.size(), 0, id + ": nothing of the prefab stands on the yard pad" + ("" if hits.is_empty() else " (at %s)" % str(s.to_local((hits[0]["collider"] as Node3D).global_position).snapped(Vector3.ONE * 0.1))))


func test_pims_hill_can_be_climbed() -> void:
	var hub: Dictionary = _hubs().filter(func(h: Dictionary) -> bool: return str(h.get("variant", "")) == "hill")[0]
	var s: TideSite = _place(hub)
	var dn: Array = s.land["dunes"][0]
	var top: float = s.bed_at(float(dn[0]), float(dn[1])).x
	assert_gt(top, 4.5, "a hill worth the view")
	# Along the path from the bund to the top no step is steeper than Lumi's motor climbs.
	var steepest: float = 0.0
	var prev: float = s.bed_at(float(dn[0]) - float(dn[2]), float(dn[1]) + 1.0).x
	for k: int in range(1, 61):
		var x: float = float(dn[0]) - float(dn[2]) * (1.0 - k / 60.0)
		var h: float = s.bed_at(x, float(dn[1]) + 1.0).x
		steepest = maxf(steepest, absf(h - prev) / (float(dn[2]) / 60.0))
		prev = h
	assert_lt(rad_to_deg(atan(steepest)), 40.0, "the path's slope")


func test_far_rig_wears_its_own_paint_and_number() -> void:
	var far: Dictionary = _hubs().filter(func(h: Dictionary) -> bool: return str(h.get("variant", "")) == "far")[0]
	var s: TideSite = _place(far)
	assert_eq(TideSiteLooks.rig_number(s), 2)
	assert_ne(TideProps.m(s, "hull"), TideProps.KEYS["hull"], "oxide red, not the Ledger's navy")
	var corran: TideSite = _place(_hubs()[2])
	assert_eq(TideProps.m(corran, "hull"), TideProps.KEYS["hull"])


func test_tern_rocks_keeps_berth_core_and_landmark_water_clear() -> void:
	var berth: Vector3 = TideSite.BERTHS["buoy_field"][0]
	for sk: Array in TideSiteLooks.SKERRIES:
		var p := Vector2(float(sk[0]), float(sk[1]))
		var r: float = sk[2]
		assert_gt(p.length() - r, 12.0, "skerry clear of the yard core")
		assert_gt(p.distance_to(Vector2(berth.x, berth.z)) - r, 14.0, "skerry clear of the berth and its ramps")
		assert_gt(p.distance_to(Vector2(4, 30)) - r, 10.5, "skerry clear of the landmark's mooring")
		assert_lt(p.length() + r, 40.0, "skerry inside the site")


func test_kelp_shallows_has_no_coral_and_coral_reach_keeps_it() -> void:
	var kelp: TideSite = _place(_hubs()[8])
	var coral: TideSite = _place(_hubs()[4])
	assert_true((kelp.get_node("Always/KelpFarm") as Node).has_meta("no_collide"), "lines and floats never wall the pilot in")
	assert_gt(coral.find_children("Kit_*", "MeshInstance3D", true, false).size(), kelp.find_children("Kit_*", "MeshInstance3D", true, false).size())


## A blossom tree stood in a salt pan and grass in the surf once the land round a base had greened.
func test_wild_plants_keep_out_of_a_bases_sea_and_salt_pans() -> void:
	var home := _place(_hubs()[0])
	assert_true(home.grows_at(Vector3(-4, 0, 4)), "the dry yard")
	assert_false(home.grows_at(Vector3(28.2, 0, -4.6)), "a salt pan")
	assert_false(home.grows_at(Vector3(-36, 0, 30)), "the sea")
	assert_true(home.grows_at(Vector3(0, 0, home.radius + 5.0)), "the planet's own land")
	var quay := _place(_hubs()[1])
	assert_false(quay.grows_at(Vector3(20, 0, 20)), "a quay has only water round it")


func test_the_museums_ground_at_home_is_free_and_low() -> void:
	var s: TideSite = _place(_hubs()[0])
	var hall: Rect2 = Museum.ground("tidewell")
	var raise: float = float(Museum.setting("raise", 0.0, "tidewell"))
	var top: float = -INF
	for ix: int in 21:
		for iz: int in 21:
			var x: float = lerpf(hall.position.x, hall.end.x, ix / 20.0)
			var z: float = lerpf(hall.position.y, hall.end.y, iz / 20.0)
			top = maxf(top, TideSiteLooks.bed(s, x, z).x)
	gut.p("museum ground %s, highest sand %.2f m, floor %.2f m" % [hall, top, raise])
	assert_lt(top, raise, "the bund stays under the hall's floor")
	var rng := RandomNumberGenerator.new()
	for k: int in 200:
		var p: Vector3 = TideSiteLooks.shore_spot(s, rng, 2.0, 13.0, -0.9, 1.6)
		assert_false(p != Vector3.INF and hall.has_point(Vector2(p.x, p.z)), "no shore prop in the hall: %s" % p)
