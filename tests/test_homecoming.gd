extends GutTest


func test_dock_approach_flies_nose_first_and_stops_at_the_collar() -> void:
	var start := Vector3(10, -46, 16)
	var contact := Vector3(13.0, 8.0 - CradleShip.radius_at(CradleShip.DOCK_Z) - 0.62, 0.0)
	var last := Homecoming.dock_pose(start, contact, 0.0)
	assert_eq(last.origin, start)
	var worst_alignment := 1.0
	var worst_roll := 1.0
	var closest := INF
	for i: int in range(1, 121):
		var pose := Homecoming.dock_pose(start, contact, i / 120.0)
		var travel := pose.origin - last.origin
		worst_alignment = minf(worst_alignment, pose.basis.z.normalized().dot(travel.normalized()))
		worst_roll = minf(worst_roll, pose.basis.x.normalized().dot(last.basis.x.normalized()))
		closest = minf(closest, contact.y - (pose * Homecoming.dock_nose()).y)
		last = pose
	assert_gt(worst_alignment, 0.999, "the nose tracks actual movement through the bend")
	assert_gt(worst_roll, 0.999, "the ship keeps its roll as the approach becomes vertical")
	assert_gt(closest, -0.001, "the nose never penetrates the docking collar")
	assert_lt((last * Homecoming.dock_nose()).distance_to(contact), 0.001)
	assert_lt(last.basis.z.normalized().distance_to(Vector3.UP), 0.001)
	assert_eq(Homecoming.dock_pose(start, contact, 1.2), last, "hold the dock until the cut")


func test_the_pilot_carries_the_seedlings_forward_and_sets_them_down_once() -> void:
	var lumi := PatchModel.new()
	lumi.preview_variant = "aurora"
	add_child_autofree(lumi)
	lumi.set_process(false)
	lumi.holding = true
	var table := Vector3(0, Homecoming.TABLE_TOP, 0)
	var last := Vector3.ZERO
	var greatest_step := 0.0
	var lowest_over_table := INF
	var travel := Homecoming.vault_pose(5.8).origin - Homecoming.vault_pose(0.0).origin
	# The hover lift is vertical. Check heading on the deck and clearance separately.
	assert_gt((-Homecoming.vault_pose(0.0).basis.z).dot(travel.slide(Vector3.UP).normalized()), 0.99)
	for i: int in 201:
		var t := i / 24.0
		lumi.transform = Homecoming.vault_pose(t)
		lumi.holding = t < Homecoming.TRAY_DOWN_S
		lumi._process(1.0 / 24.0)
		var hand := lumi.claw_point() + Vector3.UP * 0.02
		var tray := Homecoming.tray_position(hand, table, t)
		if tray.z + 0.21 >= -0.535:  # 42 cm tray crossing the planter rim
			lowest_over_table = minf(lowest_over_table, tray.y)
		if i == 96:
			assert_eq(tray, hand, "the tray travels with the same claw as in the opening")
			assert_lt(lumi.to_local(tray).z, 0.0, "the seedlings are in front of the pilot")
		if t > 5.0:
			greatest_step = maxf(greatest_step, tray.distance_to(last))
		last = tray
	assert_lt(greatest_step, 0.065, "no single-frame jump from the claw to the table")
	assert_gte(lowest_over_table, table.y - 0.001, "the tray clears the planter rim")
	assert_lt(last.distance_to(table), 0.001, "the tray stays put after the claw moves away")


func test_every_line_ends_before_the_next_and_on_its_own_picture() -> void:
	var was: String = Settings.locale_override
	for id: String in ["en", "de", "fr", "es", "pt_BR", "zh_CN", "ja"]:
		Settings.locale_override = id
		Settings.apply_language()
		var all: Array = Homecoming.film_lines(true)
		for lines: Array in all + Homecoming.film_lines(false):
			var at: Array[float] = Homecoming.line_times(lines)
			for i: int in lines.size():
				assert_gte(at[i + 1] - at[i], Subtitles.total_time(Homecoming._spoken(lines[i])), "%s: %s" % [id, lines[i][0]])
		gut.p("%s: %.0f s of film" % [id, Homecoming.film_length()])
		assert_lt(Homecoming.film_length(), 100.0 if id == "en" else 115.0, "%s: the film stays short" % id)
	Settings.locale_override = was
	Settings.apply_language()


