extends GutTest
## O020 (docs/opus/O020.md): 100 save/load cycles through the real
## SaveManager.save_game / load_game (file write, read-back, migrate, from_dict,
## Parts receipt restore, game_loaded listeners). The semantic snapshot
## (GameState.to_dict without saved_unix, keys sorted) must not drift.
## Fixture copied from tests/test_campaign_parts.gd (real files, private dev dir).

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
	SaveManager.dev_dir = "test_campaign_parts_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	_use(1)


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


func _use(profile: int) -> void:
	SaveManager.set_profile(profile)
	CradleMode.reload_for_profile()
	GameState.new_game()
	if SaveManager.has_save():
		assert_true(SaveManager.load_game())


## to_dict without the wall-clock stamp, keys sorted: what a player would see.
func _snap() -> String:
	var d: Dictionary = GameState.to_dict()
	d.erase("saved_unix")
	return JSON.stringify(d, "", true, true)


## Saves and loads n times after two warm-up cycles. JSON.stringify keeps 15
## significant digits, so the first save may round a value once (O020.md). After
## that the snapshot must hold exactly. Returns [first drifting cycle or -1, base, last].
func _cycle(n: int) -> Array:
	var start := _snap()
	for i: int in 2:
		assert_true(SaveManager.save_game(false), "warm-up save")
		GameState.new_game()
		assert_true(SaveManager.load_game(), "warm-up load")
	var first := _snap()
	if first != start:
		gut.p("O020 warm-up rounding: " + _diff(start, first))
	var changed := -1
	for i: int in n:
		assert_true(SaveManager.save_game(false))
		GameState.new_game()  # nothing survives in memory: the load alone must bring it back
		assert_true(SaveManager.load_game())
		if changed < 0 and _snap() != first:
			changed = i + 1
	return [changed, first, _snap()]


func _diff(a: String, b: String) -> String:
	var out: Array[String] = []
	_walk(JSON.parse_string(a), JSON.parse_string(b), "", out)
	return ", ".join(out.slice(0, 12))


func _walk(a: Variant, b: Variant, at: String, out: Array[String]) -> void:
	if a is Dictionary and b is Dictionary:
		for k: Variant in a:
			_walk(a[k], (b as Dictionary).get(k), "%s.%s" % [at, k], out)
		for k: Variant in b:
			if not (a as Dictionary).has(k):
				out.append("%s.%s added" % [at, k])
	elif a is Array and b is Array and (a as Array).size() == (b as Array).size():
		for i: int in (a as Array).size():
			_walk(a[i], b[i], "%s[%d]" % [at, i], out)
	elif typeof(a) != typeof(b) or a != b:
		out.append("%s %s -> %s" % [at, var_to_str(a), var_to_str(b)])


func _assert_stable(label: String) -> void:
	var r := _cycle(100)
	assert_eq(r[0], -1, "%s: snapshot drifted at cycle %d: %s" % [label, r[0], _diff(r[1], r[2]) if r[0] >= 0 else ""])


func test_large_currencies_stay_put() -> void:
	GameState.currencies["cubes"] = BigNum.new(1.2345678901234567, 300)
	GameState.currencies["parts"] = BigNum.from_float(9007199254740993.0)  # past 2^53
	GameState.stats["cubes_earned_total"] = BigNum.new(9.999999999999998, 42).serialize()
	_assert_stable("huge")
	assert_almost_eq(GameState.get_currency("cubes").mantissa, 1.2345678901234567, 1e-13, "15 significant digits kept")
	assert_eq(GameState.get_currency("cubes").exponent, 300)


func test_mantissa_near_ten_and_tiny_values() -> void:
	GameState.currencies["cubes"] = BigNum.new(9.9999999999999991, 17)
	GameState.currencies["parts"] = BigNum.from_float(0.1 + 0.2)
	_assert_stable("edges")


func test_fractional_parts_carry_survives() -> void:
	for d: float in [0.3, 0.3, 0.3, 0.05, 12.7, 0.15]:
		GameState.add_currency("parts", BigNum.from_float(d))
	var before := GameState.get_currency("parts").to_float() + float(GameState.flags.get("whole_carry", {}).get("parts", 0.0))
	_assert_stable("carry")
	var after := GameState.get_currency("parts").to_float() + float(GameState.flags.get("whole_carry", {}).get("parts", 0.0))
	assert_almost_eq(after, before, 1e-9, "balance plus carry kept")
	assert_eq(GameState.get_currency("parts").to_float(), floorf(GameState.get_currency("parts").to_float()), "Parts stay whole")


func test_ids_and_nested_state() -> void:
	GameState.flags["o020_ids"] = {"bot:Zoë": 1, "scoopie#4294967297": 2, "": 3, "1e5": 4}
	GameState.flags["o020_big_int"] = 9007199254740993
	GameState.flags["o020_list"] = [0.1, 1e-300, 1e300, -0.0, 3]
	GameState.stats["o020_frac"] = 1.0 / 3.0
	GameState.planet_state["o020"] = {"cells": [1, 2, 3], "ratio": 0.7}
	_assert_stable("ids")


func test_a_real_flight_stays_put() -> void:
	GameState.add_currency("cubes", BigNum.from_float(1234.56))
	GameState.add_currency("parts", BigNum.from_float(37.25))
	assert_true(SaveManager.save_game(false), "pad checkpoint")
	assert_true(Homeward.travel_to_planet(1, null))
	GameState.add_currency("parts", BigNum.from_float(0.3))
	_assert_stable("after a trip")
