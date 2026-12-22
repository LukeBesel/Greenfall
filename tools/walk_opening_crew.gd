extends RefCounted
## Optional continuation of WalkOpening. In --walk-opening-full every purchase
## is earned. The shorter --walk-opening-crew-only check starts at the Bot Bay
## and funds later purchases, never grants a plan, robot, job, bale or sale.
## Add --walk-opening-early-haul to --walk-opening-full --walk-opening-crew
## to buy from the plans during hex10, before the Haul Bug objective.

## --walk-opening-assist makes Lumi work on the highlighted hexes during
## both waits. With early haul, follow Juno's visible offer, pay the normal
## price and finish the cleanup together. Without early haul, wait for its end.
## Add --walk-opening-early-partner to follow both optional invitations.
const TAG := "[opening-crew]"
static var CLEANUP: int = _cleanup()  # blocks the "hex10" step asks for (data/objectives.json)


static func _cleanup() -> int:
	for d: Dictionary in Economy.read_json(Objectives.PATH)["objectives"]:
		if d.get("id") == "hex10":
			return int(d["target"])
	return 0



static func from_bay() -> void:
	if DevHooks.has("walk-opening-early-haul"):
		WalkOpening._check(false, "early haul needs a full earned run, without the staged Bay")
		return
	if WalkOpening._full or not DevHooks.has("fresh") or PlanetCfg.current != "verdance":
		WalkOpening._check(false, "crew-only needs --fresh Verdance. For earned prices use --walk-opening-full --walk-opening-crew.")
		return
	print("%s staged: tutorial complete, tower online, one clean hex, exact Bot Bay budget" % TAG)
	await Loader.wait_done()
	var w := WalkOpening._w
	var tutorial: Tutorial = w.get("tutorial")
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	if tutorial:
		tutorial.step = Tutorial.STEPS.size()
		tutorial._announce()
	(w.get("camp") as Camp).repair_now()
	GameState.flags["signal_tower"] = 1
	GameState.stats["hexes_cleaned"] = 1
	WalkTravel._set_story(WalkOpening._ob, "bench2")
	var price := BenchTiers.next_cost()
	WalkStations._set_money(price["cubes"], price["parts"])
	WalkOpening._ob.changed.emit(WalkOpening._ob.step)
	await WalkOpening._wait(WalkOpening._input_on, 30.0)
	WalkOpening._check(WalkOpening._input_on() and (tutorial == null or tutorial.done()), "the checklist releases the active mission card")
	await WalkOpening._bench2()
	if not WalkOpening._fails.is_empty():
		return
	var fleet: SphereFleet = w.get("fleet")
	WalkOpening._check(fleet.can_build("scoopie"), "the Bay kit alone pays for the first Scoopie")
	if not fleet.can_build("scoopie"):
		return
	await WalkOpening._robot()
	if WalkOpening._fails.is_empty():
		await after_first()


static func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


## Observe ordinary frame-loop work. The player stands by the Bay.
static func _wait_for(test: Callable, budget_s: float, label: String) -> bool:
	var start := _now()
	var deadline := WalkOpening._gt() + budget_s
	while not test.call() and _now() - start < budget_s and WalkOpening._gt() < deadline:
		await WalkOpening._tree.create_timer(1.0).timeout
	var ok: bool = test.call()
	WalkOpening._check(ok, "%s after %.1f game seconds, card %s, %d clean" % [label, _now() - start,
		WalkOpening._ob.current().get("id", ""), GameState.stats.get("hexes_cleaned", 0)])
	return ok


static func _buy(fleet: SphereFleet, step: String, model: String) -> bool:
	if not await WalkOpening._on_step(step):
		WalkOpening._check(false, "the %s purchase step was reached" % model)
		return false
	var price := {"cubes": fleet.build_cost(model).to_float(), "parts": fleet.build_parts(model).to_float()}
	WalkOpening._check(WalkOpening._ob._step_price() == price, "%s card and Bay price agree: %s" % [model, str(price)])
	if DevHooks.has("walk-opening-crew-only"):
		print("%s staged: budget for %s %s" % [TAG, model, str(price)])
		WalkStations._set_money(price["cubes"], price["parts"])
	else:
		# A Haul Bug can take over 60 small loads. Save in smaller batches
		# without hitting the normal per-step stuck guard.
		while WalkOpening._full and GameState.get_currency("cubes").to_float() + 100.0 < float(price["cubes"]):
			await WalkOpening._earn(GameState.get_currency("cubes").to_float() + 100.0, true)
		await WalkOpening._earn_parts(price)
	await WalkOpening._secs(0.6)
	var bay := BotBay.of(WalkOpening._w)
	WalkOpening._check(WalkOpening._beam_at(bay.stand_point(), 3.0), "%s: the paid-up card points to the Bot Bay" % model)
	if not await _buy_at_bay(fleet, model):
		return false
	await WalkOpening._done(step)
	return WalkOpening._fails.is_empty()


