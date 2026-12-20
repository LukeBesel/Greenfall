extends GutTest
## O120 · Release regression suite built from confirmed Opus counterexamples (docs/opus/O120.md).
## One inner class per counterexample. Every assertion states the CORRECT behaviour, so on base
## 6762a034 each case fails (that is the reproduction), with its fix diff applied it passes, and
## with that diff reverted again it fails (reintroduction). No case is pending or skipped on base:
## a regression must never turn into a silent pending.
##
## Runner and fix diffs: tools/opus/o120/ (run.sh, cases.tsv, fixes/). Fixtures are minimized from
## the source branches named in each class; all are real production calls with a private dev dir.


## Outer class: nothing to run (keeps GUT from reporting an empty script as a failure).
func test_suite_loads() -> void:
	assert_true(true)


# ------------------------------------------------------------------------------------------------
## C01 · O011 (opus/O011-6762a034 @4ee973e6) · PROGRESSION BLOCKER. The first arrival checkpoint of a
## planet trip is cut off mid-write (only an empty slot_1.save.tmp is left). After Continue the
## rocket must be able to fly to that planet again.
class TestC01_O011_CutArrivalCheckpoint:
	extends GutTest

	const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
		"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
	var _state: Dictionary
	var _previous: Array

	func before_each() -> void:
		SaveManager.finish_write()
		for key: String in STATE:
			_state[key] = GameState.get(key)
		_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
			CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
		SaveManager.dev_dir = "o120_c01_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
		CradleMode.path_override = ""
		CradleMode.persist = true
		Loader.active = false
		Homeward.hud_override = -1.0
		GameState._income_log = []
		GameState._crew_sales = []
		SaveManager.set_profile(1)
		CradleMode.reload_for_profile()
		GameState.new_game()

	func after_each() -> void:
		SaveManager.finish_write()
		var root := SaveManager.root_dir()
		for n: int in [1, 2]:
			var dir := SaveManager.profile_dir(n)
			if DirAccess.dir_exists_absolute(dir):
				for f: String in DirAccess.get_files_at(dir):
					DirAccess.remove_absolute(dir.path_join(f))
				DirAccess.remove_absolute(dir)
		DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
		DirAccess.remove_absolute(root)
		SaveManager.dev_dir = _previous[0]
		SaveManager.profile_slot = _previous[1]
		SaveManager.slot = _previous[2]
		CradleMode.profile = _previous[3]
		CradleMode.persist = _previous[4]
		CradleMode.path_override = _previous[5]
		Economy.planet["name"] = _previous[6]
		Loader.active = _previous[7]
		Homeward.hud_override = _previous[8]
		for key: String in STATE:
			GameState.set(key, _state[key])
		Research.reload()

	func test_c01_planet_of_a_cut_arrival_checkpoint_can_be_reached_again() -> void:
		GameState.add_currency("parts", BigNum.from_float(37.0))
		assert_true(SaveManager.save_game(false), "pad checkpoint")
		assert_true(Homeward.travel_to_planet(1, null))
		var f := FileAccess.open(SaveManager.slot_path(1) + ".tmp", FileAccess.WRITE)
		f.store_buffer(PackedByteArray())  # the arrival's first write stops before its rename
		f = null
		# Relaunch + Continue (falls back to the departure world's pad save).
		CradleMode.profile = {}
		SaveManager.profile_slot = SaveManager.read_profile_choice()
		CradleMode.reload_for_profile()
		GameState.new_game()
		assert_false(CradleMode.read_continue_save().is_empty(), "Continue is offered")
		assert_true(SaveManager.load_game())
		assert_eq(Homeward.current_planet(), 0)
		assert_true(SaveManager.save_game(false))
		var kit := float(Homeward.arrival_kit(1)["parts"])
		assert_true(Homeward.travel_to_planet(1, null), "C01/O011: the rocket can fly to that planet again")
		assert_eq(Homeward.current_planet(), 1, "C01/O011: Lumi is on the planet")
		assert_almost_eq(GameState.get_currency("parts").to_float(), 37.0 + kit, 0.00001, "C01/O011: exactly one arrival kit")


