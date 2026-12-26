extends GutTest
## High tool levels wait for Lumi's level ("lumi_levels" in data/upgrades.json, Economy.lumi_level_for).
## Lucas, 26 Dec: "do levels do anything? Like you need to be a certain level to continue upgrading
## certain things maybe?"

const TABLE: Dictionary = {
	"scoop_width": {10: 0, 11: 10, 15: 10, 16: 15, 20: 15}, "scoop_speed": {8: 0, 9: 10, 12: 10, 13: 15, 15: 15},
	"tread_speed": {10: 0, 11: 10, 16: 20}, "compartment_size": {15: 0, 16: 15, 21: 25}, "boost_cell": {3: 0, 4: 10, 5: 15, 6: 20},
	"laser_reach": {5: 0, 6: 15, 9: 25}, "magnet_arm": {3: 0, 4: 20, 6: 25}, "compactor_pressure": {10: 0, 11: 20, 21: 30}}

var _keep: Array
var _dir: String
var _slot: int
var _said: Array[String] = []


func before_each() -> void:
	_keep = [GameState.to_dict(), CradleMode.profile, CradleMode.persist]
	_dir = SaveManager.dev_dir
	_slot = SaveManager.slot
	SaveManager.dev_dir = "tool_levels_test"
	SaveManager._timer = 0.0
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	SaveManager.slot = 0
	GameState.flags = {}
	GameState.upgrades = {}
	GameState.currencies["cubes"] = BigNum.new(1.0, 14)
	_said.clear()
	EventBus.toast.connect(_hear)


func after_each() -> void:
	EventBus.toast.disconnect(_hear)
	for s: int in 3:
		SaveManager.delete_save(s)
	SaveManager.dev_dir = _dir
	SaveManager.slot = _slot
	CradleMode.profile = _keep[1]
	CradleMode.persist = _keep[2]
	GameState.from_dict(_keep[0])


func _hear(text: String, _kind: String) -> void:
	_said.append(text)


func _level(lv: int) -> void:
	GameState.flags["lumi"] = {"level": lv, "xp": 0, "total": LumiLevel.total_to(lv)}


func test_the_table() -> void:
	for id: String in TABLE:
		for next: int in TABLE[id]:
			assert_eq(Economy.lumi_level_for(id, next), int(TABLE[id][next]), "%s %d" % [id, next])
	assert_eq(Economy.lumi_level_for("lift_strength", 2), 0, "no gate where none is written")


func test_a_tool_waits_and_says_for_what() -> void:
	_level(9)
	GameState.upgrades["scoop_width"] = 10
	assert_false(Economy.is_unlocked("scoop_width"))
	assert_eq(Economy.lock_reason("scoop_width"), tr("Reach Lumi Level %d") % 10)
	assert_eq(Economy.buy_upgrade("scoop_width"), 0)
	var row: Dictionary = BenchLists._upgrade_item("scoop_width", "patch")
	assert_eq(str(row["state"]), "locked")
	assert_eq(str(row["requires"]), tr("Reach Lumi Level %d") % 10, "on its row at the workbench")
	_level(10)
	assert_true(Economy.is_unlocked("scoop_width"))
	assert_eq(Economy.lock_reason("scoop_width"), "")
	assert_eq(Economy.buy_upgrade("scoop_width"), 1)


func test_buy_max_stops_at_the_gate() -> void:
	_level(10)
	assert_eq(Economy.available_levels("scoop_width"), 15)
	assert_eq(Economy.buy_upgrade("scoop_width", 0), 15)
	assert_eq(Economy.available_levels("scoop_width"), 15, "and there it waits for level 15")
	assert_false(Economy.is_maxed("scoop_width"))


func test_what_is_bought_stays() -> void:
	_level(1)
	GameState.upgrades["scoop_width"] = 18
	var wide: float = Economy.stat("scoop_width")
	assert_eq(GameState.level_of("scoop_width"), 18)
	assert_eq(Economy.available_levels("scoop_width"), 18, "none taken away, none offered")
	GameState.upgrades["scoop_width"] = 20
	assert_true(Economy.is_maxed("scoop_width"))
	assert_gt(Economy.stat("scoop_width"), wide)


func test_the_best_level_of_any_planet_counts() -> void:
	_level(21)
	LumiLevel._note_best()
	_level(1)  # a new planet
	assert_eq(LumiLevel.best(), 21)
	GameState.upgrades["tread_speed"] = 15
	assert_true(Economy.is_unlocked("tread_speed"))
	assert_eq(int(CradleMode.from_dict(CradleMode.to_dict())[LumiLevel.BEST]), 21, "the profile keeps it")
	assert_false(CradleMode.from_dict({"worlds": [], LumiLevel.BEST: "x"}).has(LumiLevel.BEST), "a broken one is left out")


func test_an_older_save_finds_its_best_level() -> void:
	_level(34)
	assert_true(SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict()))
	var second: Dictionary = (CradleMode.worlds()[0] as Dictionary).duplicate(true)
	second["slot"] = 1
	CradleMode.worlds().append(second)
	CradleMode.profile["current"] = 1
	SaveManager.slot = 1
	_level(4)
	assert_false(CradleMode.profile.has(LumiLevel.BEST))
	LumiLevel.recall_best()
	assert_eq(LumiLevel.best(), 34, "read from the planet he left")


func test_the_level_up_says_what_opens_once() -> void:
	var lumi: LumiLevel = autofree(LumiLevel.new())
	_level(9)
	lumi.add("test", LumiLevel.need(9))
	assert_eq(LumiLevel.level(), 10)
	assert_eq(_said.size(), 1)
	for id: String in ["scoop_width", "scoop_speed", "tread_speed", "boost_cell"]:
		assert_string_contains(_said[0], tr(str(Economy.upgrade_defs[id]["name"])))
	await wait_physics_frames(2)
	_level(9)  # the next planet
	lumi.add("test", LumiLevel.need(9))
	assert_eq(_said.size(), 1, "nothing new opens there")
