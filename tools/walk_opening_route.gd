extends RefCounted
## Earned main-route continuations. Operate the local workbench and Bot Bay
## with the same controls used on the first two bases. One saved town per run.
## Add --walk-opening-fabricator to --walk-opening-route=4 on a copy of the
## Gantry save to buy a builder before paying the next town's actual bills.
## --walk-opening-builder-invite waits by the Gantry bench for Juno to
## explain the plan before opening Build. Use a funded first visit.
## Keep the flag on routes 5 and 6 to verify the same line after Continue.

const Towns := preload("res://tools/walk_opening_garden.gd")
const TAG := "[earned-route]"


## Manual hires can join before assembly finishes. Keep the actual dispatch
## slip even after three more deliveries push it out of the Bay history.
class PaidOrder:
	var fab: BotFabricator
	var model: String
	var bill: Dictionary
	var before := 0
	var progress: float
	var due: float
	var slip := {}
	var worker := {}

	func start(line: BotFabricator) -> void:
		fab = line
		var saved := SaveManager.read_save(SaveManager.slot_path())
		var order: Dictionary = saved.get("flags", {}).get("fabricator", {}).get(fab.planet_id, {})
		model = str(order.get("cur", ""))
		if model.is_empty():
			return
		before = int(order.get("made", {}).get(model, 0))
		var st := BotFabricator.state(fab.planet_id)
		# An almost complete order may arrive during --walk-opening's startup delay.
		if int(st.made.get(model, 0)) > before:
			var roster: Array = saved.get("orbit", {}).get("robots", {}).get("robots", [])
			for entry: Dictionary in st.get("deliveries", []):
				if int(entry.get("slot", -1)) == roster.size():
					slip = entry.duplicate()
			identify("delivered before the walk started")
			return
		bill = order.get("paid", st.get("paid", {}))
		progress = float(st.t)
		due = Towns._now() + (1.0 - progress) * fab.build_seconds()
		WalkOpening._check(st.cur == model and not bill.is_empty() and st.get("paid") == bill
			and progress >= float(order.t), "Continue kept the paid %s at %.1f%%, %s" % [model, progress * 100.0, bill])
		EventBus.fabricator_order_paid.connect(payment)
		fab.robot_made.connect(delivered, CONNECT_ONE_SHOT)

	func payment(id: String, _price: Dictionary) -> void:
		if slip.is_empty():
			WalkOpening._check(false, "charged for %s before delivering the prepaid %s" % [id, model])

	func delivered(id: String) -> void:
		var st := BotFabricator.state(fab.planet_id)
		var history: Array = st.get("deliveries", [])
		if not history.is_empty():
			slip = history[0].duplicate()
		WalkOpening._check(id == model and int(st.made.get(model, 0)) == before + 1
			and st.cur == "" and not st.has("paid") and int(slip.get("slot", -1)) == fab.fleet_size() - 1,
			"the first delivery completed the prepaid %s without another charge" % model)
		identify("delivered")

	func identify(label: String) -> void:
		var sites := WalkOpening._so.globe.sites
		var site := int(slip.get("site", -1))
		worker = fab._delivery_worker(WalkOpening._so.crews.crew, slip)
		WalkOpening._check(not worker.is_empty() and worker.type == model and site >= 0 and site < sites.size()
			and worker.hub == sites[site].cell and (site == 0 or HubPlan.woken(site)),
			"%s prepaid worker %s" % [label, slip])

	func stop() -> void:
		if EventBus.fabricator_order_paid.is_connected(payment):
			EventBus.fabricator_order_paid.disconnect(payment)
		if fab.robot_made.is_connected(delivered):
			fab.robot_made.disconnect(delivered)
		if model.is_empty() or not WalkOpening._fails.is_empty():
			return
		if slip.is_empty():
			var st := BotFabricator.state(fab.planet_id)
			WalkOpening._check(Towns._now() <= due + 1.0 and st.cur == model and st.get("paid") == bill
				and float(st.t) >= progress, "short leg kept the prepaid %s in assembly at %.1f%%" % [model, float(st.t) * 100.0])
			return
		var activity := fab.delivery_line(slip)
		WalkOpening._check(is_same(worker, fab._delivery_worker(WalkOpening._so.crews.crew, slip)) and not activity.is_empty(),
			"at the wake, %s in slot %d at %s · %s · junk %.2f, blocks %d, bales pressed %d, hauled %d, idle %.1f s" % [
				worker.name, worker.slot, WalkOpening._so.sites.site_name(int(slip.site)), activity,
				worker.log.junk, worker.log.cells, worker.log.bales, worker.log.hauled, worker.log.idle_s])


