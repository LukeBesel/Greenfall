extends GutTest
## F012. The first 100 West Bank hexes for a novice, an active player and an
## automation-first player (systems/fable/f012/west_bank.gd).

const WestBank := preload("res://systems/fable/f012/west_bank.gd")

const NOVICE := {"name": "novice", "reaction_ms": 600.0, "reaction_sigma": 0.5, "lapse": 0.2, "early": 0.15, "walk": 0.8, "shop_s": 12.0, "spend": "thrifty"}
const ACTIVE := {"name": "active", "spend": "impulsive", "save_for_story": 0.25, "protect_bill": true}
const AUTOMATION := {"name": "automation_first", "spend": "robots", "optional_first": true, "optional_from": "hired", "hands_off_after_driver": true}

var _loop: WestBank


func after_each() -> void:
	if _loop:
		_loop.close()
		_loop = null
	await get_tree().process_frame


func _play(p: Dictionary, world_seed: int = 4471, tuning: Dictionary = {}) -> Dictionary:
	if _loop:
		_loop.close()
		await get_tree().process_frame
	_loop = WestBank.new()
	_loop.tuning = tuning
	_loop.open(self, world_seed)
	await get_tree().process_frame
	var q := p.duplicate()
	q["limit_s"] = 4.0 * 3600.0
	var r := _loop.run_west(q)
	var g: Dictionary = r["gaps"]
	var line := {"policy": r["policy"], "seed": world_seed, "tuning": tuning, "stage": r["stage"], "bridged": r["bridged"],
		"west": r["west_clean"], "robots": r["robots"], "end_min": snappedf(_loop.now() / 60.0, 0.1),
		"cubes": roundi(r["cubes"]), "parts": int(r["parts"]), "loads": r["loads"]}
	for s: String in ["hire", "robot2", "haulbug", "base2", "lift", "west"]:
		line[s + "_min"] = snappedf(float(r["stage_t"].get(s, -60.0)) / 60.0, 0.1)
	for k: String in g:
		line["gap_" + k] = [roundi(g[k][0]), snappedf(float(g[k][1]) / 60.0, 0.1), g[k][2]]
	print("[f012] ", JSON.stringify(line))
	return r


const SEEDS: Array[int] = [4471, 7, 90210]
const PROMPTS := {"crew_prompts": [30, 50, 70]}


func _with(base: Dictionary, more: Dictionary, name: String) -> Dictionary:
	var p := base.duplicate()
	p.merge(more, true)
	p["name"] = name
	return p


## tools/verdance_pace.py, default run on this base: active minutes to the
## Orbital drive for the route closest to each player. A change that moves
## the bridge moves the departure by about as much (a first-order estimate:
## only the West Bank phase is replayed here).
const DEPART := {"novice": 415.6, "active": 219.8, "automation_first": 216.6}
const TARGET := [210.0, 300.0]


func _gap_min(r: Dictionary, key: String) -> float:
	return float(r["gaps"][key][0]) / 60.0


func _bridge_min(r: Dictionary) -> float:
	return float(r["stage_t"]["west"]) / 60.0


func _books(r: Dictionary, label: String) -> void:
	assert_eq(r["bad_credits"], [], label + ": no balance rose outside a game payout")
	for id: String in ["cubes", "parts"]:
		assert_gte(float(r["lowest"][id]), 0.0, "%s: %s never below zero" % [label, id])


