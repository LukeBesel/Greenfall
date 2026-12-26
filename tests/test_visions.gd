extends GutTest
## [visions] The rare old TVs (story/vision_tvs.gd): where they stand, that each vision is found
## once and kept, what an old save does, and that a playing vision keeps Lumi still, can be ended
## at once and leaves nothing behind. The second half runs in the real world.

const SEEDS: Array[int] = [4471, 12, 90210, 777001, 35]

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary
var _flags: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false


func after_all() -> void:
	InputGuard.release_all()
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	StorySfx.finish_pending()
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)


func after_each() -> void:
	if VisionPlayer.playing():
		VisionPlayer.current.close()
		await _wait(func() -> bool: return not VisionPlayer.playing(), 5.0)
	GameState.flags = _flags


# --- Data -------------------------------------------------------------------------------------

func test_the_data_is_whole() -> void:
	var v: Array = VisionTvs.visions()
	assert_eq(v.size(), 5)
	assert_eq(VisionTvs.slots().size(), v.size(), "a TV for every vision")
	var wren: Dictionary = Economy.read_json("res://data/wren_lines.json")
	var ages: Array = []
	for d: Dictionary in v:
		ages.append(int(d["age"]))
		assert_true(wren.has(str(d["line"])), "WREN has a line for %s" % d["id"])
		for stage: Array in wren[str(d["line"])]:
			for line: String in stage:
				assert_lt(line.length(), 90, "one short line: %s" % line)
				assert_false(line.contains("—"), line)
		for p: String in VisionScenes.files(str(d["scene"])):
			assert_true(ResourceLoader.exists(p), "%s reads %s" % [d["id"], p])
		for b: Array in StorySfx.VISION_BEDS[str(d["scene"])]:
			assert_true(str(b[0]).begins_with("v_"))
	assert_eq(ages, [1, 2, 3, 4, 5], "listed oldest first")
	var gap: float = 0.0
	for i: int in VisionTvs.slots().size():
		var m: float = float(VisionTvs.slots()[i]["minute"])
		assert_gt(m, gap, "later than the one before")
		gap = m
	assert_lt(gap, 140.0, "all of them inside the game's length")


func test_the_seed_shuffles_which_tv_shows_what() -> void:
	var seen: Dictionary = {}
	for s: int in 40:
		var o: Array[String] = VisionTvs.order_for(s)
		assert_eq(o, VisionTvs.order_for(s), "the same game, the same order")
		var set_: Dictionary = {}
		for id: String in o:
			set_[id] = true
		assert_eq(set_.size(), 5, "each vision once")
		seen[str(o)] = true
	assert_gt(seen.size(), 15)


func test_found_once_and_kept_through_a_save() -> void:
	GameState.flags = {}
	assert_eq(VisionTvs.found_ids().size(), 0)
	assert_true(VisionTvs.keep("birds"))
	assert_false(VisionTvs.keep("birds"), "the second time changes nothing")
	assert_true(VisionTvs.keep("sea"))
	assert_false(VisionTvs.keep("no_such_vision"))
	GameState.flags["vision_spots"] = {"9": {"hex": 812, "pos": [10.5, 0.25, -41.0], "yaw": 1.25, "vision": "town"}}
	var back: Variant = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.flags = back
	assert_eq(VisionTvs.found_ids(), ["birds", "sea"] as Array[String])
	var p: Dictionary = VisionTvs.saved_spot(9)
	assert_eq(int(p["hex"]), 812)
	assert_almost_eq((p["pos"] as Vector3).z, -41.0, 0.001)
	assert_eq(str(p["vision"]), "town")


func test_broken_and_old_saves_are_fine() -> void:
	for f: Dictionary in [{}, {"visions_found": 3, "vision_spots": []}, {"visions_found": ["gone", 7], "vision_spots": {"0": {"pos": [1]}}}]:
		GameState.flags = f
		assert_eq(VisionTvs.found_ids().size(), 0)
		assert_true(VisionTvs.saved_spot(0).is_empty())
		assert_true(VisionTvs.keep("sea"))


