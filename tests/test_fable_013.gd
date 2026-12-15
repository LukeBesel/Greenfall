extends GutTest
## F013. Fetching the crew's bales by hand against hiring the first driver,
## from the same seed and the same wallet at the second Scoopie
## (systems/fable/f013/haul_duel.gd), and the static 30-bale benchmark.

const HaulDuel := preload("res://systems/fable/f013/haul_duel.gd")
const Route := preload("res://systems/fable/f013/bale_route.gd")
const SEEDS: Array[int] = [4471, 7, 90210]
const HORIZON_S := 1200.0
const SCALE := Vector2(-8.0, 2.0)

var _duel: HaulDuel


func after_each() -> void:
	if _duel:
		_duel.close()
		_duel = null
	await get_tree().process_frame


func _play(arm: String, world_seed: int, overrides: Dictionary = {}, label: String = "") -> Dictionary:
	if _duel:
		_duel.close()
	_duel = HaulDuel.new()
	_duel.open(self, world_seed)
	await get_tree().process_frame
	var p := overrides.duplicate()
	p["name"] = label if label != "" else arm
	var r := _duel.run_duel(p, arm, HORIZON_S)
	r["drops"] = _duel.drops.duplicate(true)
	print("[f013] ", JSON.stringify(_line(r, world_seed)))
	return r


func _line(r: Dictionary, world_seed: int) -> Dictionary:
	var out := {"policy": r["policy"], "arm": r["arm"], "seed": world_seed}
	for key: String in ["t0_min", "minutes", "earned", "wallet_gain", "parts_gain", "crew_bales", "crew_sold_cubes", "clean",
			"lumi_loads", "haul_trips", "hauled", "hauled_cubes", "haul_min", "scoop_min", "left_for_driver",
			"idle_scoopie_min", "idle_driver_min", "queue_avg", "queue_max", "waiting", "waiting_cubes", "hire_after_min",
			"cubes_t0", "parts_t0", "parts_end", "driven", "driven_per_min"]:
		out[key] = snappedf(float(r.get(key, -1.0)), 0.1)
	out["by_source"] = r.get("by_source", {})
	return out


func _books(r: Dictionary, label: String) -> void:
	assert_true(r["duel"], label + " reached the second Scoopie")
	assert_eq(r["bad_credits"], [], label + ": no balance rose outside a game payout")
	assert_gte(float(r["lowest"]["cubes"]), 0.0, label)
	assert_gte(float(r["lowest"]["parts"]), 0.0, label)


func _static(drops: Array) -> Dictionary:
	var old := [GameState.currencies.duplicate(true), GameState.stats.duplicate(true), GameState._income_log.duplicate(true), SphereCrew.active]
	var bug := Route.by_driver(self, drops, SCALE)
	GameState.currencies = old[0]
	GameState.stats = old[1]
	GameState._income_log = old[2]
	SphereCrew.active = old[3]
	return bug


