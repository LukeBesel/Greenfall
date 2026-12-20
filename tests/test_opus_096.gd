extends GutTest
## O096: pet, robot and Lumi bonuses must never stack permanently after switching, travel and reload.
## Real production calls: Economy.stat / Economy.robot_stat / SphereRobotKinds.speed / Research.duration /
## Streak.grace_seconds / Patch.scoop_part_chance, driven by Pets.select, Designs.select,
## Designs.set_looks_only, RobotDesign theme flags and a JSON save round trip of GameState.flags.
## Oracle: an independent ledger of which perks are active, multiplied onto the stat with every perk off.

const Cat := preload("res://fauna/trail_cat.gd")
const SEED := 96
const STEPS := 3000
const LUMI_STATS := ["move_speed", "scoop_width", "scoop_reach", "capacity", "cube_value_mult", "plant_growth"]
const ROBOT_TYPES := ["scoopie", "haulbug"]

var _flags: Dictionary
var _stats: Dictionary
var _upgrades: Dictionary
var _planet: String


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_upgrades = GameState.upgrades
	_planet = HubPlan.active_planet
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	HubPlan.active_planet = ""


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.upgrades = _upgrades
	HubPlan.active_planet = _planet


## Every perk off: the reference value for a stat.
func _bare(stat_id: String) -> float:
	var keep: Dictionary = GameState.flags.duplicate(true)
	GameState.flags = {"designs_looks_only": true}
	var v: float = Economy.stat(stat_id)
	GameState.flags = keep
	return v


func _bare_robot(type_id: String) -> float:
	var keep: Dictionary = GameState.flags.duplicate(true)
	GameState.flags = {"designs_looks_only": true}
	var v: float = Economy.robot_stat(type_id, "speed")
	GameState.flags = keep
	return v


## The independent ledger: what the active perks should multiply a stat by.
func _expected_mult(stat_id: String, ledger: Dictionary) -> float:
	if ledger["looks_only"]:
		return 1.0
	var m := 1.0
	var pet: int = ledger["pet"]
	if pet >= 0 and Designs.COMPANIONS[pet][1] == stat_id:
		m *= 1.03
	var b: Dictionary = Designs.buff(ledger["design"])
	if str(b.get("stat", "")) == stat_id:
		m *= 1.0 + float(b["amount"])
	return m


func _expected_robot(type_id: String, ledger: Dictionary) -> float:
	if ledger["looks_only"]:
		return 1.0
	return 1.02 if (ledger["themes"] as Dictionary).has(type_id) else 1.0


func _round_trip() -> void:
	# The save keeps flags as JSON: write and read them back like Save + Continue does.
	var text := JSON.stringify(GameState.flags)
	var back: Variant = JSON.parse_string(text)
	GameState.flags = back if back is Dictionary else {}


func test_random_switch_travel_reload_never_stacks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for i in Cat.NAMES.size():
		Cat.befriend(i)
	GameState.flags["skins_unlocked"] = Designs.ids()
	var bare := {}
	for s: String in LUMI_STATS:
		bare[s] = _bare(s)
	var bare_r := {}
	for t: String in ROBOT_TYPES:
		bare_r[t] = _bare_robot(t)
	var ledger := {"pet": -1, "design": Designs.DEFAULT, "looks_only": false, "themes": {}}
	var checks := 0
	var worst := 0.0
	var ops := {}
	for step in STEPS:
		var op := rng.randi_range(0, 7)
		ops[op] = int(ops.get(op, 0)) + 1
		match op:
			0, 1:  # switch pet (including the same pet again and none)
				var id := rng.randi_range(-1, Cat.NAMES.size() - 1)
				Cat.select(id)
				ledger["pet"] = id
			2:  # wear a design
				var d: String = Designs.ids()[rng.randi_range(0, Designs.ids().size() - 1)]
				assert_true(Designs.select(d))
				ledger["design"] = d
			3:  # looks only
				var on := rng.randf() < 0.5
				Designs.set_looks_only(on)
				ledger["looks_only"] = on
			4:  # robot theme on/off
				var t: String = ROBOT_TYPES[rng.randi_range(0, 1)]
				var all: Dictionary = GameState.flags.get("robot_designs", {})
				if rng.randf() < 0.5:
					all[t] = {"theme": "aurora"}
					ledger["themes"][t] = true
				else:
					all.erase(t)
					ledger["themes"].erase(t)
				GameState.flags["robot_designs"] = all
				EventBus.crew_design_changed.emit(t + ".speed")
			5:  # reload
				_round_trip()
			6:  # travel: the active planet changes the hub boosts (none woken here) and back
				HubPlan.active_planet = ["verdance", "ochre", "tidewell", "rime", "anvil", ""][rng.randi_range(0, 5)]
			7:  # re-pick exactly what is already worn (no-op toggles must not compound)
				Cat.select(Cat.chosen())
				Designs.select(Designs.current())
				Designs.set_looks_only(Designs.looks_only())
		if HubPlan.active_planet != "":
			HubPlan.active_planet = ""  # compare against the ledger with no hub boosts
		for s: String in LUMI_STATS:
			var want: float = float(bare[s]) * _expected_mult(s, ledger)
			var got := Economy.stat(s)
			worst = maxf(worst, absf(got - want) / maxf(absf(want), 0.0001))
			checks += 1
		for t: String in ROBOT_TYPES:
			var want_r: float = float(bare_r[t]) * _expected_robot(t, ledger)
			worst = maxf(worst, absf(Economy.robot_stat(t, "speed") - want_r) / maxf(want_r, 0.0001))
			checks += 1
	gut.p("O096 seed %d: %d steps, %d stat checks, ops %s, worst relative error %s" % [SEED, STEPS, checks, str(ops), str(worst)])
	assert_lt(worst, 1e-6, "every stat equals bare x active perks, never a compounded value")
	for s: String in LUMI_STATS:
		Cat.select(-1)
		Designs.set_looks_only(true)
		assert_almost_eq(Economy.stat(s), float(bare[s]), 1e-6, "all perks off returns %s to its base" % s)