# ------------------------------------------------------------------------------------------------
## C02 · O114 (opus/O114-6762a034 @a926dd9a) · DUPLICATION. Two machines play one profile apart; A buys
## the Mk V drive, B (offline) plays on. Steam Cloud's sync must hand B one whole history, never A's
## drive together with B's world that still holds the drive's price.
class TestC02_O114_CloudSyncOneHistory:
	extends GutTest

	const CUBES0: float = 2000000.0
	const PARTS0: float = 400.0
	const B_GAIN: float = 500000.0
	const A_GAIN: float = 10000.0

	class FakeCloud:
		extends Object
		var files: Dictionary = {}
		func isCloudEnabledForAccount() -> bool: return true
		func isCloudEnabledForApp() -> bool: return true
		func fileWrite(n: String, data: PackedByteArray, _size: int = 0) -> bool:
			files[n] = data
			return true
		func fileRead(n: String, _size: int) -> Dictionary: return {"ret": files.has(n), "buf": files.get(n, PackedByteArray())}
		func fileExists(n: String) -> bool: return files.has(n)
		func getFileSize(n: String) -> int: return (files.get(n, PackedByteArray()) as PackedByteArray).size()
		func fileDelete(n: String) -> bool: return files.erase(n)
		func getFileCount() -> int: return files.size()
		func getFileNameAndSize(i: int) -> Dictionary: return {"name": files.keys()[i], "size": 0}

	var _keep: Array
	var _before: Dictionary
	var _cloud: FakeCloud
	var _prefix: String = SteamCloud.profile_prefix(1, true)

	func before_each() -> void:
		_before = GameState.to_dict()
		_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
			CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override]
		SteamService.detach()
		for m: String in ["A", "B"]:
			_use(m)
			_wipe(SaveManager.root_dir())
		_cloud = FakeCloud.new()

	func after_each() -> void:
		for m: String in ["A", "B"]:
			_use(m)
			_wipe(SaveManager.root_dir())
		SaveManager.dev_dir = _keep[0]
		SaveManager.profile_slot = _keep[1]
		SaveManager.slot = _keep[2]
		SaveManager.enabled = _keep[3]
		CradleMode.profile = _keep[4]
		CradleMode.persist = _keep[5]
		CradleMode.path_override = _keep[6]
		GameState.from_dict(_before)
		_cloud.free()

	func _wipe(dir: String) -> void:
		if not DirAccess.dir_exists_absolute(dir):
			return
		for sub: String in DirAccess.get_directories_at(dir):
			_wipe(dir.path_join(sub))
		for f: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)

	func _use(m: String) -> void:
		SaveManager.dev_dir = "o120_c02_" + m
		SaveManager.set_profile(1)
		SaveManager.slot = 0
		SaveManager.enabled = true
		CradleMode.persist = true
		CradleMode.path_override = ""

	func _dir(m: String) -> String:
		_use(m)
		return SaveManager.save_dir()

	func _restamp(path: String, t: float) -> void:
		var d: Dictionary = SaveManager.read_dict(path)
		assert_false(d.is_empty(), "restamp " + path)
		d["saved_unix"] = t
		assert_true(SaveManager.write_dict(path, d))
		DirAccess.remove_absolute(path + SaveManager.BACKUP_EXT)

	func _continue(m: String) -> void:
		_use(m)
		CradleMode.load_profile()
		CradleMode.apply_current()
		assert_true(SaveManager.load_game(), "Continue on " + m)

	func _snapshot() -> Dictionary:
		return {"drive": Homeward.drive(), "cubes": GameState.get_currency("cubes").to_float(),
			"parts": GameState.get_currency("parts").to_float()}

	func _push_all(m: String) -> void:
		var c := SteamCloud.new(_cloud)
		for f: String in DirAccess.get_files_at(_dir(m)):
			if f.ends_with(".save"):
				assert_true(c.push(_dir(m).path_join(f), _prefix + f), "push " + f)

	func _same(a: Dictionary, b: Dictionary) -> bool:
		return int(a["drive"]) == int(b["drive"]) and is_equal_approx(float(a["cubes"]), float(b["cubes"])) \
			and is_equal_approx(float(a["parts"]), float(b["parts"]))

	func test_c02_cloud_sync_never_mixes_two_histories() -> void:
		# t=100: ancestor on A, copied to B.
		_use("A")
		CradleMode.profile = CradleMode.default_profile()
		CradleMode.apply_current()
		GameState.from_dict({})
		GameState.currencies["cubes"] = BigNum.from_float(CUBES0)
		GameState.currencies["parts"] = BigNum.from_float(PARTS0)
		assert_true(SaveManager.save_game(false))
		assert_true(CradleMode.save_profile())
		var da: String = _dir("A")
		for f: String in ["slot_0.save", "profile.save"]:
			_restamp(da.path_join(f), 100.0)
		var db: String = _dir("B")
		DirAccess.make_dir_recursive_absolute(db)
		for f: String in ["slot_0.save", "profile.save"]:
			assert_eq(DirAccess.copy_absolute(da.path_join(f), db.path_join(f)), OK)
		_push_all("A")
		# t=200: A pays for the Mk V drive (world pays, profile owns the drive).
		_continue("A")
		var nd: Dictionary = Homeward.next_drive()
		assert_eq(int(nd.get("tier", 0)), 5)
		assert_true(Homeward._pay_drive(5, nd["cost"]), "A pays for the drive")
		Homeward.state()["drive"] = 5
		Homeward.save()
		for f: String in ["slot_0.save", "profile.save"]:
			_restamp(da.path_join(f), 200.0)
		# t=300: A plays on.
		_continue("A")
		GameState.add_currency("cubes", BigNum.from_float(A_GAIN))
		assert_true(SaveManager.save_game(false))
		_restamp(da.path_join("slot_0.save"), 300.0)
		_push_all("A")
		_continue("A")
		var a_end: Dictionary = _snapshot()
		# t=400: B, offline since t=100, plays on.
		_continue("B")
		GameState.add_currency("cubes", BigNum.from_float(B_GAIN))
		assert_true(SaveManager.save_game(false))
		_restamp(db.path_join("slot_0.save"), 400.0)
		_continue("B")
		var b_end: Dictionary = _snapshot()
		# B comes online.
		SteamCloud.new(_cloud).sync_dir(_dir("B"), _prefix)
		_continue("B")
		var b: Dictionary = _snapshot()
		gut.p("[o120 C02] A end %s | B end %s | B after sync %s" % [a_end, b_end, b])
		assert_true(_same(b, a_end) or _same(b, b_end), "C02/O114: B after sync is one machine's whole history, not a mix (drive %d, cubes %.0f)" % [int(b["drive"]), float(b["cubes"])])


