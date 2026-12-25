extends GutTest
## The Air Scrubbers a player bought stand in the start yard (planet/sites/yard_site.gd), and the CD
## player on the music stand is the modelled boombox (systems/camp/machines/boombox_model.gd).

var _quality: int
var _world: Dictionary


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH
	_world = GameState.world.duplicate(true)


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()
	GameState.world = _world


func _yard() -> YardSite:
	var y := YardSite.new()
	y.set_process(false)
	add_child_autofree(y)
	return y


func test_each_bought_scrubber_stands_in_the_yard_and_is_solid() -> void:
	var y := _yard()
	y._stand_scrubbers(2)
	assert_eq(y._scrubbers.size(), 2)
	y._stand_scrubbers(2)
	assert_eq(y._scrubbers.size(), 2, "asked again: no second set")
	y._stand_scrubbers(6)
	assert_eq(y._scrubbers.size(), 6)
	for u: Node3D in y._scrubbers:
		assert_not_null(u.get_node_or_null("Scrubber"), "the modelled unit")
		assert_not_null(u.get_node_or_null("FanPivot/Fan"), "with its rotor")
		var solid: Array[Node] = u.find_children("*", "CollisionShape3D", true, false).filter(func(n: Node) -> bool: return n.get_parent() is CollisionObject3D)
		assert_eq(solid.size(), 1, "Lumi and the robots go round it")
		assert_not_null(u.get_node_or_null("ViewWall"), "and the camera (YardArt.view_wall, without a body)")
	assert_eq(y._scrub_fans.size(), 6)
	assert_true(y.solid_signature().count(":") >= 6, "the robots hear of them")


func test_the_scrubber_bank_stays_on_the_pad_and_clear_of_its_neighbours() -> void:
	var half: float = YardKeepOut.PAD_HALF_M
	var others: Dictionary = {"locker": 0.8, "signal_tower": 1.3, "telescope": 2.0, "bot_bay": 1.4, "nursery": 2.5, "composter": 0.8}
	for i: int in 6:
		var at: Vector3 = YardSite.scrubber_xf(i).origin
		assert_lt(absf(at.x) + 0.94, half, "unit %d and its stack stay on the pad" % i)
		assert_lt(absf(at.z) + 0.75, half)
		assert_gt(at.x, 1.4 + 0.75, "clear of the crashed pod")
		for nm: String in others:
			var o: Vector3 = (VerdanceSite.START_YARD_ANCHORS[nm] as Array)[0]
			assert_gt(Vector2(at.x - o.x, at.z - o.z).length(), float(others[nm]) + 0.72, "unit %d is clear of the %s" % [i, nm])
		for j: int in i:
			assert_gt(at.distance_to(YardSite.scrubber_xf(j).origin), 1.5, "units do not overlap")
	assert_almost_eq((YardSite.scrubber_xf(0).basis * Vector3.BACK).z, -1.0, 0.001, "they face into the yard")


func test_the_fans_turn() -> void:
	var y := _yard()
	y._stand_scrubbers(1)
	y._poll = 5.0
	var before: Basis = y._scrub_fans[0].basis
	y._process(0.1)
	assert_false(before.is_equal_approx(y._scrub_fans[0].basis))


func test_the_boombox_is_the_file_and_keeps_what_the_radio_moves() -> void:
	var r := Radio.new()
	r.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(r)
	r._build()
	var body := r._set.get_node_or_null("Boombox") as MeshInstance3D
	assert_not_null(body, "the modelled set")
	assert_eq(body.mesh, YardModels.mesh(BoomboxModel.GLB, "Boombox"))
	var box: AABB = body.mesh.get_aabb()
	assert_between(box.size.z, BoomboxModel.W - 0.02, BoomboxModel.W + 0.08, "as wide as the old one")
	assert_between(box.size.x, BoomboxModel.D - 0.02, BoomboxModel.D + 0.1)
	assert_almost_eq(box.position.y, 0.0, 0.01, "it stands on the console")
	assert_gt(box.end.x, 0.13, "its face looks along +X, into the yard")
	for c: Node3D in [r._cone, r._cone2]:
		assert_not_null(c.get_node_or_null("Cone"), "each speaker node carries a driver")
		assert_almost_eq(c.position.x, BoomboxModel.CONE_AT.x, 0.001)
	assert_almost_eq(r._cone.position.z, -r._cone2.position.z, 0.001)
	assert_not_null(r._dial_mat, "the strip the radio lights while a song plays")
	r._t = 0.0
	r._process(0.0)
	assert_almost_eq(r._cone.scale.x, 1.0, 0.07)


func test_the_boombox_has_a_light_and_a_far_mesh_inside_budget() -> void:
	var tri := func(part: String) -> int:
		var m: Mesh = YardModels.mesh(BoomboxModel.GLB, part)
		var t: int = 0
		for s: int in m.get_surface_count():
			t += m.surface_get_array_index_len(s) / 3
		return t
	var near: int = tri.call("Boombox") + 2 * tri.call("Cone")
	var low: int = tri.call("BoomboxLow") + 2 * tri.call("ConeLow")
	var far: int = tri.call("BoomboxFar") + 2 * tri.call("ConeFar")
	assert_lt(near, 3600)
	assert_lt(low, near * 0.3, "Low is under a third of near")
	assert_lt(far, 80)
	var r := Radio.new()
	r.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(r)
	r._build()
	var body := r._set.get_node("Boombox") as MeshInstance3D
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(body.mesh, YardModels.mesh(BoomboxModel.GLB, "BoomboxLow"), "Low graphics draws the light mesh")
