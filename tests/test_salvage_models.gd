extends GutTest
## Every deck find is a single harvestable object, including tiny fittings.
const Quay := preload("res://planet/sites/quay_salvage.gd")
const Models := preload("res://art/salvage_models.gd")


func test_deck_and_lods_are_grounded_indexed_and_batched() -> void:
	var field := {}
	for look: String in JunkLooks.all_looks():
		var item: String = JunkLooks.spec(look).get("mesh", "")
		if Models.ITEMS.has(item):
			assert_true(JunkLooks.is_flat(look), "the upright silhouette survives the host's rolled pose")
			assert_same(JunkLooks.look_mesh(look, 0).surface_get_material(0), JunkLooks.kit_item(item, 0).surface_get_material(0))
			field[item] = true
	var material: ShaderMaterial
	for item: String in Models.ITEMS:
		assert_true(field.has(item), item + " reaches the wider streets")
		var deck := JunkLooks.kit_item(item, 0)
		assert_same(deck, JunkLooks.kit_item(item, 0))
		assert_lt(JunkLod._tris(deck), 3100, item + " deck detail")
		assert_lt(JunkLod._tris(JunkLooks.kit_mesh(item, 0)), 360, item + " Low budget")
		assert_lt(JunkLod._tris(JunkLooks.kit_mesh(item, 1)), 95, item + " distant batch")
		if material == null:
			material = deck.surface_get_material(0) as ShaderMaterial
		for model: Mesh in [deck, JunkLooks.kit_mesh(item, 0), JunkLooks.kit_mesh(item, 1)]:
			assert_eq(model.get_surface_count(), 1)
			assert_same(model.surface_get_material(0), material)
			assert_almost_eq(model.get_aabb().position.y, 0.0, 0.004, item + " planted")
			var arrays := model.surface_get_arrays(0)
			var count: int = arrays[Mesh.ARRAY_VERTEX].size()
			assert_eq(arrays[Mesh.ARRAY_COLOR].size(), count)
			assert_eq(arrays[Mesh.ARRAY_TEX_UV].size(), count)
			assert_eq(arrays[Mesh.ARRAY_TEX_UV2].size(), count)
			var last := 0
			for idx: int in arrays[Mesh.ARRAY_INDEX]:
				last = maxi(last, idx)
			assert_lt(last, count, item)
	assert_true(material.get_shader_parameter("transfers") is Texture2D)
	assert_true(material.get_shader_parameter("patina") is Texture2D)


func test_all_finds_still_sweep_once_retain_their_values_and_stay_gone_on_reload() -> void:
	var old_flags := GameState.flags
	GameState.flags = old_flags.duplicate()
	GameState.flags.erase(Quay.SWEPT)
	var deck := Quay.new()
	add_child_autofree(deck)
	var board := OutpostPad.deck_material()
	assert_same(board.get_shader_parameter("salvage_contact"), deck._shade)
	var shade_before := deck._ink.duplicate()
	assert_eq(shade_before.size(), 256 * 256)
	assert_gt(shade_before.count(0), shade_before.size() / 2)
	var found := {}
	var saved := []
	for id: int in Quay.SCRAPS.size():
		var row: Array = Quay.SCRAPS[id]
		var name_id: String = row[0]
		if not Models.ITEMS.has(name_id):
			continue
		found[name_id] = true
		if name_id == "wave_radio":
			continue  # it stays and plays (tests/test_landing_radio.gd)
		var point := Vector3(row[1], Quay.DECK, row[2])
		var payload: Dictionary = deck.take_near(point, Vector3.FORWARD, 0.13, 0.13)
		assert_false(payload.is_empty(), name_id)
		if payload.is_empty():
			continue
		assert_same(payload["mesh"], JunkLooks.kit_item(name_id, 0))
		assert_false(deck._pieces.has(id), "all the fittings leave with one scoop")
		assert_true(deck.take_near(point, Vector3.FORWARD, 0.13, 0.13).is_empty())
		var original: Array = deck._salvage[Quay.SALVAGE_MODELS[name_id]]
		assert_eq(payload["type"], original[0])
		assert_eq(payload["volume"], original[1])
		assert_false(GameState.flags.get(Quay.SWEPT, {}).has(str(id)), "reserve first")
		payload["on_arrival"].call()
		saved.append(id)
	assert_eq(found.size(), Models.ITEMS.size())
	assert_ne(deck._ink.count(0), shade_before.count(0))
	var restored := Quay.new()
	add_child_autofree(restored)
	GameState.flags = old_flags
	for id: int in saved:
		assert_false(restored._pieces.has(id), str(id) + " stays collected")
	assert_eq(restored._pieces.size(), Quay.SCRAPS.size() - saved.size() - 1, "the radio is not a scrap")
	assert_eq(restored._ink, deck._ink, "removal and load retain the exact same overlapping footprints")
	assert_same(board.get_shader_parameter("salvage_contact"), restored._shade)
	restored.hide()
	assert_ne(board.get_shader_parameter("salvage_contact"), restored._shade)
	restored.show()
	assert_same(board.get_shader_parameter("salvage_contact"), restored._shade)