# ------------------------------------------------------------------------------------------------
## C03 · O117 (opus/O117-6762a034 @6c3ac059) · DUPLICATION. Retiring the same robot twice in one frame
## (it is queued for deletion but still valid) must refund its Parts once.
class TestC03_O117_RetireOnce:
	extends GutTest

	var _keep: Dictionary

	func before_each() -> void:
		_keep = {"cur": GameState.currencies.duplicate(), "flags": GameState.flags.duplicate(true),
			"stats": GameState.stats.duplicate(true), "world": GameState.world, "orbit": GameState.orbit.duplicate(true)}
		GameState.currencies = {}
		GameState.flags = {}
		GameState.world = {}

	func after_each() -> void:
		GameState.currencies = _keep.cur
		GameState.flags = _keep.flags
		GameState.stats = _keep.stats
		GameState.world = _keep.world
		GameState.orbit = _keep.orbit
		await get_tree().process_frame

	func test_c03_retire_twice_in_one_frame_refunds_once() -> void:
		YardBuilds.mark_built("nursery")
		var r := Robot.new()
		r.type_id = "scoopie"
		r.tier = 0
		r.robot_name = "Pip-01"
		add_child_autofree(r)
		var parts0 := GameState.get_currency("parts").to_float()
		var a := Nursery.retire(null, r)
		var b := Nursery.retire(null, r)
		var got := GameState.get_currency("parts").to_float() - parts0
		for e: Variant in get_errors():
			e.handled = true  # base only: the second call reads a node already out of the tree
		assert_false(a.is_empty(), "the first retire works")
		assert_true(b.is_empty(), "C03/O117: the second retire of the same robot is refused")
		assert_almost_eq(got, float(Nursery.refund_for(0)), 0.001, "C03/O117: refunded once")
		assert_eq(Nursery.list().size(), 1, "C03/O117: one caretaker record")


