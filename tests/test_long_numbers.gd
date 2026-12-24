extends GutTest
## Numbers that run for hundreds of hours: no NaN or endless value may stay in a balance, a counter or a
## save, and nothing may drift over thousands of saves.

const OCHRE := "res://planet/planets/ochre/env.gd"
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales",
	"_clock", "_sim_accum"]

var _state: Dictionary
var _dev_dir: String
var _format: int


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_dev_dir = SaveManager.dev_dir
	_format = Settings.number_format
	SaveManager.dev_dir = "test_long_numbers_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())
	GameState._income_log = []
	GameState._crew_sales = []
	GameState.new_game()


func after_each() -> void:
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.dev_dir = _dev_dir
	Settings.number_format = _format
	for key: String in STATE:
		GameState.set(key, _state[key])


func test_a_payment_without_an_end_never_reaches_the_wallet() -> void:
	GameState.add_currency("cubes", BigNum.from_float(1250.0))
	GameState.add_currency("cubes", BigNum.from_float(INF))
	GameState.add_crew_sale(BigNum.from_float(INF))
	GameState.award_scaled_cubes(INF)
	GameState.add_currency("cubes", BigNum.from_float(NAN))
	assert_eq(GameState.get_currency("cubes").to_float(), 1250.0)
	assert_eq(BigNum.from_serialized(GameState.stats["cubes_earned_total"]).to_float(), 1250.0)
	assert_true(is_finite(GameState.income_rate()))


func test_one_nan_does_not_take_a_lifetime_counter_with_it() -> void:
	GameState.inc_stat("distance_m", 5000.0)
	GameState.inc_stat("distance_m", NAN)
	GameState.inc_stat("distance_m", INF)
	GameState.add_junk_removed("metal", 40.0)
	GameState.add_junk_removed("metal", NAN)
	assert_eq(GameState.stats["distance_m"], 5000.0)
	assert_eq(GameState.stats["junk_removed"]["metal"], 40.0)


func test_a_save_with_empty_counters_still_counts() -> void:
	var d := GameState.to_dict()
	d["stats"]["junk_removed"] = {"metal": null, "paper": 12.0}
	d["stats"]["air_filtered"] = INF
	d["flags"]["whole_carry"] = {"parts": null}
	d["currencies"]["parts"] = [7.0, 0]
	GameState.from_dict(d)
	GameState.add_junk_removed("metal", 3.0)
	GameState.add_currency("parts", BigNum.from_float(2.5))
	GameState.add_currency("parts", BigNum.from_float(0.5))
	assert_eq(GameState.stats["junk_removed"], {"metal": 3.0, "paper": 12.0})
	assert_false(GameState.stats.has("air_filtered"))
	assert_eq(GameState.get_currency("parts").to_float(), 10.0)


func test_a_nan_anywhere_is_written_as_a_number() -> void:
	var d := GameState.to_dict()
	d["orbit"] = {"robots": {"robots": [{"hopper": 3.5, "dir": [0.0, NAN, 1.0]}, {"hopper": NAN}]}}
	d["flags"]["time_of_day"] = NAN
	var path := SaveManager.save_dir().path_join("slot_0.save")
	assert_true(SaveManager.write_dict(path, d))
	var back := SaveManager.read_dict(path)
	assert_eq(back["orbit"], {"robots": {"robots": [{"hopper": 3.5, "dir": [0.0, 0.0, 1.0]}, {"hopper": 0.0}]}})
	assert_eq(back["flags"]["time_of_day"], 0.0)