func test_quay_can_clears_the_monitor_and_crate_shade_leaves_with_the_pickup() -> void:
	# Keep the monitor cluster and one isolated crate in a partially swept yard.
	var remaining := [27, 29, 30, 31, 35]
	var swept := {}
	for id: int in Quay.SCRAPS.size():
		if not remaining.has(id):
			swept[str(id)] = true
	var old_flags := GameState.flags
	GameState.flags = old_flags.duplicate()
	GameState.flags[Quay.SWEPT] = swept
	var deck := Quay.new()
	add_child_autofree(deck)
	GameState.flags = old_flags
	var can: Array = deck._pieces[30]
	var can_box := (can[0] as MultiMesh).mesh.get_aabb()
	for id: int in [27, 29, 31]:
		var neighbour: Array = deck._pieces[id]
		var space := (neighbour[2] as Transform3D).affine_inverse() * (can[2] as Transform3D)
		var bounds := (neighbour[0] as MultiMesh).mesh.get_aabb()
		assert_false(bounds.intersects(space * can_box), "can clears " + str(Quay.SCRAPS[id][0]))
	# Sample beside each rail in the actual rotated footprint.
	var crate: Array = deck._pieces[35]
	var box := (crate[0] as MultiMesh).mesh.get_aabb()
	for side: float in [-1.0, 1.0]:
		var edge := (crate[2] as Transform3D) * (box.get_center() + Vector3.RIGHT * box.size.x * side * 0.5)
		var px := Vector2i(Vector2(edge.x, edge.z) * Quay.PX_PER_M + Vector2.ONE * (Quay.SHADE_RES * 0.5))
		assert_gt(deck._ink[px.y * Quay.SHADE_RES + px.x], 90, "shade reaches the crate rail")
	for id: int in remaining:
		var point := (deck._pieces[id][2] as Transform3D).origin
		assert_false(deck.take_near(point, Vector3.FORWARD, 0.13, 0.13).is_empty())
	assert_eq(deck._ink.count(0), deck._ink.size(), "no residual shade after pickup")


class AimYard extends Node:
	var field := HexField.new()
	var view: Node = self
	func piece_mesh(_pid: int) -> Mesh:
		return null
	func piece_transform(pid: int) -> Transform3D:
		return Transform3D(Basis.IDENTITY, field.piece_pos[pid])


