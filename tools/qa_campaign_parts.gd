extends Node
## See docs/qa/campaign_parts.md for the isolated two-process commands.
## Stage an unfinished delivery, spend on Ochre and use the title's Continue
## on a new process. All expectations stay outside the game save.

const START := 235.75
const BALE := 432.125
const HELD := 63.125
const CHEST := 2.625
const MENU := "res://scenes/main_menu.tscn"
var _failed := false
var _loaded_glass := -1.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	var fresh := DevHooks.has("fresh")
	var report := SaveManager.save_dir().path_join("campaign_parts.check")
	if SaveManager.dev_dir != "qa_campaign_parts" or not DevHooks.has("no-steam") or not DevHooks.has("menu") \
			or SaveManager.has_save() == fresh or FileAccess.file_exists(report) == fresh:
		push_error("Use the isolated two-process commands in docs/qa/campaign_parts.md.")
		tree.quit(2)
		return
	Settings.no_write = true
	reparent(tree.root)
	tree.create_timer(700.0, true, false, true).timeout.connect(func() -> void:
		push_error("Timed out waiting for the campaign Parts check")
		tree.quit(2))
	if fresh:
		await _depart(report)
	else:
		var before := SaveManager.read_dict(report)
		if _check(before.has_all(["glass", "away", "hub"]), "first-process measurements available"):
			await _resume(before)
	print("[parts QA] ", "FAIL " if _failed else "PASS ", SaveManager.slot_path())
	tree.quit(1 if _failed else 0)


func _depart(report: String) -> void:
	Loader.goto("res://scenes/slice.tscn")
	await Loader.wait_done()
	var fleet := _fleet()
	var truck := fleet.spawn_kit("haulbug", "Cargo")
	truck["carry"] = [BALE]
	var hub := int(fleet.crew.hubs[1])
	var far := fleet.crew.spawn("scoopie", 0, fleet.crew.depot_of(hub), hub, "Remote", "clean")
	far["hopper"] = 0.375
	# --walk-planets exercises the gate and rocket controls separately.
	GameState.flags.merge({"verdance_repair_route": false, "onboard_brief": true,
		"tutorial_step": Tutorial.STEPS.size(), "rocket_tier": 3, "whole_carry": {"parts": 0.0}}, true)
	GameState.orbit["rocket_owned"] = true
	Homeward.state()["drive"] = 5
	GameState.upgrades["baler_speed"] = 2  # a yard upgrade, unlike Lumi's gear
	var p := get_tree().current_scene.get("patch") as Patch
	p.compartment.add("paper", CHEST)
	var cargo := JunkCube.create(BigNum.from_float(HELD), {})
	get_tree().current_scene.call("add_cube", cargo)
	p.pick_up(cargo)
	GameState.currencies["cubes"] = BigNum.from_float(START)
	GameState.currencies["parts"] = BigNum.zero()
	GameState.add_currency("parts", BigNum.from_float(23.75))
	if not _check(Homeward.travel_to_planet(1, get_tree()), "depart for Ochre during a delivery"):
		return
	await _settle()
	var origin := SaveManager.read_save(SaveManager.slot_path(0))
	var held: Array = origin.get("orbit", {}).get("robots", {}).get("robots", [])
	_check(held.size() == 2 and held[0]["carry"] == [BALE] and int(held[1]["hub"]) == hub
			and held[1]["hopper"] == 0.375, "pending cargo and partial hopper saved at hub %d" % hub)
	_parts(423, 0.75)
	_check(Homeward.current_planet() == 1 and _fleet().robot_total() == 4, "four Ochre starters")
	_check_gear(false, 0)
	var price := Economy.cost_for_n("compartment_size", 1).to_float()
	var glass := _money()
	_check(Economy.buy_upgrade("compartment_size") == 1 and is_equal_approx(_money(), glass - price),
			"chest upgrade paid with %.2f Glass" % price)
	_check(GameState.spend("parts", BigNum.from_float(420)), "spend 420 Parts")
	GameState.add_currency("parts", BigNum.from_float(0.5))
	_parts(4, 0.25)
	Telescope.of(self)._on_sim_tick(175.0)
	var seconds := RemoteProgress.away_s(CradleMode.worlds()[0])
	_check(seconds >= 175 and _estimate() > 0.0, "parked work after %.2f simulated seconds" % seconds)
	_check(SaveManager.save_game(true, true), "queue background save on Ochre")
	SaveManager.finish_write()
	_check(SaveManager.write_dict(report, {"glass": _money(), "away": seconds, "hub": hub}),
			"record the first process's measurements")