func test_three_players_over_the_first_hundred_west_bank_hexes() -> void:
	for world_seed: int in SEEDS:
		var novice := await _play(NOVICE, world_seed)
		var active := await _play(ACTIVE, world_seed)
		var auto := await _play(AUTOMATION, world_seed)
		var novice_prompted := await _play(_with(NOVICE, PROMPTS, "novice+crew_prompts"), world_seed)
		var active_prompted := await _play(_with(ACTIVE, PROMPTS, "active+crew_prompts"), world_seed)
		var auto_cheap := await _play(_with(AUTOMATION, {}, "automation_first+half_robot_parts"), world_seed, {"robot_parts": 0.5})
		for r: Dictionary in [novice, active, auto, novice_prompted, active_prompted, auto_cheap]:
			var label := "%s %d" % [r["policy"], world_seed]
			assert_true(r["bridged"], label + " repairs the Wend")
			assert_gte(int(r["west_clean"]), 100, label + " cleaned 100 West Bank hexes")
			_books(r, label)

		# The fit.
		assert_between(_bridge_min(active), 58.0, 75.0, "active: the bridge in a little over an hour")
		assert_between(_bridge_min(auto), 78.0, 100.0, "automation first: slower than playing along")
		assert_between(_bridge_min(novice), 100.0, 125.0, "a card-following novice: about two hours")

		# The longest gap. The card asks a novice for nothing between Lift
		# Strength II and the bridge, while the wallet fills.
		assert_gt(_gap_min(novice, "no_purchase"), 70.0, "novice: over 70 minutes without a purchase")
		assert_eq(str(novice["gaps"]["no_purchase"][2]), "after lift_strength")
		assert_eq(int(novice["robots"]), 3, "novice: still the opening crew at the bridge")
		assert_gt(float(novice["cubes"]), 5000.0, "novice: thousands of cubes the card never asked for")
		assert_lt(_gap_min(novice, "nothing"), 1.0, "novice: yet a row was affordable all along")
		assert_lt(_gap_min(active, "no_purchase"), 7.5, "active: never eight minutes without a purchase")
		assert_lt(_gap_min(active, "nothing"), 10.0, "active: never ten minutes with nothing affordable")
		# Automation first waits on Parts, which only Lumi's own scoop brings in quantity.
		assert_between(_gap_min(auto, "no_purchase"), 12.0, 24.0, "automation first: a quarter of an hour between robots")
		assert_lt(float(auto["parts"]), 60.0, "automation first: the wallet is out of Parts, not cubes")
		assert_gt(float(active["parts"]), 1500.0, "active: digging and salvage leave a Parts glut nothing asks for")

		# Change 1: the card asks for a third, fourth and fifth Scoopie at 30, 50 and 70 hexes.
		var saved := _bridge_min(novice) - _bridge_min(novice_prompted)
		assert_between(saved, 25.0, 40.0, "crew prompts: the novice reaches the bridge about half an hour sooner")
		assert_lt(_gap_min(novice_prompted, "no_purchase"), 20.0, "crew prompts: the longest wait falls under 20 minutes")
		assert_almost_eq(_bridge_min(active_prompted), _bridge_min(active), 3.0, "crew prompts: an active player barely notices")
		# Change 2: robots at half their Parts.
		var faster := _bridge_min(auto) - _bridge_min(auto_cheap)
		assert_lt(faster, 0.0, "half Parts does not help the crew-first route: it hires more robots and reaches the bridge later")

		# Against the departure target.
		var active_depart := float(DEPART["active"]) - (_bridge_min(active) - _bridge_min(active_prompted))
		assert_between(active_depart, float(TARGET[0]), float(TARGET[1]), "crew prompts keep the active route inside 210 to 300")
		var novice_depart := float(DEPART["novice"]) - saved
		assert_gt(novice_depart, float(TARGET[1]), "crew prompts alone do not bring the card-only route inside the target")
		var auto_depart := float(DEPART["automation_first"]) - faster
		print("[f012] depart seed %d | active %.1f | novice %.1f to %.1f | automation %.1f to %.1f with half Parts" % [
			world_seed, active_depart, float(DEPART["novice"]), novice_depart, float(DEPART["automation_first"]), auto_depart])
		assert_gt(auto_depart, float(TARGET[0]), "so it stays inside the departure target")


## Continue after each West Bank purchase, and prices put back after a run.
func test_continue_and_tuning_leave_no_trace() -> void:
	var scoopie_parts: Variant = Economy.robots["scoopie"]["parts"]
	var plain := await _play(NOVICE)
	var reloaded := await _play(_with(NOVICE, {"reload_after": ["hire", "robot2", "haulbug", "base2", "lift"]}, "novice+continue"))
	assert_eq(reloaded["stage_t"], plain["stage_t"], "every stage at the same game second across Continue")
	assert_almost_eq(float(reloaded["cubes"]), float(plain["cubes"]), 1.0, "the same wallet to the cube")
	assert_eq(int(reloaded["parts"]), int(plain["parts"]))
	var tuned := await _play(ACTIVE, 4471, {"robot_parts": 0.5, "robot_cost": 0.5})
	assert_eq(float(Economy.robots["scoopie"]["parts"]), ceilf(float(scoopie_parts) * 0.5), "the tuned price is live during the run")
	assert_true(tuned["bridged"])
	_loop.close()
	_loop = null
	assert_eq(Economy.robots["scoopie"]["parts"], scoopie_parts, "and restored afterwards")