func test_first_sweep_reaches_the_music_pair_and_preserves_the_pod_exit() -> void:
	var old_flags := GameState.flags
	GameState.flags = old_flags.duplicate()
	GameState.flags.erase(Quay.SWEPT)
	var deck := Quay.new()
	add_child_autofree(deck)
	GameState.flags = old_flags
	var site := VerdanceSite.new()
	autofree(site)
	site.site_id = "start_yard"
	var anchors := site.anchors()
	var film := Intro.new()
	autofree(film)
	film._table = Economy.read_json(Intro.TABLE_PATH)
	film.yard_fn = func(key: String) -> Variant: return anchors[key][0]
	film.site_xf = Intro.site_for_anchor(Transform3D(Basis.IDENTITY, anchors["pod"][0]))
	# SliceOrbit turns the site and CrashSite turns the capsule within it.
	var pod := Node3D.new()
	add_child_autofree(pod)
	pod.basis = Basis(Vector3.UP, Intro.POD_YAW) * Basis.from_euler(Vector3(CrashSite.LEAN.x, Intro.POD_YAW, CrashSite.LEAN.z))
	film._pod = pod
	film._measure_pod()
	var door := film._w(film._door_spot())
	var stop := film._w(film._end_spot())
	for row: Array in Quay.SCRAPS:
		var p := Vector3(row[1], Quay.DECK, row[2])
		var dist := Geometry3D.get_closest_point_to_segment(p, door, stop).distance_to(p)
		assert_gt(dist - float(row[4]) * 0.5, 0.65, row[0] + " clears the landing walk")
	var reach := Economy.base_stat("scoop_reach")
	var width := Economy.base_stat("scoop_width")
	var heading := film._end_facing()
	var yard := AimYard.new()
	add_child_autofree(yard)
	var lumi := Patch.new()
	lumi.world = yard
	yard.add_child(lumi)
	lumi.set_physics_process(false)
	lumi.transform = Transform3D(Basis.looking_at(heading), stop)
	for item: String in ["mix_tapes"]:
		var left: int = deck._pieces.size()
		lumi._update_aim()
		lumi._update_aim()
		assert_eq(deck._pieces.size(), left, "looking never reserves the piece")
		var pickup: Dictionary = deck.take_near(stop + heading * Patch.SCOOP_AHEAD, heading, reach, width)
		assert_same(pickup.get("mesh"), JunkLooks.kit_item(item, 0), item + " without moving")
		assert_eq(lumi.pickup_fx.aim, (pickup["xf"] as Transform3D).origin, item + " is marked before the pulse")
		assert_gt(lumi.pickup_fx.aim_radius, 0.0)
	# The game can also enter the yard without the film.
	var yaw: float = float(PlanetCfg.value("verdance", "arrival_yaw_deg", 0.0))
	heading = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw))
	var from_pad := deck.take_near(Vector3(0, 0.2, 0.5) + heading * Patch.SCOOP_AHEAD, heading, reach, width)
	assert_same(from_pad.get("mesh"), JunkLooks.kit_item("arc_cell", 0))


func test_quay_ring_yields_to_a_field_piece_and_respects_scoop_availability() -> void:
	var flags := GameState.flags
	GameState.flags = flags.duplicate()
	GameState.flags.erase(Quay.SWEPT)
	var deck := Quay.new()
	add_child_autofree(deck)
	GameState.flags = flags
	var yard := AimYard.new()
	add_child_autofree(yard)
	var lumi := Patch.new()
	lumi.world = yard
	yard.add_child(lumi)
	lumi.set_physics_process(false)
	var pos: Vector3 = (deck._pieces[0][2] as Transform3D).origin
	lumi.position = pos + Vector3.BACK * (Patch.SCOOP_AHEAD + 0.1)
	lumi._cubing = Patch.CUBE_TIME * 0.32
	lumi._update_aim()
	assert_null(lumi.pickup_fx.aim, "the ram may still be waiting for a piece in flight")
	lumi._cube_spawned = true
	lumi._update_aim()
	assert_eq(lumi.pickup_fx.aim, pos, "the scoop works as soon as the bale clears the hatch")
	lumi._cubing = 0.0
	var field := yard.field
	field.hex_size = 100.0
	field.axial_to_id[Vector2i.ZERO] = 0
	field.hex_pieces.append(PackedInt32Array([0]))
	field.piece_alive.append(1)
	field.piece_vol.append(0.1)
	field.piece_pos.append(pos + Vector3.FORWARD)
	lumi._update_aim()
	assert_eq(lumi.pickup_fx.aim, field.piece_pos[0], "field first, exactly as on pickup")
	field.piece_alive[0] = 0
	lumi._update_aim()
	assert_eq(lumi.pickup_fx.aim, pos)
	deck.hide()
	lumi._update_aim()
	assert_null(lumi.pickup_fx.aim, "an inactive quay cannot steal the ring")
	deck.show()
	lumi.compartment.reserve(lumi.capacity())
	lumi._update_aim()
	assert_null(lumi.pickup_fx.aim, "in-flight cargo will fill the chest")
	lumi.compartment.pending = 0.0
	deck.remove_from_group("local_salvage")
	lumi._update_aim()
	assert_null(lumi.pickup_fx.aim, "no active quay")