func _stage() -> SpaceStage:
	var st := SpaceStage.new()
	add_child_autofree(st)
	st.set_live(false)
	return st


func test_small_hits_throw_small_sparks_and_the_ark_keeps_its_long_ones() -> void:
	var st := _stage()
	for hit: Array in [[0.25, 0.4], [1.7, 1.6]]:
		st._fx.clear()
		st.blast(Vector3.ZERO, hit[0], Color.WHITE, false)
		assert_gt(st._fx.size(), 0)
		var longest := 0.0
		for f: Dictionary in st._fx:
			longest = maxf(longest, (f["node"] as Node3D).scale.z)
		assert_lte(longest, float(hit[1]) + 0.001, "hit of size %.2f" % hit[0])
		if hit[0] > 1.0:
			assert_gt(longest, 0.6, "a hit on the ark still throws metre-long streaks")


func test_small_pieces_shrink_away_and_never_jump_in_size() -> void:
	var st := _stage()
	st.set_process(false)
	st.show_set("vault")
	st.leaf(SpaceStage.VAULT_AT, Vector3.UP, 0.28, 0.25)
	st.sparks(SpaceStage.VAULT_AT, 6, 1.0, Vector3.ZERO, 0.25)
	var last: Array[float] = []
	for f: Dictionary in st._fx:
		last.append((f["node"] as Node3D).scale.z)
	var pieces: Array[Dictionary] = st._fx.duplicate()
	for step: int in 80:
		st._process(0.05)
		for i: int in pieces.size():
			if is_instance_valid(pieces[i]["node"]) and float(pieces[i]["life"]) > 0.0:
				var now: float = (pieces[i]["node"] as Node3D).scale.z
				assert_lte(now, last[i] + 0.001, "piece %d only gets smaller" % i)
				last[i] = now
	assert_true(st._fx.is_empty(), "all gone")


func test_the_tray_gets_a_soft_glow_with_leaves_and_no_blast() -> void:
	var st := _stage()
	st.show_set("vault")
	st.soft_glow(SpaceStage.VAULT_AT + Vector3.UP, 0.75, Color.GREEN, 9, 0.3)
	var glow: Node3D = st.root_of("vault").get_node("SoftGlow")
	assert_eq(st._fx.size(), 9, "nine leaves")
	for f: Dictionary in st._fx:
		assert_gt((f["vel"] as Vector3).y, 0.0, "leaves lift")
		assert_lt((f["node"] as Node3D).scale.x, 0.1, "small leaves")
	assert_eq(st.shake, 0.0, "the room does not shake")
	var brightest := 0.0
	var light: OmniLight3D = glow.get_child(1)
	for i: int in 200:
		await get_tree().process_frame
		if not is_instance_valid(glow):
			break
		brightest = maxf(brightest, light.light_energy)
	assert_lt(brightest, 1.2, "a glow, not a flash")
	assert_false(is_instance_valid(glow), "it goes by itself")


