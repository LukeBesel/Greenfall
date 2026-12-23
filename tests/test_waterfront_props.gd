extends GutTest
## The quay has close-up salvage. The field and distant litter share the
## source kit, so a new detail must not leak into those much larger batches.

const Quay := preload("res://planet/sites/quay_salvage.gd")
const Details := preload("res://art/quay_props.gd")
const Wharf := preload("res://planet/sites/wharf_timber.gd")


func test_harbour_rails_enter_the_leaning_post_at_both_ends() -> void:
	var g := BuildingDetail.Geo.new()
	var a := Transform3D(Basis(Vector3.RIGHT, 0.11), Vector3(171, -4.5, 34))
	var b := Transform3D(Basis(Vector3.BACK, 0.12), Vector3(173, -4.4, 34.2))
	Wharf.post(g, a, 1.66, 0.145, Color("93694e"))
	Wharf.post(g, b, 0.56, 0.162, Color("97755b"))
	assert_eq(g.tri_count(), 70, "the original two tide-marked posts")
	var first := g.v.size()
	Wharf.rails(g, a, b, 1.66, 0.56, 0.45, 0.22)
	assert_eq(g.tri_count(), 90, "bowed rails stay within the straight rail cost")
	for post: Transform3D in [a, b]:
		var touches := 0
		for i: int in range(first, g.v.size()):
			var local := post.affine_inverse() * g.v[i]
			if Vector2(local.x, local.z).length() < 0.1:
				touches += 1
				assert_between(local.y, 0.0, 1.66 if post == a else 0.56)
		assert_gte(touches, 14, "upper and lower rail ends are embedded")
	assert_eq(g.mesh().get_surface_count(), 1)


func test_broken_jetty_keeps_planks_only_where_both_joists_survive() -> void:
	var row: Array[Transform3D] = [
		Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(-0.9, 0, 0)),
		Transform3D(Basis(Vector3.RIGHT, -0.11), Vector3(0.9, 0, 0))]
	var last: Array[Transform3D] = [
		Transform3D(Basis(Vector3.RIGHT, -0.11), Vector3(-0.9, 0, -2.4)),
		Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.9, 0, -2.4))]
	var single := BuildingDetail.Geo.new()
	Wharf.planks(single, row, last, false, 3)
	assert_eq(single.tri_count(), 10, "one cap plank sits on the pair of posts")
	var full := BuildingDetail.Geo.new()
	Wharf.planks(full, row, last, true, 3)
	assert_eq(full.tri_count(), 30)
	for i: int in 3:
		var board := AABB(full.v[i * 30], Vector3.ZERO)
		for v: int in range(i * 30 + 1, i * 30 + 30):
			board = board.expand(full.v[v])
		for k: int in 2:
			var q := (row[k] * (Vector3.UP * Wharf.TOP)).lerp(last[k] * (Vector3.UP * Wharf.TOP), i * 0.15)
			assert_true(board.has_point(q), "both bearing points pass through this board")


func test_fittings_keep_the_pickup_pivot_and_single_surface() -> void:
	for item: String in Details.PROFILES:
		var source := JunkLooks.kit_mesh(item, 0)
		var prop := JunkLooks.kit_item(item, 0)
		assert_same(prop, JunkLooks.kit_item(item, 0), item + " is cached")
		assert_eq(prop.get_surface_count(), 1, item + " is one draw")
		var bounds := source.get_aabb()
		assert_almost_eq(prop.get_aabb().position, bounds.position, Vector3.ONE * 0.001, item)
		assert_almost_eq(prop.get_aabb().end, bounds.end, Vector3.ONE * 0.001, item)
		assert_lt(JunkLod._tris(prop), 360, item + " stays in the Low budget")
		var mat := prop.surface_get_material(0) as ShaderMaterial
		assert_same(mat.shader, Details.SHADER)
		assert_eq(mat.get_shader_parameter("profile"), Details.PROFILES[item])
		for key: String in ["albedo_tex", "normal_tex", "orm_tex"]:
			assert_true(mat.get_shader_parameter(key) is Texture2D, item + " uses " + key)