func test_by_hand_against_the_first_driver_on_the_same_seed() -> void:
	for world_seed: int in SEEDS:
		var ignore := await _play("ignore", world_seed)
		var manual := await _play("manual", world_seed)
		var patient := await _play("manual", world_seed, {"haul_at": 20}, "manual_at_20")
		var driver := await _play("driver", world_seed)
		var late := await _play("driver", world_seed, {"until_hired": "manual"}, "manual_then_driver")
		for r: Dictionary in [ignore, manual, patient, driver, late]:
			_books(r, "%s %d" % [r["policy"], world_seed])
			assert_almost_eq(float(r["t0_min"]), float(ignore["t0_min"]), 0.001, "the same minute at the second Scoopie")
			assert_almost_eq(float(r["cubes_t0"]), float(ignore["cubes_t0"]), 0.01, "and the same wallet")
			assert_between(float(r["crew_bales"]), 70.0, 90.0, "two Scoopies press about four bales a minute either way")
			assert_lt(float(r["idle_scoopie_min"]), 1.0, "and are never held up by the queue")

		# By hand: a trip a bale, all of Lumi's time, for less than he gave up.
		assert_eq(int(manual["lumi_loads"]), 0, "fetching leaves no time to scoop")
		assert_gte(int(manual["haul_trips"]), 60, "over sixty walks to the scale in twenty minutes")
		assert_eq(int(manual["hauled"]), int(manual["haul_trips"]), "one bale a walk: no Carry Stack yet")
		var own: float = float(ignore["by_source"]["sale"]) + float(ignore["by_source"]["scoop"])
		assert_lt(float(manual["hauled_cubes"]), 0.5 * own, "the crew's bales pay under half of what his own scooping did")
		assert_lt(float(manual["earned"]), 0.8 * float(ignore["earned"]), "by hand earns a fifth less than leaving them")
		assert_lt(float(patient["earned"]), 0.8 * float(ignore["earned"]), "waiting for twenty bales first does not rescue it")
		assert_gt(int(manual["waiting"]), 15, "and bales are still left over")
		assert_lt(float(manual["parts_gain"]), 20.0, "nor does it bring the Parts a driver costs")

		# The driver.
		assert_eq(int(driver["drivers"]), 1)
		assert_between(float(driver["hire_after_min"]), 2.0, 6.0, "hired three to four minutes after the second Scoopie")
		assert_gt(float(driver["wallet_gain"]), 1.1 * float(ignore["wallet_gain"]), "paid for inside twenty minutes, with a tenth to spare")
		assert_gt(float(driver["lumi_loads"]), 2.0 * float(ignore["lumi_loads"]), "Lumi scoops over twice as many loads")
		assert_gt(float(driver["parts_gain"]), float(ignore["parts_gain"]) + 100.0, "and so finds far more Parts")
		assert_gte(float(driver["clean"]), float(ignore["clean"]))
		# ...is saturated by two cleaners and Lumi.
		assert_lt(float(driver["idle_driver_min"]), 3.0, "the driver hardly rests")
		assert_gt(int(driver["waiting"]), 40, "and over forty bales still wait at the end")
		assert_gt(float(late["earned"]), float(manual["earned"]) - 1.0, "hiring late is never worse than never")
		assert_lte(float(late["earned"]), float(driver["earned"]), "and never better than hiring at once")

		# The static benchmark: the first thirty crew bales, nothing pressing more.
		var drops: Array = ignore["drops"]
		assert_eq(drops.size(), 30)
		var hand := Route.by_hand(drops, SCALE, 1, 4.6, 4.0)
		var bug := _static(drops)
		print("[f013] static seed %d | by hand %.0f s, %d trips, %.0f m | driver %.0f s, %d trips | moving queue: driver %.1f bales a minute" % [
			world_seed, hand["seconds"], hand["trips"], hand["metres"], bug["seconds"], bug["trips"], driver["driven_per_min"]])
		assert_eq(int(bug["left"]), 0)
		assert_eq(int(bug["hauled"]), 30)
		assert_almost_eq(float(bug["sold"]), float(bug["value"]), 0.01, "every bale is paid once")
		assert_between(float(bug["seconds"]), 120.0, 180.0, "static: one driver clears thirty bales in about two and a half minutes")
		assert_between(float(hand["seconds"]), 450.0, 560.0, "static: by hand takes about eight and a half")
		var static_rate := 30.0 / (float(bug["seconds"]) / 60.0)
		assert_lt(float(driver["driven_per_min"]), 0.8 * static_rate, "the moving queue runs at under four fifths of the static rate")


func test_the_same_duel_replays_identically() -> void:
	var a := await _play("driver", 4471)
	var b := await _play("driver", 4471)
	for key: String in ["t0_min", "earned", "wallet_gain", "crew_bales", "lumi_loads", "driven", "waiting", "hire_after_min"]:
		assert_almost_eq(float(a[key]), float(b[key]), 0.01, key)