func test_the_last_picture_holds_the_ark_the_rocket_and_the_green_planet() -> void:
	var st := _stage()
	st.ark.rotation = Vector3(0, -PI * 0.5, 0)
	st.ark.position = Vector3(0, 8, 0)
	var dock := st.ark.dock_world()
	for u: float in [0.85, 1.0]:
		var view := Homecoming.space_view(u, dock + Vector3.DOWN * 2.0)
		st.aim(view[0], view[1], 42.0)
		var cam := Transform3D(st.cam.global_transform).affine_inverse()
		# Half the picture is tan(21 deg) tall at one metre; the letterbox takes a fifth of it.
		var tall := tan(deg_to_rad(21.0)) * 0.8
		var wide := tan(deg_to_rad(21.0)) * 16.0 / 9.0
		for p: Vector3 in [dock, st.ark.to_global(Vector3(0, 0, -28)), st.ark.to_global(Vector3(0, 0, 22)), st.ark.dome_world()]:
			var q := cam * p
			assert_lt(absf(q.y / q.z), tall, "inside the letterbox at %.2f" % u)
			assert_lt(absf(q.x / q.z), wide, "inside the frame at %.2f" % u)
		# The planet's edge straight ahead sits above the lower bar.
		var to_core := st.planet.global_position - st.cam.global_position
		var edge := asin(SpaceStage.PLANET_R / to_core.length())
		var below := (-st.cam.global_basis.z).angle_to(to_core)
		assert_lt(below - edge, atan(tall) * 0.6, "Verdance stays in view at %.2f" % u)
	assert_gt(Homecoming.space_view(1.0, dock)[0].distance_to(Homecoming.space_view(0.9, dock)[0]), 0.3, "the camera still moves after docking")


func test_the_waking_lights_run_along_the_hull_to_the_bay() -> void:
	var ark := CradleShip.new()
	add_child_autofree(ark)
	for step: int in 11:
		SystemProps.wake_ark(ark, step / 10.0, step * 0.5)
	assert_eq(ark.find_children("HomeWake*", "", true, false).size(), 1, "built once")
	var spots: Array[Vector3] = ark.get_node("HomeWake").get_meta("spots")
	assert_gt(spots.size(), 20)
	for i: int in range(1, spots.size()):
		assert_lte(absf(spots[i].z - CradleShip.DOCK_Z), absf(spots[i - 1].z - CradleShip.DOCK_Z), "each one is nearer the bay")
	var last := float(spots.size() - 1) / spots.size()
	assert_eq(SystemProps.wake_level(0.0, 0.0), 0.0, "asleep")
	assert_eq(SystemProps.wake_level(0.5, 0.0), 1.0, "the far end first")
	assert_eq(SystemProps.wake_level(0.5, last), 0.0, "the bay last")
	assert_eq(SystemProps.wake_level(1.0, last), 1.0, "all awake")


# --- The way home, the sill and the windows -------------------------------------------------

class Stub extends Node3D:
	var hud: Node
	var patch: Node3D
	var wren: Node
	var music: Node
	var rocket: Node


var _kept: Array = []


func _earned(treasures: Array, relics: Array, green: bool = true) -> void:
	_kept = [GameState.flags, GameState.stats, CradleMode.profile, SaveManager.enabled]
	GameState.flags = {"treasures": treasures}
	GameState.stats = {}
	SaveManager.enabled = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.state()["drive"] = 7
	for k: int in Homeward.planets().size():
		Homeward.state()["pct"][str(Homeward.planet_def(k)["id"])] = 1.0 if green else 0.5
	Homeward.relics().append_array(relics)


func after_each() -> void:
	Engine.time_scale = 1.0
	if not _kept.is_empty():
		GameState.flags = _kept[0]
		GameState.stats = _kept[1]
		CradleMode.profile = _kept[2]
		SaveManager.enabled = _kept[3]
		_kept = []
	Homecoming.playing = false
	get_tree().paused = false
	Audio.set_music_mood("explore")


func test_the_way_home_passes_every_world_once_in_the_order_of_the_journey() -> void:
	var ids: Array = HomecomingWorlds.list().map(func(d: Dictionary) -> String: return d["id"])
	assert_eq(ids, Homeward.planets().map(func(d: Dictionary) -> String: return d["id"]))
	assert_eq(Homecoming.WORLD_LINES.size(), ids.size())
	assert_eq(HomecomingWorlds.healed(0.0), 0.0, "it opens on the world as it was")
	var world_s := float(HomecomingWorlds.cfg()["world_s"])
	assert_eq(HomecomingWorlds.healed(world_s - 1.0), 1.0, "and there is time to look at it as it is")
	assert_eq(HomecomingWorlds.extra(world_s - 1.0), 1.0)


