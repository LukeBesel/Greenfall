extends GutTest
## [eggs2] Collectible gnomes (EggCollect / EggDisplay), the jukebox hushing the score, the
## telescope placed away from spawn, and the TV's broadcast.

var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary


func before_each() -> void:
	DevHooks.args["close-planets"] = true  # [planets] these checks are the one-planet release's: every planet after Verdance shut
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = GameState.currencies.duplicate()
	GameState.flags = {}


func after_each() -> void:
	DevHooks.args.erase("close-planets")
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur
	Audio.unhush_music("jukebox")
	Audio.unhush_music("test")
	Audio.step_hush(10.0)


func _field(seed_v: int) -> HexField:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	var f := HexField.new(9, 3.2, seed_v, CityLayout.new(seed_v, 150.0, false))
	f.generate(types, Vector2i(6, 12))
	return f


func _defs() -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in Economy.read_json("res://data/eggs.json").get("eggs", []):
		out[str(e["id"])] = e
	return out


## E pressed twice in a row: the snail stayed a little higher each time, and a screen stayed bright in the
## colour of its flash.
func test_a_second_press_leaves_nothing_moved_or_bright() -> void:
	var eggs: EasterEggs = autofree(EasterEggs.new())
	var snail: Node3D = add_child_autofree(Node3D.new())
	eggs._hop(snail)
	await wait_seconds(0.12)
	assert_gt(snail.position.y, 0.02, "it hops")
	eggs._hop(snail)
	await wait_seconds(0.7)
	assert_almost_eq(snail.position.y, 0.0, 0.001, "and comes down where it was")
	var screen: MeshInstance3D = add_child_autofree(MeshInstance3D.new())
	var glass := StandardMaterial3D.new()
	glass.emission = Color(0.0, 0.0, 1.0)
	glass.emission_energy_multiplier = 0.5
	screen.material_override = glass
	eggs._flash(screen, Color(1.0, 0.0, 0.0), 4.0)
	await wait_seconds(0.4)
	eggs._flash(screen, Color(1.0, 0.0, 0.0), 4.0)
	await wait_seconds(2.6)
	var now: StandardMaterial3D = screen.material_override
	assert_eq(now.emission, Color(0.0, 0.0, 1.0), "its own colour again")
	assert_almost_eq(now.emission_energy_multiplier, 0.5, 0.001)


func test_gnomes_are_collectible_pickups() -> void:
	var g: Dictionary = _defs()["gnomes"]
	assert_true(bool(g.get("collect", false)))
	assert_eq(str(g.get("prompt", "")), "E   pick up gnome")
	assert_eq(int(g.get("parts", 0)), 5)


func test_collect_counts_once_per_part() -> void:
	assert_eq(EggCollect.count("gnomes"), 0)
	assert_eq(EggCollect.add("gnomes", 2), 1)
	assert_eq(EggCollect.add("gnomes", 2), 1, "the same gnome twice still counts once")
	assert_eq(EggCollect.add("gnomes", 0), 2)
	assert_true(EggCollect.has_part("gnomes", 0))
	assert_false(EggCollect.has_part("gnomes", 4))
	assert_false(EggCollect.is_complete("gnomes", 5))


func test_old_save_seen_gnomes_count_as_collected() -> void:
	# Old saves stored walked-past gnomes under the same key.
	GameState.flags["egg_gnomes_parts"] = [1.0, 3.0]  # as a loaded save hands them back
	assert_eq(EggCollect.count("gnomes"), 2)
	assert_true(EggCollect.has_part("gnomes", 3))
	assert_eq(EggCollect.add("gnomes", 1), 2, "a loaded part is not added twice")


