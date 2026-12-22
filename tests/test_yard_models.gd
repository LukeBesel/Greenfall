extends GutTest
## The landing yard's modelled workbench and Bot Bay (systems/camp/yard_models.gd): the files' own
## meshes are what is drawn, near and far, in both states; nothing of the Kit-built ones they replaced
## is left; and power, repair, the tools' way back and the robots' ride over the deck still hold.


func _bench() -> Node3D:
	var bench := Node3D.new()
	add_child_autofree(bench)
	bench.add_child(MeshInstance3D.new())
	YardArt.dress_bench(bench)
	return bench


func _shown(root: Node, far: bool) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.is_visible_in_tree() and mi.has_meta("yard_far_m") == far:
			out.append(mi)
	return out


func _tris(list: Array[MeshInstance3D]) -> int:
	var n: int = 0
	for mi: MeshInstance3D in list:
		for s: int in mi.mesh.get_surface_count():
			@warning_ignore("integer_division")
			n += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


func test_the_bench_draws_the_artists_parts_in_both_states() -> void:
	var bench := _bench()
	var body := bench.get_child(0) as MeshInstance3D
	YardArt.bench_state(bench, false, false)
	for nm: String in ["Upper", "Drawer", "Lantern"]:
		assert_eq((body.get_node(nm) as MeshInstance3D).mesh, YardModels.mesh(YardModels.BENCH, nm + "Worn"), "broken " + nm)
	assert_eq(body.mesh, YardModels.mesh(YardModels.BENCH, "BodyWorn"))
	assert_eq(_tris(_shown(bench, false)), 9778, "broken, near")
	assert_eq(_tris(_shown(bench, true)), 648, "broken, far")
	YardArt.bench_state(bench, true, false)
	for nm: String in ["Upper", "Drawer", "Lantern"]:
		assert_eq((body.get_node(nm) as MeshInstance3D).mesh, YardModels.mesh(YardModels.BENCH, nm), "fixed " + nm)
	assert_eq(_tris(_shown(bench, false)), 9134, "fixed, near")
	assert_eq(_tris(_shown(bench, true)), 600, "fixed, far")
	assert_eq(_shown(bench, true).size(), 1, "one mesh far away")
	assert_eq(_shown(bench, true)[0].mesh.get_surface_count(), 1, "and one draw")
	assert_eq(bench.get_child_count(), 1, "Camp takes the bench's other children for its tools")


func test_the_lantern_stutters_dark_and_lit() -> void:
	var bench := _bench()
	YardArt.bench_state(bench, true, false)
	var lantern := bench.get_child(0).get_node("Lantern") as MeshInstance3D
	var light := lantern.get_child(0) as Light3D
	assert_true(light.visible)
	YardArt.set_powered(lantern, false)
	assert_eq(lantern.mesh, YardModels.mesh(YardModels.BENCH, "LanternWorn"))
	assert_false(light.visible)
	YardArt.set_powered(lantern, true)
	assert_eq(lantern.mesh, YardModels.mesh(YardModels.BENCH, "Lantern"))
	assert_true(light.visible)


func test_the_bay_draws_the_artists_parts_and_only_its_ring_follows_a_build() -> void:
	var bay := Node3D.new()
	add_child_autofree(bay)
	var pad: MeshInstance3D = YardModels.bot_bay(bay)[1]
	assert_eq(_tris(_shown(bay, false)), 12606, "idle")
	assert_eq(_tris(_shown(bay, true)), 860, "far")
	YardArt.set_powered(pad, true)
	assert_eq(_tris(_shown(bay, false)), 12822, "building")
	var lit: int = 0
	for l: Node in bay.find_children("*", "Light3D", true, false):
		lit += int((l as Light3D).visible)
	assert_eq(lit, bay.find_children("*", "Light3D", true, false).size())
	YardArt.set_powered(pad, false)
	assert_eq(_tris(_shown(bay, false)), 12606, "the pad itself stays")
	for nm: String in ["BayShell", "BayFar"]:
		assert_eq((bay.get_node(nm) as MeshInstance3D).mesh, YardModels.mesh(YardModels.BAY, nm))


func test_nothing_of_the_old_models_is_built_or_loaded() -> void:
	var bench := _bench()
	var bay := Node3D.new()
	add_child_autofree(bay)
	YardModels.bot_bay(bay)
	var mats: Dictionary = {}
	for root: Node in [bench, bay]:
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			assert_false(mi.has_meta("kit_state"), str(mi.name) + " is no Kit mesh")
			assert_null(mi.material_override)
			for s: int in mi.mesh.get_surface_count():
				assert_null(mi.get_surface_override_material(s))
				var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
				mats[m] = true
				assert_eq(m.albedo_texture.resource_path, "res://assets/yard/yard_color.png")
	assert_lte(mats.size(), 4, "both stations share their materials")
	var names: Array = (YardArt as Script).get_script_method_list().map(func(d: Dictionary) -> String: return d["name"])
	for old: String in ["bench_body", "bench_upper", "bench_drawer", "bench_scraps", "bot_bay", "bot_bay_pad"]:
		assert_false(names.has(old), "YardArt.%s is gone" % old)