func test_only_what_this_save_found_stands_on_the_sill() -> void:
	_earned(["harmonica", "thermos", "no_such_thing"], ["rime_core"])
	assert_eq(HomecomingShelf.finds().map(func(f: Dictionary) -> String: return f["id"]), ["harmonica", "thermos", "rime_core"])
	assert_eq(Homecoming.shelf_line(), Homecoming.SHELF_SOME)
	var sill := HomecomingShelf.new()
	add_child_autofree(sill)
	await sill.raise()
	assert_eq(sill.things.size(), 3)
	assert_eq(sill.last["id"], "rime_core", "he sets the last one down himself")
	GameState.flags["treasures"] = []
	assert_eq(Homecoming.shelf_line(), Homecoming.SHELF_GIFTS)
	Homeward.relics().clear()
	assert_true(HomecomingShelf.finds().is_empty(), "nothing found, nothing shown")


func test_a_full_sill_has_room_for_everything() -> void:
	var all: Array = []
	var relics: Array = []
	for d: Dictionary in Homeward.planets():
		all.append_array(Treasures.list(str(d["id"])).map(func(x: Dictionary) -> String: return x["id"]))
		if str(d.get("relic", "")) != "":
			relics.append(d["relic"])
	_earned(all, relics)
	assert_eq(Homecoming.shelf_line(), Homecoming.SHELF_NELL)
	var sill := HomecomingShelf.new()
	add_child_autofree(sill)
	await sill.raise()
	assert_eq(sill.things.size(), all.size() + relics.size())
	for i: int in sill.things.size():
		var a: Dictionary = sill.things[i]
		var box: AABB = HomecomingShelf.bounds(a["node"])
		assert_almost_eq(box.position.y, 0.0, 0.002, "%s stands on the board" % a["id"])
		assert_lt(box.size.y, HomecomingShelf.TALLEST + 0.01)
		for j: int in i:
			var b: Dictionary = sill.things[j]
			assert_gt((a["pos"] as Vector3).distance_to(b["pos"]), HomecomingShelf.WIDEST * 0.95, "%s and %s do not touch" % [a["id"], b["id"]])


func test_the_settlers_windows_come_on_one_by_one() -> void:
	var st := _stage()
	st.ark.rotation = Vector3(0, -PI * 0.5, 0)
	st.ark.position = Vector3(0, 8, 0)
	var w := HomecomingWindows.on(st.ark, Homecoming.space_view(1.0, Vector3.ZERO)[0])
	gut.p("%d windows" % w.count())
	assert_gt(w.count(), 40)
	assert_eq(HomecomingWindows.level(0.0, 0.0), 0.0, "asleep")
	assert_eq(HomecomingWindows.level(1.0, 1.0), 1.0, "all awake")
	var lit := func(k: float) -> int:
		var n := 0
		for i: int in 100:
			n += int(HomecomingWindows.level(k, i / 100.0) > 0.5)
		return n
	assert_between(lit.call(0.15), 1, 8, "a few at first")
	assert_gt(lit.call(0.6) - lit.call(0.4), lit.call(0.3) - lit.call(0.1), "then more and more")


func _film() -> Homecoming:
	var w := Stub.new()
	add_child_autofree(w)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.current = true
	var subs := Subtitles.new()
	subs.world = w
	w.add_child(subs)
	return Homecoming.play_now(w)


func _until(what: Callable, s: float = 90.0) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
	return what.call()


func _gone(n: Node) -> bool:
	var ref: WeakRef = weakref(n)
	return await _until(func() -> bool: return ref.get_ref() == null)


