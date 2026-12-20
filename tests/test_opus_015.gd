extends GutTest
## O015 (docs/opus/O015.md): profiles with missing, unknown, reordered, fractional
## and over-max upgrade levels, through two real save + Continue cycles. Prices,
## stats and equipped tools must be stable after the first load, and a level the
## data no longer allows must not keep granting more than the maximum.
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


func _relaunch() -> void:
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_false(CradleMode.read_continue_save().is_empty())
	assert_true(SaveManager.load_game())


## Everything a level feeds: its price, the stat it raises, maxed state.
func _snapshot() -> Dictionary:
	var out := {}
	for id: String in Economy.upgrade_order:
		var u: Dictionary = Economy.upgrade_defs[id]
		out[id] = [GameState.level_of(id), Economy.upgrade_cost(id).to_float(), Economy.stat(str(u["stat"])), Economy.is_maxed(id)]
	return out


func _cycle(upgrades: Dictionary) -> Array:
	GameState.upgrades = upgrades
	assert_true(SaveManager.save_game(false))
	_relaunch()
	var first := _snapshot()
	assert_true(SaveManager.save_game(false))
	_relaunch()
	var second := _snapshot()
	return [first, second]


func test_unknown_missing_and_reordered_keys_are_stable_over_two_migrations() -> void:
	var a := _cycle({"scoop_width": 3, "retired_widget": 4, "tread_speed": 2, "lift_strength": 1})
	assert_eq(a[0], a[1], "second load equals the first")
	var b := _cycle({"lift_strength": 1, "tread_speed": 2, "retired_widget": 4, "scoop_width": 3})
	assert_eq(a[1], b[1], "key order changes nothing")
	var c := _cycle({"scoop_width": 3, "tread_speed": 2, "lift_strength": 1})
	assert_eq(a[1], c[1], "an unknown key changes no price or stat")
	assert_eq(GameState.upgrades.get("retired_widget"), null, "no unknown key survives in c")


func test_fractional_levels_load_as_the_level_paid_for() -> void:
	var r := _cycle({"scoop_width": 2.9, "tread_speed": 3.0})
	assert_eq(r[1]["scoop_width"][0], 2)
	assert_eq(r[0], r[1])


func test_a_level_over_the_data_maximum_grants_only_the_maximum() -> void:
	var over := {}
	var at_max := {}
	for id: String in Economy.upgrade_order:
		var m := Economy.upgrade_max(id)
		if m > 0:
			over[id] = m + 3
			at_max[id] = m
	var hi: Dictionary = _cycle(over)[1]
	var ok: Dictionary = _cycle(at_max)[1]
	var beyond: Array = []
	for id: String in ok:
		if not is_equal_approx(float(hi[id][2]), float(ok[id][2])):
			beyond.append("%s: %s > %s" % [id, hi[id][2], ok[id][2]])
	assert_eq(beyond, [], "stats above their maximum level")