func test_far_takes_over_where_near_ends_and_sooner_on_low() -> void:
	var was: int = Settings.quality
	var bench := _bench()
	var bay := Node3D.new()
	add_child_autofree(bay)
	YardModels.bot_bay(bay)
	for q: int in [Settings.Quality.HIGH, Settings.Quality.LOW]:
		Settings.quality = q
		YardModels._on_settings()
		for pair: Array in [[bench, YardModels.BENCH_NEAR_M], [bay, YardModels.BAY_NEAR_M]]:
			var want: float = float(pair[1]) * (YardModels.LOW_K if q == Settings.Quality.LOW else 1.0)
			for n: Node in (pair[0] as Node).find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				assert_almost_eq(mi.visibility_range_begin if mi.has_meta("yard_far_m") else mi.visibility_range_end, want, 0.001, str(mi.name))
	Settings.quality = was
	YardModels._on_settings()


## Each tool's corners, followed on their way back, cross no face of the bench.
func test_the_tools_go_round_the_cabinet() -> void:
	var tm: TriangleMesh = YardModels.mesh(YardModels.BENCH, "Body").generate_triangle_mesh()
	var specs: Array = [["metal_toolbox", Vector3(-0.6, 0.95, 0.0), 0.2], ["clipboard", Vector3(0.35, 0.955, 0.1), 0.0], ["oil_tin", Vector3(0.8, 0.95, -0.2), 0.0]]
	for i: int in specs.size():
		var home := Transform3D(Basis(Vector3.UP, specs[i][2]), specs[i][1])
		var rest := Transform3D(Basis.from_euler(Vector3(PI * 0.5 if i % 2 == 0 else 0.0, i * 1.7, 0.25 - i * 0.2)),
			Vector3(-0.9 + i * 0.55, 0.08 if i % 2 == 0 else 0.05, 0.75 + (i % 2) * 0.15))
		var from: Transform3D = Camp.BROKEN_DELTA.affine_inverse() * rest
		var box: AABB = AssetLib.model_mesh_lite(specs[i][0], 3000).get_aabb()
		var hits: Array[int] = [0, 0]
		for way: int in 2:
			var over: Vector3 = Camp.TOOL_ARCS[i] if way == 1 else Vector3.ZERO
			for c: int in 8:
				var p: Vector3 = box.get_endpoint(c)
				for k: int in range(1, 24):  # its last centimetre, onto the bench top, may touch
					var a: Vector3 = Camp.tool_path(from, home, over, (k - 1) / 25.0) * p
					hits[way] += int(not tm.intersect_segment(a, Camp.tool_path(from, home, over, k / 25.0) * p).is_empty())
		gut.p("%s: %d crossings straight, %d on its arc" % [specs[i][0], hits[0], hits[1]])
		assert_eq(hits[1], 0, str(specs[i][0]))
		assert_true(Camp.tool_path(from, home, Camp.TOOL_ARCS[i], 1.0).is_equal_approx(home), "it lands where it stood")


func test_a_robot_stands_on_the_deck_and_drives_off_it() -> void:
	var bay := BotBay.new()
	add_child_autofree(bay)
	bay.position = Vector3(3, 1, 2)
	for wheels: Vector3 in [BotBay.WHEELS, BotBay.WHEELS_HAUL]:
		var facing := Basis(Vector3.UP, PI)  # out of the mouth
		var on: Transform3D = bay.deck_pose(Transform3D(facing, bay.position), wheels)
		assert_almost_eq(on.origin.y, BotBay.DECK_Y, 0.001, "on the pad")
		assert_true(on.basis.is_equal_approx(Basis.IDENTITY), "and level")
		var sunk: Transform3D = bay.deck_pose(Transform3D(facing, bay.position + Vector3(0, 0.03, 0)), wheels)
		assert_almost_eq(sunk.origin.y, BotBay.DECK_Y - 0.03, 0.001, "higher paving needs less lift")
		var half: Transform3D = bay.deck_pose(Transform3D(facing, bay.position + Vector3(0, 0, BotBay.DECK_EDGE.y)), wheels)
		assert_lt(half.origin.y, BotBay.DECK_Y)
		assert_gt((half * Vector3(0, 0, wheels.z)).y, (half * Vector3(0, 0, wheels.y)).y + 0.05, "front wheels down first")
		assert_eq(bay.deck_pose(Transform3D(facing, bay.position + Vector3(0, 0, 2.2)), wheels), Transform3D.IDENTITY, "off it")
		var last: float = BotBay.DECK_Y
		for z: int in range(0, 220):  # it never jumps
			var y: float = bay.deck_pose(Transform3D(facing, bay.position + Vector3(0, 0, z * 0.01)), wheels).origin.y
			assert_between(last - y, -0.0001, 0.03, "at %.2f m" % (z * 0.01))
			last = y