func _resume(before: Dictionary) -> void:
	var seconds := RemoteProgress.away_s(CradleMode.worlds()[0])
	_check(is_equal_approx(seconds, float(before["away"])), "closed game added no time, %.2f seconds" % seconds)
	Loader.goto(MENU)
	await Loader.wait_done()
	var button := get_tree().current_scene.get("_continue") as Button
	if not _check(button and button.is_visible_in_tree() and not button.disabled, "Continue available"):
		return
	EventBus.game_loaded.connect(func() -> void: _loaded_glass = _money(), CONNECT_ONE_SHOT)
	button.pressed.emit()
	await _settle()
	_check(Homeward.current_planet() == 1 and _fleet().robot_total() == 4, "one crew on Continue")
	_check_gear(false, 1)
	_check(is_equal_approx(_loaded_glass, float(before["glass"])), "restored %.2f Glass" % _loaded_glass)
	_parts(4, 0.25)
	var estimate := _estimate()
	if not _check(Homeward.travel_to_planet(0, get_tree()), "return to Verdance"):
		return
	await _settle()
	var workers := _fleet().crew.robots()
	if not _check(workers.size() == 2 and workers[0]["role"] == "haul" and workers[1]["role"] == "clean"
			and int(workers[1]["hub"]) == int(before["hub"]), "restore both job assignments"):
		return
	_check_gear(true, 1)
	_parts(4, 0.25)
	var actual := float(GameState.stats.get("remote_cubes", 0.0))
	_check(actual > 0 and absf(estimate - actual) < 0.01, "map %.7f, parked crew paid %.7f" % [estimate, actual])
	var truck: Dictionary = workers[0]
	for i: int in 600:
		if truck["carry"].is_empty():
			break
		await get_tree().physics_frame
	var sold := BALE * Hub.trade_mult()
	_check(truck["carry"].is_empty() and int(truck["log"]["hauled"]) == 1, "one delivery")
	var total := _money()
	_check(absf(total - START - actual - sold) < 0.01, "delivery %.7f, balance %.7f" % [sold, total])
	if not _check(SaveManager.save_game(), "save completed landing"):
		return
	Loader.goto(MENU)
	await Loader.wait_done()
	if not _check(SaveManager.load_game(), "reload completed landing"):
		return
	var claim := RemoteProgress.landing_claim(CradleMode.current_world(), int(GameState.flags.get("landing_claim_id", 0)))
	_check(claim.is_empty() and is_equal_approx(total, _money())
			and GameState.orbit["robots"]["robots"][0]["carry"].is_empty(), "no second payment due")
	_check(GameState.orbit["lumi"]["cargo"]["carried"].size() == 1
			and GameState.level_of("compartment_size") == 1, "still carrying the same load after reload")
	_check(CradleMode.select_world(1) and SaveManager.load_game() and GameState.level_of("compartment_size") == 1,
			"revisit Ochre with the same upgrade")
	_parts(4, 0.25)


func _check_gear(home: bool, chest_level: int) -> void:
	var p := get_tree().current_scene.get("patch") as Patch
	_check(RocketTiers.tier() == 3 and Homeward.drive() == 5, "same ship and orbital drive")
	_check(GameState.level_of("compartment_size") == chest_level
			and GameState.level_of("baler_speed") == (2 if home else 0), "portable chest size and local hydraulics")
	_check(is_equal_approx(p.compartment.fill, CHEST if home else 0.0)
			and p.carried.size() == (1 if home else 0)
			and (not home or is_equal_approx(p.carried.front().value.to_float(), HELD)),
			"the stack and chest contents belong to their own planet")


func _settle() -> void:
	while not Loader.busy():
		await get_tree().process_frame
	await Loader.wait_done()
	while SaveManager.in_flight():
		await get_tree().process_frame
	SaveManager.finish_write()


func _fleet() -> SphereFleet:
	return get_tree().current_scene.get("fleet") as SphereFleet


func _estimate() -> float:
	var w: Dictionary = CradleMode.worlds()[0]
	var pay := RemoteProgress.pending(RemoteProgress.snapshot(w), w)
	return float(pay["cubes"]) + float(pay["waiting_value"])


func _money() -> float:
	return GameState.get_currency("cubes").to_float()


func _parts(whole: int, remainder: float) -> void:
	var balance := GameState.get_currency("parts").to_float()
	var carry := float(GameState.flags.get("whole_carry", {}).get("parts", 0.0))
	_check(is_equal_approx(balance, whole) and is_equal_approx(carry, remainder),
			"%.0f Parts and %.2f carried" % [balance, carry])


func _check(ok: bool, label: String) -> bool:
	_failed = _failed or not ok
	print("[parts QA] ", "ok " if ok else "FAIL ", label)
	return ok
