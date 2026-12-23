extends GutTest
## [camp] The landing yard: the upgradeable trash bin, yard builds (radio, nursery), the broken
## workbench on fresh bases, old-save migration, and the 3 m spacing between yard interactables.

var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _districts: Dictionary


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_world = GameState.world
	_districts = GameState.districts
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world
	GameState.districts = _districts


func test_trash_bin_levels() -> void:
	assert_eq(TrashBin.level(), 1, "a base starts with the dented bin")
	assert_gte(TrashBin.max_level(), 4)
	assert_eq(TrashBin.value_mult(), 1.0, "level 1 pays the plain rate")
	assert_ne(TrashBin.block_reason(5), "", "can't afford it with no cubes")
	assert_false(TrashBin.upgrade(5))
	GameState.add_currency("cubes", BigNum.from_float(1.0e6))
	GameState.add_currency("parts", BigNum.from_float(1.0e4))
	assert_eq(TrashBin.block_reason(1), "", "level 2 only needs cubes")
	var got: Array = []
	var cb := func(l: int) -> void: got.append(l)
	TrashBin.events.changed.connect(cb)
	assert_true(TrashBin.upgrade(1))
	TrashBin.events.changed.disconnect(cb)
	assert_eq(TrashBin.level(), 2)
	assert_eq(got, [2], "the bin's body hears about it")
	assert_ne(TrashBin.block_reason(1), "", "level 3 needs a bigger hub")
	var last: float = TrashBin.value_mult()
	var feed: float = TrashBin.feed_interval()
	while TrashBin.upgrade(5):
		assert_gt(TrashBin.value_mult(), last, "every level pays more")
		assert_lt(TrashBin.feed_interval(), feed, "and swallows faster")
		last = TrashBin.value_mult()
		feed = TrashBin.feed_interval()
	assert_eq(TrashBin.level(), TrashBin.max_level())
	assert_true(TrashBin.next_def().is_empty())
	assert_eq(int(GameState.world["trash_bin"]["level"]), TrashBin.max_level(), "saved with the district")


## Asking whether something is built must leave the save alone (the speed test compares the save
## of a played game with a plain load: a "camp" record made by a question shows up as a difference).
func test_asking_whether_something_is_built_writes_nothing() -> void:
	GameState.world.erase("camp")
	assert_false(YardBuilds.built("radio"))
	assert_false(GameState.world.has("camp"), "the question made no camp record")
	YardBuilds.mark_built("radio")
	assert_true(YardBuilds.built("radio"))
	GameState.world.erase("camp")


func test_yard_builds_need_level_flag_and_cubes() -> void:
	GameState.add_currency("cubes", BigNum.from_float(1.0e6))
	assert_false(YardBuilds.built("radio"), "no radio on a fresh base")
	assert_ne(YardBuilds.block_reason("radio", 1), "", "the radio needs hub level 2")
	assert_true(YardBuilds.build("radio", 2))
	assert_true(YardBuilds.built("radio"))
	assert_false(YardBuilds.build("radio", 2), "built once")
	assert_false(YardBuilds.listed("nursery"), "no nursery listed before anything has grown")
	assert_false(YardBuilds.build("nursery", 5))
	GameState.flags["first_sprout"] = true
	assert_true(YardBuilds.listed("nursery"))
	assert_true(YardBuilds.build("nursery", 1))


func test_fresh_bench_is_broken_old_saves_keep_theirs() -> void:
	assert_false(Camp.bench_ok(), "a fresh base's workbench is broken")
	Camp.set_bench_ok(true)
	assert_true(Camp.bench_ok())
	GameState.world = {"field": {}, "hub_level": 2}
	assert_true(Camp.bench_ok(), "an already-played district keeps a working bench")
	Camp.migrate()
	assert_true(YardBuilds.built("radio"), "a level 2 base from an old save keeps its radio")
	assert_false(YardBuilds.built("nursery"), "no caretakers, no nursery")
	GameState.world = {}
	Camp.migrate()
	assert_false(YardBuilds.built("radio"), "fresh districts start bare")


## The trash bin is the player's to build, at a new yard on any planet. Old saves keep theirs.
func test_fresh_yard_has_no_bin_old_saves_keep_theirs() -> void:
	GameState.world = {}
	assert_false(Camp.bench_ok(), "asking about the bench first must not make the yard look old")
	assert_false(Camp.bin_ok(), "a fresh yard has no trash bin")
	GameState.world = {}
	Camp.set_bench_ok(true)
	assert_false(Camp.bin_ok(), "a working bench brings no bin")
	GameState.world = {"camp": {"bench": false}}
	assert_true(Camp.bin_ok(), "a save from before keeps the bin that stood there, even on its first step")
	GameState.world = {"field": {}}
	assert_true(Camp.bin_ok())
	GameState.world = {"camp": {"bench": true, "bin": false}}
	assert_false(Camp.bin_ok(), "a new save without the bin stays without it")