static func run(order: int) -> void:
	WalkOpening._check(order in [4, 5, 6], "continue to Verdance base %d" % order)
	var watch := PaidOrder.new()
	if order in [5, 6] and DevHooks.has("walk-opening-fabricator"):
		var fab := BotFabricator.of(WalkOpening._w)
		if fab:
			watch.start(fab)
	if WalkOpening._fails.is_empty():
		await Towns.run(order, _route.bind(order))
	if watch.fab:
		watch.stop()


static func _route(fleet: SphereFleet, order: int) -> void:
	var sites := WalkOpening._so.sites
	var previous := WalkOpening._ob.plan_site(order - 1)
	var here := Towns._site
	var initial_workers := 0
	if order > 4 and DevHooks.has("walk-opening-fabricator"):
		var line := BotFabricator.of(WalkOpening._w)
		WalkOpening._check(line != null and not line.paused() and line.protected_funds(),
			"Continue restored the working Fabricator and reserve")
		if line:
			initial_workers = line.built_count()
			print("%s continued with %d automated workers, %s" % [TAG, initial_workers, line.status_line()])
	WalkOpening._check(HubPlan.woken(previous) and GameState.flags.get("rocket_piece_plates", false)
		and not GameState.flags.get("rocket_frame_bent", false) and not DevHooks.has("hop-skip"),
		"the previous base and Gantry frame were saved")
	if not WalkOpening._fails.is_empty():
		return
	# The input flag may wake before the restored town has finished streaming.
	# Wait for HubFrame to bind its bench and outposts to the saved pad.
	await WalkOpening._wait(func() -> bool:
		return sites.purpose.site == sites.rocket_site() and WalkOpening._input_on(), 45.0)
	if sites.rocket_site() != here:
		var origin := sites.rocket_site()
		WalkOpening._check(origin == previous and sites.purpose.site == origin,
			"continue at base %d with the rocket at %d and the local yard at %d" % [previous, origin, sites.purpose.site])
		if not WalkOpening._fails.is_empty():
			return
		# Stack Works has the largest bill. Improve the working crews
		# before earning it, while they can still repay the investment.
		if order == 6:
			await _invest(fleet, origin, order)
			if not WalkOpening._fails.is_empty():
				return
		if order == 4:
			if DevHooks.has("walk-opening-fabricator"):
				await _start_builder(origin)
				if not WalkOpening._fails.is_empty():
					return
			await _prepare_heights()
		else:
			await _prepare_later(order)
		if not WalkOpening._fails.is_empty():
			return
		if order != 6:
			await _invest(fleet, origin, order)
		if not WalkOpening._fails.is_empty():
			return
		await Towns._flight(origin, order)
		if not WalkOpening._fails.is_empty():
			return
	var ship := sites.hop.parked()
	WalkOpening._check(sites.purpose.site == here and fleet.here_hub() == Towns._local_cell and ship != null
		and ship.condition != ShipModel.COND_WRECK and "plates" in ship.pieces, "landed with the repaired hull and local hiring available")
	if not WalkOpening._fails.is_empty():
		return
	await Towns._station(fleet)
	if not WalkOpening._fails.is_empty():
		return
	var part: Dictionary = HubPlan.entry(sites.purpose.planet, here)["piece"]
	WalkOpening._check(bool(GameState.flags.get("rocket_piece_" + str(part.id), false)),
		"earned the " + str(part.name))
	WalkOpening._check(HubPlan.restored_main(sites.purpose.planet) >= order,
		"the route counts all %d required bases" % order)
	if order == 6:
		var pc := sites.sm.planet_counts()
		var drive: Dictionary = Homeward.next_drive().get("cost", {})
		print("%s after the last wake, %d eligible hexes left to launch and the next drive costs %s" % [
			TAG, maxi(0, ceili(Homeward.leave_pct(0) * pc.y) - pc.x), str(drive)])
	if DevHooks.has("walk-opening-fabricator"):
		var fab := BotFabricator.of(WalkOpening._w)
		WalkOpening._check(fab != null and not fab.paused() and fab.protected_funds(),
			"the automatic line stayed on through flight and the next wake")
		if fab:
			WalkOpening._check(fab.built_count() >= initial_workers, "the line kept all completed orders")
			print("%s built %d automated workers, %s" % [TAG, fab.built_count(), fab.status_line()])
	Towns._mark("next goal")


