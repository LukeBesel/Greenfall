extends GutTest
## Bug hunt: Garden Mode let a solid decoration (fountain, statue, bench) stand on the home rocket
## pad, on the home Bot Bay spot and, at a far base, on every build spot and the rocket pad
## (Decor._near_anchor only knew eleven hub-0 anchors, 2.2 m round each). Real world, home and a
## far base. Decorations already saved on such a spot still load and can be picked up.

const SOLID: Array[String] = ["fountain", "statue", "bench"]
const FAR: int = 9

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro", "garden", "hop-skip"]:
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


## Why `type` can't stand with its footprint's corner cell at the world point `at` ("" = it can),
## leaving out the reasons that are about the ground (not cleaned yet, water).
func _why(type: String, at: Vector3) -> String:
	var d: Decor = _decor()
	return d.place_block_reason(type, Decor.cell_at(d.to_local(at)), 0)


func _machines() -> String:
	return TranslationServer.translate("Too close to the base machines")


func test_home_rocket_pad_and_bot_bay_spot_take_no_decor() -> void:
	var d: Decor = _decor()
	assert_not_null(d, "the home base has its decor")
	if d == null:
		return
	assert_eq(d.hub_index, 0)
	var pad: Transform3D = _so().sites.sm.pad_xf(0)
	# Inside the rocket's 5 x 6 m footprint, more than 2.2 m from the anchor.
	for off: Vector3 in [Vector3(0, 0, 0), Vector3(1.6, 0, 2.3), Vector3(-2.0, 0, -2.4), Vector3(-2.2, 0, 1.2), Vector3(0.4, 0, -2.8)]:
		for t: String in SOLID:
			assert_eq(_why(t, pad * off), _machines(), "%s on the home rocket pad at %s" % [t, str(off)])
	var bay: Vector3 = _so().yard_point("bot_bay")
	for t: String in SOLID:
		assert_eq(_why(t, bay), _machines(), "%s on the home Bot Bay spot" % t)


## Bought after Garden Mode has opened, on spots nothing marks: the machine stood inside the statue.
func test_home_spots_of_machines_still_to_be_bought_take_no_decor() -> void:
	var so: SliceOrbit = _so()
	var yard: Transform3D = so.sites.sm.prefab(0).global_transform
	var st: Stations = Stations.of(_world)
	assert_not_null(st, "the home base has its stations")
	if st == null or _decor() == null:
		return
	var spots: Dictionary = {"generator": so.yard_point("generator"), "Bot Fabricator": so.yard_point("fabricator"),
		"recycler": st.to_global(st.recycler_at)}
	for i: int in 6:
		spots["Air Scrubber %d" % (i + 1)] = yard * YardSite.scrubber_xf(i).origin
	assert_eq(int((_world.get("hub") as Hub).scrubber_def()["max"]), 6)
	for nm: String in spots:
		for t: String in SOLID:
			assert_eq(_why(t, spots[nm]), _machines(), "%s on the %s's spot" % [t, nm])
	# The yard itself still takes some.
	var d: Decor = _decor()
	var free_cells: int = 0
	for x: int in range(-9, 10):
		for z: int in range(-9, 10):
			if not d._near_anchor(Vector3(x + 0.5, 0.0, z + 0.5)):
				free_cells += 1
	assert_gt(free_cells, 40, "room is left on the pad (%d cells)" % free_cells)


## Cells more than 2.2 m from a machine's middle that its body or its hand plate still covers, and
## the lamps. One-cell kinds: a statue's other cells reach a refused one anyway.
func test_home_machines_edges_plate_and_lamps_take_no_decor() -> void:
	var so: SliceOrbit = _so()
	var st: Stations = Stations.of(_world)
	assert_not_null(st, "the home base has its stations")
	if st == null or _decor() == null:
		return
	var fab: Array = so.yard_slot("fabricator", Vector3.ZERO)
	var fab_xf: Transform3D = (fab[0] as Node3D).global_transform * (fab[1] as Transform3D)
	var spots: Dictionary = {"recycler's hand plate": st.to_global(st.recycler_at + Recycler.PAD_LOCAL),
		"Bot Fabricator's back left corner": fab_xf * Vector3(-1.9, 0, -1.8),
		"Bot Fabricator's back right corner": fab_xf * Vector3(1.9, 0, -1.8)}
	for nm: String in YardSite.LAMP_ANCHORS:
		spots["yard lamp %s" % nm] = so.yard_point(nm)
	for nm: String in spots:
		for t: String in ["path", "lamp"]:
			assert_eq(_why(t, spots[nm]), _machines(), "%s on the %s" % [t, nm])