static func _buy_at_bay(fleet: SphereFleet, model: String, offer: Dictionary = {}) -> bool:
	var bay := BotBay.of(WalkOpening._w)
	await WalkOpening._open_bay()
	var row := "build_" + model
	var selected := WalkOpening._sel(WalkOpening._ld())
	WalkOpening._check(bay.is_open() and selected == row, "%s: the Bay opens at its price button (%s)" % [model, selected])
	if selected != row or not bay.is_open():
		return false
	var before := fleet.count(model)
	if not offer.is_empty():
		WalkOpening._check(_offer_open(model) and fleet.can_build(model), "the optional %s hire is still available at the Bay" % model)
		if not WalkOpening._fails.is_empty():
			await WalkOpening._close_bay()
			return false
		await load("res://tools/walk_opening_garden.gd")._pay(offer, model, WalkOpening._click_tag.bind(row))
		print("%s paid early hire at %.1f game s, %d clean" % [TAG, _now(), int(GameState.stats.get("hexes_cleaned", 0))])
	else:
		await WalkOpening._click_tag(row)
	await WalkOpening._collect_order(model)
	WalkOpening._check(fleet.count(model) == before + 1, "%s: release builds exactly one" % model)
	await WalkOpening._close_bay()
	return WalkOpening._fails.is_empty()


## Dig for any missing Parts while the crew works. The Bay, plans, price
## and cue must agree without the normal cleanup objective bypass.
static func _early_ready(fleet: SphereFleet) -> bool:
	if not await WalkOpening._on_step("hex10"):
		return false
	await WalkOpening._earn_parts({"cubes": fleet.build_cost("haulbug").to_float(), "parts": fleet.build_parts("haulbug").to_float()})
	if not WalkOpening._fails.is_empty():
		return false
	if not await _wait_for(func() -> bool: return fleet.can_build("haulbug"), 600.0, "early Haul Bug plans and price ready"):
		return false
	if Settings.subtitles_enabled and not await _wait_for(func() -> bool:
			return GameState.flags.get("glim_guide", {}).has("hex10/haul"), 45.0, "Juno offers the early hire"):
		return false
	WalkOpening._check(WalkOpening._ob.current().get("id") == "hex10" and not GameState.flags.get("haul_requested", false),
		"the plans arrived before the cleanup objective finished")
	return WalkOpening._fails.is_empty()


static func _before_cleanup_ends() -> bool:
	return WalkOpening._ob.current().get("id") == "hex10" and not GameState.flags.get("haul_requested", false) \
		and int(GameState.stats.get("hexes_cleaned", 0)) < WalkOpening._ob.target_of(WalkOpening._ob.current())


static func _offer_open(model: String) -> bool:
	if model == "scoopie":
		return WalkOpening._ob.current().get("id") == "hex3" and int(GameState.stats.get("hexes_cleaned", 0)) < 3
	return _before_cleanup_ends()


## A scoop or timed press can outlast a caption. Observe the visible line each
## frame and finish the action in progress before heading back to the Bay.
static func _assist_to_offer(fleet: SphereFleet, model: String) -> Dictionary:
	var partner := model == "scoopie"
	var cue := "hex3/scoopie" if partner else "hex10/haul"
	if not await WalkOpening._on_step("hex3" if partner else "hex10"):
		WalkOpening._check(false, "the early %s hire starts on its cleanup task" % model)
		return {}
	var price := {}
	var notice := func() -> void:
		if not price.is_empty():
			return
		var bar := Subtitles.current
		if not is_instance_valid(bar) or bar._cur.get("guide") != cue or bar._phase != 2 \
				or not bar.visible or not bar._label.is_visible_in_tree() or bar.current_text().is_empty():
			return
		price["cubes"] = fleet.build_cost(model).to_float()
		price["parts"] = fleet.build_parts(model).to_float()
		WalkOpening._check(_offer_open(model) and Research.robot_unlocked(model) and fleet.can_build(model)
			and GameState.can_afford_all(price), "Juno's offer has unlocked plans, a local Bay and an affordable price")
		print("%s visible '%s' at %.1f game s | %d clean, %d waiting, %d cubes, %d Parts | price %s" % [
			TAG, bar.current_text(), _now(), int(GameState.stats.get("hexes_cleaned", 0)),
			fleet.crew.bales_waiting(fleet.crew.hub_cell), WalkOpening._wallet("cubes"), WalkOpening._wallet("parts"), str(price)])
	WalkOpening._tree.process_frame.connect(notice)
	var stop := func() -> bool: return not price.is_empty() or not _offer_open(model)
	await _assist_until("Juno's offer", "working with one Scoopie" if partner else "working with both Scoopies", stop)
	WalkOpening._tree.process_frame.disconnect(notice)
	WalkOpening._check(not price.is_empty() and _offer_open(model), "Juno offered %s on screen during cleanup" % model)
	return price