func test_gnome_bed_shows_collected_and_salutes() -> void:
	GameState.flags["egg_gnomes_parts"] = [0, 4]
	var d: EggDisplay = EggDisplay.make("gnomes", 5, "GNOME PATROL", func(i: int) -> Node3D: return EggProps.build("gnome", i))
	add_child_autofree(d)
	assert_eq(d.figures.size(), 5)
	assert_true(d.figures[0].visible)
	assert_false(d.figures[1].visible)
	assert_eq((d.get_node("Count") as Label3D).text, "2 / 5")
	EggCollect.add("gnomes", 1)
	d.pop_in(1)
	assert_true(d.figures[1].visible)
	var target := Vector3(2, 0, 3)
	var hidden := d.figures[2].rotation
	var before := get_tree().get_processed_tweens()
	d.salute(d.to_global(target))
	for tw: Tween in get_tree().get_processed_tweens():
		if tw not in before:
			tw.custom_step(2.0)  # Finish the staggered turns without waiting in real time.
	for i: int in [0, 1, 4]:
		var figure := d.figures[i]
		var to := target - figure.position
		assert_almost_eq(figure.rotation.y, atan2(to.x, to.z), 0.001, "figure %d faces Lumi" % i)
	assert_eq(d.figures[2].rotation, hidden, "an empty slot does not salute")


func test_no_base_display_for_collectibles() -> void:
	assert_false(_defs()["gnomes"].has("display"), "collectibles go to Lumi's collection and the Museum, not the yard")


func test_museum_lists_every_collectible_kind() -> void:
	var kinds: Array = []
	var ids: Array = []
	for x: Dictionary in Museum.exhibits():
		kinds.append(str(x["kind"]))
		ids.append(str(x["id"]))
		assert_true(str(x.get("name", "")) != "", "%s has a name" % x["id"])
		assert_true(Museum.hint(x) != "", "%s has a hint" % x["id"])
		if str(x["kind"]) in ["egg", "egg_parts"]:
			assert_true(_defs().has(str(x["ref"])), "%s refers to a real egg" % x["id"])
		if str(x["kind"]) == "relic":
			assert_false(Homeward.relic_def(str(x["ref"])).is_empty(), "%s is a real relic" % x["id"])
	for k: String in ["egg_parts", "egg", "eggs", "shards", "trinkets"]:
		assert_has(kinds, k)
	# [one planet] The four planet relics are exhibits only once their planets are open.
	assert_does_not_have(kinds, "relic")
	DevHooks.args["open-planets"] = true
	var open_kinds: Array = Museum.exhibits().map(func(x: Dictionary) -> String: return str(x["kind"]))
	DevHooks.args.erase("open-planets")
	assert_eq(open_kinds.count("relic"), 4)
	for x: Dictionary in Museum.cfg()["exhibits"]:
		if str(x["kind"]) == "relic":
			assert_false(Homeward.relic_def(str(x["ref"])).is_empty(), "%s is a real relic" % x["id"])
	for id: String in ["gnomes", "biscuit", "time_capsule", "broadcast", "shards"]:
		assert_has(ids, id)
	var cost: Dictionary = Museum.cost()
	for c: String in cost:
		assert_has(["cubes", "parts", "seeds"], c, "museum cost uses the three currencies")


func test_museum_progress_and_completion() -> void:
	var g: Dictionary = Museum.exhibit("gnomes")
	assert_eq(Museum.progress(g), Vector2i(0, 5))
	EggCollect.add("gnomes", 0)
	EggCollect.add("gnomes", 3)
	assert_eq(Museum.progress(g), Vector2i(2, 5))
	assert_false(Museum.is_full(g))
	GameState.flags["egg_tv"] = true
	assert_true(Museum.is_full(Museum.exhibit("broadcast")))
	GameState.flags["museum_built"] = true
	assert_false(Museum.complete())
	assert_false(Museum.check_complete(), "not every plinth is full")
	assert_false(bool(GameState.flags.get("museum_complete", false)))