func _roll(w: Node) -> CreditsRoll:
	for n: Node in w.get_children():
		if n is CreditsRoll and not n.is_queued_for_deletion():
			return n
	return null


func test_watched_to_the_end_it_is_done_only_after_the_last_picture() -> void:
	_earned(["harmonica"], ["ochre_glass", "anvil_ingot"])
	Glim.set_found(true)
	Engine.time_scale = 12.0
	var h: Homecoming = _film()
	var w: Node = h.world
	assert_true(await _until(func() -> bool: return h._outside.size() == 5 and h._way != null), "the sets stand")
	assert_eq(Audio.get_music_mood(), "homecoming")
	assert_true(await _until(func() -> bool: return not h._twinkles.is_empty()), "the last picture plays")
	assert_false(Homeward.done(), "not done before it is over")
	assert_false(bool(GameState.flags.get("credits_seen", false)))
	assert_true(h._juno.visible and h._juno.is_visible_in_tree(), "Juno is at the window")
	assert_almost_eq((h._shelf_set.last["node"] as Node3D).position, h._shelf_set.last["pos"] as Vector3, Vector3.ONE * 0.001, "the last thing is on the sill")
	assert_true(await _until(func() -> bool: return _roll(w) != null), "then the title")
	assert_true(Homeward.done())
	assert_true(bool(GameState.flags.get("credits_seen", false)))
	assert_true(Audio.film_plays, "with its music")
	_roll(w).skip()
	assert_true(await _gone(h), "and free play")
	assert_false(Homecoming.playing)
	assert_false(get_tree().paused)
	assert_false(get_viewport().disable_3d)


func test_one_press_skips_the_whole_film_from_any_picture() -> void:
	for part: String in ["", "worlds", "shelf"]:
		_earned(["harmonica"], ["ochre_glass"])
		Engine.time_scale = 12.0
		var h: Homecoming = _film()
		var w: Node = h.world
		var there := {
			"": func() -> bool: return h._c.stage != null,
			"worlds": func() -> bool: return h._way != null and h._way.ship != null,
			"shelf": func() -> bool: return h._vault_ready and h._c.stage._set == "vault",
		}
		assert_true(await _until(there[part]), part)
		h._c.skipped = true  # as Cine does on Esc
		assert_true(await _until(func() -> bool: return _roll(w) != null, 15.0), "straight to the title from '%s'" % part)
		assert_true(Homeward.done())
		_roll(w).skip()
		await _gone(h)
		after_each()


func test_a_quit_in_the_middle_leaves_the_ending_to_replay() -> void:
	_earned(["harmonica"], ["ochre_glass"])
	Engine.time_scale = 12.0
	var h: Homecoming = _film()
	assert_true(await _until(func() -> bool: return h._way != null and h._way.ship != null))
	h.world.free()
	for i: int in 5:
		await get_tree().process_frame
	assert_false(Homeward.done(), "never done")
	assert_false(bool(GameState.flags.get("bloom_finale_seen", false)))
	assert_false(bool(GameState.flags.get("credits_seen", false)))
	assert_false(Homecoming.playing, "and it can play again")
	assert_false(get_viewport().disable_3d)
	assert_false(Subtitles.film_holds_toasts)


func test_a_save_with_worlds_still_at_work_keeps_its_own_approach() -> void:
	_earned([], [], false)
	Glim.set_found(false)
	Engine.time_scale = 12.0
	var h: Homecoming = _film()
	var w: Node = h.world
	assert_true(await _until(func() -> bool: return h._vault_ready))
	assert_null(h._way, "no way home past green worlds")
	assert_null(h._juno, "no Juno who was never found")
	assert_almost_eq((h._outside[1] as PlanetGlobe).restoration, 0.5, 0.001, "the worlds outside are as far as they are")
	h._c.skipped = true
	await _until(func() -> bool: return _roll(w) != null, 15.0)
	assert_true(Homeward.done())
	_roll(w).skip()
	await _gone(h)