func test_an_unbuilt_bin_takes_nothing_until_it_stands() -> void:
	var dep: Depot = add_child_autofree(Depot.new())
	dep.set_standing(false)
	assert_false(dep.pad_contains(dep.global_position))
	assert_false(dep.is_physics_processing())
	assert_false(dep._chute.visible)
	assert_true(dep.find_children("*", "CollisionShape3D", true, false).all(func(c: CollisionShape3D) -> bool: return c.disabled), "nothing to bump into")
	var spot: BuildSpot = dep.get_node("BuildSpot_trash_bin")
	assert_true(spot.visible and spot.get_node_or_null("Sign") != null)
	assert_almost_eq(spot.position, dep._chute.position * 0.5, Vector3.ONE * 0.01, "the mark covers the scale and the bin")
	dep.set_standing(true, true)
	assert_true(dep.pad_contains(dep.global_position))
	assert_true(dep._chute.visible and dep.is_physics_processing())
	spot._refresh()
	assert_true(spot.is_queued_for_deletion(), "the mark goes once the bin stands")


## Every fixed yard interaction point at least min_gap apart (from the data, no scene needed).
func test_yard_interactables_are_spaced() -> void:
	var gap: float = float(YardBuilds.cfg().get("min_gap", 3.0))
	assert_gte(gap, 3.0)
	var radio: Vector3 = YardBuilds.pos("radio", Radio.POS)
	var ryaw: float = deg_to_rad(float(YardBuilds.def("radio").get("yaw_deg", 180.0)))
	var tcfg: Dictionary = RemoteProgress.cfg()
	var tp: Array = tcfg.get("pos", [0, 0])
	var door: Vector3 = Vector3(float(tp[0]), 0, float(tp[1])) + Basis(Vector3.UP, deg_to_rad(float(tcfg.get("yaw_deg", 0.0)))) * Vector3(0, 0, 2.2)
	var pts: Dictionary = {
		"workbench": Vector3(-3.6, 0, 2.2),
		"trash_bin": Camp.BIN_ANCHOR,
		"composter": Composter.POS,
		"flower": Vector3(2.9, 0, 1.4),
		"radio": radio + Basis(Vector3.UP, ryaw) * Vector3(1.0, 0, 0),
		"telescope": door,
	}
	var keys: Array = pts.keys()
	for i: int in keys.size():
		for j: int in range(i + 1, keys.size()):
			var a: Vector3 = pts[keys[i]]
			var b: Vector3 = pts[keys[j]]
			assert_gte(Vector2(a.x - b.x, a.z - b.z).length(), gap, "%s and %s are far enough apart" % [keys[i], keys[j]])
	assert_gte(Vector2(radio.x + 3.6, radio.z - 2.2).length(), 8.0, "the radio is nowhere near the workbench")


## The escape pod's crash site (intro2): the pod, its ~8 m furrow and the door ramp stay clear of
## the yard's things.
func test_yard_keeps_off_the_crash_site() -> void:
	var pod := Vector3(Intro.POD_POS.x, 0, Intro.POD_POS.z)
	var keep: Array = [[pod, 3.0]]
	for t: float in [1.0, 2.0, 3.0, 4.0]:
		keep.append([pod + Vector3(-0.48, 0, -0.88) * t, 1.6])  # door ramp
	for t: float in [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]:
		keep.append([pod + Vector3(-0.83, 0, 0.55) * t, 1.6])  # furrow
	var tp: Array = RemoteProgress.cfg().get("pos", [0, 0])
	var things: Dictionary = {
		"workbench": [Vector3(-4.9, 0, 2.2), 2.0],
		"trash_bin": [Vector3(0, 0, -3.2), 2.2],
		"radio": [YardBuilds.pos("radio", Radio.POS), 1.0],
		"nursery": [Nursery.SPOTS[0], 3.0],
		"telescope": [Vector3(float(tp[0]), 0, float(tp[1])), 2.4],
	}
	for k: String in things:
		var p: Vector3 = things[k][0]
		var r: float = things[k][1]
		for z: Array in keep:
			var c: Vector3 = z[0]
			assert_gt(Vector2(p.x - c.x, p.z - c.z).length(), r + float(z[1]), "%s clear of the crash site at (%.1f, %.1f)" % [k, c.x, c.z])


func test_landing_locker_is_ready_once_without_charging_or_unlocking_the_fleet() -> void:
	LockerCabinet.provision_landing_yard("ochre")
	assert_false(LockerCabinet.is_built())
	LockerCabinet.provision_landing_yard("verdance")
	assert_true(LockerCabinet.is_built())
	assert_true(LockerCabinet.owned())
	assert_false(YardBuilds.built("bot_bay"))
	assert_false(YardBuilds.build("locker", 5))
	var saved := GameState.world.duplicate(true)
	LockerCabinet.provision_landing_yard("verdance")
	assert_eq(GameState.world, saved)
	assert_true(GameState.currencies.is_empty())
	for id: String in ["pearl", "graphite", "slate", "cyan", "orange"]:
		assert_true(LumiStyle.swatch_unlocked(id))
	assert_false(LumiStyle.swatch_unlocked("white"))


func test_exploration_paints_skip_owned_colours_and_cannot_charge_again() -> void:
	LockerCabinet.provision_landing_yard("verdance")
	GameState.flags.style_bought = ["swatch:copper"]
	GameState.currencies["parts"] = BigNum.from_float(500)
	var found: Array[String] = []
	for i: int in 52:
		var paint := LumiStyle.find_paint()
		if paint != "":
			found.append(paint)
			assert_true(LumiStyle.swatch_unlocked(paint))
			assert_false(LumiStyle.buy("swatch", paint))
	assert_eq(found, ["midnight", "rosegold"])
	assert_eq(GameState.currencies["parts"].to_float(), 500.0)
	assert_false(LumiStyle.swatch_unlocked("white"))