func test_deck_wrappers_follow_reserved_pickups_in_the_same_batch() -> void:
	var flags := GameState.flags
	GameState.flags = flags.duplicate()
	GameState.flags.erase(Quay.SWEPT)
	var deck := Quay.new()
	add_child_autofree(deck)
	GameState.flags = flags
	var old_motion := Settings.reduced_motion
	Settings.reduced_motion = false
	var wrappers := deck._flakes
	var draws := deck.get_child_count()
	assert_false(deck.is_processing())
	for id: int in [0, 1]:
		var p := (deck._pieces[id][2] as Transform3D).origin
		assert_false(deck.take_near(p, Vector3.FORWARD, 0.1, 0.1).is_empty())
		assert_false(deck._pieces.has(id), "pickup is reserved immediately")
	assert_true(deck.is_processing())
	deck._process(LitterView.SCOOP_S * 0.5)
	assert_eq(deck._pulls.size(), 2)
	assert_ne(deck._pulls[0]["first"], deck._pulls[1]["first"])
	assert_same(deck._flakes, wrappers)
	assert_eq(deck.get_child_count(), draws)
	deck._process(LitterView.SCOOP_S)
	assert_false(deck.is_processing())
	var at := (deck._pieces[2][2] as Transform3D).origin
	deck.take_near(at, Vector3.FORWARD, 0.1, 0.1)
	deck.hide()
	assert_true(deck._pulls.is_empty(), "a level change cannot resume an old sweep")
	deck.show()
	Settings.reduced_motion = true
	at = (deck._pieces[3][2] as Transform3D).origin
	assert_false(deck.take_near(at, Vector3.FORWARD, 0.1, 0.1).is_empty())
	assert_false(deck.is_processing(), "instant with reduced motion")
	Settings.reduced_motion = old_motion


func test_street_finds_stay_one_pickup_in_their_existing_slots() -> void:
	var grid := SphereGrid.for_freq(2)
	var field := SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.setup(field)
	var shared := JunkLooks.kit_mesh("wave_radio", 0).surface_get_material(0)
	for row: Array in [
		["trashbag#1", "returns_sack", "plastic", 0],
		["compost_bag_02#1", "maps_carton", "paper", 0],
		["wine_bottles_01#1", "bottle_carrier", "glass", 1],
		["wine_bottles_01#2", "spent_bottles", "glass", 1],
		["wine_bottles_01#3", "net_float", "glass", 1],
		["WetFloorSign_01#0", "wash_pail", "plastic", 1],
		["rubber_boots#1", "boot_pair", "rubber", 1],
	]:
		var key: String = row[0]
		var model := JunkLooks.host(key)
		var rolled: int = row[3]
		var kind := Economy.junk_ids.find(row[2])
		var volume := 0.0
		for def: Dictionary in Economy.junk_types[row[2]]["models"]:
			if def["id"] == model:
				volume = float(def["vol"])
		assert_between(volume, 0.01, Pace.MEDIUM_VOL - 0.01, "host remains starter salvage in the right material")
		assert_eq(JunkLooks.spec(key)["mesh"], row[1])
		assert_true(JunkLooks.is_flat(key))
		var dir := grid.centers[0]
		var pose := SphereGrid.frame(dir) * Basis(Vector3.RIGHT, rolled * PI * 0.5)
		var pid := field._add_piece(0, dir, pose, field._lifts(model)[rolled], kind, model, rolled, volume, 1.0, 0.0)
		view._grow_pid_arrays()
		var g := view._group_for(model, volume, key)
		view._grp[pid] = g
		view._build_far(g)
		var near := JunkLooks.look_mesh(key, 0)
		for band: int in 2:
			view._append(pid, band + 1)
			var batch := view._g_mm[2 * g + band]
			var shape := batch.mesh
			assert_eq(shape.get_surface_count(), 1)
			assert_same(shape.surface_get_material(0), shared)
			var limit := JunkLod._tris(JunkLooks.kit_mesh("tarp_heap", band))
			if model == "wine_bottles_01" and band == 1:
				limit = 64  # the old bottle row cost 252 triangles even at distance
			if model == "rubber_boots":
				assert_lt(shape.get_aabb().size.x, 0.36, "one pair instead of the 89 cm row")
				if band == 1:
					limit = 62  # the old boot scan's distant budget
			assert_lte(JunkLod._tris(shape), limit, key + " batch budget")
			assert_almost_eq(shape.get_aabb().position.y, near.get_aabb().position.y, 0.001)
			assert_almost_eq(shape.get_aabb().size.y, near.get_aabb().size.y, 0.012, key + " silhouette")
			var lift := view.piece_transform(pid)
			assert_almost_eq(lift.basis.y.normalized().dot(dir), 1.0, 0.001, "rolled host stands on its base")
			var base := shape.get_aabb().get_center()
			base.y = shape.get_aabb().position.y
			var foot := lift * base
			if model == "wine_bottles_01":
				assert_lt(foot.distance_to(lift.origin), 0.003, "flight and aim start on the caddy in both bands")
			assert_almost_eq((foot - field.terrain.ground(dir)).dot(dir), 0.0, 0.002)
			if row[1] == "spent_bottles":
				assert_between(shape.get_aabb().size.y, 0.12, 0.21, "fallen bottles stay low")
				assert_gt(shape.get_aabb().size.x, 0.30)
			else:
				assert_gt(shape.get_aabb().size.y, 0.29, key + " has a readable profile")
			assert_same(view.piece_mesh(pid), near, "all contents fly together")
			assert_eq(batch.visible_instance_count, 1)
			view.hide_piece(pid)
			assert_eq(batch.visible_instance_count, 0)
		assert_eq(field.piece_model[pid], model)
		assert_eq(field.piece_pose[pid], rolled)
		assert_eq(field.piece_type[pid], kind)
		assert_almost_eq(field.piece_vol[pid], volume, 0.0001)