func test_cables_and_cards_belong_to_their_owner_mesh() -> void:
	for item: String in ["box_open", "crt_monitor", "pc_case", "crate_parts"]:
		var source := JunkLooks.kit_mesh(item, 0)
		var prop := JunkLooks.kit_item(item, 0)
		assert_gt(JunkLod._tris(prop), JunkLod._tris(source), item)
		var count: int = source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
		var arrays: Array = prop.surface_get_arrays(0)
		var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		assert_eq(paint.size(), arrays[Mesh.ARRAY_VERTEX].size())
		assert_eq(paint[0].a, 0.0, "the original hull keeps its texture maps")
		assert_gt(paint[count].a, 0.1, "the fittings have their own finish")
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var largest := -1
		for index: int in indices:
			largest = maxi(largest, index)
		assert_lt(largest, paint.size(), "merged indices refer to this surface")


func test_the_carpet_and_fitted_pickups_keep_the_standard_material() -> void:
	for item: String in ["bottle_pet", "can_crushed"]:
		var near := JunkLooks.kit_item(item, 0)
		var far := JunkLooks.kit_item(item, 1)
		assert_eq(JunkLod._tris(far), JunkLod._tris(JunkLooks.kit_mesh(item, 1)))
		assert_ne(near.surface_get_material(0), far.surface_get_material(0))
		var mat := far.surface_get_material(0) as ShaderMaterial
		assert_eq(mat.shader.resource_path, JunkLooks.PIECE_SHADER)
	var fitted := JunkLooks.look_mesh("Television_01#0", 0)
	var field_mat := fitted.surface_get_material(0) as ShaderMaterial
	assert_eq(field_mat.shader.resource_path, JunkLooks.PIECE_SHADER)


func test_the_entire_terminal_is_reserved_at_once() -> void:
	var deck := Quay.new()
	var flags := GameState.flags
	GameState.flags = flags.duplicate()
	GameState.flags.erase(Quay.SWEPT)
	add_child_autofree(deck)
	GameState.flags = flags
	var row: Array = Quay.SCRAPS[0]
	var point := Vector3(row[1], Quay.DECK, row[2])
	var pickup: Dictionary = deck.take_near(point, Vector3.FORWARD, 0.1, 0.1)
	assert_false(pickup.is_empty())
	assert_false(deck._pieces.has(0))
	assert_true(deck.take_near(point, Vector3.FORWARD, 0.1, 0.1).is_empty())
	var mesh: Mesh = pickup["mesh"]
	assert_eq(JunkLod._tris(mesh), JunkLod._tris(JunkLooks.kit_item("crt_monitor", 0)))


func _contact_at(deck: Quay, pos: Vector3) -> int:
	var px := Vector2i(Vector2(pos.x, pos.z) * Quay.PX_PER_M + Vector2.ONE * (Quay.SHADE_RES * 0.5))
	return deck._ink[px.y * Quay.SHADE_RES + px.x]


func test_quay_wrapper_has_a_fold_and_two_grounded_corners_within_the_quad_budget() -> void:
	var sheet := Quay._wrapper()
	assert_eq(sheet.get_surface_count(), 1)
	assert_eq(JunkLod._tris(sheet), 2)
	var corners := {}
	for p: Vector3 in sheet.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		corners[p] = p.y
	assert_eq(corners.size(), 4)
	assert_eq(corners.values().count(0.0), 2)
	assert_almost_eq(sheet.get_aabb().end.y, 0.05, 0.001, "the shader reads a full crease")