## An early offer can land midway through a Scoopie load. Count material
## actually lifted during this interval, including the unfinished hopper.
static func _crew_collected() -> float:
	var fleet: SphereFleet = WalkOpening._w.get("fleet")
	var total := 0.0
	for u: Dictionary in fleet.crew.hub_robots(fleet.crew.hub_cell):
		total += float(u.log.get("junk", 0))
	return total


static func _assist_until(next: String, label: String, ready: Callable = Callable()) -> bool:
	var start := _now()
	var before := int(GameState.stats.get("junk_scooped", 0))
	var bots := int(GameState.stats.get("robot_bales", 0))
	var collected := _crew_collected()
	var watching_offer := ready.is_valid()
	if watching_offer:
		# Juno can speak as the new Scoopie rolls out. Keep collecting while
		# it reaches its first pile, with a hard limit for a stalled crew.
		var noticed := ready
		ready = func() -> bool:
			if not noticed.call():
				return false
			if _now() - start >= 30.0:
				return true
			return int(GameState.stats.get("junk_scooped", 0)) > before and _crew_collected() > collected
	else:
		ready = func() -> bool: return WalkOpening._ob.current().get("id") == next
	await load("res://tools/walk_opening_garden.gd")._clean_until(ready, label)
	var taken := int(GameState.stats.get("junk_scooped", 0)) - before
	var pressed := int(GameState.stats.get("robot_bales", 0)) - bots
	print("%s together | %s | %.1f game s, %d player pickups, %d crew bales, %d clean, %d cubes, %d Parts" % [
		TAG, next, _now() - start, taken, pressed, int(GameState.stats.get("hexes_cleaned", 0)),
		WalkOpening._wallet("cubes"), WalkOpening._wallet("parts")])
	var swept := _crew_collected() - collected
	if watching_offer:
		print("%s crew picked up %.2f units during the offer window" % [TAG, swept])
	WalkOpening._check(taken > 0 and (swept > 0.0 if watching_offer else pressed > 0), "Lumi and the crew both worked toward " + next)
	return WalkOpening._fails.is_empty()


## The Bay has its own screen. Walk back to the bench, which can still
## be on the Build tab after buying the Bay.
static func _haul_tools() -> void:
	await WalkOpening._open_bench()
	if not WalkOpening._fails.is_empty():
		return
	var screen := WalkOpening._w.get("upgrades") as UpgradesScreen
	if screen._tab != "patch":
		if WalkOpening._pad:
			for i: int in UpgradesScreen.TABS.size():
				if screen._tab == "patch":
					break
				await WalkOpening._tap_ui("ui_tab_prev")
		else:
			await WalkOpening._click(screen._tab_buttons[0])
		await WalkOpening._frames(6)
	WalkOpening._check(screen._tab == "patch" and _before_cleanup_ends(), "back at Upgrades before the cleanup ends")
	if WalkOpening._fails.is_empty():
		await load("res://tools/walk_opening_garden.gd")._compare_tools(1, 2)
	await WalkOpening._close_bench()


