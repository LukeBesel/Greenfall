extends GutTest
## What goes with Lumi on the first flight to another planet, and what the new planet says: Blink and
## his photo mode, the lessons already learnt, and Verdance's name kept off the other planets' Bloom
## notices. Real saves in a folder of the test's own; no player's profile is read or written.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log"]
const OTHERS: Array[String] = ["ochre", "tidewell", "rime", "anvil"]

var _state: Dictionary
var _previous: Array
var _planet: String
var _said: Array[String] = []


func before_each() -> void:
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"]]
	_planet = PlanetCfg.current
	DevHooks.args["open-planets"] = true
	SaveManager.dev_dir = "test_wave_w_landing_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	GameState._income_log = []
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()
	_said.clear()
	EventBus.toast.connect(_hear)


func after_each() -> void:
	EventBus.toast.disconnect(_hear)
	DevHooks.args.erase("open-planets")
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	var folder := SaveManager.profile_dir(1)
	if DirAccess.dir_exists_absolute(folder):
		for file: String in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	for key: String in STATE:
		GameState.set(key, _state[key])
	PlanetCfg.use_planet(_planet)


func _hear(text: String, _kind: String = "") -> void:
	_said.append(text)


## The flight without its pictures: this world is saved, the next one is prepared or loaded.
func _fly(k: int) -> void:
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(k, null))
	assert_eq(Homeward.current_planet(), k)
	CradleMode.restore_locker()


func test_blink_and_photo_mode_come_along() -> void:
	YardBuilds.mark_built(CameraBot.ID)
	YardBuilds.mark_built("generator")
	_fly(1)
	assert_true(CameraBot.available(), "Blink is built once for the whole game")
	assert_false(YardBuilds.built("generator"), "Verdance's machines stay in Verdance's yard")
	_fly(0)
	assert_true(CameraBot.available())
	assert_true(YardBuilds.built("generator"))


func test_blink_built_on_the_second_planet_is_there_on_the_way_back() -> void:
	_fly(1)
	assert_false(CameraBot.available(), "nobody has built him yet")
	YardBuilds.mark_built(CameraBot.ID)
	_fly(0)
	assert_true(CameraBot.available())


func test_a_new_planet_does_not_teach_the_first_lessons_again() -> void:
	for id: String in ["map_seen", "map_hint", "map_turned", "bale_howto"]:
		GameState.flags[id] = true
	Codex.unlock("junk:glass")
	assert_ne(Codex.introduce(["junk:glass"] as Array[String]), "", "the Codex is explained at the first find")
	GameState.flags["codex_lesson"] = ""  # the player has opened the book
	_fly(1)
	assert_eq(Codex.introduce(["junk:glass"] as Array[String]), "", "and never again")
	assert_true(GameState.flags.get("map_turned", false), "nor how the map turns")
	assert_true(GameState.flags.get("bale_howto", false), "nor how a bale is made")
	GameState.stats["hexes_cleaned"] = 2
	_said.clear()
	var layers: OrbitLayers = autofree(OrbitLayers.new())
	layers._map_hint(0, Vector3.ZERO, BigNum.zero())
	assert_eq(_said, [] as Array[String], "nor which key opens the map")


## Achievements holds the Codex line back while the shuttle job, a flight or a film has the radio.
func test_a_codex_lesson_still_waiting_is_told_on_the_next_planet() -> void:
	Codex.unlock("junk:glass")
	assert_ne(Codex.introduce(["junk:glass"] as Array[String]), "")
	GameState.flags["codex_lesson_pending"] = true  # found, but not said yet
	_fly(1)
	var tracker: Achievements = autofree(Achievements.new())
	assert_string_contains(tracker._codex_lesson([]), tr(str(Codex.entry("junk:glass").name)))
	assert_eq(tracker._codex_lesson([]), "", "once")


func test_the_big_bloom_milestone_names_the_planet_it_was_reached_on() -> void:
	var bloom: Bloom = autofree(Bloom.new())
	for planet: String in OTHERS:
		PlanetCfg.use_planet(planet)
		_said.clear()
		bloom._celebrate("verdance_bloom")
		assert_eq(_said.size(), 1, planet)
		assert_string_contains(str(_said), tr(PlanetCfg.name_of(planet)))
		assert_false(str(_said).contains("Verdance"), str(_said))
	PlanetCfg.use_planet("verdance")
	_said.clear()
	bloom._celebrate("verdance_bloom")
	assert_string_contains(str(_said), tr("Verdance Bloom"))


func test_seed_ark_waves_are_not_planted_across_verdance_on_another_planet() -> void:
	var bloom: Bloom = autofree(Bloom.new())
	Bloom.done_list().append("verdance_bloom")
	Bloom.ark_state()
	for planet: String in OTHERS + (["verdance"] as Array[String]):
		PlanetCfg.use_planet(planet)
		_said.clear()
		GameState.inc_stat("plants_bloomed", Bloom.ark_target(int(Bloom.ark_state()["wave"])))
		bloom._report_waves()
		assert_eq(_said.size(), 1, planet)
		assert_eq(str(_said).contains("Verdance"), planet == "verdance", str(_said))
