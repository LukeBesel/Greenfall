extends GutTest
## A save that came back from a later build (Steam Cloud, a second computer) opens here, and what this
## build does not know is still in the file after it saved: unknown keys, robots of a new type, more
## upgrade levels than are sold today, story steps that do not exist yet.
## A real save of the round world in a scratch folder (SaveManager.dev_dir), never the player's.

const SAVE: String = "res://tests/fixtures/old_saves/v6_globe_planting.save"

var _keep: Array
var _args: Dictionary
var _state: Dictionary
var _world: Node3D


func before_each() -> void:
	_args = DevHooks.args.duplicate()
	_state = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override, PlanetCfg.current]
	DevHooks.args["orbit"] = "1"
	DevHooks.args["no-intro"] = "1"
	DevHooks.args.erase("fresh")
	SaveManager.dev_dir = "newer_saves_test"
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()


func after_each() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_world = null
	get_tree().paused = false
	SaveManager.enabled = false
	SaveManager.remove_tree(SaveManager.root_dir())
	DevHooks.args = _args
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	PlanetCfg.current = _keep[7]
	GameState.from_dict(_state)
	SteamService.detach()


func _open() -> void:
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _world.get("planet") == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for i: int in 30:
		get_tree().paused = false
		await get_tree().physics_frame


func test_what_a_later_build_wrote_is_still_there_after_a_save_here() -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE), ProjectSettings.globalize_path(SaveManager.slot_path()))
	var d: Dictionary = SaveManager.migrate(SaveManager.read_dict(SaveManager.slot_path()))
	d["version"] = GameState.SAVE_VERSION + 1
	d["weather"] = {"storms": 3}
	d["orbit"]["tunnels"] = [1, 2]
	d["world"]["aquarium"] = {"fish": ["carp"]}
	d["orbit"]["hub_worlds"]["0"]["aquarium"] = {"fish": ["carp"]}
	d["stats"]["whales_met"] = 2
	d["flags"]["submarine"] = true
	d["upgrades"]["sonar"] = 3
	var most: int = Economy.upgrade_max("lift_strength")
	d["upgrades"]["lift_strength"] = most + 2
	var robots: Array = d["orbit"]["robots"]["robots"]
	robots.append({"name": "Nemo", "type": "submarine_bot", "tier": 1, "role": "dive", "hub": robots[0]["hub"], "dir": robots[0]["dir"],
		"heading": robots[0]["heading"], "hopper": 0.0, "carry": [], "log": {}})
	var n: int = robots.size()
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), d))
	await _open()
	assert_eq(GameState.level_of("lift_strength"), most, "a level not sold here works as the highest one")
	assert_eq(int(_world.get("fleet").robot_total()), n, "the unknown robot works in the crew")
	assert_true(SaveManager.save_game())
	assert_true(FileAccess.file_exists("%s.v%d" % [SaveManager.slot_path(), GameState.SAVE_VERSION + 1]), "and the later build's file is kept beside it")
	var out: Dictionary = SaveManager.read_dict(SaveManager.slot_path())
	assert_eq(out.get("weather"), {"storms": 3.0}, "a new part of the save")
	assert_eq(out["orbit"].get("tunnels"), [1.0, 2.0], "a new part of the globe")
	assert_eq(out["orbit"]["hub_worlds"]["0"].get("aquarium"), {"fish": ["carp"]}, "a new part of the yard")
	assert_eq(float(out["stats"].get("whales_met", 0)), 2.0)
	assert_true(out["flags"].get("submarine", false))
	assert_eq(int(out["upgrades"].get("sonar", 0)), 3, "a new upgrade")
	assert_eq(int(out["flags"]["levels_over"]["lift_strength"]), most + 2, "the levels bought there")
	var nemo: Array = (out["orbit"]["robots"]["robots"] as Array).filter(func(r: Dictionary) -> bool: return r["name"] == "Nemo")
	assert_eq(nemo.size(), 1)
	assert_eq(nemo[0].get("later_type"), "submarine_bot", "the robot knows what it is")
	assert_eq(nemo[0]["type"], "scoopie", "and every reader here sees a type it knows")


## The later build gets its own back: this build plays the later one for a robot and levels it knows.
func test_a_robot_and_levels_come_back_where_they_are_known() -> void:
	var most: int = Economy.upgrade_max("lift_strength")
	var d: Dictionary = GameState.to_dict()
	d["upgrades"] = {"lift_strength": most - 1}
	d["flags"] = {"levels_over": {"lift_strength": most, "old_tool": 9}}
	GameState.from_dict(d)
	assert_eq(GameState.level_of("lift_strength"), most, "the paid level is back")
	assert_false(GameState.flags["levels_over"].has("lift_strength"))
	GameState.from_dict(GameState.to_dict())
	assert_eq(GameState.level_of("lift_strength"), most, "and stays")
	var grid := SphereGrid.new()
	grid.generate(3)
	grid.radius_m = SphereGrid.radius_for(3, 10.0)
	var crew: SphereCrew = autofree(SphereCrew.new())
	crew.grid = grid
	crew.from_dict({"robots": [{"name": "A", "type": "scoopie", "later_type": "haulbug", "tier": 0, "hub": 0, "dir": [0, 1, 0]}], "bales": []})
	assert_eq(str(crew.units[0]["type"]), "haulbug")
	assert_false(crew.units[0].has("later_type"))


## Verdance's card in a later build with steps this one does not have, saved in the middle of one.
func test_a_later_storys_step_is_passed_over_and_not_forgotten() -> void:
	PlanetCfg.current = "verdance"
	var card: Objectives = autofree(Objectives.new())
	card.chain = Economy.read_json(Objectives.PATH)["objectives"]
	card.revealed = true
	var ids: Array = card.chain.map(func(s: Dictionary) -> String: return str(s["id"]))
	var later: Array = ids.duplicate()
	later.insert(3, "later_lamp")
	later.insert(9, "later_boat")
	for at: int in later.size() + 1:
		GameState.flags = {"objectives_v2": true, "objectives_v3": true, "objectives_v4": true, "objectives_v5": true, "objectives_journey": true,
			"objective_step": at, "route_ids": later.duplicate(), "route_sites": "9"}
		GameState.stats = {}
		GameState.upgrades = {}
		card.step = at
		card._follow_route()
		card._catch_up()
		var ahead: Array = later.slice(at).filter(func(id: String) -> bool: return id in ids)
		assert_eq(card.step, ids.find(ahead[0]) if not ahead.is_empty() else ids.size(), "a save on '%s'" % (later[at] if at < later.size() else "all done"))
		if at > 3:
			assert_has(GameState.flags["route_done"], "later_lamp", "what it did there is remembered")


## The first save of this build on Verdance starts keeping the ids and moves nothing.
func test_verdance_starts_to_keep_its_step_ids() -> void:
	PlanetCfg.current = "verdance"
	var card: Objectives = autofree(Objectives.new())
	card.chain = Economy.read_json(Objectives.PATH)["objectives"]
	for at: int in card.chain.size() + 1:
		GameState.flags = {"objective_step": at}
		card.step = at
		card._follow_route()
		assert_eq(card.step, at)
		assert_eq(GameState.flags["route_ids"].size(), card.chain.size())