func test_max_single_perk_never_exceeds_one_pet_and_one_design() -> void:
	for i in Cat.NAMES.size():
		Cat.befriend(i)
	var base := _bare("move_speed")
	# Owning every pet changes nothing until one is chosen; choosing one gives +3% once.
	assert_almost_eq(Economy.stat("move_speed"), base, 1e-6)
	var fastest := 0.0
	for i in Cat.NAMES.size():
		Cat.select(i)
		fastest = maxf(fastest, Economy.stat("move_speed"))
	assert_almost_eq(fastest, base * 1.03, 1e-6, "eleven friends still give one +3%")


func test_robot_body_speed_is_recomputed_not_compounded() -> void:
	# sphere_fleet._refresh_stat assigns SphereRobotKinds.speed (it never multiplies the old value).
	var base := SphereRobotKinds.speed("scoopie", 0)
	GameState.flags["robot_designs"] = {"scoopie": {"theme": "aurora"}}
	var themed := SphereRobotKinds.speed("scoopie", 0)
	for i in 50:
		EventBus.crew_design_changed.emit("scoopie.speed")
		EventBus.crew_design_changed.emit("*.speed")
	assert_almost_eq(SphereRobotKinds.speed("scoopie", 0), themed, 1e-6)
	assert_true(themed <= base * 1.02 + 1e-6, "theme gives at most +2%% (top speed may cap it)")
	GameState.flags.erase("robot_designs")
	assert_almost_eq(SphereRobotKinds.speed("scoopie", 0), base, 1e-6, "theme off returns the base")


func test_design_only_perks_do_not_compound() -> void:
	GameState.flags["skins_unlocked"] = Designs.ids()
	var chance0 := Patch.scoop_part_chance("electronics")
	var grace0 := Streak.new().grace_seconds()
	assert_true(Research.exists("haul_rig"))
	var res0 := Research.duration("haul_rig")
	for i in 40:
		Designs.select(["aurora", "pixel", "nova", "bolt"][i % 4])
		_round_trip()
	Designs.select("aurora")
	Designs.set_looks_only(true)
	assert_almost_eq(Patch.scoop_part_chance("electronics") * 1.08, chance0, 1e-6, "Aurora gives exactly one +8%")
	Designs.set_looks_only(false)
	assert_almost_eq(Patch.scoop_part_chance("electronics"), chance0, 1e-6)
	Designs.select("pixel")
	assert_almost_eq(Streak.new().grace_seconds(), grace0 * 1.1, 1e-6, "Pixel gives exactly one +10%")
	Designs.select("nova")
	assert_almost_eq(Research.duration("haul_rig"), res0 / 1.08, 1e-6, "Nova gives exactly one +8% research speed")
	Designs.select("aurora")
	assert_almost_eq(Research.duration("haul_rig"), res0, 1e-6)


func test_travel_with_woken_hubs_keeps_lumi_and_robot_stats_stable() -> void:
	# No hub on this SHA declares "boosts" in data/planets.json, so HubPlan.stat_mod must be a no-op.
	var orbit_keep: Dictionary = GameState.orbit
	GameState.orbit = {"hub_plan": {"9": {"woken": true}, "7": {"woken": true}, "3": {"woken": true}}}
	var ref := {}
	for s: String in LUMI_STATS + ["scoopie.speed", "scoopie.work_rate"]:
		ref[s] = Economy.stat(s)
	for p: String in ["verdance", "ochre", "verdance", "tidewell", "rime", "anvil", "verdance", ""]:
		HubPlan.active_planet = p
		for s: String in ref:
			assert_almost_eq(Economy.stat(s), float(ref[s]), 1e-6, "%s after travel to %s" % [s, p])
	GameState.orbit = orbit_keep