# ------------------------------------------------------------------------------------------------
## C04 · O024 (opus/O024-6762a034 @3afc3a2c) · VALUE DUPLICATION. Placing and picking up garden decor
## refunds its price; the refund must not count as earned / produced cubes (requests, events and
## Lumi levels pay from those ledgers).
class TestC04_O024_RefundIsNotIncome:
	extends GutTest

	const ITEM: String = "bird_bath"
	var _keep: Dictionary
	var _decor: Decor

	func before_each() -> void:
		_keep = {"cur": GameState.currencies.duplicate(true), "stats": GameState.stats.duplicate(true),
			"flags": GameState.flags.duplicate(true), "world": GameState.world.duplicate(true), "clock": GameState._clock,
			"log": GameState._income_log.duplicate(), "crew": GameState._crew_sales.duplicate()}
		GameState._income_log.clear()
		GameState._crew_sales.clear()
		GameState.currencies["cubes"] = BigNum.from_float(10000.0)
		GameState.stats["cubes_earned_total"] = BigNum.from_float(50000.0).serialize()
		GameState.stats["cubes_produced_total"] = BigNum.from_float(50000.0).serialize()
		_decor = Decor.new()
		add_child_autofree(_decor)

	func after_each() -> void:
		GameState.currencies = _keep.cur
		GameState.stats = _keep.stats
		GameState.flags = _keep.flags
		GameState.world = _keep.world
		GameState._clock = _keep.clock
		GameState._income_log.assign(_keep.log)
		GameState._crew_sales.assign(_keep.crew)

	func test_c04_ten_place_and_pick_up_cycles_earn_nothing() -> void:
		var earned0 := BigNum.from_serialized(GameState.stats.cubes_earned_total).to_float()
		var produced0 := GameState.production_earnings()
		var wallet0 := GameState.get_currency("cubes").to_float()
		var rate0 := GameState.income_rate()
		for i: int in 10:
			assert_eq(Decor.buy_block_reason(ITEM), "", "affordable")
			GameState.spend_all(Decor.cost(ITEM))
			_decor._add({"t": ITEM, "x": 0, "z": 0, "r": 0}, false)
			_decor._store()
			assert_eq(str(_decor.remove(0).get("t", "")), ITEM)
		assert_almost_eq(GameState.get_currency("cubes").to_float(), wallet0, 0.001, "full refund")
		assert_eq(BigNum.from_serialized(GameState.stats.cubes_earned_total).to_float(), earned0, "C04/O024: refunds are not lifetime earnings")
		assert_eq(GameState.production_earnings(), produced0, "C04/O024: refunds are not production earnings")
		assert_eq(GameState.income_rate(), rate0, "C04/O024: refunds are not income rate")


# ------------------------------------------------------------------------------------------------
## C05 · O110 (opus/O110-6762a034 @15c99847) · SAVE ROLLBACK. A save written after loading a save
## stamped by a clock ahead of this one must not carry an older stamp, or Steam Cloud keeps the
## older progress and replaces the newer one.
class TestC05_O110_MonotonicStamp:
	extends GutTest

	var _keep: float

	func before_each() -> void:
		_keep = GameState.saved_unix

	func after_each() -> void:
		GameState.saved_unix = _keep

	func test_c05_save_stamp_never_goes_behind_the_loaded_stamp() -> void:
		var loaded: float = Time.get_unix_time_from_system() + 86400.0
		GameState.saved_unix = loaded  # loaded a save from a computer one day ahead
		var d: Dictionary = GameState.to_dict()
		assert_gt(float(d["saved_unix"]), loaded, "C05/O110: the newer save carries a newer stamp")

	func test_c05_nan_away_step_pays_nothing() -> void:
		var w: Dictionary = {}
		RemoteProgress.add_away(w, NAN)
		assert_eq(RemoteProgress.away_s(w), 0.0, "C05/O110: a NaN step adds no away time")
		assert_eq(RemoteProgress.away_s({"away_s": NAN}), 0.0, "C05/O110: a NaN record pays nothing")


