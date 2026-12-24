extends GutTest
## Both copies of profile.save lost: the world saves put back what they prove, and the player is told.

var _keep: Array = []


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.persist, CradleMode.profile, CradleMode.path_override]
	SaveManager.dev_dir = "profile_echo_test"
	SaveManager.profile_slot = 1
	SaveManager.slot = 0
	SaveManager.enabled = true
	SaveManager.damage_notice = ""
	CradleMode.path_override = ""
	CradleMode.persist = true
	CradleMode.recovered_notice = ""
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())


func after_each() -> void:
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.damage_notice = ""
	CradleMode.recovered_notice = ""
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.profile = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.new_game()


func _lose_profile() -> void:
	for f: String in DirAccess.get_files_at(SaveManager.save_dir()):
		if f.begins_with("profile."):
			DirAccess.remove_absolute(SaveManager.save_dir().path_join(f))
	SaveManager.remove_tree(SaveManager.save_dir().path_join("history"))  # its dated copies too
	CradleMode.profile = {}
	CradleMode.load_profile()


func test_name_tools_and_share_come_back_and_the_player_is_told() -> void:
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.profile["name"] = "Mira"
	Homeward.state()["pct"] = {"verdance": 1.0}
	Homeward.state()["techs"] = ["deep_drill", "tide_pump", "cryo_beacon", "heat_core"]
	Homeward.mark_beat("verdance_exit")
	assert_true(SaveManager.save_game(false))
	_lose_profile()
	assert_eq(str(CradleMode.profile.get("name")), "Mira")
	assert_eq(Homeward.stored_pct(0), 1.0)
	assert_eq(Homeward.cap_for(0), 1.0)
	assert_true(Homeward.beat_done("verdance_exit"))
	assert_true(SaveManager.load_game())
	for s: String in ["Mira", tr("%s %d%% clean") % ["Verdance", 100], Homeward.tech_name("heat_core")]:
		assert_string_contains(SaveManager.damage_notice, s)
	assert_false("\n" in SaveManager.damage_notice)
	SaveManager.damage_notice = ""
	assert_true(SaveManager.load_game())
	assert_eq(SaveManager.damage_notice, "", "said once")


## Saves from before the copy: each planet's own share proves its tool.
func test_older_saves_prove_the_tools_by_their_planets() -> void:
	var slots := {0: ["verdance", 100], 1: ["ochre", 26], 2: ["tidewell", 25], 3: ["rime", 10]}
	for s: int in slots:
		var d := {"version": GameState.SAVE_VERSION, "saved_unix": 1000.0 + s, "flags": {"world_index": s}, "stats": {"time_played": 7200.0},
			"orbit": {"schema": 1, "planet_id": slots[s][0], "crew_regions": {"pct": [slots[s][1], 100], "hubs": {}}},
			"campaign_parts": {"rev": 10 - s, "amount": [1.0, 1], "carry": 0.0, "slots": [0, 1, 2, 3]}}
		assert_true(SaveManager.write_dict(SaveManager.slot_path(s), d))
	_lose_profile()
	assert_eq(CradleMode.worlds().size(), 4)
	assert_eq(Homeward.techs(), ["tide_pump", "deep_drill"])
	assert_almost_eq(Homeward.stored_pct(0), 0.9, 0.0001, "Rime at 10% has not given its beacon")
	assert_almost_eq(Homeward.stored_pct(1), 0.26, 0.0001)
	assert_true(Homeward.beat_done("ochre_arrive"), "the welcome does not come again")
	var said := CradleMode.recovered_notice
	SaveManager.profile_slot = 2
	CradleMode.load_profile()
	assert_eq(CradleMode.recovered_notice, "", "another profile does not hear it")
	assert_string_contains(said, tr("Your name was not in them. You can set it again under Profiles."))


## The finished test save: Ochre's own file says 24.91% where the profile had 25.05%.
func test_a_tool_found_at_the_mark_is_not_lost_to_rounding() -> void:
	_worlds([1.0, 0.2491, 0.24, 0.1], 0.0)
	assert_eq(Homeward.techs(), ["tide_pump", "deep_drill"])
	assert_almost_eq(Homeward.stored_pct(0), 0.9, 0.0001)


func test_a_planet_recorded_at_100_had_every_tool() -> void:
	_worlds([1.0, 0.2, 0.2, 0.2], 1.0)
	assert_eq(Homeward.stored_pct(0), 1.0)
	assert_eq(Homeward.techs().size(), 4)


func _worlds(shares: Array, restored: float) -> void:
	for s: int in 4:
		assert_true(SaveManager.write_dict(SaveManager.slot_path(s), {"version": GameState.SAVE_VERSION, "saved_unix": 1000.0 + s,
			"flags": {"world_index": s}, "stats": {"time_played": 7200.0, "planets_restored": restored if s == 0 else 0.0},
			"orbit": {"schema": 1, "planet_id": ["verdance", "ochre", "tidewell", "rime"][s], "crew_regions": {"pct": [roundi(shares[s] * 10000), 10000], "hubs": {}}},
			"campaign_parts": {"rev": 10 - s, "amount": [1.0, 1], "carry": 0.0, "slots": [0, 1, 2, 3]}}))
	_lose_profile()


func test_a_profile_that_is_there_is_left_alone() -> void:
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.profile["name"] = "Mira"
	assert_true(SaveManager.save_game(false))
	CradleMode.profile["name"] = "Dad"
	assert_true(CradleMode.save_profile())
	CradleMode.load_profile()
	assert_eq(str(CradleMode.profile["name"]), "Dad")
	assert_eq(CradleMode.recovered_notice, "")