static func _start_builder(site: int) -> void:
	var w := WalkOpening._w
	var fresh := not BotFabricator.built(w)
	if fresh:
		if DevHooks.has("walk-opening-builder-invite"):
			var goal: String = WalkOpening._ob.current().get("id", "")
			var offered := func() -> bool: return GameState.flags.get("glim_guide", {}).has("builder_plans")
			await WalkOpening._walk_to(func() -> Vector3: return w.call("bench_pos"),
				WalkOpening._bench_action, "the Gantry bench")
			await WalkOpening._wait(offered, 45.0)
			WalkOpening._check(offered.call() and WalkOpening._ob.current().get("id") == goal
				and not BotFabricator.built(w), "Juno offers the builder without taking over " + goal)
			if not WalkOpening._fails.is_empty():
				return
		await WalkOpening._open_bench()
		var bench := w.get("upgrades") as UpgradesScreen
		for i: int in UpgradesScreen.TABS.size():
			if UpgradesScreen.TABS[i].id == "build":
				await WalkOpening._click(bench._tab_buttons[i])
				await WalkOpening._frames(4)
				break
		await Towns._pay(BotFabricator.cost("verdance"), "bot_fabricator", WalkOpening._click_tag.bind("bot_fabricator"))
		await WalkOpening._close_bench()
		var starter := BotFabricator.of(w)
		WalkOpening._check(starter and starter.weight("scoopie") == 2 and starter.weight("haulbug") == 1,
			"the new table starts with the Verdance mix of two cleaners per driver")
	var fab := BotFabricator.of(w)
	WalkOpening._check(fab != null and fab.protected_funds(), "the builder keeps a reserve")
	if not fab or not fab.paused() or not WalkOpening._fails.is_empty():
		return
	await WalkOpening._open_bay(site)
	var menu := WalkOpening._ld(site)
	if fresh:
		WalkOpening._check(WalkOpening._sel(menu) == "fabricator" and fab.paused(),
			"first Bay visit leads straight to the stopped builder")
	elif menu:
		menu.select_id("fabricator")
		await WalkOpening._frames(4)
	if menu and menu._d_custom is FabricatorPanel:
		var start := (menu._d_custom as FabricatorPanel)._pause
		if WalkOpening._pad and fresh:
			await WalkOpening._tap_ui("ui_accept")
			await WalkOpening._frames(4)
			WalkOpening._check(start.has_focus() and fab.paused(), "pad: first confirm highlights Start without spending")
			if start.has_focus() and fab.paused():
				await WalkOpening._tap_ui("ui_accept")
		else:
			await WalkOpening._click(start)
	await WalkOpening._close_bay(site)
	WalkOpening._check(not fab.paused(), "started the line in the Gantry Bot Bay")
	Towns._mark("builder started")