func test_museum_is_not_there_at_the_start() -> void:
	var hw: Dictionary = Homeward.state().duplicate(true)
	Homeward.state()["answered"] = false
	assert_false(Museum.unlocked(), "locked until Lumi has reached the next planet (tests/test_museum_hall.gd)")
	assert_ne(Museum.blocker(), "")
	for k: String in hw:
		Homeward.state()[k] = hw[k]


func test_museum_builds_with_ghosts_for_missing() -> void:
	GameState.flags["museum_built"] = true
	GameState.flags["egg_tv"] = true
	EggCollect.add("gnomes", 1)
	var m := Museum.new()
	add_child_autofree(m)
	m._build_hall(false)
	assert_eq(m.plinths.size(), Museum.shown().size())
	assert_not_null(m.gnome_bed)
	assert_true(m.gnome_bed.figures[1].visible)
	assert_false(m.gnome_bed.figures[0].visible, "a ghost stands in the empty slot")


func test_jukebox_hushes_music_until_lumi_walks_away() -> void:
	var eggs := EasterEggs.new()
	add_child_autofree(eggs)
	var box := Node3D.new()
	eggs.add_child(box)
	eggs._jukebox_node = box
	eggs._play_jukebox()
	assert_true(Audio.is_music_hushed(), "the waltz silences the score")
	Audio.step_hush(Audio.HUSH_FADE_S * 0.5)
	assert_almost_eq(Audio.get_hush(), 0.5, 0.05, "fades, not cuts")
	Audio.step_hush(Audio.HUSH_FADE_S)
	assert_eq(Audio.get_hush(), 1.0)
	var mus: int = AudioServer.get_bus_index("Music")
	assert_true(AudioServer.is_bus_mute(mus), "background music fully out while the jukebox plays")
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index("Songs")), "the jukebox also fades out recorded songs")
	eggs.update_jukebox(Vector3(5, 0, 0))
	assert_true(Audio.is_music_hushed(), "still playing close by")
	eggs.update_jukebox(Vector3(EasterEggs.JUKEBOX_LEAVE_M + 1.0, 0, 0))
	assert_false(Audio.is_music_hushed(), "walking away brings the music back")
	Audio.step_hush(Audio.HUSH_FADE_S * 2.0)
	assert_eq(Audio.get_hush(), 0.0)
	assert_eq(AudioServer.is_bus_mute(mus), Settings.music_volume <= 0.0001)


func test_jukebox_end_restores_music() -> void:
	var eggs := EasterEggs.new()
	add_child_autofree(eggs)
	var box := Node3D.new()
	eggs.add_child(box)
	eggs._jukebox_node = box
	eggs._play_jukebox()
	assert_true(Audio.is_music_hushed())
	eggs._jukebox_player.finished.emit()
	assert_false(Audio.is_music_hushed(), "the waltz ending fades the score back in")


func test_hush_owners_stack() -> void:
	Audio.hush_music("test")
	Audio.hush_music("jukebox")
	Audio.unhush_music("jukebox")
	assert_true(Audio.is_music_hushed())
	Audio.unhush_music("test")
	assert_false(Audio.is_music_hushed())


func test_telescope_is_far_from_spawn() -> void:
	var defs: Dictionary = _defs()
	var ids: Array[String] = []
	for id: String in defs:
		if bool(defs[id].get("starter", false)):
			ids.append(id)
	for seed_v: int in [7, 1234, 98765]:
		var field: HexField = _field(seed_v)
		var plan: Array[Dictionary] = EasterEggs.plan_spots(field, ids, defs, [Vector3.ZERO])
		var found_it: bool = false
		for p: Dictionary in plan:
			if p["id"] == "stars":
				found_it = true
				var pos: Vector3 = p["pos"]
				assert_gt(Vector2(pos.x, pos.z - EasterEggs.SPAWN_Z).length(), 25.0, "seed %d: telescope out of the start area" % seed_v)
				assert_false(field.is_water(field.hex_at(pos)))
		assert_true(found_it, "seed %d: telescope placed" % seed_v)