## 50 hours of autosaves, with income, a price and a found half Part between them.
func test_nothing_drifts_over_three_thousand_saves() -> void:
	GameState.currencies = {"cubes": BigNum.from_float(123456789012.0), "parts": BigNum.from_float(1949.0)}
	GameState.stats["cubes_earned_total"] = BigNum.from_float(987654321098.0).serialize()
	GameState.stats["time_played"] = 8536.7
	GameState.stats["distance_m"] = 13313.2977406973
	GameState.add_junk_removed("metal", 1.0 / 3.0)
	var still: Dictionary = {}
	for i: int in 3000:
		GameState.add_currency("cubes", BigNum.from_float(1007.0))
		assert_true(GameState.spend("cubes", BigNum.from_float(7.0)), "" if i > 0 else "a small price")
		GameState.add_currency("parts", BigNum.from_float(0.5))
		GameState.stats["time_played"] += 60.0
		var d: Dictionary = JSON.parse_string(SaveManager.json_bytes(GameState.to_dict()).get_string_from_utf8())
		GameState.from_dict(SaveManager.migrate(d))
		if i == 0:
			still = {"distance_m": GameState.stats["distance_m"], "junk": GameState.stats["junk_removed"].duplicate()}
	assert_eq(Currencies.have_units(GameState.get_currency("cubes").to_float()), 123456789012.0 + 3000.0 * 1000.0)
	assert_eq(Currencies.have_units(BigNum.from_serialized(GameState.stats["cubes_earned_total"]).to_float()), 987654321098.0 + 3000.0 * 1007.0)
	assert_eq(GameState.get_currency("parts").to_float(), 1949.0 + 1500.0)
	assert_almost_eq(float(GameState.stats["time_played"]), 8536.7 + 180000.0, 0.000001)
	assert_eq(GameState.stats["distance_m"], still["distance_m"])
	assert_eq(GameState.stats["junk_removed"], still["junk"])


func test_the_income_window_survives_months_in_one_sitting() -> void:
	GameState._clock = 1677722.0  # 466 h: Vector2 holds only every second tick from here
	for i: int in 300:
		GameState._physics_process(0.1)
		GameState.add_crew_sale(BigNum.from_float(50.0))
	assert_almost_eq(GameState.crew_sale_rate(), 500.0, 5.0)
	var d := GameState.to_dict()
	for i: int in range(0, (d["crew_sale_ticks"] as Array).size(), 2):
		assert_between(int(d["crew_sale_ticks"][i]), 0, 600)
	GameState.from_dict(d)
	assert_almost_eq(GameState.crew_sale_rate(), 500.0, 5.0, "the rate beside the wallet comes back")
	assert_lt(GameState._clock, 200000.0)


func test_the_bench_never_offers_a_level_the_wallet_refuses() -> void:
	var id: String = Pace.UP_SCOOP_SIZE
	GameState.upgrades = {}
	var def: Dictionary = Economy.upgrade_defs[id].duplicate()
	var was: Dictionary = Economy.upgrade_defs[id]
	def["base_cost"] = 600000000000000.0
	def.erase("first_cost")
	Economy.upgrade_defs[id] = def
	GameState.currencies["cubes"] = BigNum.from_float(599999999999999.0)
	assert_false(GameState.can_afford("cubes", Economy.upgrade_cost(id)))
	assert_eq(Economy.max_affordable(id), 0)
	GameState.currencies["cubes"] = BigNum.from_float(600000000000000.0)
	assert_eq(Economy.max_affordable(id), 1)
	Economy.upgrade_defs[id] = was


func test_big_numbers_read_well() -> void:
	var eng := BigNum.Format.ENGINEERING
	assert_eq(BigNum.from_float(999999.0).format(eng), BigNum.from_float(1000000.0).format(eng))
	assert_eq(BigNum.from_float(999999999.0).format(eng), BigNum.from_float(1.0e9).format(eng))
	assert_eq(BigNum.from_float(12360.0).format(eng), "12.36e3")
	assert_false(BigNum.from_float(-0.001).format().begins_with("-"))
	assert_eq(BigNum.from_float(-1500.0).format(), "-1.5K")
	Settings.number_format = BigNum.Format.SHORT
	assert_eq(CodexScreen._int(1.0e18), "1Qi")
	assert_eq(CodexScreen._int(1.0e300), BigNum.from_float(1.0e300).format())
	assert_string_ends_with(CodexScreen._int(1234567.0), "567")


func test_ochres_water_and_leaves_move_smoothly_after_days() -> void:
	var ochre: GDScript = load(OCHRE)
	for hours: float in [1.0, 30.0, 500.0]:
		var t := hours * 3600.0 + 1800.0
		var a := Vector2(float(ochre.call("shader_seconds", t)), 0.0).x  # as the shader gets it, in 32 bits
		var b := Vector2(float(ochre.call("shader_seconds", t + 1.0 / 60.0)), 0.0).x
		assert_almost_eq(b - a, 1.0 / 60.0, 0.001, "%d h" % hours)