static func _prepare_heights() -> void:
	var hub := WalkOpening._w.get("hub") as Hub
	if SignalTower.tier() < 2:
		await _bench("hb_signal_tower", SignalTower.next_cost())
		WalkOpening._check(SignalTower.tier() == 2, "built the second signal tower tier")
	if not WalkOpening._fails.is_empty():
		return
	if BenchTiers.tier() < 3:
		await _bench("bench_tier", BenchTiers.next_cost())
		WalkOpening._check(BenchTiers.tier() == 3, "paid for the Research Desk")
	if not WalkOpening._fails.is_empty():
		return
	if int(GameState.stats.get("research_done", 0)) < 1:
		var research := "scoop_beam"
		if Research.active_id() == "":
			await _bench(research, {"cubes": Research.cost(research).to_float()})
			WalkOpening._check(Research.is_active(research) or Research.has(research), "Scoop Beam is being researched")
		if not WalkOpening._fails.is_empty():
			return
		await WalkOpening._wait(func() -> bool: return int(GameState.stats.get("research_done", 0)) > 0, 90.0)
		WalkOpening._check(int(GameState.stats.get("research_done", 0)) > 0, "the first project finished on the live research clock")
		Towns._mark("research complete")
	# Long before the flight the first three bases have usually cleared 20
	# blocks. Let the objective catch up without touching its counter.
	await WalkOpening._secs(2.0)
	if RocketTiers.tier() < 2 and WalkOpening._fails.is_empty():
		await _bench("rocket_tier", RocketTiers.next_def()["cost"])
		WalkOpening._check(RocketTiers.tier() == 2, "built the Mk II rocket")
	if hub.level < 3 and WalkOpening._fails.is_empty():
		await _bench("hub_level", hub.level_def(3)["cost"])
		WalkOpening._check(hub.level >= 3, "reached base level 3")


static func _prepare_later(order: int) -> void:
	var hub := WalkOpening._w.get("hub") as Hub
	if order == 6 and RocketTiers.tier() < 3:
		await _bench("rocket_tier", RocketTiers.next_def()["cost"])
		WalkOpening._check(RocketTiers.tier() == 3, "the Mk III rocket can supply Stack Works")
	var level := order - 1
	if hub.level < level and WalkOpening._fails.is_empty():
		await _bench("hub_level", hub.level_def(level)["cost"])
		WalkOpening._check(hub.level >= level, "reached base level %d" % level)


static func _bench(id: String, price: Dictionary) -> void:
	await Towns._save_for(price, id)
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._secs(0.8)
	var dest := WalkOpening._ob.step_target(WalkOpening._ob.current())
	var point := WalkOpening._w.call("bench_pos") as Vector3
	var arrow: Variant = WalkOpening._ob.waypoint_target()
	print("%s %s at %s, card %s, row %s, marker %.1f m from the bench" % [
		TAG, id, WalkOpening._so.sites.purpose.site, WalkOpening._ob.current().get("id", ""),
		str(dest.get("row", [])), point.distance_to(arrow) if arrow is Vector3 else -1.0])
	await Towns._walk(point, "the local workbench", 3.0)
	await WalkOpening._open_bench()
	if WalkOpening._fails.is_empty():
		await Towns._pay(price, id, WalkOpening._click_tag.bind(id))
		if Research.is_active(id):
			var step := WalkOpening._ob.step_target(WalkOpening._ob.current())
			print("%s research running, guide %s, selected %s" % [TAG, str(step), WalkOpening._sel(WalkOpening._ld())])
	await WalkOpening._close_bench()
	Towns._mark(id)


