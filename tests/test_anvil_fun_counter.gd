extends GutTest
## The counting robot's sheets (planet/planets/anvil/fun/counter.gd): when one is put up, in what
## order they come, and that every sheet reads right whatever was counted.

const Counter := preload("res://planet/planets/anvil/fun/counter.gd")
const NUMS: Array[String] = ["junk", "boots", "hexes", "left", "bales", "perfect", "sold", "crew", "dist", "short", "stops",
	"before", "days", "hours", "landings", "pct", "bases"]

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.flags = {}
	GameState.stats = {"time_played": 40000.0}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


func test_there_is_one_sheet_and_one_threshold_for_every_base() -> void:
	assert_eq(Counter.total(), HubPlan.entries("anvil").size())
	var shares: Array = []
	for e: Dictionary in HubPlan.entries("anvil"):
		shares.append(float(Counter.cfg()["share"].get(str(int(e["site"])), 9.0)))
	assert_lt(float(shares.max()), 0.96)
	assert_lt(float(shares.min()), 0.15)
	assert_gt(shares.filter(func(s: float) -> bool: return s >= 0.6).size(), 6, "enough left for the late game")


func test_every_number_on_a_sheet_is_filled_in_for_none_one_and_many() -> void:
	for v: int in [0, 1, 1234567]:
		var nums: Dictionary = {}
		for key: String in NUMS:
			nums[key] = float(v)  # as a load gives them back
		for n: int in range(1, Counter.total() + 1):
			var p: Dictionary = Counter.paper(n, nums)
			assert_false(str(p["body"]).contains("{") or str(p["body"]).contains(".0"), "sheet %d: %s" % [n, p["body"]])
			assert_string_contains(str(p["header"]), "%d of %d" % [n, Counter.total()])
	assert_eq(Counter.grouped(1234567), "1,234,567")
	assert_eq(Counter.grouped(999), "999")


func test_gardens_are_not_given_away_early() -> void:
	for n: int in range(1, 10):
		var text: String = JSON.stringify(Counter.cfg()["sheets"][n - 1]).to_lower()
		assert_false(text.contains("garden") or text.contains("pot"), "sheet %d" % n)


## His post is set down while Lumi plays: the ground's own mesh must not be read back for it.
func test_a_base_keeps_the_heights_of_its_ground() -> void:
	var kit := AnvilEnv.kit()
	var root := Node3D.new()
	AnvilSites.ground_patch(kit, root, 48.0, 555)
	AnvilSites.ground_cover(kit, root, 46.0, 13.0, 0.0, 655)
	var ground := root.get_node("Ground") as MeshInstance3D
	assert_true(ground.has_meta("heights"))
	var heights: AnvilSites.PlantingSurface = ground.get_meta("heights")
	assert_almost_eq(heights.height(0.0, 0.0), -0.03, 0.05)
	assert_false(is_finite(heights.height(60.0, 0.0)))
	assert_false(FileAccess.get_file_as_string("res://planet/planets/anvil/fun/counter.gd").contains("get_faces"))
	root.free()
	kit.free()


func test_he_waits_for_the_base_to_be_awake_and_clean_enough() -> void:
	assert_false(Counter.due(4, false, 1.0))
	assert_false(Counter.due(4, true, 0.05))
	assert_true(Counter.due(4, true, 1.0))


func test_an_old_save_with_everything_clean_gets_them_one_at_a_time() -> void:
	assert_true(Counter.due(4, true, 1.0))
	Counter.st()["up"] = {"4": 40000.0}
	Counter.st()["hung_t"] = 40000.0
	assert_false(Counter.due(4, true, 1.0), "one for each base")
	assert_false(Counter.due(5, true, 1.0), "the next one only after a while")
	GameState.stats["time_played"] = 41000.0
	assert_true(Counter.due(5, true, 1.0))


func test_it_comes_back_from_a_save_as_it_was() -> void:
	Counter.st()["up"] = {"4": 40000.0, "5": 40500.0}
	Counter.st()["read"] = {"4": 1}
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_eq(Counter.sheet_at(4), 1)
	assert_eq(Counter.sheet_at(5), 0)
	assert_eq(Counter.read_count(), 1)