func test_every_set_builds_and_frees() -> void:
	for pid: String in VisionTvs.planets():
		for d: Dictionary in VisionTvs.visions(pid):
			_build(d)


func _build(d: Dictionary) -> void:
	var st: VisionScenes.Stage = VisionScenes.make(str(d["scene"]))
	assert_not_null(st)
	add_child(st)
	for c: Callable in st.steps():
		c.call()
	for t: float in [0.0, 7.0, 20.0]:
		st.tick(t)
	assert_gt(st.get_child_count(), 6, "%s has its parts" % d["id"])
	st.free()


func test_every_later_planet_has_its_own() -> void:
	var wren: Dictionary = Economy.read_json("res://data/wren_lines.json")
	var ids: Dictionary = {}
	assert_eq(VisionTvs.planets(), ["verdance", "ochre", "tidewell", "rime", "anvil"])
	assert_gte(VisionTvs.total(), 17)
	for pid: String in VisionTvs.planets():
		var v: Array = VisionTvs.visions(pid)
		assert_eq(VisionTvs.slots(pid).size(), v.size(), "%s: a TV for every vision" % pid)
		assert_eq(VisionTvs.total(pid), v.size())
		for i: int in v.size():
			var d: Dictionary = v[i]
			assert_false(ids.has(d["id"]), "one id once: %s" % d["id"])
			ids[d["id"]] = true
			assert_eq(int(d["age"]), i + 1, "listed oldest first")
			if pid == "verdance":
				continue
			assert_false(wren.has("vision_" + str(d["id"])), "its line is in its own file")
			for line: String in [d["name"], d["desc"]] + (d["wren"] as Array):
				assert_false(line.contains("—") or line.contains("!"), line)
			assert_lt(str(d["wren"][0]).length(), 90)
			for p: String in VisionScenes.files(str(d["scene"])):
				assert_true(ResourceLoader.exists(p), "%s reads %s" % [d["id"], p])
			assert_gt(StorySfx.vision_beds(str(d["scene"])).size(), 0, "%s has a sound" % d["id"])


func test_a_later_planets_tv_shows_its_own_place() -> void:
	for pid: String in ["ochre", "tidewell", "rime", "anvil"]:
		var own: Array[String] = []
		for s: Dictionary in VisionTvs.slots(pid):
			own.append(str(s["vision"]))
			assert_eq(str(VisionTvs.vision(str(s["vision"])).get("planet", "")), pid)
		for seed_v: int in SEEDS:
			assert_eq(VisionTvs.order_for(seed_v, pid), own, "the seed never moves them")


func test_a_base_can_keep_ground_free() -> void:
	var slot: Dictionary = {"free": [[-20, -24, 8, 4]]}
	assert_true(VisionTvs.kept_free(slot, Vector3(-6.4, 3.0, -10.3)))
	assert_false(VisionTvs.kept_free(slot, Vector3(30.0, 0.0, -10.0)))
	assert_false(VisionTvs.kept_free({}, Vector3.ZERO))
	for pid: String in VisionTvs.planets():
		for s: Dictionary in VisionTvs.slots(pid):
			for b: Array in s.get("free", []):
				assert_true(b.size() == 4 and float(b[0]) < float(b[2]) and float(b[1]) < float(b[3]), "%s, base %d" % [pid, int(s["site"])])


func test_finds_count_for_their_planet() -> void:
	GameState.flags = {"visions_found": ["sea", "rime_lake", "rime_snow"]}
	assert_eq(VisionTvs.found_ids("rime").size(), 2)
	assert_eq(VisionTvs.found_ids("verdance"), ["sea"] as Array[String])
	assert_eq(VisionTvs.found_ids("anvil").size(), 0)
	assert_eq(VisionTvs.found_ids().size(), 3)


# --- The real world --------------------------------------------------------------------------------

func _start() -> void:
	if is_instance_valid(_world):
		return
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	await _wait(func() -> bool: return _world.get("orbit") != null and (_world.get("orbit") as SliceOrbit).layers != null and _world.get("codex") != null, 240.0)
	await _wait(func() -> bool: return _tv() != null, 20.0)
	_flags = GameState.flags.duplicate(true)