# ------------------------------------------------------------------------------------------------
## C06 · O015 (opus/O015-6762a034 @2b31854b). A save with an upgrade level above the data maximum
## (a balance pass lowered max_level, or a damaged save) must load at the maximum.
class TestC06_O015_UpgradeLevelClamp:
	extends GutTest

	var _keep: Dictionary

	func before_each() -> void:
		_keep = GameState.upgrades.duplicate()

	func after_each() -> void:
		GameState.upgrades = _keep

	func test_c06_over_max_upgrade_levels_load_at_the_maximum() -> void:
		var over: Dictionary = {}
		for id: String in Economy.upgrade_order:
			if Economy.upgrade_max(id) > 0:
				over[id] = Economy.upgrade_max(id) + 3
		assert_gt(over.size(), 0, "fixture: capped upgrades exist")
		GameState.upgrades = {}
		GameState.from_dict({"upgrades": over})
		var beyond: Array = []
		for id: String in over:
			if int(GameState.upgrades.get(id, 0)) > Economy.upgrade_max(id):
				beyond.append("%s=%d>%d" % [id, int(GameState.upgrades[id]), Economy.upgrade_max(id)])
		assert_eq(beyond, [], "C06/O015: no upgrade loads above its maximum")


# ------------------------------------------------------------------------------------------------
## C07 · O038 (opus/O038-6762a034 @b65cc7ec) · LEDGER. A lake Lumi empties must not count as a cleaned
## land hex (cleaned_count drives the planet meter); live and reloaded counts must agree.
class TestC07_O038_LakeNotLand:
	extends GutTest

	const HOME := 100
	var grid: SphereGrid
	var terrain: SphereTerrain

	func before_all() -> void:
		grid = SphereGrid.new()
		grid.generate(5)
		grid.radius_m = SphereGrid.radius_for(5, 10.0)
		terrain = SphereTerrain.new(grid, 7)

	func test_c07_emptied_lake_is_not_a_cleaned_land_hex() -> void:
		var cells := SphereCells.new(grid.cell_count())
		var lake: int = grid.neighbors(HOME)[0]
		cells.state[lake] = 5
		cells.junk[lake] = 1.0
		var field := SphereField.new(grid, terrain, cells, 7)
		assert_gt(field.materialize(lake).size(), 0)
		var before := field.cleaned_count
		for p: int in field.pieces_in(lake):
			if field.piece_alive[p] == 1:
				field.remove_piece(p)
		SphereWork.write_cell(cells, field, lake, 0.0)
		assert_eq(field.cleaned_count, before, "C07/O038: an emptied lake is not a cleaned land hex")
		var c2 := SphereCells.new(grid.cell_count())
		assert_true(c2.apply_dict(cells.to_dict()))
		assert_eq(SphereField.new(grid, terrain, c2, 7).cleaned_count, field.cleaned_count, "C07/O038: live count == reloaded count")


# ------------------------------------------------------------------------------------------------
## C08 · O113 (opus/O113-6762a034 @5f1f1d97). Closing the window must send the pending Steam stats
## store (the close-request save queues one STORE_DELAY later and the process exits first).
class TestC08_O113_StoreOnClose:
	extends GutTest

	class Fake:
		extends Object
		var stored: int = 0
		func isSteamRunning() -> bool: return true
		func isCloudEnabledForAccount() -> bool: return false
		func isCloudEnabledForApp() -> bool: return false
		func setAchievement(_n: String) -> bool: return true
		func getAchievement(_n: String) -> Dictionary: return {"ret": true, "achieved": false}
		func setStatInt(_n: String, _v: int) -> bool: return true
		func setStatFloat(_n: String, _v: float) -> bool: return true
		func storeStats() -> bool:
			stored += 1
			return true

	var _f: Fake

	func before_each() -> void:
		SteamService.detach()
		_f = Fake.new()

	func after_each() -> void:
		SteamService._store_pending = false
		SteamService.detach()
		_f.free()

	func test_c08_close_request_flushes_the_pending_stats_store() -> void:
		assert_true(SteamService.attach(_f, false))
		_f.stored = 0
		SteamService.push_stats()
		assert_true(SteamService._store_pending, "a store is queued")
		SteamService.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		assert_eq(_f.stored, 1, "C08/O113: the pending store goes out with the close request")
		assert_false(SteamService._store_pending, "C08/O113: nothing left waiting at exit")
