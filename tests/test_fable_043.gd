extends GutTest
## F043: bales shown as cubes and bales kept as records stay one set while Lumi
## switches between two full piles faster than the bale view syncs.
## The harness (tools/fable/f043/site_switch.gd) drives the game's own code.

const SiteSwitch := preload("res://tools/fable/f043/site_switch.gd")

var _saved: Array


func before_each() -> void:
	_saved = [GameState.stats, GameState.upgrades, GameState.currencies, GameState.flags, GameState._income_log,
		SphereCrew.active, JunkCube.planet_radius]
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []
	GameState.upgrades = {"baler": 1}


func after_each() -> void:
	GameState.stats = _saved[0]
	GameState.upgrades = _saved[1]
	GameState.currencies = _saved[2]
	GameState.flags = _saved[3]
	GameState._income_log = _saved[4]
	SphereCrew.active = _saved[5]
	JunkCube.planet_radius = _saved[6]


func test_every_bale_is_sold_once_with_no_switching() -> void:
	assert_eq(SiteSwitch.run_sites(self, ""), "")


func test_seeded_site_switching_never_duplicates_or_strands_a_bale() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("F043_SEED")) if OS.has_environment("F043_SEED") else 43
	var runs := int(OS.get_environment("F043_RUNS")) if OS.has_environment("F043_RUNS") else 60
	var failures: Array[String] = []
	for n: int in runs:
		var trace := ""
		for k: int in rng.randi_range(8, 28):
			trace += SiteSwitch.SITE_OPS[rng.randi() % SiteSwitch.SITE_OPS.length()]
		var bad := SiteSwitch.run_sites(self, trace)
		if bad != "":
			failures.append("%s: %s" % [trace, bad])
	failures.sort_custom(func(a: String, b: String) -> bool: return a.find(":") < b.find(":"))
	assert_eq(failures.size(), 0, "%d of %d traces failed; shortest first:\n%s" % [failures.size(), runs, "\n".join(failures.slice(0, 8))])