func _wait(until: Callable, s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(until.call()):
		if Time.get_ticks_msec() - t0 > s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _tv() -> VisionTvs:
	var hf: HubFrame = _so().hub_frame
	return hf.node(VisionTvs.HOST_KEY) as VisionTvs if hf else null


func _key(action: String, down: bool) -> void:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var e: InputEventKey = ev.duplicate()
			e.pressed = down
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			return
	fail_test("no key bound to %s" % action)


func test_the_first_tv_stands_in_the_dirt_of_the_first_town() -> void:
	await _start()
	var t: VisionTvs = _tv()
	assert_not_null(t, "the attach line is in planet/sites/orbit_sites.gd")
	if t == null:
		return
	var set_: MeshInstance3D = t.tv.get_node("Set")
	assert_eq(set_.mesh.get_surface_count(), 2, "cabinet and glass")
	assert_false(t._snow == set_.mesh.surface_get_material(VisionTvs.PICTURE), "its own copy: another set stays dark")
	var f: SphereField = _world.field
	var hex: int = f.hex_at(t.tv.global_position)
	assert_false(f.is_clean(hex), "in dirty land")
	assert_eq(int(VisionTvs.saved_spot(0)["hex"]), hex)
	# Cleaning its ground, as robots do, leaves the set where it is.
	var at: Vector3 = t.tv.global_position
	f.force_clean(hex)
	for k: int in 5:
		await get_tree().process_frame
	assert_true(is_instance_valid(t.tv) and t.tv.is_inside_tree() and t.tv.visible)
	assert_eq(t.tv.global_position, at)


## Every rule, on several seeds, at all five places on the route. The first town is standing; the
## others are planned on their land as it is before Lumi gets there.
func test_places_on_several_seeds() -> void:
	await _start()
	var t: VisionTvs = _tv()
	if t == null:
		return
	var f: SphereField = _world.field
	var g: OrbitPlanet = _so().globe
	for slot: Dictionary in VisionTvs.slots():
		var hub: int = int(slot["site"])
		var frame := Node3D.new()
		_world.add_child(frame)
		frame.global_transform = g.sites[hub]["transform"]
		var cells: PackedInt32Array = g.grid.cells_around(int(g.sites[hub]["cell"]), SiteManager.REGION_RINGS)
		var used: Array[Vector3] = t._taken() if hub == 0 else ([] as Array[Vector3])
		var spots: Dictionary = {}
		for s: int in SEEDS:
			var p: Dictionary = VisionTvs.plan(frame, f, cells, slot, used, s)
			assert_false(p.is_empty(), "hub %d, seed %d finds a place" % [hub, s])
			if p.is_empty():
				continue
			gut.p("hub %d seed %d: hex %d, %.0f m out" % [hub, s, int(p["hex"]), VisionTvs._flat(p["pos"])])
			assert_eq(p, VisionTvs.plan(frame, f, cells, slot, used, s), "the same seed, the same place")
			var at: Vector3 = frame.to_global(p["pos"])
			var c: int = f.hex_at(at)
			assert_between(VisionTvs._flat(p["pos"]), float(slot["min_m"]) - 0.5, float(slot["max_m"]) + 0.5)
			assert_false(f.is_water(c), "dry")
			assert_false(f.is_clean(c), "dirty")
			assert_eq(int(f.hex_hub[c]), 0, "not in the yard")
			assert_false(f.terrain.on_service_road(at, 2.0), "not on the service road")
			assert_false(bool(f.keep_out.call(at.normalized())), "not in a house or on a pad")
			assert_eq(TargetReach.for_field(f).reach(at), "", "Lumi can get there")
			var ahead: Vector3 = frame.to_global((p["pos"] as Vector3) + Basis(Vector3.UP, float(p["yaw"])) * Vector3(0, 0, 3.0))
			assert_false(bool(f.keep_out.call(ahead.normalized())), "nothing stands before its glass")
			spots[str(p["pos"])] = true
		assert_gt(spots.size(), 2, "different games, different places")
		frame.free()


func test_an_old_save_gets_its_tv() -> void:
	await _start()
	var hf: HubFrame = _so().hub_frame
	GameState.flags.erase("vision_spots")
	GameState.flags.erase("visions_found")
	var old: Node = _tv()
	hf.remove_child(old)
	old.free()
	hf._build(VisionTvs.HOST_KEY)
	assert_not_null(_tv())
	assert_false(VisionTvs.saved_spot(0).is_empty(), "chosen now, and saved")
	# Built again (Lumi left and came back): the same spot, even with everything round it cleaned.
	var at: Vector3 = _tv().tv.position
	old = _tv()
	hf.remove_child(old)
	old.free()
	hf._build(VisionTvs.HOST_KEY)
	assert_almost_eq(_tv().tv.position, at, Vector3.ONE * 0.01)


## A street lamp or a bench is in no list of what stands in a town: two sets in forty stood in one.
func test_a_set_keeps_out_of_solid_things() -> void:
	await _start()
	var hf: HubFrame = _so().hub_frame
	var f: SphereField = _world.field
	var slot: Dictionary = VisionTvs.slots()[0]
	var none: Array[Vector3] = []
	var p: Dictionary = VisionTvs.plan(hf, f, hf.region(), slot, none, 4471)
	var lamp := StaticBody3D.new()
	lamp.collision_layer = PhysLayers.PROP
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.position.y = 0.5
	lamp.add_child(cs)
	hf.add_child(lamp)
	for ahead: float in [0.0, 1.2]:
		lamp.position = (p["pos"] as Vector3) + Basis(Vector3.UP, float(p["yaw"])) * Vector3(0, 0, ahead)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var q: Dictionary = VisionTvs.plan(hf, f, hf.region(), slot, none, 4471)
		assert_gt((q["pos"] as Vector3).distance_to(lamp.position), 0.9, "%.1f m before the glass" % ahead)
		assert_false(q == p, "another place, or turned away")
	lamp.free()


## Land Lumi has not been near has no heaps yet when the spot is chosen: they came later, onto the set.
func test_no_heap_stands_on_a_set() -> void:
	await _start()
	var f: SphereField = _world.field
	var hf: HubFrame = _so().hub_frame
	var had: Dictionary = VisionTvs.saved_spot(0)
	var ways: Array[bool] = [true, false]  # a heap that is there already; one its cell gets later
	for laid: bool in ways:
		var at := Vector3.INF
		var cell: int = -1
		for c: int in hf.region():
			if (f.materialized[c] == 1) == laid and int(f.hex_hub[c]) == 0 and f.cells.is_dirty(c) and not f.is_water(c):
				var heaps: Array = f.hex_piles[c] if laid else f._roll_piles(c).map(func(p: TrashPiles.Pile) -> Vector4: return p.shape)
				if not heaps.is_empty():
					at = f.pile_transform(c, heaps[0]).origin
					cell = c
					break
		if cell < 0:
			gut.p("no such heap (laid %s)" % laid)
			continue
		var here: Vector3 = hf.to_local(at)
		GameState.flags["vision_spots"] = {"0": {"hex": cell, "pos": [here.x, here.y, here.z], "yaw": 0.0, "vision": "sea"}}
		var old: Node = _tv()
		hf.remove_child(old)
		old.free()
		hf._build(VisionTvs.HOST_KEY)
		f.materialize(cell)
		assert_almost_eq(f.ground_height(cell, at), 0.0, 0.01, "no heap over the set (laid %s)" % laid)
		for pile: Vector4 in f.hex_piles[cell]:
			assert_gt(f.grid.great_circle_m(f.pile_transform(cell, pile).origin.normalized(), at.normalized()), pile.z, "nor beside it")
	GameState.flags["vision_spots"] = {"0": {"hex": int(had["hex"]), "pos": [had["pos"].x, had["pos"].y, had["pos"].z], "yaw": had["yaw"], "vision": had["vision"]}}
	var last: Node = _tv()
	hf.remove_child(last)
	last.free()
	hf._build(VisionTvs.HOST_KEY)


func test_tuning_in_keeps_lumi_still_and_ends_at_once() -> void:
	await _start()
	var t: VisionTvs = _tv()
	var lumi: Patch = _world.get("patch")
	GameState.flags.erase("visions_found")
	t.use()
	assert_true(VisionPlayer.playing())
	assert_true(VisionTvs.is_found(t.vision_id), "kept as soon as it is tuned in")
	assert_null(VisionPlayer.open(_world, "sea"), "one at a time")
	var got: bool = await _wait(func() -> bool: return VisionPlayer.current.phase == VisionPlayer.Phase.PLAY, 60.0)
	assert_true(got, "the picture comes")
	assert_true(get_viewport().disable_3d, "the game's own 3D rests")
	var si: SphereInput = lumi.input as SphereInput
	if si:
		assert_true(si.keys_withheld())
	var from: Vector3 = lumi.global_position
	_key("move_forward", true)
	for k: int in 40:
		await get_tree().physics_frame
	_key("move_forward", false)
	assert_lt(from.distance_to(lumi.global_position), 0.15, "Lumi stands still")
	_key(JunoHub.ask("codex"), true)
	_key(JunoHub.ACTION, false)
	await get_tree().process_frame
	assert_false((_world.get("codex") as CodexScreen).is_open, "no screen opens over it")
	_key("ui_cancel", true)
	_key("ui_cancel", false)
	var took: float = 0.0  # in game time, so a busy computer changes nothing
	while VisionPlayer.playing() and took < 2.0:
		await get_tree().process_frame
		took += minf(get_process_delta_time(), 0.1)
	assert_lt(took, 0.6, "Esc ends it at once")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(get_viewport().disable_3d)
	assert_true((lumi.input as PlayerInput).enabled, "Lumi can go on")
	assert_false(lumi.cine_hold)
	assert_false(_so().any_screen_open(), "and the pause menu did not open")
	assert_null(_world.get_node_or_null("VisionPlayer"), "nothing is left of it")
	assert_false(Audio.is_music_hushed())


func test_a_pause_under_it_waits_and_gives_nothing_back_early() -> void:
	await _start()
	var p: VisionPlayer = VisionPlayer.open(_world, "sea")
	await _wait(func() -> bool: return p.phase == VisionPlayer.Phase.PLAY, 60.0)
	(_world.get("pause_menu") as PauseMenu).open_menu()
	var at: float = p.picture_t
	for k: int in 10:
		await get_tree().process_frame
	assert_almost_eq(p.picture_t, at, 0.12, "the picture waits")
	(_world.get("pause_menu") as PauseMenu).close_menu()
	for k: int in 6:
		await get_tree().process_frame
	assert_true(VisionPlayer.playing())
	assert_false((_world.get("patch").input as PlayerInput).enabled, "still held")
	p.close()
	await _wait(func() -> bool: return not VisionPlayer.playing(), 3.0)
	assert_true((_world.get("patch").input as PlayerInput).enabled)


func test_the_codex_lists_them_by_age_and_plays_one_again() -> void:
	await _start()
	GameState.flags["visions_found"] = ["town", "sea"]
	var cx: CodexScreen = _world.get("codex")
	_so().open_codex("codex")
	await get_tree().process_frame
	var names: Array[String] = []
	for b: Node in cx.find_children("*", "Button", true, false):
		if (b as Button).text.left(4).contains(".  "):
			names.append((b as Button).text)
	assert_eq(names.size(), 5, str(names))
	if names.size() == 5:
		assert_eq(names[0], "1.  The warm sea")
		assert_eq(names[1], "2.  ? ? ?")
		assert_eq(names[3], "4.  A summer evening")
	cx._watch_vision("town")
	assert_true(await _wait(func() -> bool: return VisionPlayer.playing(), 5.0), "it plays again")
	assert_false(cx.is_open)
	VisionPlayer.current.close()
	assert_true(await _wait(func() -> bool: return cx.is_open, 5.0), "and comes back to the Codex")
	cx.close_screen()
	assert_eq(VisionTvs.found_ids().size(), 2, "watching again counts nothing")