func test_street_looks_keep_some_signs_and_shards_and_skip_the_many_surface_row() -> void:
	var glass_counts := [0, 0, 0, 0, 0, 0]
	var pails := 0
	for k: int in 1024:
		var glass := JunkLooks.pick("wine_bottles_01", 16 * 4096 + k)
		var plastic := JunkLooks.pick("WetFloorSign_01", 16 * 4096 + k)
		if glass.begins_with("wine_bottles_01#"):
			glass_counts[int(glass.get_slice("#", 1))] += 1
		if plastic == "WetFloorSign_01#0":
			pails += 1
	assert_eq(glass_counts.reduce(func(a, b): return a + b), 1024)
	for k: int in glass_counts.size():
		var due: float = 1024.0 * float(JunkLooks.variants("wine_bottles_01")[k]["share"])
		assert_between(float(glass_counts[k]), due * 0.7, due * 1.3)
	assert_between(pails, 590, 750)


func test_street_glass_varies_in_one_hex_and_survives_a_partial_sweep() -> void:
	var grid := SphereGrid.for_freq(2)
	var field := SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
	var ids := PackedInt32Array()
	var glass := "wine_bottles_01"
	var dir := grid.centers[0]
	var frame := SphereGrid.frame(dir)
	for i: int in 8:
		for model: String in [glass, "cardboard_box_01"]:
			var material := Economy.junk_ids.find("glass" if model == glass else "paper")
			ids.append(field._add_piece(0, dir, frame, field._lifts(model)[0], material, model, 0, 1.2, 1.0, 0.0))
	field.hex_pieces[0] = ids
	field.materialized[0] = 1
	var before := {}
	for pass_id: int in 2:
		var view := SphereJunkView.new()
		add_child_autofree(view)
		view.set_process(false)
		view.setup(field)
		view._queue.append([0, true])
		view._pump(32)
		var shown := {}
		for pid: int in ids:
			if pass_id == 1 and pid in [0, 3]:
				assert_eq(view._where[pid], 0)
				continue
			var key := view._g_look[view._grp[pid]]
			if pass_id == 0:
				before[pid] = key
				if field.piece_model[pid] == glass:
					shown[key] = int(shown.get(key, 0)) + 1
			else:
				assert_eq(key, before[pid], "collecting one piece leaves every other silhouette alone")
		if pass_id == 0:
			assert_gt(shown.size(), 4, "most of the six kinds of glass among eight pieces")
			for count: int in shown.values():
				assert_lt(count, 3)
			field.piece_alive[0] = 0
			field.piece_alive[3] = 0