func test_swept_yard_keeps_only_the_current_machine_footprints_after_repair_and_reload() -> void:
	var site := VerdanceSite.new()
	site.site_id = "start_yard"
	add_child_autofree(site)
	var bench := Node3D.new()
	site.add_child(bench)
	bench.add_child(MeshInstance3D.new())
	YardArt.dress_bench(bench)
	var camp := Camp.new()
	autofree(camp)
	camp._bench = bench
	camp._bench_xf = bench.transform
	var flags := GameState.flags
	var world := GameState.world
	var swept := {}
	for id: int in Quay.SCRAPS.size():
		swept[str(id)] = true
	GameState.flags = {Quay.SWEPT: swept}
	GameState.world = {"camp": {"bin": true}}
	var deck := Quay.new()
	site.add_child(deck)
	GameState.flags = flags
	GameState.world = world
	assert_true(deck._pieces.is_empty())
	assert_gt(_contact_at(deck, Vector3(-4.56, 0, 5.96)), 95, "the radio stays")
	var anchors := site.anchors()
	for key: String in ["bench", "depot", "bin"]:
		assert_gt(_contact_at(deck, anchors[key][0]), 95, key)
	var extension: Vector3 = anchors["bin"][0] + Vector3.BACK
	assert_eq(_contact_at(deck, extension), 0, "the narrow bin leaves bare stone here")
	var broken := deck._ink.duplicate()
	watch_signals(YardArt.events)
	# A pre-camp save acquires its working bench during setup, after
	# the yard has been drawn. An instant repair also skips the sound.
	GameState.world = {"field": {}}
	camp._apply_bench(Camp.bench_ok(), false)
	var repaired := deck._ink.duplicate()
	camp._apply_bench(false, false)
	assert_true(deck._ink == broken)
	camp.repair_now()
	camp.repair_now()
	GameState.world = world
	assert_true(deck._ink == repaired)
	assert_signal_not_emitted(YardArt.events, "bench_lit")
	assert_signal_emit_count(YardArt.events, "bench_pose", 3)
	assert_false(repaired == broken, "the pedestals follow the bench when it straightens")
	deck._bin_changed(2)
	assert_gt(_contact_at(deck, extension), 100, "the larger skip reaches this area")
	var upgraded := deck._ink.duplicate()
	deck._bin_changed(1)
	assert_true(deck._ink == repaired, "swapping bins leaves no residue")
	deck.free()
	GameState.flags = {Quay.SWEPT: swept}
	GameState.world = {"camp": {"bench": true}, "trash_bin": {"level": 2}}
	var restored := Quay.new()
	site.add_child(restored)
	GameState.flags = flags
	GameState.world = world
	assert_true(upgraded == restored._ink, "identical live and loaded contacts")


func test_soft_sacks_keep_their_base_and_stay_inside_the_original_bounds() -> void:
	var box := AssetLib.model_aabb("trashbag")
	var base := box.get_center()
	base.y = box.position.y
	var lowest := INF
	var tallest := 0.0
	for k: int in 16:
		var frame := Basis.from_euler(Vector3(0.26, k * 0.8, -0.14))
		var source := Transform3D(frame.scaled(Vector3.ONE * (0.90 + k * 0.013)), Vector3(8, 11, -4))
		var result := JunkLooks.sack_pose(source, box)
		assert_almost_eq(result * base, source * base, Vector3.ONE * 0.0001)
		var ratio := result.basis.y.length() / result.basis.x.length()
		lowest = minf(lowest, ratio)
		tallest = maxf(tallest, ratio)
		var bounds := (source.affine_inverse() * result) * box
		assert_true(box.grow(0.001).encloses(bounds))
	assert_gt(tallest - lowest, 0.3, "both slumped and full bags")


func test_paint_follows_the_mesh_in_both_distance_bands() -> void:
	var expected := {
		"trashbag#0": JunkLooks.Finish.TARP, "can_rusted#0": JunkLooks.Finish.DRINK,
		"multi_cleaner_bottle#0": JunkLooks.Finish.PET, "cardboard_box_01#1": JunkLooks.Finish.CARTON,
		"plastic_crate_01#0": JunkLooks.Finish.CRATE, "russian_food_cans_01#0": JunkLooks.Finish.ORIGINAL,
	}
	for look: String in expected:
		for band: int in 2:
			var mat := JunkLooks.look_mesh(look, band).surface_get_material(0) as ShaderMaterial
			assert_eq(mat.get_shader_parameter("finish"), expected[look], look)
	var view := SphereJunkView.new()
	view.set_process(false)
	add_child_autofree(view)
	for model: String in ["trashbag", "can_rusted"]:
		var group := view._group_for(model, 1.4)
		view._build_far(group)
		for band: int in 2:
			var drawn: Mesh = view._g_mm[group * 2 + band].mesh
			var mat := drawn.surface_get_material(0) as ShaderMaterial
			assert_eq(mat.get_shader_parameter("finish"), JunkLooks.FINISHES[model], model)