static func after_first() -> void:
	var early := DevHooks.has("walk-opening-early-haul")
	var assist := DevHooks.has("walk-opening-assist")
	if assist and not WalkOpening._full:
		WalkOpening._check(false, "assist needs the full earned crew route")
		return
	if early and not WalkOpening._full:
		WalkOpening._check(false, "early haul needs --walk-opening-full and --walk-opening-crew")
		return
	var fleet: SphereFleet = WalkOpening._w.get("fleet")
	var crew := fleet.crew
	var home := crew.hub_cell
	var start := _now()
	WalkOpening._check(fleet.count("scoopie") == 1 and fleet.crew_size("clean") == 1 and fleet.crew_size("haul") == 0,
		"one local Scoopie rolls out alone")
	WalkOpening._check(fleet.crew_cap() >= 2 and not Research.robot_unlocked("haulbug"), "room for a second cleaner before the Haul Bug")
	var partner := DevHooks.has("walk-opening-early-partner")
	if partner:
		var quote := await _assist_to_offer(fleet, "scoopie")
		if quote.is_empty() or not WalkOpening._fails.is_empty() or not await _buy_at_bay(fleet, "scoopie", quote):
			return
		var reached := func() -> bool: return WalkOpening._ob.current().get("id") != "hex3"
		await load("res://tools/walk_opening_garden.gd")._clean_until(reached, "finishing three blocks with both Scoopies")
		WalkOpening._check(WalkOpening._ob.current().get("id") == "hex10", "the partner was already hired at block three")
		if not WalkOpening._fails.is_empty():
			return
	elif assist:
		if not await _assist_until("robot2", "working with one Scoopie"):
			return
	elif not await _wait_for(func() -> bool: return WalkOpening._ob.current().get("id") == "robot2", 600.0, "Scoopie reaches the second hire"):
		return
	if not partner and not await _buy(fleet, "robot2", "scoopie"):
		return
	var offer := {}
	if early and assist:
		offer = await _assist_to_offer(fleet, "haulbug")
		if offer.is_empty() or not WalkOpening._fails.is_empty():
			return
	elif early:
		if not await _early_ready(fleet):
			return
	elif assist:
		if not await _assist_until("haul", "working with both Scoopies"):
			return
		WalkOpening._check(Research.robot_unlocked("haulbug"), "the Haul Bug plans are ready after the cleanup")
	elif not await _wait_for(func() -> bool: return WalkOpening._ob.current().get("id") == "haul" and Research.robot_unlocked("haulbug"),
			1000.0, "two cleaners finish the cleanup with the Haul Bug plans ready"):
		return
	WalkOpening._check(crew.bales_waiting(home) > 0 and crew.cashed == 0.0, "bales wait on the ground until a hauler is hired")
	WalkOpening._check(GameState.crew_sale_rate() == 0.0, "no automatic rate before the first delivery")
	if assist:
		WalkOpening._check(Once.done(CurrencyCluster.FIRST_BALE_BONUS), "the wallet identified the unsold bale bonus")
	var sales: Array[float] = []
	var report := func(hub: int, value: float) -> void:
		if hub == home and sales.is_empty():
			sales.append(value)
			WalkOpening._check(GameState.get_currency("cubes").to_float() >= value, "the sale reaches the wallet")
			WalkOpening._check(is_equal_approx(GameState.crew_sale_rate(), value / 10.0),
				"only the driver's sale starts the automatic rate")
			print("%s first home sale: %.2f cubes, %.1f game seconds after the first hire" % [TAG, value, _now() - start])
	crew.hub_bale_cashed.connect(report)
	var bought: bool
	if early:
		bought = await _buy_at_bay(fleet, "haulbug", offer)
	else:
		bought = await _buy(fleet, "haul", "haulbug")
	if bought:
		WalkOpening._check(fleet.crew_size("clean") == 2 and fleet.crew_size("haul") == 1, "both cleaners and the hauler work at home")
		await _wait_for(func() -> bool: return not sales.is_empty() and sales[0] > 0.0, 200.0, "the Haul Bug sells a real load independently")
		if early and assist and WalkOpening._fails.is_empty():
			WalkOpening._check(_before_cleanup_ends(), "the first sale came while still cleaning")
			if DevHooks.has("walk-opening-haul-tools") and WalkOpening._fails.is_empty():
				await _haul_tools()
			WalkOpening._check(Once.done(CoinFlight.FIRST_HAUL), "the HUD identified the driver's first payment")
			var handoff := []
			var record := func(_i: int) -> void:
				handoff.append(WalkOpening._ob.current().get("id"))
				var paid := WalkOpening._ob.clear_receipt
				var goals: Node = WalkOpening._w.get("hud").get("goals")
				var card := goals.get("objective") as ObjectiveCard
				var expected := "+%s %s" % [Settings.fmt(paid), Currencies.local_unit()] if paid else ""
				WalkOpening._check(expected != "" and card._busy and card._count.visible and card._count.text == expected,
					"the tenth block confirms its deposit on the card (%s)" % card._count.text)
			WalkOpening._ob.completed.connect(record)
			var finished := func() -> bool: return WalkOpening._ob.step > WalkOpening._index("haul") and int(GameState.stats.get("hexes_cleaned", 0)) >= CLEANUP
			await load("res://tools/walk_opening_garden.gd")._clean_until(finished, "finishing the cleanup with the Haul Bug")
			WalkOpening._ob.completed.disconnect(record)
			WalkOpening._check(handoff == ["base2"], "the tenth block led straight to the Workshop, without a second Bot Bay marker: %s" % [handoff])
			WalkOpening._check(finished.call() and fleet.count("haulbug") == 1 and WalkOpening._ob.current().get("id") == "base2",
				"the real clears and one paid Haul Bug led to the Workshop without a second hire")
		elif early and not assist:
			WalkOpening._check(WalkOpening._ob.current().get("id") == "hex10", "the first sale came while still cleaning")
			await _wait_for(func() -> bool: return WalkOpening._ob.step > WalkOpening._index("haul") and GameState.stats.get("hexes_cleaned", 0) >= CLEANUP,
				1000.0, "the crew finishes ten hexes and the owned Haul Bug satisfies its objective")
		WalkOpening._check(WalkOpening._ob.step > WalkOpening._index("haul") and WalkOpening._input_on(), "the next mission is playable")
	crew.hub_bale_cashed.disconnect(report)
