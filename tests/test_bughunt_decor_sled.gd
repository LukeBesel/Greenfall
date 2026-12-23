extends GutTest
## Bug hunt: Garden Mode let a solid decoration (fountain, statue, bench) stand on the Sled Post's
## spot by the home rocket pad and on the ground the hover-sled parks on beside it (the post has no
## yard anchor, so Decor._near_anchor did not know it). Real world, home base. A decoration an old
## save has there still loads and can be picked up.

const SOLID: Array[String] = ["fountain", "statue", "bench"]

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro", "garden"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _so().layers == null or _so().hub_frame == null or _world.get("codex") == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	await _ticks(60)


func after_all() -> void:
	InputGuard.release_all()
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _decor() -> Decor:
	return _so().hub_frame.node("Decor") as Decor


func _why(type: String, at: Vector3) -> String:
	var d: Decor = _decor()
	return d.place_block_reason(type, Decor.cell_at(d.to_local(at)), 0)


func _machines() -> String:
	return TranslationServer.translate("Too close to the base machines")


func _post() -> SledPost:
	for n: Node in _world.find_children("SledPost", "", true, false):
		return n as SledPost
	return null


func test_sled_post_and_parking_spot_take_no_decor() -> void:
	var d: Decor = _decor()
	var post: SledPost = _post()
	assert_not_null(d, "the home base has its decor")
	assert_not_null(post, "the home base has its Sled Post spot")
	if d == null or post == null:
		return
	assert_eq(d.hub_index, 0)
	assert_false(SledPost.is_built(), "the Sled Post is not built yet")
	var park: Transform3D = Transform3D(post.global_basis, post.park_point())
	var sled: HoverSled = _so().sites.sled
	gut.p("post %s, park %s, the sled stands %.2f m from the park point" % [str(d.to_local(post.global_position)), str(d.to_local(park.origin)), sled.global_position.distance_to(park.origin)])
	for built: bool in [false, true]:
		if built:
			YardBuilds.mark_built(SledPost.ID)
			await _ticks(4)
			assert_true(SledPost.is_built(), "the Sled Post is built")
		for t: String in SOLID:
			var tag: String = "%s, post %s" % [t, "built" if built else "not built"]
			assert_eq(_why(t, post.global_position), _machines(), "on the Sled Post: " + tag)
			assert_eq(_why(t, post.global_transform * Vector3(0, 0, 1.2)), _machines(), "where Lumi stands at the Sled Post: " + tag)
			assert_eq(_why(t, sled.global_position), _machines(), "on the parked sled: " + tag)
			# The sled's own outline (1.0 x 1.8 m) round its parking place.
			for off: Vector3 in [Vector3.ZERO, Vector3(0.45, 0, 0.85), Vector3(-0.45, 0, -0.85), Vector3(0.45, 0, -0.85), Vector3(-0.45, 0, 0.85)]:
				assert_eq(_why(t, park * off), _machines(), "on the sled's parking place at %s: %s" % [str(off), tag])
	# The rule is not "nowhere near": a bench still fits within a few metres of the parking place.
	var c0: Vector2i = Decor.cell_at(d.to_local(park.origin))
	var open_cells: int = 0
	for x: int in range(-8, 9):
		for z: int in range(-8, 9):
			if d.place_block_reason("bench", c0 + Vector2i(x, z), 0) != _machines():
				open_cells += 1
	assert_gt(open_cells, 0, "the yard machines' rule leaves ground near the parking place")


func test_old_save_decor_on_the_parking_spot_stays_and_can_be_picked_up() -> void:
	var d: Decor = _decor()
	var post: SledPost = _post()
	if d == null or post == null:
		fail_test("no decor or no Sled Post")
		return
	var cell: Vector2i = Decor.cell_at(d.to_local(post.park_point()))
	var saved: Variant = GameState.world.get("decor")
	GameState.world["decor"] = {"items": [{"t": "statue", "x": cell.x, "z": cell.y, "r": 0}]}
	var old := Decor.new()
	_so().hub_frame.add_child(old)
	old.setup(_world)
	assert_eq(old.items.size(), 1, "the saved statue on the sled's parking place is still there")
	var before: float = GameState.get_currency("cubes").to_float()
	assert_eq(str(old.remove(old.item_at(cell)).get("t", "")), "statue", "and can be picked up")
	assert_almost_eq(GameState.get_currency("cubes").to_float() - before, 30000.0, 0.5, "for its price")
	old.queue_free()
	GameState.world["decor"] = saved
	d.persist_save()