## Budget the next workbench, Bay and two hires before optional fleet upgrades.
## On the last leg earn the wake while testing upgrades to six existing pairs.
static func _invest(fleet: SphereFleet, site: int, order: int) -> void:
	var planet := WalkOpening._so.sites.purpose.planet
	var reserve := HubPlan.wake_cost(planet).duplicate()
	if order == 6:
		reserve.cubes = 0.0
		var hub := WalkOpening._w.get("hub") as Hub
		if hub.level < 5:
			reserve.parts += float(hub.level_def(5)["cost"].get("parts", 0))
	for id: String in ["bench", "bot_bay"]:
		var cost := FarYard.cost(planet, id)
		for currency: String in cost:
			reserve[currency] = float(reserve.get(currency, 0)) + float(cost[currency])
	for model: String in ["scoopie", "haulbug"]:
		reserve.cubes += fleet.build_cost(model).to_float()
		reserve.parts += fleet.build_parts(model).to_float()
	print("%s keep %.0f cubes and %.0f Parts for the next town, another Scoopie costs %.0f and %.0f" % [
		TAG, reserve.cubes, reserve.parts, fleet.build_cost("scoopie").to_float(), fleet.build_parts("scoopie").to_float()])
	if not GameState.can_afford_all(reserve):
		print("%s defer optional purchases while saving for the next yard" % TAG)
		return
	var initial := _work(fleet)
	print("%s before upgrades, %d ground bales planet-wide, %d waiting here, %d waiting at home, %.2f m/s, %d bales per load" % [
		TAG, fleet.crew.bales.size(), fleet.crew.bales_waiting(fleet.here_hub()), fleet.crew.bales_waiting(fleet.crew.hub_cell),
		SphereRobotKinds.speed("haulbug", fleet.tier_of("haulbug")), _slots(fleet)])
	var bay := BotBay.of(WalkOpening._w, str(site))
	await Towns._walk(bay.stand_point(), "the local Bot Bay", 4.0)
	await WalkOpening._open_bay(site)
	var upgrades := ["bot_scoopie_scoop_rate", "bot_haulbug_speed", "bot_haulbug_carry", "tier_scoopie"]
	if order >= 5:
		upgrades.append_array(["bot_scoopie_efficiency", "tier_haulbug"])
	for id: String in upgrades:
		if not WalkOpening._fails.is_empty():
			return
		var cost: Dictionary
		if id.begins_with("tier_"):
			var model := id.trim_prefix("tier_")
			if fleet.tier_of(model) > 0:
				continue
			var req := fleet.tier_requirements(model)
			cost = {"cubes": req.cost.to_float(), "parts": req.parts.to_float()}
		else:
			var target := 1 if order == 4 or id == "bot_scoopie_efficiency" else 2
			if GameState.level_of(id) >= target:
				continue
			cost = {"cubes": Economy.upgrade_cost(id).to_float()}
		if WalkOpening._wallet("cubes") < reserve.cubes + cost.cubes or WalkOpening._wallet("parts") < reserve.parts + float(cost.get("parts", 0)):
			continue
		await Towns._pay(cost, id, WalkOpening._click_tag.bind(id, site))
		print("%s %s covers %d cleaners and %d haulers, %.3f cleaning units/s, %.2f m/s, %.0f fork slots" % [
			TAG, id, fleet.count("scoopie"), fleet.count("haulbug"), _work(fleet),
			SphereRobotKinds.speed("haulbug", fleet.tier_of("haulbug")), _slots(fleet)])
	await WalkOpening._close_bay(site)
	WalkOpening._check(_work(fleet) >= initial, "fleet cleanup rate %.3f to %.3f before travel" % [initial, _work(fleet)])
	Towns._mark("fleet upgrades")


static func _work(fleet: SphereFleet) -> float:
	return fleet.count("scoopie") * CrewRate.unit_rate("scoopie", fleet.tier_of("scoopie"))


static func _slots(fleet: SphereFleet) -> int:
	var tier := fleet.tier_of("haulbug")
	return maxi(1, int(Economy.robot_stat("haulbug", "carry", tier) * SphereRobotKinds.load_mult("haulbug", tier)))
