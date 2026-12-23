extends GutTest
## Two achievements count something over several planets, but their numbers were kept in each
## planet's own save: "Take five flights between planets" counted only the arrivals on the planet
## Lumi stood on, and "three different biomes" could never pass 1, as each planet has one biome.
## Real save files in a folder of their own; no player's profile is read or written.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log"]

var _state: Dictionary
var _previous: Array
var _args: Dictionary


func before_each() -> void:
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"]]
	_args = DevHooks.args.duplicate()
	DevHooks.args["open-planets"] = true
	SaveManager.dev_dir = "test_wave_extras_flights_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	GameState._income_log = []
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()
	GameState.flags["verdance_repair_route"] = false  # the first launch needs no repaired route here
	assert_true(SaveManager.save_game(false))


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	var folder := SaveManager.profile_dir(1)
	if DirAccess.dir_exists_absolute(folder):
		for name_: String in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(name_))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	DevHooks.args = _args
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	for key: String in STATE:
		GameState.set(key, _state[key])


func _fly(k: int) -> void:
	assert_true(Homeward.travel_to_planet(k, null), "flight to planet %d" % k)
	assert_true(SaveManager.save_game(false))


func test_five_flights_there_and_back_count_as_five() -> void:
	var badge := Achievements.def("trail_planet_flights_5")
	for k: int in [1, 0, 1]:
		_fly(k)
	# Closed and continued in between: the count comes back from the disk.
	SaveManager.finish_write()
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	assert_true(SaveManager.load_game())
	assert_almost_eq(Achievements.value_of(badge["cond"]), 3.0, 0.001, "three flights, whichever way they went")
	_fly(0)
	assert_false(Achievements.met(badge), "four are not enough")
	_fly(1)
	assert_true(Achievements.met(badge), "the fifth flight")
	assert_has(Achievements.check_all(50.0), "trail_planet_flights_5")


func test_an_older_profile_starts_from_the_flights_its_planet_knows() -> void:
	(Homeward.state() as Dictionary).erase("flights")
	GameState.stats["planet_flights"] = 3.0
	assert_eq(Homeward.flights(), 3)
	_fly(1)
	assert_eq(Homeward.flights(), 4)


func test_three_biomes_are_three_planets_with_a_biome_of_their_own() -> void:
	var badge := Achievements.def("biome_3")
	var biomes: Array[String] = []
	for k: int in range(1, Homeward.planets().size()):
		var id := str(Homeward.planet_def(k)["id"])
		var biome := str(PlanetLook.junk(id).get("biome", ""))
		assert_ne(biome, "", "%s has a wilderness biome" % id)
		assert_does_not_have(biomes, biome, "%s has its own" % id)
		biomes.append(biome)
		# What a landing leaves behind: the arrival memo in the profile, the biome in this
		# planet's own save (Bloom._visit_biome).
		Homeward.mark_beat("%s_arrive" % id)
		GameState.flags["biomes_visited"] = [biome]
		assert_eq(Achievements.met(badge), k >= 3, "after %d planets" % k)