## The compost press stands only while the player plants by hand; its ground is free otherwise.
func test_home_compost_press_takes_no_decor_while_planting_by_hand() -> void:
	if _decor() == null:
		fail_test("the home base has no decor")
		return
	var beside: Vector3 = _so().sites.sm.prefab(0).global_transform * Vector3(6.5, 0, 5.5)  # 1.8 m from the press
	var was: int = AutoGrow.force
	AutoGrow.force = 0
	var by_hand: String = _why("path", beside)
	AutoGrow.force = 1
	var by_itself: String = _why("path", beside)
	AutoGrow.force = was
	assert_eq(by_hand, _machines(), "a path beside the compost press")
	assert_ne(by_itself, _machines(), "no press, no machine there")


func test_far_base_build_spots_and_pad_take_no_decor() -> void:
	var sites: OrbitSites = _so().sites
	assert_true(await sites.hop_to(FAR), "the hop to base %d" % FAR)
	var fy: FarYard = FarYard.of(_world)
	var t0: int = Time.get_ticks_msec()
	while (_decor() == null or _decor().hub_index != FAR or fy.spot_node(FAR, "bot_bay") == null) and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	await _ticks(30)
	var d: Decor = _decor()
	assert_not_null(d, "the far base has its decor")
	if d == null:
		return
	assert_eq(d.hub_index, FAR)
	for id: String in FarYard.ORDER:
		var holder: Node3D = fy.spot_node(FAR, id).get_parent() as Node3D
		assert_false(FarYard.is_built(FAR, id), "%s is not built yet" % id)
		for t: String in SOLID:
			assert_eq(_why(t, holder.global_position), _machines(), "%s on base %d's %s spot" % [t, FAR, id])
			assert_eq(_why(t, fy.spot_point(FAR, id)), _machines(), "%s on the E point of base %d's %s spot" % [t, FAR, id])
	# Where a sled called to this base's Sled Post comes down (1.0 x 1.8 m), with only its spot there and with the post.
	var park: Transform3D = (fy.spot_node(FAR, SledPost.ID).get_parent() as Node3D).global_transform * Transform3D(Basis(), SledPost.PARK - SledPost.POST)
	for built: bool in [false, true]:
		if built:
			assert_true(fy.build(FAR, SledPost.ID, true), "the Sled Post is built")
			await _ticks(4)
		for off: Vector3 in [Vector3.ZERO, Vector3(0.45, 0, 0.85), Vector3(-0.45, 0, -0.85), Vector3(0.45, 0, -0.85), Vector3(-0.45, 0, 0.85)]:
			for t: String in SOLID:
				assert_eq(_why(t, park * off), _machines(), "%s on the sled's parking place at %s, post built %s" % [t, str(off), str(built)])
	var pad: Transform3D = sites.sm.pad_xf(FAR)
	for off: Vector3 in [Vector3(0, 0, 0), Vector3(1.6, 0, 2.3), Vector3(-2.0, 0, -2.4)]:
		for t: String in SOLID:
			assert_eq(_why(t, pad * off), _machines(), "%s on base %d's rocket pad at %s" % [t, FAR, str(off)])
	var dep: Depot = fy.depot_spot(FAR)  # still a marked spot: nothing stands before the player builds it
	for t: String in SOLID:
		assert_eq(_why(t, dep.global_position), _machines(), "%s on base %d's scale" % [t, FAR])
	# Open ground well away from the yard still takes one (the rule is not "nowhere").
	var open_cells: int = 0
	for x: int in range(-40, 41, 4):
		for z: int in range(-40, 41, 4):
			if d.place_block_reason("bench", Vector2i(x, z), 0) == "":
				open_cells += 1
	assert_gt(open_cells, 0, "a bench still fits somewhere round base %d" % FAR)
	# A decoration an old save has on a spot stays, and can be picked up (refunded).
	var cell: Vector2i = Decor.cell_at(d.to_local((fy.spot_node(FAR, "bot_bay").get_parent() as Node3D).global_position))
	GameState.world["orbit_decor"] = {str(FAR): {"items": [{"t": "fountain", "x": cell.x, "z": cell.y, "r": 0}]}}
	var old := Decor.new()
	old.hub_index = FAR
	_so().hub_frame.add_child(old)
	old.setup(_world)
	assert_eq(old.items.size(), 1, "the saved fountain on the Bot Bay spot is still there")
	var before: float = GameState.get_currency("cubes").to_float()
	assert_eq(str(old.remove(old.item_at(cell)).get("t", "")), "fountain", "and can be picked up")
	assert_almost_eq(GameState.get_currency("cubes").to_float() - before, 40000.0, 0.5, "for its price")
	old.queue_free()
	_decor().persist_save()
