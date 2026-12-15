extends GutTest
## Lucas, 11 Dec (docs/LUCAS_PLAN.md):
## [GF-054] "The trash bin upgrades: Dented Bin, Scrap Skip, Weigh Skip, Compactor, Shredder."
## [GF-081] "The Locker is a physical build in the yard, bought with Parts, that you open with E. It is
## not a workbench tab." [GF-082] "It unlocks with the base (base level 2), and every base can build
## its own." [GF-102] "Photo mode comes with a camera-robot build (Blink), unlocked early-ish but
## needing a good amount of Parts. No photo mode before it."

var _cur: Dictionary
var _flags: Dictionary
var _world: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_world = GameState.world
	_stats = GameState.stats.duplicate(true)
	GameState.currencies = {}
	GameState.flags = {}
	GameState.world = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.world = _world
	GameState.stats = _stats
	Camp.set_bench_ok(false)


func test_bin_upgrades_in_lucas_order() -> void:
	var names: Array[String] = []
	for l: int in range(1, TrashBin.max_level() + 1):
		names.append(TrashBin.name_of(l))
	assert_eq(names, ["Dented Bin", "Scrap Skip", "Weigh Skip", "Compactor", "Shredder"] as Array[String])
	var last := 0.0
	for l: int in range(1, TrashBin.max_level() + 1):
		var d: Dictionary = TrashBin.levels()[l - 1]
		assert_gt(float(d.get("value_mult", 0.0)), last, "%s pays more than the one before" % names[l - 1])
		last = float(d.get("value_mult", 0.0))


func test_locker_is_a_yard_build_bought_with_parts_and_opened_with_e() -> void:
	assert_eq(HubBuilds.kind_now("locker"), "one_time", "bought once in the Build tab")
	var cost: Dictionary = YardBuilds.def("locker").get("cost", {})
	assert_gt(float(cost.get("parts", 0.0)), 0.0, "it costs Parts")
	for td: Dictionary in UpgradesScreen.TABS:
		assert_ne(str(td["id"]), "locker", "no Locker tab on the workbench")
	var src: String = (load("res://systems/camp/locker_cabinet.gd") as GDScript).source_code
	assert_true(src.contains("tr(\"E   open locker\")"), "E at the cabinet opens it")
	assert_false(LockerCabinet.owned(), "no Locker on a fresh game")


func test_locker_unlocks_at_base_level_two_at_every_base() -> void:
	assert_eq(int(YardBuilds.def("locker").get("requires_level", 0)), 2)
	assert_false(bool(YardBuilds.def("locker").get("global", false)), "each base builds its own")
	Camp.set_bench_ok(true)
	GameState.add_currency("cubes", BigNum.from_float(1.0e5))
	GameState.add_currency("parts", BigNum.from_float(1.0e4))
	assert_ne(YardBuilds.block_reason("locker", 1), "", "not at base level 1")
	assert_eq(YardBuilds.block_reason("locker", 2), "")
	assert_true(YardBuilds.build("locker", 2))
	assert_true(LockerCabinet.owned())
	GameState.world = {}  # another base
	assert_false(YardBuilds.built("locker"), "the next base has none yet")
	assert_eq(YardBuilds.block_reason("locker", 2), "", "and can build its own")
	assert_true(FarYard.ORDER.has("locker"), "far bases have a marked Locker spot")


func test_no_photo_mode_before_blink() -> void:
	var pm := PhotoMode.new()
	add_child_autofree(pm)
	assert_false(CameraBot.available())
	assert_eq(pm.block_reason(true), "locked", "photo mode stays shut before Blink")
	var cost: Dictionary = YardBuilds.def(CameraBot.ID).get("cost", {})
	assert_gte(float(cost.get("parts", 0.0)), 50.0, "a good amount of Parts")
	var played: float = float(YardBuilds.def(CameraBot.ID).get("or_played_s", 0.0))
	assert_true(played > 0.0 and played <= 1800.0, "early-ish: listed by half an hour of play (%d s)" % played)
	YardBuilds.mark_built(CameraBot.ID)
	assert_ne(pm.block_reason(true), "locked", "Blink built: photo mode opens")


## [GF-088] "Cosmetic parts unlock throughout the whole game, on long targets." Lucas, 15 Dec: "more
## should be earned later". Besides the default look's own starters, nothing in Lumi's builder opens
## at the Locker's base level 2, before Lumi Level 10, or before 10 finished Requests.
func test_lumi_parts_are_earned_late() -> void:
	var d: Dictionary = Economy.read_json("res://data/style_parts.json")
	var items: Array = (d["swatches"] as Array).duplicate()
	for slot: String in d["options"]:
		items.append_array(d["options"][slot])
	var free := 0
	for it: Dictionary in items:
		var u: Dictionary = it.get("unlock", {})
		if u.is_empty():
			if str(it["id"]) != "none":
				free += 1
			continue
		if u.has("lumi_level"):
			assert_gte(int(u["lumi_level"]), 10, "%s: Lumi Level %d is too early" % [it["id"], int(u["lumi_level"])])
		var c: Dictionary = u.get("cond", {})
		if str(c.get("type", "")) == "hub_level":
			assert_gte(int(c["target"]), 4, "%s: base level %d comes with the Locker" % [it["id"], int(c["target"])])
		if str(c.get("key", "")) == "contracts_done":
			assert_gte(int(c["target"]), 10, "%s: %d Requests is too few" % [it["id"], int(c["target"])])
	assert_lte(free, 9, "only the default look's own pieces are free (%d)" % free)