func test_telescope_move_keeps_other_eggs_in_place() -> void:
	var defs: Dictionary = _defs()
	var ids: Array[String] = ["duck", "stars", "tv"]
	var field: HexField = _field(4242)
	var a: Array[Dictionary] = EasterEggs.plan_spots(field, ids, defs, [])
	var near: Dictionary = defs.duplicate(true)
	near["stars"].erase("min_spawn_dist")
	var b: Array[Dictionary] = EasterEggs.plan_spots(field, ids, near, [])
	assert_eq(a.size(), 3)
	for i: int in a.size():
		if a[i]["id"] != "stars":
			assert_eq(a[i]["pos"], b[i]["pos"], "%s stays put" % a[i]["id"])


func test_globe_vending_leaves_the_road_without_rerolling_other_finds() -> void:
	var grid := SphereGrid.for_hex_size(4, 10.0)
	var terrain := SphereTerrain.new(grid)
	var pad := terrain.reserve_site(0, 80.0)
	var f := SphereField.new(grid, terrain, SphereCells.new(grid.cell_count()))
	var town := VerdanceSite.new()
	add_child_autofree(town)
	town.layout = CityLayout.new()
	var eggs := EasterEggs.new()
	add_child_autofree(eggs)
	eggs.global_transform = terrain.site_transform(pad)
	eggs.frame_cells = pad.cells
	var road := Vector3(18, 0, 0)
	var plan: Array[Dictionary] = [
		{"id": "vending", "pos": road, "hex": f.hex_at(eggs.to_global(road)), "yaw": 0.0},
		{"id": "duck", "pos": Vector3(18, 0, 12), "yaw": 0.3}]
	var before := plan.duplicate(true)
	GameState.flags["egg_vending"] = true
	f.keep_out = func(_dir: Vector3) -> bool: return true
	eggs._move_road_vending(town, f, plan, [])
	assert_eq(plan, before, "keep a find if every nearby spot is blocked")
	f.keep_out = Callable()
	eggs._move_road_vending(town, f, plan, [])
	var spot: Vector3 = plan[0].pos
	assert_eq(town.layout.surface_at(spot.x, spot.z), CityLayout.Surface.SIDEWALK)
	assert_lt(spot.distance_to(road), 9.1)
	assert_eq(plan[0].hex, f.hex_at(eggs.to_global(spot)))
	assert_eq(TargetReach.for_field(f).reach(eggs.to_global(spot)), "")
	assert_true(EasterEggs.is_found(plan[0].id))
	assert_eq(plan[1], before[1])
	eggs._move_road_vending(town, f, plan, [])
	assert_eq(plan[0].pos, spot, "leave a machine already on the pavement in place")


func test_tv_broadcast_tells_the_story() -> void:
	assert_between(TvBroadcast.FRAMES.size(), 5, 7)
	var caps: Array[String] = []
	for i: int in TvBroadcast.FRAMES.size():
		caps.append(TvBroadcast.caption(i))
	assert_has(caps, "MINING RIGS LAND ON EVERY WORLD")
	assert_has(caps, "EVACUATION: ALL RESIDENTS TO THE CRADLE")
	assert_eq(str(TvBroadcast.FRAMES[-1]["kind"]), "static", "ends in static")


func test_tv_broadcast_plays_through_and_can_close() -> void:
	var b := TvBroadcast.new()
	add_child_autofree(b)
	b.start()
	var done: Array = [false]
	b.finished.connect(func() -> void: done[0] = true)
	for k: int in 3:
		var line := tr(TvBroadcast.caption(k))
		b._process(maxf(TvBroadcast.FRAME_S, Subtitles.total_time(line, Settings.subtitle_hold)))
		assert_eq(b.frame, k + 1)
	assert_eq(b.frame, 3)
	b.picture.queue_redraw()
	await wait_process_frames(2)
	b.close()
	assert_true(done[0])
