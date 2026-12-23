extends RefCounted
## --walk-opening-full --walk-opening-drive on an earned Stack Works save.
## Follow the cleanup marker, buy through the local Bay, then take the same
## rocket to Ochre and back. The real launch threshold and wallet still apply.
## --walk-opening-drive=ochre uses a saved return ticket and earns Glass from a fresh load.
## --walk-opening-drive=depot clears the first three Ochre hexes.
## --walk-opening-drive=spring flies from the repaired Wheel to Spring Terraces.
## Use terraces to clean there and dome to build and wake from the cleaned save.
## --walk-opening-drive=wheel confirms the suggested flight from that checkpoint.
## --walk-opening-drive=bucket continues cleanup from a Fallen Wheel landing.
## --walk-opening-drive=hire checks a second local cleaner after Stack Works.
## --walk-opening-drive=first also checks the one-time flight and both saves.
## Add --walk-opening-confirm-flight to use the focused buttons through Mk V
## and launch. The return trip still selects Other planets by pointer.
## --walk-opening-drive=cut takes Juno's optional flight during the 10% survey.
## Use pump to clean the local blocks after landing, wind to restart the
## Wind Pump, then crew to buy a local Bay and watch the crew sell.
## Use mirrors for the next suggested flight after the Wind Pump, then panels to clean.
## For each later yard use --walk-opening-drive=ochre-fly, ochre-clean,
## ochre-wake or ochre-crew with --walk-yard-order=5 (order in the plan).
## Then use ochre-exit on the first playthrough to earn the departure threshold.
## Use ochre-tidewell on its saved checkpoint for the first trip to Tidewell.
## Continue with tidewell-pad for the radio, Salt deliveries and Bot Bay prompt.
## Use tidewell-dredger on that save to build and release the first Dredger.
## Then tidewell-fly with --walk-yard-order=2 checks North Quay.
## Continue with tidewell-clean then tidewell-wake at the same yard order.
## Use tidewell-rime or rime-anvil for first flights. Resume with rime-pad or anvil-pad.
## After the last repair use tidewell-exit or rime-exit, optionally --walk-opening-survey-to=4 to stop at 4%.
## --walk-opening-drive=return follows an earned return to the first optional yard.
## --walk-opening-drive=yard resumes at that pad and checks the crew and repairs.
## --walk-opening-drive=next flies to, staffs and wakes the next suggested yard.
## --walk-opening-drive=survey watches a paid ten-town save to exact land clearance.
## Use --walk-opening-survey-to=50 to stop at an earlier percentage.
## Add --walk-opening-streets at 99% and again on Continue to check Juno's handoff.
## --walk-opening-drive=pickup flies from Tank Hill to a finished yard
## and brings one of its idle robots back in the rocket.
## --walk-opening-drive=shuttle uses the local Bot Bay on a ten-town
## save with spare workers and either a full fleet or one paid build.
## Run again on its saved shuttle checkpoint to follow two more trips.
## Add --walk-opening-model-offers to buy only the models Juno actually
## suggests at each stop, checking both the quote and the selected row.
## Add --walk-opening-arms to buy the two optional builder upgrades.
## Keep --walk-opening-fabricator after route 6 to check the paid line on return.
## Add --walk-opening-priority with --walk-opening-fabricator (pad or pointer)
## on the first Stack Works visit to follow one Build next order through
## delivery, work and the next automatic purchase from the original mix.

const Towns := preload("res://tools/walk_opening_garden.gd")
const TAG := "[earned-drive]"
static var _started: float
static var _wall_ms: int


## A paid assembly can finish before the requested model starts. Its receipt
## and subsequent automatic hires must never count as the requested worker.
class PriorityOrder:
	var fab: BotFabricator
	var model: String
	var price: Dictionary
	var mix: Dictionary
	var balances := {}
	var debits := {}
	var previous: String
	var paid := false
	var saving := false
	var resumed := false
	var receipt := {}

	func start(line: BotFabricator, id: String) -> void:
		fab = line
		model = id
		price = BotFabricator.robot_cost(id, fab.planet_id)
		mix = fab.mix().duplicate()
		previous = str(BotFabricator.state(fab.planet_id).cur)
		for key: String in price:
			balances[key] = GameState.get_currency(key).to_float()
		EventBus.currency_changed.connect(balance_changed)
		fab.robot_made.connect(delivered)

	# ReserveWatch starts a fresh tally before each Fabricator process tick.
	# Count every debit up to the order signal, even if a sale adds funds.
	func balance_changed(id: String, amount: BigNum) -> void:
		if balances.has(id) and not paid:
			var spent := maxf(0.0, float(balances[id]) - amount.to_float())
			debits[id] = float(debits.get(id, 0.0)) + spent
			balances[id] = amount.to_float()

	func payment(id: String, bill: Dictionary) -> void:
		if not receipt.is_empty():
			if not resumed:
				resumed = true
				WalkOpening._check(fab.queue().is_empty() and fab.mix() == mix and fab.weight(id) > 0,
					"the next automatic %s comes from the unchanged mix" % id)
			return
		var st := BotFabricator.state(fab.planet_id)
		WalkOpening._check(not paid and previous.is_empty() and id == model and bill == price
			and st.cur == model and st.get("paid") == price and fab.queue().is_empty() and fab.mix() == mix,
			"Build next charged once for %s at assembly start, reserve wait %s" % [model, saving])
		for key: String in price:
			var spent := float(debits.get(key, 0.0))
			WalkOpening._check(absf(spent - float(price[key])) < 0.001,
				"Build next spent %.2f of %s %s" % [spent, price[key], key])
		paid = true

	func delivered(id: String) -> void:
		if not previous.is_empty():
			WalkOpening._check(id == previous and fab.queue() == [model] and not paid,
				"the existing %s finished ahead of the unpaid order" % previous)
			previous = ""
			return
		if not receipt.is_empty():
			return
		var logbook: Array = BotFabricator.state(fab.planet_id).get("deliveries", [])
		if not logbook.is_empty():
			receipt = logbook[0].duplicate()
		WalkOpening._check(paid and id == model and receipt.get("type") == model and fab.latest_request() == receipt
			and int(receipt.get("slot", -1)) == WalkOpening._so.crews.crew.units.size() - 1
			and not fab.delivery_line(receipt).is_empty(), "Build next delivered %s with live activity" % str(receipt))

	func stop() -> void:
		EventBus.currency_changed.disconnect(balance_changed)
		fab.robot_made.disconnect(delivered)
		if not WalkOpening._fails.is_empty():
			return
		var crew := WalkOpening._so.crews.crew
		var slot := int(receipt.get("slot", -1))
		WalkOpening._check(paid and slot >= 0 and slot < crew.units.size() and fab.mix() == mix
			and fab.queue().is_empty() and fab.latest_request() == receipt and not fab.delivery_line(receipt).is_empty(),
			"Build next still identifies the requested worker and the original mix is intact")
		if not WalkOpening._fails.is_empty():
			return
		WalkOpening._check(resumed, "the Fabricator paid for another worker from the mix before flight")
		var unit := crew.units[slot]
		var metric := "hauled" if unit.role == "haul" else "junk"
		WalkOpening._check(float(unit.log[metric]) > 0.0, "Build next %s at %s, %s %.2f before flight" % [
			unit.name, WalkOpening._so.sites.site_name(int(receipt.site)), metric, unit.log[metric]])


## Observe the live line. Count only time when the next worker could
## actually have been bought without protecting the drive payment.
class ReserveWatch:
	var fab: BotFabricator
	var priority: PriorityOrder
	var blocked := false
	var since := 0.0
	var held := 0.0
	var waits := 0
	var orders := 0
	var longest := 0.0

	func start(line: BotFabricator) -> void:
		fab = line
		WalkOpening._tree.process_frame.connect(sample)
		EventBus.fabricator_order_paid.connect(paid)

	func paid(model: String, price: Dictionary) -> void:
		orders += 1
		WalkOpening._check(fab.protected_funds() and GameState.can_afford_all(fab.reserve()),
			"automatic %s order %d leaves the drive payment intact" % [model, orders])
		if priority:
			priority.payment(model, price)

	func sample() -> void:
		if not is_instance_valid(fab):
			return
		# The walk's manual purchases happen via input before process_frame.
		if priority and not priority.paid:
			priority.debits.clear()
		var waiting := false
		if fab.status == "Waiting for cubes and parts." and fab.protected_funds():
			var next := fab.upcoming(1)
			if not next.is_empty():
				var bill := BotFabricator.robot_cost(next[0], fab.planet_id)
				waiting = GameState.can_afford_all(bill) and not GameState.can_afford_all(fab._required(next[0]))
		if waiting and priority and not priority.paid and not priority.saving and fab.queue() == [priority.model]:
			priority.saving = true
			WalkOpening._check(fab.display_status().get("saving", false), "Build next shows SAVING while the drive blocks payment")
		if waiting and not blocked:
			waits += 1
			since = Towns._now()
		elif blocked and not waiting:
			finish_wait()
		blocked = waiting

	func finish_wait() -> void:
		var duration := Towns._now() - since
		longest = maxf(longest, duration)
		held += duration
		print("%s reserve hold %d lasted %.1f game s" % [TAG, waits, duration])

	func stop() -> void:
		WalkOpening._tree.process_frame.disconnect(sample)
		EventBus.fabricator_order_paid.disconnect(paid)
		if priority:
			priority.stop()
		if blocked:
			finish_wait()
		print("%s drive savings through cleanup | %d automatic orders, %d holds, %.1f game s held, longest %.1f" % [
			TAG, orders, waits, held, longest])


## Watch the existing walk across the scene change, including the frames
## before the incoming world has a camera. Never advance the film by hand.
class FlightWatch:
	var frames := 0
	var progress := 0.0
	var valid := true
	var boost := false
	var approach := false
	var ascent_frames := 0
	var pad_sales := 0.0
	var held_sales := true

	func sample(planet: String, first: bool) -> void:
		if Loader.active:
			frames += 1
			valid = valid and Loader.flight_destination == planet and Loader.first_orbit == first \
				and Loader.is_processing_input() and Loader.shown >= progress
			progress = Loader.shown
			return
		var hop := WalkOpening._tree.get_first_node_in_group(HubHop.FLIGHT_GROUP) as HubHop
		if not hop or not hop.flying or not hop.ship or hop._skipped:
			return
		if first and frames == 0 and WalkOpening._w.get("launching") == true:
			var sales := WalkOpening._so.crews.crew.cashed
			if ascent_frames == 0:
				pad_sales = sales
			held_sales = held_sales and sales == pad_sales
			ascent_frames += 1
		if frames == 0 and hop.ship.plume.power > 0.5:
			boost = boost or Settings.reduced_motion or (not hop.ship._boosters.is_empty() and hop.ship._boosters[0].scale.y > 1.0)
		elif frames > 0 and hop.progress > 0.5 and hop._skip_hint:
			approach = true


static func run() -> void:
	# On a paid Continue the first checkpoint can be immediate. The scene
	# is built before the loader fades, while SaveManager still guards it.
	await Loader.wait_done()
	_started = Towns._now()
	_wall_ms = Time.get_ticks_msec()
	var mode := DevHooks.get_s("walk-opening-drive", "")
	if mode in ["tidewell-exit", "rime-exit"]:
		await _survey_exit(3 if mode == "rime-exit" else 2)
		return
	if mode == "tidewell-crew":
		await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and WalkOpening._ob.revealed, 45.0)
		var order := int(DevHooks.get_f("walk-yard-order", 3))
		WalkOpening._check(Homeward.current_planet() == 2 and WalkOpening._ob.current().get("id") == "tw_crew10", "Continue restores the Tidewell hiring goal")
		if WalkOpening._fails.is_empty():
			await Towns.staff_woken_yard(order)
		var fleet := WalkOpening._w.get("fleet") as SphereFleet
		while WalkOpening._fails.is_empty() and fleet.robot_total() < 10:
			var before := fleet.robot_total()
			await Towns._hire(fleet, "scoopie", "clean")
			WalkOpening._check(fleet.robot_total() == before + 1, "one release adds one robot to Tidewell")
		if WalkOpening._fails.is_empty():
			await WalkOpening._secs(5.0)
			WalkOpening._check(WalkOpening._ob.current().get("id") == "hub_fly_4", "ten robots lead to the fourth flight")
			_save("tidewell_crew10")
		return
	if mode == "tidewell-base":
		await _tidewell_base()
		return
	if mode in ["tidewell-rime", "rime-anvil", "rime-pad", "anvil-pad"]:
		await _outer_landing(mode)
		return
	var route := mode.get_slice("-", 0)
	var action := mode.get_slice("-", 1)
	if route in ["tidewell", "rime", "anvil"] and action in ["clean", "wake", "fly"]:
		await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and WalkOpening._ob.revealed, 45.0)
		var order := int(DevHooks.get_f("walk-yard-order", 2))
		var ob := WalkOpening._ob
		var task := ob.current()
		var here := WalkOpening._so.sites.sm.planet_id == route
		if action == "fly":
			WalkOpening._check(here and (task.get("id") == "hub_fly_%d" % order or Objectives.offers_survey_flight(task)),
				"Continue names the requested flight on " + route)
			if WalkOpening._fails.is_empty():
				await _yard_flight(order)
		else:
			WalkOpening._check(here and task.get("id") in ["hub_wake_%d" % order, "visit_%d" % ob.plan_site(order)],
				"Continue restores the local repair on " + route)
			if WalkOpening._fails.is_empty():
				if action == "clean":
					await _clean_yard(order)
				else:
					await _restart_yard(order)
		return
	if mode == "tidewell-dredger":
		await _tidewell_dredger()
		return
	if mode == "tidewell-pad":
		await _tidewell_pad()
		return
	if mode == "shuttle":
		await _shuttle()
		return
	if mode == "pickup":
		await _pickup()
		return
	WalkOpening._check(Homeward.current_planet() in [0, 1] and not DevHooks.has("hop-skip"),
		"continue the first flight without skipping")
	if mode.begins_with("ochre-") or mode in ["ochre", "depot", "wheel", "bucket", "restart", "spring", "terraces", "dome", "cut", "pump", "wind", "crew", "mirrors", "panels"]:
		await _ochre_load()
		return
	if mode == "hire":
		await Towns.run(6, _verify_hire, true)
		return
	if mode == "survey":
		await _survey()
		return
	if mode in ["return", "next"]:
		await _return_visit(mode == "next")
		if mode == "next" and WalkOpening._fails.is_empty():
			await _yard()
		return
	if mode == "yard":
		await _yard()
		return
	var verify := DevHooks.get_s("walk-opening-drive", "") == "first"
	var check_builder := DevHooks.has("walk-opening-fabricator")
	var at_takeoff := 0
	var boarding := {}
	if verify:
		WalkOpening._check(Homeward.current_planet() == 0 and Homeward.world_of(1) < 0
			and not Homeward.beat_done(Homeward.ORBIT_LOG) and not Codex.is_unlocked("homeward:" + Homeward.ORBIT_LOG)
			and not Loader.first_orbit and Loader.flight_destination.is_empty() and not GameState.flags.has("home_first_orbit"),
			"an unstamped Continue on Verdance before the first flight")
	if Homeward.current_planet() == 0 and WalkOpening._fails.is_empty():
		var watch := ReserveWatch.new()
		if check_builder:
			var fab := BotFabricator.of(WalkOpening._w)
			if fab:
				watch.start(fab)
		await Towns.run(6, _earn.bind(watch), true)
		if check_builder:
			if watch.fab:
				watch.stop()
			at_takeoff = _check_builder("departure")
		if not WalkOpening._fails.is_empty():
			return
		await _fly(1, verify, boarding)
	if Homeward.current_planet() == 1 and WalkOpening._fails.is_empty():
		WalkOpening._check(SystemMap.launch_blocker(WalkOpening._w, 0) == "",
			"the rocket can return without any work on Ochre")
		if WalkOpening._fails.is_empty():
			# A Continue on Ochre still has Verdance's boarding save.
			if boarding.is_empty() and Homeward.world_of(0) >= 0:
				var slot := int(CradleMode.worlds()[Homeward.world_of(0)].slot)
				boarding = _assembly_snapshot(SaveManager.read_save(SaveManager.slot_path(slot)))
			var payments: Array[String] = []
			var record := func(model: String, _price: Dictionary) -> void: payments.append(model)
			EventBus.fabricator_order_paid.connect(record)
			await _fly(0, verify, boarding)
			EventBus.fabricator_order_paid.disconnect(record)
			if WalkOpening._fails.is_empty():
				_check_flight_orders(boarding, payments)
	if WalkOpening._fails.is_empty():
		WalkOpening._check(Homeward.current_planet() == 0 and Homeward.drive() >= 5
			and HubPlan.restored_main("verdance") == HubPlan.main_total("verdance")
			and WalkOpening._so.sites.planet_fraction() >= Homeward.leave_pct(0),
			"the six bases, clean share and paid drive survived the return")
		if check_builder:
			WalkOpening._check(_check_builder("return") >= at_takeoff, "automatic orders survived the round trip")
		_save("return")


## Let the paid crews work in the live world. Keep the counted survey
## separate from the restoration credit locked behind off-world tools.
static func _survey() -> void:
	var sites := WalkOpening._so.sites
	var sm := sites.sm
	var crew := WalkOpening._so.crews.crew
	var counts := sm.planet_counts()
	var stop := int(DevHooks.get_f("walk-opening-survey-to", 100))
	var cap := Homeward.cap_for(0)
	WalkOpening._check(Homeward.current_planet() == 0 and Homeward.beat_done(Homeward.ORBIT_LOG)
		and HubPlan.next_site("verdance") < 0 and counts.y > 0 and stop in range(1, 101)
		and Homeward.blocking_tech(0) == "deep_drill", "paid Verdance return with every town awake and the first tool still away")
	if not WalkOpening._fails.is_empty():
		return
	var streets := DevHooks.has("walk-opening-streets") and stop == 100
	var already := _streets_said()
	var lines: Array[String] = []
	if streets:
		var juno := GlimDirector.of(WalkOpening._w)
		WalkOpening._check(juno != null and Glim.is_found() and (not already or counts.x == counts.y),
			"Juno is present and the streets receipt cannot precede the last block")
		if not WalkOpening._fails.is_empty():
			return
		juno.guide_spoke.connect(func(line: String) -> void:
			if juno.guide._candidate == "home_restore/streets":
				lines.append(line)
				print("%s Juno at %s: %s" % [TAG, sm.live_counts(), line])
				WalkOpening._check(sm.live_counts().x == sm.live_counts().y, "Juno waited for the last counted street"))
	var start := counts
	var last := WalkOpening._gt()
	var report := last
	var goal := ceili(counts.y * stop / 100.0)
	var limit := ceili(counts.y * cap)
	print("%s survey from %s, target %d, tool at %d" % [TAG, start, goal, limit])
	_survey_yards(sites, crew)
	var marks := [50, roundi(100 * cap), 80, 95, 99]
	while not marks.is_empty() and counts.x * 100 >= int(marks.front()) * counts.y:
		marks.pop_front()
	while counts.x < goal and WalkOpening._fails.is_empty():
		await WalkOpening._secs(5.0)
		var now := WalkOpening._gt()
		var next := sm.planet_counts()
		if next.y != start.y or next.x < counts.x:
			WalkOpening._check(false, "survey changed backwards from %s to %s" % [counts, next])
			return
		if next.x > counts.x:
			last = now
		counts = next
		if now - report >= 300.0:
			report = now
			print("%s live survey %s at %.1f min, %d workers, last clear %.1f s ago" % [
				TAG, counts, Towns._now() / 60.0, crew.units.size(), now - last])
		if now - last >= 900.0:
			_survey_yards(sites, crew)
			_save("survey_stalled")
			WalkOpening._check(false, "fifteen game minutes without a counted clear at %s" % counts)
			return
		if not marks.is_empty() and counts.x * 100 >= int(marks.front()) * counts.y:
			var mark := int(marks.pop_front())
			_survey_yards(sites, crew)
			_save("survey_%d" % mark)
			if mark == roundi(cap * 100):
				await _check_tool_trip()
	if not WalkOpening._fails.is_empty():
		return
	if counts.x >= limit:
		await _check_tool_trip()
	_survey_yards(sites, crew)
	if DevHooks.has("walk-opening-fabricator"):
		_check_builder("survey")
	WalkOpening._check(counts.x >= goal and (stop != 100 or counts.x == counts.y),
		"paid crew reached %d%% of counted land" % stop)
	if streets:
		await WalkOpening._wait(_streets_said, 120.0)
		await WalkOpening._secs(20.0)  # beyond the guide's cooldown
		WalkOpening._check(_streets_said() and lines.size() == (0 if already else 1),
			"Continue keeps Juno quiet" if already else "one line for the ten towns")
		await _check_tool_trip()
		var line := BotFabricator.of(WalkOpening._w)
		if line and line.shuttle_on() and not line.paused() and BotFabricator.state("verdance").get("cur", "") == "":
			var state := line.display_status()
			WalkOpening._check(state.tag == TranslationServer.translate("idle").to_upper(), "no shuttle destination after clearance: " + str(state.line))
		var map := WalkOpening._so.layers.system_map
		WalkOpening._check(map != null and map._rocket_destination(0) == 1, "the next rocket selection follows the Deep Drill")
	_save("survey_stop_%d" % stop)
	if streets and WalkOpening._fails.is_empty():
		var saved := SaveManager.read_save(SaveManager.slot_path())
		WalkOpening._check(saved.get("flags", {}).get("glim_guide", {}).has("home_restore/streets"),
			"the last-street line survived the ground save")


static func _streets_said() -> bool:
	return GameState.flags.get("glim_guide", {}).has("home_restore/streets")


static func _check_tool_trip() -> void:
	await WalkOpening._wait(func() -> bool: return WalkOpening._ob.current().has("_tool_trip"), 30.0)
	var trip := StoryArc.verdance_trip()
	var card := WalkOpening._ob.current()
	WalkOpening._check(card.has("_tool_trip") and trip.get("tool") == "deep_drill"
		and card.get("text") == trip.get("title") and not Homeward.restored(0),
		"the card names the Deep Drill and Verdance still needs the tool")


static func _survey_yards(sites: OrbitSites, crew: SphereCrew) -> void:
	var sm := sites.sm
	for i: int in sm.regions.size():
		var counts := sm.region_counts(i)
		var hub := int(sm.sites[i].cell)
		var cleaning := 0
		var idle := 0
		for u: Dictionary in crew.units:
			if u.hub == hub and u.role == "clean":
				cleaning += 1
				idle += int(u.mode == "idle")
		var claimed := 0
		var reachable := 0
		var survey := crew._survey_for(hub)
		var radius := crew.region_m()
		for c: int in sm.regions[i]:
			if not crew.cells.is_dirty(c) or crew.cells.has_flag(c, SphereCells.F_HUB):
				continue
			claimed += int(crew.is_claimed(c))
			if crew._local_cell(hub, c, radius, survey) and crew.haul_land(hub, c).has(c):
				reachable += 1
		print("%s yard %s %s, %d cleaners (%d idle), %d claimed, %d reachable" % [
			TAG, sites.site_name(i), counts, cleaning, idle, claimed, reachable])


## Scroll with the destination buttons so even the last town can be
## clicked. Right chooses the first offered passenger for that flight.
static func _pickup_button(picker: RocketPicker, town: String, with_robot: bool) -> Button:
	var row := WalkTravel._row_of(picker, town)
	var fly := WalkTravel._find_button(row, TranslationServer.translate("Fly"))
	if not fly or fly.disabled:
		WalkOpening._check(false, "no usable Fly button for " + town)
		return null
	for i: int in picker._list.get_child_count():
		if fly.has_focus():
			break
		if WalkOpening._pad:
			await WalkOpening._tap_ui("ui_down")
		else:
			await WalkOpening._key_tap(KEY_DOWN)
	if not fly.has_focus():
		WalkOpening._check(false, "destination navigation did not reach " + town)
		return null
	if not with_robot:
		return fly
	if fly.focus_neighbor_right.is_empty():
		WalkOpening._check(false, "no passenger for %s on arrival: check idle workers, reachable work and room in the destination crew" % town)
		return null
	var ride := fly.get_node(fly.focus_neighbor_right) as Button
	if WalkOpening._pad:
		await WalkOpening._tap_ui("ui_right")
	else:
		await WalkOpening._key_tap(KEY_RIGHT)
	WalkOpening._check(ride != null and ride.has_focus() and not ride.disabled and row.is_ancestor_of(ride),
		"Right reaches the passenger button for " + town)
	return ride


static func _pickup() -> void:
	var sites := WalkOpening._so.sites
	var crew := WalkOpening._so.crews.crew
	var tank := sites.rocket_site()
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and sites.sm.nearest == tank, 60.0)
	WalkOpening._check(Homeward.current_planet() == 0 and Homeward.beat_done(Homeward.ORBIT_LOG)
		and HubPlan.entry("verdance", tank).get("id") == "tank_hill" and HubPlan.next_site("verdance") < 0
		and sites.sm.nearest == tank and WalkOpening._input_on() and not DevHooks.has("hop-skip"),
		"continue the paid ten-town save at Tank Hill with full local flights")
	if not WalkOpening._fails.is_empty():
		return
	await Towns._open_rocket(tank)
	if not WalkOpening._fails.is_empty():
		return
	var picker := sites.picker
	var home := WalkTravel._row_of(picker, sites.site_name(0))
	var source := -1
	# Read the actual list. Rebuilding the offers here could pick another
	# worker if a crew finished a job while the menu was opening.
	for entry: Dictionary in sites.destinations():
		var row := WalkTravel._row_of(picker, entry.name)
		if row and row.get_index() == 1 and WalkTravel._row_has(picker, entry.name, TranslationServer.translate("Pick up a robot here")):
			source = int(entry.site)
			break
	if not home or home.get_index() != 0 or source < 0:
		_survey_yards(sites, crew)
		WalkOpening._check(false, "no pickup directly after Home: a finished Bay needs an idle worker with a useful, open job at Tank Hill")
		return
	var outbound := await _pickup_button(picker, sites.site_name(source), false)
	if not WalkOpening._fails.is_empty():
		return
	print("%s pickup after Home: %s" % [TAG, sites.site_name(source)])
	await WalkOpening._click(outbound)
	await Towns._landing(source)
	await _pickup_probed(sites, source)
	if not WalkOpening._fails.is_empty():
		return
	await Towns._open_rocket(source)
	if not WalkOpening._fails.is_empty():
		return
	var ride := await _pickup_button(picker, sites.site_name(tank), true)
	if not WalkOpening._fails.is_empty():
		return
	# The builder can append workers during either flight. Track the
	# passenger by identity and save order, since names can repeat.
	var hubs := crew.units.map(func(u: Dictionary) -> int: return u.hub)
	var chosen: Array[Dictionary] = []
	picker.picked_with_robot.connect(func(site: int, u: Dictionary) -> void:
		if site == tank:
			chosen.append(u), CONNECT_ONE_SHOT)
	print("%s return to %s: %s" % [TAG, sites.site_name(tank), ride.text])
	await WalkOpening._click(ride)
	var slot := crew.units.find_custom(func(u: Dictionary) -> bool: return not chosen.is_empty() and is_same(u, chosen[0]))
	var src := int(sites.sm.sites[source].cell)
	var dst := int(sites.sm.sites[tank].cell)
	WalkOpening._check(slot >= 0 and slot < hubs.size() and hubs[slot] == src and chosen[0].mode == "passenger"
		and chosen[0].hub == src, "the selected worker boards from the pickup yard and stays assigned there in flight")
	var checkpoint := await Towns._landing(tank)
	if not WalkOpening._fails.is_empty():
		return
	var roster: Array = checkpoint.get("orbit", {}).get("robots", {}).get("robots", [])
	var matched := roster.size() >= hubs.size() and crew.units.size() >= hubs.size()
	for i: int in hubs.size():
		var expected: int = dst if i == slot else hubs[i]
		if not matched or crew.units[i].hub != expected or int(roster[i].hub) != expected:
			matched = false
			break
	WalkOpening._check(matched and sites.rocket_site() == tank and is_same(crew.units[slot], chosen[0])
		and chosen[0].mode != "passenger" and roster[slot].name == chosen[0].name and roster[slot].type == chosen[0].type,
		"only the chosen worker changed yards in the live crew and the automatic Tank Hill landing save")
	await _pickup_probed(sites, tank)


## The landing save is immediate. Let the new town finish its physics
## queries before leaving it again or quitting on the return leg.
static func _pickup_probed(sites: OrbitSites, site: int) -> void:
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._wait(func() -> bool: return sites.sm.probed.get(site, false), 240.0)
	WalkOpening._check(sites.sm.probed.get(site, false), "%s finished its ground and anchor checks" % sites.site_name(site))


## Switch on the shuttle during assembly or at the hiring limit. Deliver
## any prepaid worker first, then transfer without charging for new hires.
static func _shuttle() -> void:
	var sites := WalkOpening._so.sites
	var crew := WalkOpening._so.crews.crew
	var site := sites.rocket_site()
	var fab := BotFabricator.of(WalkOpening._w)
	var st := BotFabricator.state("verdance")
	var model := str(st.get("cur", ""))
	var resume := fab != null and fab.shuttle_on()
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and sites.sm.nearest == site, 60.0)
	WalkOpening._check(Homeward.current_planet() == 0 and Homeward.beat_done(Homeward.ORBIT_LOG)
		and HubPlan.next_site("verdance") < 0 and sites.sm.nearest == site and WalkOpening._input_on()
		and fab and not fab.paused() and fab.queue().is_empty(),
		"continue at a staffed yard with all ten towns awake and the Fabricator running")
	if not WalkOpening._fails.is_empty():
		return
	var full := model.is_empty() and fab.fleet_size() >= fab.cap_now()
	if resume:
		WalkOpening._check(model.is_empty() and not st.has("paid"), "the active shuttle resumed without a purchase")
	elif full:
		WalkOpening._check(not st.has("paid") and fab.shuttle_available() and fab.display_status().get("full", false),
			"the hiring limit leaves the free crew shuttle available")
	else:
		WalkOpening._check(not model.is_empty() and st.has("paid"), "a paid order is in progress before switching to the shuttle")
	if not WalkOpening._fails.is_empty():
		return
	var hubs := crew.units.map(func(u: Dictionary) -> int: return u.hub)
	var built := fab.built_count()
	var orders: Array[String] = []
	var record := func(id: String, _price: Dictionary) -> void: orders.append(id)
	EventBus.fabricator_order_paid.connect(record)
	if resume:
		await _resume_shuttle(fab, hubs)
	else:
		await _shuttle_trip(site, fab, model, st.get("paid", {}).duplicate(), hubs)
	EventBus.fabricator_order_paid.disconnect(record)
	var added := 0 if model.is_empty() else 1
	WalkOpening._check(orders.is_empty() and not st.has("paid") and st.cur == "" and fab.shuttle_on()
		and fab.built_count() == built + added and crew.units.size() == hubs.size() + added,
		"only the previously paid robot joined the fleet, no automatic orders during shuttle duty" if added else
		"the shuttle kept the same roster size without a paid order")


## Reload the first dispatch with the shuttle still on. Never open the Bay
## or change a setting. Observe the next two transfers through normal play.
static func _resume_shuttle(fab: BotFabricator, hubs: Array) -> void:
	var sites := WalkOpening._so.sites
	var crew := WalkOpening._so.crews.crew
	var st := BotFabricator.state("verdance")
	var saved := SaveManager.read_save(SaveManager.slot_path())
	var line: Dictionary = saved.get("flags", {}).get("fabricator", {}).get("verdance", {})
	var history: Array = line.get("deliveries", [])
	var remaining := float(st.get("shuttle_s", 0.0))
	var elapsed := Towns._now() - float(saved.get("stats", {}).get("time_played", 0.0))
	var interval := float(BotFabricator.settings("verdance").shuttle_s)
	WalkOpening._check(line.get("shuttle", false) and not history.is_empty() and history[0].has("from")
		and history == st.get("deliveries") and _shuttle_roster(saved, crew)
		and remaining > 0.0 and absf(float(line.shuttle_s) - remaining - elapsed) < 1.0,
		"Continue restores the roster, shuttle history and %.1f s left on the timer" % remaining)
	if not WalkOpening._fails.is_empty():
		return
	var previous: Dictionary = history[0]
	if previous.has("slot"):
		var live_line := fab.delivery_line(previous)
		WalkOpening._check(not live_line.is_empty(), "Continue tracks %s · %s" % [previous.name, live_line])
	var hub := int(sites.sm.sites[int(previous.site)].cell)
	WalkOpening._check(crew.units.any(func(u: Dictionary) -> bool:
		return u.hub == hub and u.type == previous.type and u.name == previous.name),
		"%s is still assigned to %s" % [previous.name, sites.site_name(int(previous.site))])
	if not WalkOpening._fails.is_empty():
		return
	var expected := [previous]
	var workers: Array[Dictionary] = []
	for leg: int in 2:
		var start := Towns._now()
		var moves: Array[float] = []
		var moved := func() -> void: moves.append(Towns._now() - start)
		fab.worker_moved.connect(moved)
		await WalkOpening._wait(func() -> bool: return not moves.is_empty(), remaining + interval + 2.0)
		fab.worker_moved.disconnect(moved)
		if moves.is_empty():
			_survey_yards(sites, crew)
			WalkOpening._check(false, "no dispatch in two shuttle checks after Continue")
			return
		WalkOpening._check(moves.size() == 1 and moves[0] >= remaining - 0.5
			and float(st.shuttle_s) >= interval - 1.0 and crew.units.size() == hubs.size(),
			"shuttle %d after %.1f s respects the %.1f s timer and adds no workers" % [leg + 1, moves[0], remaining])
		if not WalkOpening._fails.is_empty():
			return
		var trip: Dictionary = st.deliveries[0]
		var slot := _shuttle_slot(crew, hubs, trip)
		if not WalkOpening._fails.is_empty():
			return
		var worker := crew.units[slot]
		var metric := "hauled" if worker.role == "haul" else "junk"
		workers.append({"slot": slot, "worker": worker, "hub": worker.hub, "metric": metric, "before": worker.log[metric]})
		hubs[slot] = worker.hub
		expected.push_front(trip.duplicate())
		remaining = float(st.shuttle_s)
		print("%s shuttle %s, %s to %s" % [TAG, trip.name, sites.site_name(int(trip.from)), sites.site_name(int(trip.site))])
	# Check the three-entry history before a later dispatch can retire the
	# original slip. JSON reloads site numbers as floats.
	_save("shuttle_resume")
	if not WalkOpening._fails.is_empty():
		return
	saved = SaveManager.read_save(SaveManager.slot_path())
	line = saved.get("flags", {}).get("fabricator", {}).get("verdance", {})
	history = line.get("deliveries", [])
	WalkOpening._check(line.get("shuttle", false) and is_equal_approx(float(line.get("shuttle_s", 0.0)), remaining)
		and line.get("cur") == "" and not line.has("paid") and _shuttle_roster(saved, crew)
		and history.size() == 3 and st.deliveries == expected, "both new assignments and the running shuttle survived the next save")
	if not WalkOpening._fails.is_empty():
		return
	for i: int in expected.size():
		var trip: Dictionary = expected[i]
		WalkOpening._check(history[i].name == trip.name and history[i].type == trip.type
			and int(history[i].get("from", -1)) == int(trip.from) and int(history[i].site) == int(trip.site)
			and int(history[i].get("slot", -1)) == int(trip.get("slot", -1))
			and int(history[i].get("hub", -1)) == int(trip.get("hub", -1)),
			"saved shuttle history %d is %s" % [i + 1, trip.name])
	# A cleaner can still be walking when the next shuttle leaves. Start
	# each measurement on dispatch, then allow both journeys to finish.
	for entry: Dictionary in workers:
		var worker: Dictionary = entry.worker
		await WalkOpening._wait(func() -> bool: return worker.log[entry.metric] > entry.before, 180.0)
		WalkOpening._check(is_same(crew.units[entry.slot], worker) and worker.hub == entry.hub
			and worker.log[entry.metric] > entry.before,
			"%s worked after transfer, %s %.2f to %.2f" % [worker.name, entry.metric, entry.before, worker.log[entry.metric]])


static func _shuttle_roster(saved: Dictionary, crew: SphereCrew) -> bool:
	var roster: Array = saved.get("orbit", {}).get("robots", {}).get("robots", [])
	if roster.size() != crew.units.size():
		return false
	for i: int in roster.size():
		var u := crew.units[i]
		if int(roster[i].hub) != u.hub or roster[i].name != u.name or roster[i].type != u.type:
			return false
	return true


## Save order identifies the worker even when two robots share a name.
static func _shuttle_slot(crew: SphereCrew, hubs: Array, trip: Dictionary) -> int:
	var sm := WalkOpening._so.sites.sm
	var slot := -1
	for i: int in hubs.size():
		if hubs[i] != crew.units[i].hub:
			WalkOpening._check(slot < 0, "only one worker moved on this shuttle")
			slot = i
	WalkOpening._check(slot >= 0 and trip.has("from") and trip.from != trip.site
		and hubs[slot] == sm.sites[int(trip.from)].cell and crew.units[slot].hub == sm.sites[int(trip.site)].cell
		and crew.units[slot].name == trip.name and crew.units[slot].type == trip.type
		and int(trip.get("slot", -1)) == slot and int(trip.get("hub", -1)) == crew.units[slot].hub,
		"the shuttle log matches the worker's old and new yards")
	return slot


static func _shuttle_trip(site: int, fab: BotFabricator, model: String, paid: Dictionary, hubs: Array) -> void:
	var sites := WalkOpening._so.sites
	var crew := WalkOpening._so.crews.crew
	var st := BotFabricator.state("verdance")
	var controls := await _shuttle_menu(site)
	if not controls:
		return
	var before_log: Array = st.get("deliveries", []).duplicate(true)
	await WalkOpening._click_tag("crew_shuttle", site)
	if model.is_empty():
		WalkOpening._check(fab.shuttle_on() and st.cur == "" and not st.has("paid")
			and controls._d_btn.text == TranslationServer.translate("Stop shuttle"),
			"the full crew can switch modes without starting an order")
	else:
		WalkOpening._check(fab.shuttle_on() and st.cur == model and st.get("paid") == paid,
			"the Crew shuttle switch keeps the paid %s in assembly" % model)
	await WalkOpening._close_bay(site)
	if not WalkOpening._fails.is_empty():
		return
	var dispatched := func() -> bool:
		var logbook: Array = st.get("deliveries", [])
		return not logbook.is_empty() and logbook[0].has("from") and logbook != before_log
	await WalkOpening._wait(dispatched, fab.build_seconds() + 90.0)
	if not dispatched.call():
		_survey_yards(sites, crew)
		WalkOpening._check(false, "no shuttle dispatch after assembly, check idle crews and open jobs")
		return
	var trip: Dictionary = st.deliveries[0]
	var src := int(trip.from)
	var dst := int(trip.site)
	var slot := _shuttle_slot(crew, hubs, trip)
	if model.is_empty():
		WalkOpening._check(crew.units.size() == hubs.size() and crew.units.size() == fab.cap_now(),
			"the first transfer leaves all slots occupied")
	else:
		WalkOpening._check(crew.units.size() == hubs.size() + 1 and crew.units.back().type == model
			and st.deliveries.size() >= 2 and st.deliveries[1].name == crew.units.back().name,
			"the first shuttle follows the paid build")
	if not WalkOpening._fails.is_empty():
		return
	var worker := crew.units[slot]
	var metric := "hauled" if worker.role == "haul" else "junk"
	var before := float(worker.log[metric])
	print("%s shuttle %s, %s to %s, %d workers" % [TAG, trip.name, sites.site_name(src), sites.site_name(dst), crew.units.size()])
	var menu := await _shuttle_menu(site)
	if not menu:
		return
	var listed := false
	for item: Node in menu._list.get_children():
		if item is BenchBots.Deliveries:
			listed = WalkTravel._list_has(item, trip.name) and WalkTravel._list_has(item, sites.site_name(src)) \
				and WalkTravel._list_has(item, sites.site_name(dst))
			var row := item.get_child(1) as BenchBots.Delivery
			var activity := row.activity.text
			WalkOpening._check(row.activity.is_visible_in_tree() and not activity.is_empty()
				and not fab.delivery_line(trip).is_empty(), "live crew status for %s · %s" % [worker.name, activity])
	WalkOpening._check(listed, "Recent deliveries shows the worker and both yards")
	await WalkOpening._close_bay(site)
	if not WalkOpening._fails.is_empty():
		return
	_save("shuttle")
	if not WalkOpening._fails.is_empty():
		return
	var save := SaveManager.read_save(SaveManager.slot_path())
	var line: Dictionary = save.get("flags", {}).get("fabricator", {}).get("verdance", {})
	var roster: Array = save.get("orbit", {}).get("robots", {}).get("robots", [])
	var deliveries: Array = line.get("deliveries", [])
	WalkOpening._check(line.get("shuttle", false) and float(line.get("shuttle_s", 0.0)) > 0.0
		and not deliveries.is_empty() and int(deliveries[0].get("from", -1)) == src
		and int(deliveries[0].site) == dst and deliveries[0].name == worker.name
		and not fab.delivery_line(deliveries[0]).is_empty()
		and roster.size() == crew.units.size() and int(roster[slot].hub) == worker.hub
		and roster[slot].name == worker.name and roster[slot].type == worker.type,
		"save keeps the shuttle on, its cooldown, dispatch and the worker's new assignment")
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._wait(func() -> bool: return float(worker.log[metric]) > before, 180.0)
	WalkOpening._check(worker.hub == sites.sm.sites[dst].cell and float(worker.log[metric]) > before,
		"%s worked at %s, %s %.2f to %.2f" % [worker.name, sites.site_name(dst), metric, before, worker.log[metric]])


static func _shuttle_menu(site: int) -> ListDetail:
	await WalkOpening._open_bay(site)
	var menu := WalkOpening._ld(site)
	if not menu or not WalkOpening._fails.is_empty():
		WalkOpening._check(false, "could not open the local Bot Bay")
		return null
	await WalkOpening._click(menu._cat_btns.get("fabricator") as Button)
	WalkOpening._check(menu._rows.has("crew_shuttle"), "the Fabricator offers Crew shuttle")
	return menu if WalkOpening._fails.is_empty() else null


static func _yard() -> void:
	var site := WalkOpening._so.sites.rocket_site()
	var order := int(HubPlan.entry("verdance", site).get("order", -1))
	WalkOpening._check(Homeward.current_planet() == 0 and Homeward.beat_done(Homeward.ORBIT_LOG)
		and order > 0 and not HubPlan.is_main("verdance", site), "Continue on a Verdance side-town pad")
	if WalkOpening._fails.is_empty():
		await Towns.run(order, Towns._station)
		_save("side_town")


## The earned Stack Works save has nine personal sales and an active crew.
## Let them finish the survey, then use the offered flight on the real picker.
static func _return_visit(continuing: bool) -> void:
	var sites := WalkOpening._so.sites
	var ob := WalkOpening._ob
	var personal := int(GameState.stats.get("cubes_cashed", 0))
	var start := sites.sm.planet_counts()
	var automatic := _check_builder("arrival")
	WalkOpening._check(Homeward.current_planet() == 0 and Homeward.beat_done(Homeward.ORBIT_LOG)
		and personal < 10 and not "cash_10" in GameState.flags.get("goals_done", []),
		"earned return with the manual sales challenge still open")
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._wait(func() -> bool: return ob.current().get("id") == "return_yard", 240.0)
	var offer := ob.current()
	var text := str(offer.get("text", ""))
	var job: String = GameState.flags.get("verdance_return_job", {}).get("id", "")
	print("%s after %s, %s / %s at %s" % [TAG, job, offer.get("id"), text, sites.sm.planet_counts()])
	WalkOpening._check(offer.get("id") == "return_yard" and job in GameState.flags.get("goals_done", [])
		and (continuing or sites.sm.planet_counts().x > start.x) and int(GameState.stats.cubes_cashed) == personal,
		"crew earned the survey and a new destination without changing Lumi's sales")
	if not WalkOpening._fails.is_empty():
		return
	var choice := -1
	for row: Dictionary in sites.destinations():
		if not row.has("locked") and offer.get("_survey_stop") == row.name and not HubPlan.seen(row.site):
			choice = int(row.site)
			break
	WalkOpening._check(choice > 0 and not HubPlan.is_main("verdance", choice)
		and ob.step_target(offer).get("pos") == sites.rocket_spot.global_position, "marked rocket offers the new yard")
	if not WalkOpening._fails.is_empty():
		return
	Towns._site = choice
	Towns._local_cell = int(WalkOpening._so.globe.sites[choice].cell)
	Towns._town = sites.site_name(choice)
	Towns._last_t = Towns._now()
	await Towns._flight(sites.rocket_site(), int(HubPlan.entry("verdance", choice).order), true)
	await WalkOpening._wait(func() -> bool: return ob.current().get("id") == "visit_%d" % choice, 20.0)
	WalkOpening._check(ob.current().get("id") == "visit_%d" % choice and _check_builder("new yard") >= automatic,
		"Lumi has a local task on landing, the builder is still running")
	# The arrival title owns the HUD briefly. Check the handoff itself
	# as well as the guide audit throughout the rest of the visit.
	var hud := WalkOpening._w.get("hud") as HUD
	await WalkOpening._wait(func() -> bool: return not hud.all_held(), 8.0)
	await WalkOpening._secs(1.0)
	# The Cradle may take the screen as the arrival title fades. A marker
	# is only visible in gameplay. Check the same target once control returns.
	if CradleAnswers.playing:
		await WalkOpening._wait(func() -> bool: return not CradleAnswers.playing and WalkOpening._input_on(), 150.0)
		WalkOpening._check(Homeward.answered() and WalkOpening._input_on(), "the Cradle returned control before the first marker")
		await WalkOpening._secs(1.0)
	var point: Variant = ob.waypoint_target()
	var marker: Variant = ob.waypoint.shown_pos()
	# A harbour block can have its centre behind a wall. Verify both
	# the requested block and the nearest walkable point on its edge.
	var spot := TargetReach.beacon_point(WalkOpening._w, point) if point is Vector3 else Vector3.ZERO
	print("%s landing marker %s, open ground %s" % [TAG, ob.waypoint.state_text(), spot])
	WalkOpening._check(not hud.all_held() and point is Vector3 and ob.waypoint.points_to(point) and
		(OrbitUp.ground_dist(WalkOpening._p.global_position, spot) <= Waypoint.NEAR_M or
			(marker is Vector3 and marker.distance_to(spot) <= Waypoint.MOVE_SAME_M)),
		"the first local job has a matching marker when the title clears")
	# The pad is usable before the final collision probes. At accelerated
	# speed, wait for the actual probes instead of guessing a fixed delay.
	await WalkOpening._wait(func() -> bool: return sites.sm.probed.get(choice, false), 240.0)
	WalkOpening._check(sites.sm.probed.get(choice, false), "new yard finished its ground and anchor checks")
	# A working crew can light the beacon during those probes. Let
	# the whole transmission finish before saving or starting a crew.
	if CradleAnswers.playing:
		await WalkOpening._wait(func() -> bool: return not CradleAnswers.playing and WalkOpening._input_on(), 150.0)
		WalkOpening._check(Homeward.answered() and WalkOpening._input_on(), "the Cradle answered and Lumi can move again")
	_save("next_visit" if continuing else "first_visit")


static func _check_builder(label: String) -> int:
	var fab := BotFabricator.of(WalkOpening._w)
	WalkOpening._check(fab != null and not fab.paused() and fab.protected_funds() and fab.built_count() > 0,
		"the paid line and reserve are on at " + label)
	if not fab:
		return 0
	print("%s %s, %d automatic workers, %s, reserve %s" % [
		TAG, label, fab.built_count(), fab.status_line(), fab.reserve()])
	return fab.built_count()


static func _save(label: String) -> void:
	if not WalkOpening._fails.is_empty():
		return
	WalkOpening._check(SaveManager.save_game(), "can save on the ground at " + label)
	SaveManager.finish_write()
	var saved := SaveManager.read_save(SaveManager.slot_path())
	var orbit: Dictionary = saved.get("orbit", {})
	var live := WalkOpening._so.sites.sm.planet_counts()
	var counts: Array = orbit.get("crew_regions", {}).get("pct", [])
	WalkOpening._check(orbit.get("planet_id") == WalkOpening._so.globe.planet_id
		and counts.size() == 2 and int(counts[0]) == live.x and int(counts[1]) == live.y,
		"the saved departure count matches the live map")
	if WalkOpening._fails.is_empty():
		# A runner can copy the isolated save directory at this line. No game
		# scripts change the play clock, wallet, map or crew for checkpoints.
		print("%s checkpoint %s | %.1f game min total | +%.1f game min | %.1f elapsed min | %d/%d | %d %s, %d Parts" % [
			TAG, label, Towns._now() / 60.0, (Towns._now() - _started) / 60.0,
			(Time.get_ticks_msec() - _wall_ms) / 60000.0, live.x, live.y,
			WalkOpening._wallet("cubes"), Currencies.local_unit(), WalkOpening._wallet("parts")])


static func _earn(fleet: SphereFleet, watch: ReserveWatch) -> void:
	var sites := WalkOpening._so.sites
	await WalkOpening._wait(func() -> bool:
		return sites.purpose.site == sites.rocket_site() and WalkOpening._input_on(), 60.0)
	var gate := Homeward.leave_pct(0)
	WalkOpening._check(gate > 0.0 and HubPlan.restored_main("verdance") == HubPlan.main_total("verdance")
		and sites.purpose.site == sites.rocket_site() and GameState.orbit.get("rocket_owned", false),
		"six main bases and the repaired rocket are present")
	if not WalkOpening._fails.is_empty():
		return
	if sites.planet_fraction() < gate:
		WalkOpening._check(sites.rocket_site() == Towns._site and fleet.here_hub() == Towns._local_cell,
			"the active yard is Stack Works")
		if not WalkOpening._fails.is_empty():
			return
		# Take the offered second cleaner. Additional haulers are for a local
		# backlog, not just bales waiting on the opposite side of the planet.
		await _help_yard(fleet)
	if DevHooks.has("walk-opening-priority") and WalkOpening._fails.is_empty():
		await _build_next(watch)
	for percent: int in range(1, roundi(100.0 * gate) + 1):
		var goal := float(percent) / 100.0
		# A whole-percent checkpoint is written before that stop's optional
		# purchase. Revisit that choice on Continue without buying it twice.
		if sites.planet_fraction() >= goal + 0.01 or sites.planet_fraction() >= gate:
			continue
		if not WalkOpening._fails.is_empty():
			return
		if sites.planet_fraction() < goal:
			await Towns._clean_until(func() -> bool: return sites.planet_fraction() >= goal, "%d%% clean" % percent)
			_save("clean_%02d" % percent)
		if not WalkOpening._fails.is_empty():
			return
		# Buy one model at a time and keep a funded drive in reserve. Let
		# players see the benefit across the operating crews between stops.
		match percent:
			6:
				await _model(fleet, "scoopie", 2)
			7:
				if DevHooks.has("walk-opening-model-offers"):
					await _model(fleet, "scoopie", 2)
			8:
				await _model(fleet, "haulbug", 2)
				await _help_yard(fleet)
			9, 11:
				if DevHooks.has("walk-opening-arms"):
					await _arm(1 if percent == 9 else 2)
			12:
				await _model(fleet, "scoopie", 3)
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._wait(func() -> bool: return Homeward.system_open(), 60.0)
	WalkOpening._check(Homeward.system_open(), "the cleanup and repairs opened the system map")
	if Homeward.drive() < 5:
		var cost: Dictionary = Homeward.next_drive()["cost"]
		if not Homeward.cost_ok(cost):
			await Towns._clean_until(func() -> bool: return Homeward.cost_ok(cost), "Mk V budget")
		WalkOpening._check(Homeward.cost_ok(cost) and Homeward.drive_blocker() == "",
			"the earned wallet and all progress gates allow Mk V")
	# A late Continue can reach the gate just as the requested worker is
	# delivered. Give the line a bounded chance to resume before departure.
	if watch.priority and not watch.priority.resumed and WalkOpening._fails.is_empty():
		await WalkOpening._wait(func() -> bool: return watch.priority.resumed, watch.fab.build_seconds())
	_save("funded")


static func _build_next(watch: ReserveWatch) -> void:
	var fab := watch.fab
	WalkOpening._check(fab and not fab.paused() and fab.protected_funds()
		and fab.drive_reserve_active() and fab.queue().is_empty() and not Homeward.system_open(),
		"Build next needs an active protected Fabricator before the survey ends")
	if not WalkOpening._fails.is_empty():
		return
	var site := Towns._site
	await WalkOpening._open_bay(site)
	var menu := WalkOpening._ld(site)
	WalkOpening._check(menu != null, "open the local Bot Bay for Build next")
	if not WalkOpening._fails.is_empty():
		return
	if WalkOpening._pad:
		for i: int in menu._cat_btns.size():
			if menu._rows.has("priority"):
				break
			await WalkOpening._tap_ui("ui_right")
	elif not menu._rows.has("priority"):
		await WalkOpening._click(menu._cat_btns.get("fabricator") as Button)
	WalkOpening._check(menu._rows.has("priority"), "the Fabricator category offers Build next")
	if not WalkOpening._fails.is_empty():
		return
	if WalkOpening._pad:
		await WalkOpening._pad_accept(menu._rows.priority)
	else:
		await WalkOpening._click(menu._rows.priority)
	var panel := menu._d_custom as FabricatorPanel.Priority
	WalkOpening._check(panel != null, "Build next opens its model controls")
	if not WalkOpening._fails.is_empty():
		return
	# Prefer a different model from the current forecast, with a driver
	# first when both jobs are available. Demand depends on the live yards.
	var next := fab.upcoming(1)
	var choice := ""
	for id: String in ["haulbug", "scoopie"]:
		if panel._buttons.has(id) and not panel._buttons[id].disabled:
			choice = id
			if not next.has(id):
				break
	WalkOpening._check(not choice.is_empty(), "a reachable cleaning or hauling job is available")
	if not WalkOpening._fails.is_empty():
		return
	var button := panel._buttons[choice]
	if WalkOpening._pad:
		for i: int in panel._buttons.size():
			if button.has_focus():
				break
			await WalkOpening._tap_ui("ui_down")
	var quote := Currencies.cost_text(BotFabricator.robot_cost(choice, fab.planet_id), 1.0, true)
	WalkOpening._check((not WalkOpening._pad or button.has_focus()) and not button.disabled and button.text == TranslationServer.translate("Queue")
		and button.accessibility_name.contains(quote),
		"Build next offers %s ahead of forecast %s" % [choice, str(next)])
	if not WalkOpening._fails.is_empty():
		return
	watch.priority = PriorityOrder.new()
	watch.priority.start(fab, choice)
	if WalkOpening._pad:
		await WalkOpening._tap_ui("ui_accept")
	else:
		await WalkOpening._click(button)
	var order := watch.priority
	if not order.paid:
		WalkOpening._check(fab.queue() == [choice] and fab.upcoming(1) == [choice] and fab.mix() == order.mix
			and button.text == TranslationServer.translate("Cancel"), "Build next is first and still cancellable")
	await WalkOpening._close_bay(site)


static func _verify_hire(fleet: SphereFleet) -> void:
	# Continue can start over the old hub before the landing frame settles.
	await WalkOpening._wait(func() -> bool: return fleet.here_hub() == Towns._local_cell, 15.0)
	WalkOpening._check(fleet.here_hub() == Towns._local_cell, "the local yard is active before hiring")
	var hires := []
	var record := func(cell: int, role: String) -> void: hires.append([cell, role])
	fleet.hired_at.connect(record)
	await _help_yard(fleet)
	fleet.hired_at.disconnect(record)
	WalkOpening._check(hires.count([Towns._local_cell, "clean"]) == 1, "one paid cleaner joined this yard")


static func _help_yard(fleet: SphereFleet) -> void:
	if not WalkOpening._fails.is_empty():
		return
	var site := Towns._site
	for model: String in ["scoopie", "haulbug"]:
		var role := "clean" if model == "scoopie" else "haul"
		if fleet.crew_size(role) != 1 or not fleet.can_build(model):
			continue
		if role == "haul" and not CrewTalk.needs_hauler(fleet.crew, Towns._local_cell):
			continue
		var price := {"cubes": fleet.build_cost(model).to_float(), "parts": fleet.build_parts(model).to_float()}
		if not _spare(price):
			continue
		var bay := BotBay.of(WalkOpening._w, str(site))
		await Towns._walk(bay.stand_point(), "the local Bot Bay", 4.0)
		await Towns._hire(fleet, model, role)
		_save("local_" + model)
		if not WalkOpening._fails.is_empty():
			return


static func _spare(price: Dictionary) -> bool:
	var drive: Dictionary = Homeward.next_drive().get("cost", {})
	var bill := price.duplicate()
	if Homeward.cost_ok(drive):
		for key: String in drive:
			bill[key] = float(bill.get(key, 0.0)) + float(drive[key])
	return GameState.can_afford_all(bill)


static func _arm(level: int) -> void:
	var fab := BotFabricator.of(WalkOpening._w)
	if not fab or fab.level() != level or not Homeward.cost_ok(Homeward.next_drive().cost) or not _spare(fab.upgrade_cost()):
		return
	var site := Towns._site
	var bay := BotBay.of(WalkOpening._w, str(site))
	await Towns._walk(bay.stand_point(), "the local Bot Bay", 4.0)
	await WalkOpening._open_bay(site)
	if not WalkOpening._fails.is_empty():
		return
	var row := "fabricator_upgrade"
	var suggested: bool = WalkOpening._ob.current().get("_launch_work", {}).get("bay", "") == row
	print("%s builder suggestion %s, selected %s" % [TAG, suggested, WalkOpening._sel(WalkOpening._ld(site))])
	if suggested:
		WalkOpening._check(WalkOpening._sel(WalkOpening._ld(site)) == row, "the Bot Bay opens on the offered arm")
	await Towns._pay(fab.upgrade_cost(), row, WalkOpening._click_tag.bind(row, site))
	await WalkOpening._close_bay(site)
	WalkOpening._check(fab.level() == level + 1 and Homeward.cost_ok(Homeward.next_drive().cost),
		"arm fitted with the drive still funded")
	_save("arm_%d" % (level + 1))


static func _model(fleet: SphereFleet, model: String, tier: int) -> void:
	if fleet.tier_of(model) + 1 != tier:
		return
	var req := fleet.tier_requirements(model)
	if not req.get("ok", false):
		return
	var price := {"cubes": req.cost.to_float(), "parts": req.parts.to_float()}
	var id := "tier_" + model
	var follow := DevHooks.has("walk-opening-model-offers")
	if follow:
		var offer: Dictionary = WalkOpening._ob.current().get("_launch_work", {})
		if offer.get("bay") != id:
			print("%s skipped %s without Juno's offer" % [TAG, id])
			return
		WalkOpening._check(offer.get("upgrade_cost") == price and Homeward.cost_ok(Homeward.next_drive().cost)
			and _spare(price), "the offered %s price matches the Bay and protects the drive" % id)
		if not WalkOpening._fails.is_empty():
			return
	if not _spare(price):
		return
	var site := Towns._site
	var bay := BotBay.of(WalkOpening._w, str(site))
	await Towns._walk(bay.stand_point(), "the local Bot Bay", 4.0)
	await WalkOpening._open_bay(site)
	if not WalkOpening._fails.is_empty():
		return
	if follow:
		WalkOpening._check(WalkOpening._sel(WalkOpening._ld(site)) == id, "the Bot Bay opens on " + id)
		if not WalkOpening._fails.is_empty():
			return
	await Towns._pay(price, id, WalkOpening._click_tag.bind(id, site))
	await WalkOpening._close_bay(site)
	WalkOpening._check(fleet.tier_of(model) == tier,
		"%d %s robots use %s" % [fleet.count(model), model, Economy.tier_name(tier)])
	_save("%s_%d" % [model, tier + 1])


static func _fly(destination: int, verify: bool, boarding: Dictionary) -> void:
	var so := WalkOpening._so
	await Towns._open_rocket(so.sites.rocket_site())
	if not WalkOpening._fails.is_empty():
		return
	var other := WalkPlanets._find_button(so.sites.picker, TranslationServer.translate("Other planets"))
	WalkOpening._check(other != null and not other.disabled, "Other planets is available at the rocket")
	if not WalkOpening._fails.is_empty():
		return
	var confirm := destination in [1, 2, 3, 4] and DevHooks.has("walk-opening-confirm-flight")
	if confirm:
		WalkOpening._check(other.has_focus(), "the first confirmation opens Other planets")
		if not WalkOpening._fails.is_empty():
			return
		await WalkOpening._tap("ui_accept")
	else:
		await WalkOpening._click(other)
	await WalkOpening._secs(1.5)
	var panel := WalkPlanets._map(so.w)
	WalkOpening._check(panel != null and panel.is_open, "the system map opens")
	if not WalkOpening._fails.is_empty():
		return
	if confirm:
		WalkOpening._check(panel.selected == destination and panel._zoom_planet < 0,
			"the map opens on %s and waits for a separate zoom" % Homeward.planet_name(destination))
		if not WalkOpening._fails.is_empty():
			return
		await WalkOpening._tap("ui_accept")
		await WalkOpening._secs(1.5)
		WalkOpening._check(panel._zoom_planet == destination, "confirm zooms before purchase")
	for i: int in 6:
		if panel.selected == destination:
			break
		await WalkOpening._tap("ui_left" if panel.selected > destination else "ui_right")
		await WalkOpening._frames(4)
	var planet := Homeward.planet_name(destination)
	var earning_drive := false
	WalkOpening._check(panel.selected == destination, "selected " + planet)
	if not WalkOpening._fails.is_empty():
		return
	var required := int(Homeward.planet_def(destination).get("nav", 0))
	if Homeward.drive() < required:
		var button := WalkPlanets._find_button(panel, TranslationServer.translate("Build the drive"))
		WalkOpening._check(button != null and not button.disabled, "Build the drive is available")
		if not WalkOpening._fails.is_empty():
			return
		var cost: Dictionary = Homeward.next_drive()["cost"]
		earning_drive = WalkOpening._ob.current().get("id") == "home_drive_5"
		if confirm:
			WalkOpening._check(button.has_focus(), "the drive purchase has focus")
			if not WalkOpening._fails.is_empty():
				return
		await Towns._pay(cost, "Mk V" if required == 5 else "Mk VI", WalkOpening._tap.bind("ui_accept") if confirm else WalkOpening._click.bind(button))
		WalkOpening._check(Homeward.drive() == required and Homeward.unlocked(destination), "the installed drive reaches " + planet)
		_save("mk_v" if required == 5 else "mk_vi")
	if verify and destination == 1 and not Homeward.has_tech("deep_drill"):
		var tool_line := " ".join(HomewardDirector.exit_lines("drive_built"))
		var shown := 0
		for label in panel._panel.find_children("*", "Label", true, false):
			if label.is_visible_in_tree() and label.text == tool_line:
				shown += 1
		WalkOpening._check(shown == 1 and not tool_line.is_empty(), "the first launch card explains the Deep Drill once")
	var launch := WalkPlanets._launch_button(panel)
	WalkOpening._check(launch != null and not launch.disabled, "can launch to " + planet)
	if confirm and launch:
		WalkOpening._check(launch.has_focus(), "the launch action has focus after the purchase")
	if not WalkOpening._fails.is_empty():
		return
	WalkOpening._next_so = null
	var watch := FlightWatch.new() if verify else null
	var first := destination == 1
	var sample: Callable
	var source := SaveManager.slot_path()
	var at_pad := {}
	if first:
		# Launch saves synchronously and stops assembly. A worker can still
		# arrive while the walk is aiming the pointer at the button.
		launch.pressed.connect(func() -> void: at_pad.merge(_live_assembly()), CONNECT_ONE_SHOT)
	if verify:
		sample = watch.sample.bind(planet, first)
		WalkOpening._tree.process_frame.connect(sample)
	if confirm:
		await WalkOpening._tap("ui_accept")
	else:
		await WalkOpening._click(launch)
	var deadline := Time.get_ticks_msec() + 360000
	while WalkOpening._next_so == null and Time.get_ticks_msec() < deadline:
		await WalkOpening._tree.process_frame
	var next := WalkOpening._next_so
	if not next or not await WalkOpening._bind(next):
		if verify:
			WalkOpening._tree.process_frame.disconnect(sample)
		WalkOpening._check(false, "could not load " + planet)
		return
	await Loader.wait_done()
	var hop := next.sites.hop
	await WalkOpening._wait(func() -> bool:
		return (not hop.flying and not hop._veil and not hop._holding_radio
			and next.cam.target == WalkOpening._p and WalkOpening._input_on()), 240.0)
	if verify:
		WalkOpening._tree.process_frame.disconnect(sample)
	WalkOpening._check(Homeward.current_planet() == destination and not hop.flying and not hop._veil
		and next.cam.target == WalkOpening._p and WalkOpening._input_on() and hop.parked() != null
		and next.sites.rocket_site() == 0, "landed beside the ship on " + planet)
	var map: SystemMap = next.layers.system_map if next.layers else null
	WalkOpening._check(not hop._skipped and not Subtitles.film_holds_toasts and not WalkOpening._tree.paused
		and not next.sites.picker.is_open and (not map or not map.is_open),
		"the full approach ended without leaving a menu or the film open")
	SaveManager.finish_write()
	var saved := SaveManager.read_save(SaveManager.slot_path())
	var landed: Dictionary = saved.get("orbit", {})
	WalkOpening._check(landed.get("planet_id") == next.globe.planet_id and int(landed.get("rocket_site", -1)) == 0
		and landed.get("rocket_owned", false), "touchdown saved the pilot and rocket on " + planet)
	if verify:
		WalkOpening._check(watch.boost and watch.approach and watch.valid and watch.progress > 0.0,
			"%s climb, %d loader frames (first orbit %s) and approach" % [planet, watch.frames, first])
		_check_record(saved)
	if first:
		var departure := SaveManager.read_save(source)
		if earning_drive:
			var goals: Array = departure.get("flags", {}).get("goals_done", [])
			WalkOpening._check(goals.count("home_drive_5") == 1 and not goals.has("home_land_1"),
				"Verdance saved the drive reward before boarding and reserved the landing reward")
		if verify:
			WalkOpening._check(watch.ascent_frames > 1 and watch.held_sales,
				"no extra Verdance crew sales during %d ascent frames" % watch.ascent_frames)
			_check_kit(departure, landed)
		boarding.merge(_assembly_snapshot(departure))
		_check_return_crew(at_pad, boarding, "boarding")
	elif destination == 0:
		var touchdown := _assembly_snapshot(saved)
		_check_return_crew(boarding, touchdown, "touchdown")
		# The line can run again before the landing veil clears.
		_check_return_crew(touchdown, _live_assembly(), "back in control")


static func _check_record(saved: Dictionary) -> void:
	var flags: Dictionary = saved.get("flags", {})
	var profile := SaveManager.read_save(CradleMode.profile_path())
	var beats: Array = profile.get("homeward", {}).get("beats", [])
	var key := "homeward:" + Homeward.ORBIT_LOG
	WalkOpening._check(not Loader.first_orbit and Loader.flight_destination.is_empty() and not Loader.is_processing_input()
		and not GameState.flags.has("home_first_orbit") and not flags.has("home_first_orbit")
		and not flags.has("arrived_from_rocket") and not flags.has("home_arrived_planet"),
		"the flight display and temporary arrival flags cleared")
	WalkOpening._check(beats.count(Homeward.ORBIT_LOG) == 1 and Codex.is_unlocked(key)
		and flags.get("codex", []).count(key) == 1, "one First orbit record in the profile and current Codex")


## Keep only the stable identity of each worker. Names may repeat. Live
## units hold mutable job state and references to the outgoing scene.
static func _assembly_snapshot(saved: Dictionary) -> Dictionary:
	var line: Dictionary = saved.get("flags", {}).get("fabricator", {}).get("verdance", {})
	return _assembly(line, saved.get("orbit", {}).get("robots", {}).get("robots", []))


static func _live_assembly() -> Dictionary:
	var line: Dictionary = GameState.flags.get("fabricator", {}).get("verdance", {})
	return _assembly(line, WalkOpening._so.crews.crew.units)


static func _assembly(line: Dictionary, units: Array) -> Dictionary:
	var roster := []
	for unit: Dictionary in units:
		roster.append({"slot": int(unit.get("slot", roster.size())), "type": unit.type,
			"name": unit.get("name", ""), "hub": int(unit.get("hub", -1)), "tier": int(unit.get("tier", 0)),
			"role": unit.get("role", SphereRobotKinds.saved_role(unit))})
	# JSON restores whole numbers as floats. A live delivery increments
	# just its own model as an int, leaving the other counters as floats.
	var builder := line.duplicate(true)
	for key: String in ["made", "mix"]:
		for model: String in builder.get(key, {}):
			builder[key][model] = float(builder[key][model])
	return {"line": builder, "roster": roster}


static func _check_return_crew(before: Dictionary, after: Dictionary, label: String) -> void:
	if before.is_empty() or before.roster.is_empty() or after.roster.size() < before.roster.size():
		WalkOpening._check(false, "missing Verdance crew at " + label)
		return
	var first: int = before.roster.size()
	var last: int = after.roster.size()
	for i: int in first:
		if before.roster[i] != after.roster[i]:
			WalkOpening._check(false, "%s slot %d changed from %s to %s" % [label, i, before.roster[i], after.roster[i]])
			return
	WalkOpening._check(true, "%s: all %d workers kept their slot, model, job, name, home and tier" % [label, first])
	var old: Dictionary = before.line
	var line: Dictionary = after.line
	if not old.get("built", false):
		WalkOpening._check(first == last and not line.get("built", false), "no new workers without a Fabricator at " + label)
		return
	var expected: Dictionary = old.get("made", {}).duplicate()
	var slips: Array = line.get("deliveries", [])
	for i: int in range(first, last):
		var worker: Dictionary = after.roster[i]
		var index := last - i - 1  # newest first, including transfers
		var slip: Dictionary = slips[index] if index < slips.size() else {}
		WalkOpening._check(not slip.has("from") and int(slip.get("slot", -1)) == i and slip.get("type") == worker.type
			and slip.get("name") == worker.name and int(slip.get("hub", -1)) == worker.hub,
			"%s: new worker in slot %d matches Fabricator dispatch %s" % [label, i, slip])
		expected[worker.type] = float(expected.get(worker.type, 0)) + 1.0
	WalkOpening._check(line.get("built", false) and expected == line.get("made", {})
		and old.get("level", 1) == line.get("level", 1) and old.get("mix", {}) == line.get("mix", {})
		and old.get("paused", false) == line.get("paused", false) and old.get("protected", false) == line.get("protected", false),
		"%s: builder settings and delivery counts agree with %d new arrivals" % [label, last - first])
	var model := str(old.get("cur", ""))
	if model.is_empty():
		return
	if last > first:
		WalkOpening._check(after.roster[first].type == model, "%s: the prepaid %s arrived first" % [label, model])
		return
	# Older paid assemblies predate itemized receipts. Use the same price
	# schedule as BotFabricator.state when the save predates local plans.
	var bill: Dictionary = old.get("paid", BotFabricator.robot_cost(model, "verdance" if old.has("protected") else ""))
	var start := float(old.get("t", 0.0))
	var progress := float(line.get("t", 0.0))
	WalkOpening._check(line.get("cur") == model and not bill.is_empty() and line.get("paid") == bill
		and old.get("paid_request") == line.get("paid_request") and (progress >= start or is_equal_approx(progress, start)),
		"%s: the same paid %s continued from %.2f%% to %.2f%%" % [label, model, start * 100, progress * 100])


## Each order has one payment. A prepaid order can finish and another of
## the same model can start before input returns, even with no menu open.
static func _check_flight_orders(boarding: Dictionary, payments: Array[String]) -> void:
	var expected := payments.duplicate()
	if boarding.line.get("cur", "") != "":
		expected.push_front(boarding.line.cur)
	var actual: Array[String] = []
	var live := _live_assembly()
	for i: int in range(boarding.roster.size(), live.roster.size()):
		actual.append(live.roster[i].type)
	if live.line.get("cur", "") != "":
		actual.append(live.line.cur)
	WalkOpening._check(actual == expected, "deliveries and assembly %s match prepaid and newly charged orders %s" % [
		actual, expected])


static func _check_kit(departure: Dictionary, landed: Dictionary) -> void:
	# Include anything the crew earned on the walk to the boarding ramp.
	var wallet: Dictionary = departure.get("currencies", {})
	var parts := BigNum.from_serialized(wallet.get("parts", [0, 0])).to_float()
	var kit := Homeward.arrival_kit(1)
	var crew: Array = landed.get("robots", {}).get("robots", [])
	var bench: bool = landed.get("hub_worlds", {}).get("0", {}).get("camp", {}).get("bench", false)
	WalkOpening._check(bench and Camp.bench_ok() and crew.size() == kit.get("robots", []).size()
		and is_equal_approx(GameState.get_currency("parts").to_float(), parts + float(kit.get("parts", 0))),
		"the first Ochre checkpoint has its bench, arrival crew and the Parts balance plus one kit")


## Board the earned rocket, walk out for a load and check the actual scale
## sale. No stage flags, temporary grants or simulated cleanup counts.
static func _ochre_load() -> void:
	WalkOpening._check(Homeward.drive() >= 5 and Homeward.world_of(1) >= 0,
		"continue after the first earned Ochre landing")
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._wait(WalkOpening._input_on, 60.0)
	if Homeward.current_planet() == 0:
		await _fly(1, false, {})
		# Each planet has its own play clock. Start timing at touchdown.
		_started = Towns._now()
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and WalkOpening._ob.revealed, 45.0)
	WalkOpening._check(Homeward.current_planet() == 1 and WalkOpening._card() != "",
		"Ochre gives the returning player a goal")
	var mode := DevHooks.get_s("walk-opening-drive", "")
	if mode == "ochre-tidewell":
		WalkOpening._check(Homeward.leave_ready(1) and Homeward.unlocked(2), "Tidewell remains open after Continue")
		if not WalkOpening._fails.is_empty():
			return
		await _fly(2, false, {})
		_started = Towns._now()  # Tidewell has its own play clock.
		if not WalkOpening._fails.is_empty():
			return
		await WalkOpening._wait(func() -> bool: return WalkOpening._ob.revealed and WalkOpening._card() != "", 45.0)
		WalkOpening._check(WalkOpening._ob.current().get("id") == "tw_pad" and WalkOpening._card() != "",
			"Tidewell introduces the landing pad cleanup")
		print("%s Tidewell arrival | %s | %s" % [TAG, WalkOpening._card(), WalkOpening._card(true)])
		_save("tidewell_arrival")
		return
	if mode == "ochre-exit":
		# Keep cleaning alongside the crews. Check the map and the flight
		# director independently before saving for the next planet.
		var sm := WalkOpening._so.sites.sm
		var needed := Homeward.leave_pct(1)
		WalkOpening._check(needed > 0 and sm.planet_id == "ochre", "Ochre has a departure threshold")
		if sm.planet_fraction() < needed:
			WalkOpening._check(not Homeward.unlocked(2), "Tidewell stays locked before the first departure")
			await Towns._clean_until(func() -> bool: return sm.planet_fraction() >= needed, "Ochre departure")
		await WalkOpening._wait(func() -> bool: return WalkOpening._card() != "" and WalkOpening._ob.current().get("id") != "ochre_exit", 30.0)
		WalkOpening._check(Homeward.leave_ready(1) and Homeward.unlocked(2), "the live survey opens Tidewell")
		WalkOpening._check(WalkOpening._card() != "" and WalkOpening._ob.current().get("id") != "ochre_exit", "the card advances past cleanup")
		var task := WalkOpening._ob.current()
		WalkOpening._check(WalkOpening._card().contains(Homeward.planet_name(2)), "the objective names Tidewell")
		var target := WalkOpening._ob.step_target(task)
		WalkOpening._check(target.get("to") == "place" and target.get("pos") is Vector3, "the next stop is marked in the world")
		print("%s Ochre departure | %s | %s" % [TAG, WalkOpening._card(), WalkOpening._card(true)])
		_save("ochre_exit")
		return
	if mode.begins_with("ochre-"):
		var order := int(DevHooks.get_f("walk-yard-order", -1))
		WalkOpening._check(order >= 2 and WalkOpening._ob.plan_site(order) > 0, "a valid Ochre destination was requested")
		if not WalkOpening._fails.is_empty():
			return
		match mode:
			"ochre-fly":
				await _yard_flight(order)
			"ochre-clean":
				await _clean_yard(order)
			"ochre-wake":
				await _restart_yard(order)
			"ochre-crew":
				await Towns.staff_woken_yard(order)
				_save("ochre_%d_crew" % order)
			_:
				WalkOpening._check(false, "unknown Ochre walkthrough mode " + mode)
		return
	match mode:
		"panels":
			await _clean_yard(5)
			return
		"mirrors":
			await _yard_flight(5)
			return
		"wind":
			await _restart_yard(4)
			return
		"crew":
			await Towns.staff_woken_yard(4)
			_save("cut_crew")
			return
		"pump":
			await _clean_yard(4)
			return
		"cut":
			await _yard_flight(4)
			return
		"spring", "wheel":
			await _yard_flight(3 if mode == "spring" else 2)
			return
		"restart", "dome":
			await _restart_yard(3 if mode == "dome" else 2)
			return
		"bucket", "terraces":
			await _clean_yard(3 if mode == "terraces" else 2)
			return
		"depot":
			await _depot()
			return
	print("%s Ochre before load | %s | %s" % [TAG, WalkOpening._card(), WalkOpening._card(true)])
	if not WalkOpening._fails.is_empty():
		return
	# The earned Baler travels with Lumi. A loose-load dump is disabled.
	var sales := int(GameState.stats.get("cubes_cashed", 0))
	var start := GameState.get_currency("cubes").to_float()
	await WalkOpening._make_and_sell_bale()
	await WalkOpening._secs(2.0)
	var gain := GameState.get_currency("cubes").to_float() - start
	WalkOpening._check(int(GameState.stats.get("cubes_cashed", 0)) > sales
		and gain > 0, "Lumi earned %s at the Ochre scale" % Currencies.local_amount(gain))
	print("%s Ochre after load | %s | %s" % [TAG, WalkOpening._card(), WalkOpening._card(true)])
	_save("ochre_load")


## A chart is earned at 15%. Check the actual drive goal and price before
## letting the keyboard driver attempt a purchase on the destination map.
static func _drive_goal_ready(dest: int) -> bool:
	var goal := WalkOpening._ob.current()
	var tier := int(Homeward.planet_def(dest).get("nav", 0))
	var offer := Homeward.next_drive()
	return Homeward.discovered(dest) and Homeward.charted(dest, Homeward.pct_list()) \
		and Homeward.drive() < tier and int(offer.get("tier", -1)) == tier \
		and goal.get("key") == "drive_tier" and int(goal.get("target", -1)) == tier \
		and Homeward.cost_ok(offer.cost)


## Read the departure slot again after the new planet has autosaved.
## Crew may finish tiles while Lumi boards, so only count regressions fail.
static func _check_departure_slot(slot: int, planet: String, counts: Vector2i, awake: Array[int], roster: Array) -> void:
	SaveManager.finish_write()
	var orbit: Dictionary = SaveManager.read_save(SaveManager.slot_path(slot)).get("orbit", {})
	var pct: Array = orbit.get("crew_regions", {}).get("pct", [])
	WalkOpening._check(SaveManager.slot != slot and orbit.get("planet_id") == planet
		and pct.size() == 2 and int(pct[1]) == counts.y and int(pct[0]) >= counts.x,
		"%s kept at least %d/%d cleared tiles in its own slot" % [planet, counts.x, counts.y])
	for site: int in awake:
		if not orbit.get("hub_plan", {}).get(str(site), {}).get("woken", false):
			WalkOpening._check(false, "%s lost repaired base %d after flight" % [planet, site])
			return
	WalkOpening._check(true, "%s kept %d repaired bases" % [planet, awake.size()])
	var saved: Array = _assembly({}, orbit.get("robots", {}).get("robots", [])).roster
	WalkOpening._check(saved.slice(0, roster.size()) == roster,
		"%s kept all %d workers with their names, jobs, tiers and home bases" % [planet, roster.size()])


static func _outer_landing(mode: String) -> void:
	var dest := 3 if mode in ["tidewell-rime", "rime-pad"] else 4
	var intro := "rime_camp" if dest == 3 else "anvil_gate"
	var planet := Homeward.planet_name(dest)
	var resume := mode.ends_with("-pad")
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and WalkOpening._ob.revealed, 45.0)
	if not resume:
		WalkOpening._check(Homeward.current_planet() == dest - 1 and Homeward.leave_ready(dest - 1)
			and (Homeward.unlocked(dest) or _drive_goal_ready(dest)), "Continue keeps the route open to " + planet)
		if not WalkOpening._fails.is_empty():
			return
		var sm := WalkOpening._so.sites.sm
		var origin := sm.planet_id
		var slot := SaveManager.slot
		var counts := sm.planet_counts()
		var awake: Array[int] = []
		for entry: Dictionary in HubPlan.entries(origin):
			var site := int(entry.site)
			if HubPlan.woken(site):
				awake.append(site)
		var roster: Array = _assembly({}, WalkOpening._so.crews.crew.units).roster
		await _fly(dest, false, {})
		_started = Towns._now()
		if not WalkOpening._fails.is_empty():
			return
		_check_departure_slot(slot, origin, counts, awake, roster)
		await WalkOpening._wait(func() -> bool: return WalkOpening._ob.revealed and WalkOpening._card() != "", 45.0)
	WalkOpening._check(Homeward.current_planet() == dest and WalkOpening._ob.current().get("id") == intro
		and WalkOpening._card() != "", planet + " introduces the three marked hexes")
	if not WalkOpening._fails.is_empty():
		return
	if resume:
		await _depot(intro)
	_save(WalkOpening._so.sites.sm.planet_id + ("_pad" if resume else "_arrival"))


## After the main harbour repairs, follow the real cleanup markers one percent at
## a time. Save between legs so a late navigation fault can be replayed.
static func _survey_exit(source: int) -> void:
	var dest := source + 1
	var planet := "rime" if source == 3 else "tidewell"
	var here := Homeward.planet_name(source)
	var next_name := Homeward.planet_name(dest)
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and WalkOpening._ob.revealed, 45.0)
	var sm := WalkOpening._so.sites.sm
	var gate := Homeward.leave_pct(source)
	var final := roundi(gate * 100.0)
	var stop := int(DevHooks.get_f("walk-opening-survey-to", final))
	WalkOpening._check(Homeward.current_planet() == source and sm.planet_id == planet
		and HubPlan.restored_main(planet) == HubPlan.main_total(planet) and gate > 0.0 and stop in range(1, final + 1),
		"Continue restores %s with every main base awake" % here)
	if not WalkOpening._fails.is_empty():
		return
	for percent in range(1, stop + 1):
		var target := percent / 100.0
		if sm.planet_fraction() >= target:
			continue
		WalkOpening._check(not Homeward.unlocked(dest), next_name + " is locked below the departure threshold")
		if not WalkOpening._fails.is_empty():
			return
		await Towns._clean_until(func() -> bool: return sm.planet_fraction() >= target, "%s %d%%" % [here, percent])
		if not WalkOpening._fails.is_empty():
			return
		_save("%s_clean_%02d" % [planet, percent])
	if stop < final:
		return
	await WalkOpening._wait(func() -> bool: return WalkOpening._ob.current().get("_onward") == dest or _drive_goal_ready(dest), 45.0)
	WalkOpening._check(Homeward.leave_ready(source) and (Homeward.unlocked(dest) or _drive_goal_ready(dest)), here + " charts a reachable route to " + next_name)
	WalkOpening._check(WalkOpening._card().contains(next_name), "the objective names " + next_name)
	var marker := WalkOpening._ob.step_target(WalkOpening._ob.current())
	WalkOpening._check(marker.get("to") == "place" and marker.get("pos") is Vector3, "the rocket has a marker")
	_save(planet + "_exit")


## tidewell-base starts after the Quay Pump and the first 25 clears.
static func _tidewell_base() -> void:
	var ob := WalkOpening._ob
	var sites := WalkOpening._so.sites
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and ob.revealed and sites.purpose.site == 1, 45.0)
	WalkOpening._check(Homeward.current_planet() == 2 and ob.current().get("id") == "tw_base3",
		"Continue keeps the Saltpan upgrade")
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._wait(func() -> bool: return ob.field_bench() is Vector3 or not FarYard.is_built(1, "bench"), 60.0)
	if ob.field_bench() is Vector3:
		WalkOpening._check(ob.step_target(ob.current()).get("pos") == ob.field_bench(), "the upgrade points to the field bench")
		var frame := sites.sm.prefab(1).global_transform * Transform3D(Basis(Vector3.UP, 0.3), Vector3.ZERO)
		print("%s approach in raft coordinates %s to %s" % [TAG, frame.affine_inverse() * WalkOpening._p.global_position, frame.affine_inverse() * (ob.field_bench() as Vector3)])
		# Approach the workbench along the open aisle west of the cabins.
		if (frame.affine_inverse() * WalkOpening._p.global_position).z < -10.0:
			await Towns._walk(frame * Vector3(-8.65, 0, -11.0), "the quay slipway", 0.7)
			await Towns._walk(frame * Vector3(-8.65, 0.75, 0.6), "the workshop aisle", 0.7)
			if not WalkOpening._fails.is_empty():
				return
	else:
		await Towns._open_rocket(1)
		var home := WalkTravel._fly_button(sites.picker, sites.site_name(0))
		WalkOpening._check(home != null and home.has_focus() and not home.disabled, "Home is the first choice")
		if not WalkOpening._fails.is_empty():
			return
		await WalkOpening._key_tap(KEY_ENTER)
		await Towns._landing(0)
		if not WalkOpening._fails.is_empty():
			return
	var hub := WalkOpening._w.get("hub") as Hub
	for level in range(hub.level + 1, 4):
		await WalkOpening._open_bench()
		WalkOpening._check(WalkOpening._sel(WalkOpening._ld()) == "hub_level", "the bench selects the base upgrade")
		if not WalkOpening._fails.is_empty():
			return
		await Towns._pay(hub.level_def(level)["cost"], "Saltpan Landing", WalkOpening._click_tag.bind("hub_level"))
		WalkOpening._check(hub.level == level, "Saltpan Landing level %d" % level)
		await WalkOpening._close_bench()
		if not WalkOpening._fails.is_empty():
			return
	await WalkOpening._wait(func() -> bool: return ob.current().get("id") == "hub_fly_3", 15.0)
	WalkOpening._check(ob.flight_destination(ob.current()) == sites.site_name(ob.plan_site(3)), "the next goal names Corran Rig")
	_save("tidewell_base3")


static func _tidewell_dredger() -> void:
	var ob := WalkOpening._ob
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and ob.revealed, 45.0)
	WalkOpening._check(Homeward.current_planet() == 2 and ob.current().get("id") == "tw_dredger",
		"Continue remembers the Dredger job")
	if not WalkOpening._fails.is_empty():
		return
	if not BotBay.built():
		await WalkOpening._open_bench()
		WalkOpening._check(WalkOpening._sel(WalkOpening._ld()) == "bot_bay", "the workbench selects the Bay")
		if not WalkOpening._fails.is_empty():
			return
		await WalkOpening._click_tag("bot_bay")
		await WalkOpening._close_bench()
		await WalkOpening._secs(1.0)
	var fleet := WalkOpening._w.get("fleet") as SphereFleet
	WalkOpening._check(BotBay.built() and fleet.can_build("dredger"), "the crew has space and funds for a Dredger")
	if not WalkOpening._fails.is_empty():
		return
	if not await load("res://tools/walk_opening_crew.gd")._buy_at_bay(fleet, "dredger"):
		return
	await WalkOpening._wait(func() -> bool: return ob.current().get("id") == "hub_fly_2", 15.0)
	var town := WalkOpening._so.sites.site_name(ob.plan_site(2))
	WalkOpening._check(ob.current().get("id") == "hub_fly_2" and ob.flight_destination(ob.current()) == town,
		"the released Dredger opens the flight to " + town)
	_save("tidewell_dredger")


static func _tidewell_pad() -> void:
	var ob := WalkOpening._ob
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and ob.revealed, 45.0)
	WalkOpening._check(Homeward.current_planet() == 2 and ob.current().get("id") == "tw_pad",
		"Continue opens on Tidewell with the pad cleanup")
	if not WalkOpening._fails.is_empty():
		return
	await _depot("tw_pad")
	if not WalkOpening._fails.is_empty():
		return
	var sold := int(GameState.stats.get("cubes_cashed", 0))
	var balance := GameState.get_currency("cubes").to_float()
	if sold < 3:
		WalkOpening._check(ob.current().get("id") == "tw_salt", "the harbour explains Salt")
	for i in range(sold, 3):
		if int(GameState.stats.get("cubes_cashed", 0)) >= 3 or not WalkOpening._fails.is_empty():
			break
		await WalkOpening._make_and_sell_bale()
	await WalkOpening._wait(func() -> bool: return ob.current().get("id") == "tw_dredger", 15.0)
	WalkOpening._check(int(GameState.stats.get("cubes_cashed", 0)) >= 3 and ob.current().get("id") == "tw_dredger",
		"three deliveries lead to the Dredger")
	if sold < 3:
		WalkOpening._check(GameState.get_currency("cubes").to_float() > balance, "the scale paid Salt")
	print("%s Tidewell | %s | %s" % [TAG, WalkOpening._card(), WalkOpening._card(true)])
	_save("tidewell_salt")


static func _depot(step_id := "ochre_depot") -> void:
	var field := WalkOpening._w.get("field") as SphereField
	var pilot := WalkOpening._p
	var goal := WalkOpening._ob
	var start := Towns._now()
	var last := -1
	var retry := 0
	WalkOpening._skip.clear()
	while Towns._now() - start < 600 and WalkOpening._fails.is_empty():
		var count := int(GameState.stats.get("hexes_cleaned", 0))
		if count != last:
			print("%s depot %.1fs | %d clean | target %d | %s" % [TAG, Towns._now() - start, count, goal.target_hex, WalkOpening._card()])
			last = count
			retry = 0
		if count >= 3:
			break
		if WalkOpening._answered or pilot.compartment.fill >= pilot.capacity() * 0.9:
			await WalkOpening._tap("cube")
			await WalkOpening._secs(2.0)
			continue
		var piece := WalkOpening._liftable(field, goal.target_hex)
		if piece < 0:
			retry += 1
			WalkOpening._skip.clear()
			if retry > 10:
				break
			await WalkOpening._secs(1.0)
			continue
		await WalkOpening._scoop_piece(field, piece)
	await WalkOpening._secs(4.0)
	WalkOpening._check(last >= 3 and goal.current().get("id", "") != step_id and WalkOpening._card() != "",
		"the depot opens a new goal after three clears")
	print("%s after depot | %s | %s" % [TAG, WalkOpening._card(), WalkOpening._card(true)])
	if goal.current().get("id", "") == "tower":  # WREN is silent here until the mast stands
		await WalkOpening._tower()
	if step_id == "ochre_depot":
		_save("depot")


static func _yard_flight(order: int) -> void:
	var ob := WalkOpening._ob
	var target := ob.plan_site(order)
	var sites := WalkOpening._so.sites
	var town := sites.site_name(target)
	var survey: bool = Objectives.offers_survey_flight(ob.current())
	if survey:
		WalkOpening._check(Objectives.step_why(ob.current()).contains(town), "the survey keeps " + town + " in view")
	WalkOpening._check(ob.flight_destination(ob.current()) == town and (survey or ob.progress()[1] == town),
		"the flight suggestion names " + town + " at tier " + str(GameState.flags.get("rocket_tier", 1)))
	if not WalkOpening._fails.is_empty():
		return
	await Towns._open_rocket(sites.rocket_site())
	var button := WalkTravel._fly_button(sites.picker, town)
	WalkOpening._check(button != null and not button.disabled and button.has_focus(), "confirm flies to " + town)
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._key_tap(KEY_ENTER)
	await Towns._landing(target)
	var expected := "visit_%d" % target if survey else "hub_wake_%d" % order
	await WalkOpening._wait(func() -> bool: return ob.current().get("id") == expected, 10.0)
	WalkOpening._check(ob.current().get("id") == expected and sites.purpose.site == target,
		"the landing gives a local repair goal at " + town)
	var yard := FarYard.of(WalkOpening._w)
	var landed := Towns._now()
	var landed_ms := Time.get_ticks_msec()
	await WalkOpening._wait(func() -> bool: return yard.spot_point(target, FarYard.BIN) is Vector3, 180.0)
	WalkOpening._check(yard.bin_waits(target), "nothing stands yet and the bin's spot is marked after %.1f game seconds (%d ms elapsed)"
		% [Towns._now() - landed, Time.get_ticks_msec() - landed_ms])
	print("%s %s | %s | %s" % [TAG, town, WalkOpening._card(), WalkOpening._card(true)])
	if sites.sm.planet_id in ["tidewell", "rime", "anvil"]:
		_save("%s_%d_arrival" % [sites.sm.planet_id, order])
		return
	_save({2: "wheel", 3: "spring", 4: "cut", 5: "mirrors"}.get(order, "ochre_%d_arrival" % order))
	if WalkOpening._fails.is_empty() and DevHooks.has("walk-wheel-clean"):
		await _clean_yard(order)


static func _clean_yard(order: int) -> void:
	var sites := WalkOpening._so.sites
	var target := WalkOpening._ob.plan_site(order)
	var town := sites.site_name(target)
	WalkOpening._check(sites.purpose.site == target, "Lumi is at " + town)
	if WalkOpening._fails.is_empty():
		await _yard_bin(target)
		var step := sites.purpose.current_step(target)
		var count := int(step.get("need", 0))
		WalkOpening._check(step.get("do") == "clean" and count > 0, town + " asks for local cleanup")
		await Towns._clean_until(func() -> bool: return sites.purpose.cleaned_here(target) >= count, town)
		await WalkOpening._secs(3.0)
		print("%s %s clean | %s | %s" % [TAG, town, WalkOpening._card(), WalkOpening._card(true)])
		if sites.sm.planet_id in ["tidewell", "rime", "anvil"]:
			_save("%s_%d_clean" % [sites.sm.planet_id, order])
			return
		_save({2: "wheel_clean", 3: "spring_clean", 4: "cut_clean", 5: "mirrors_clean"}.get(order, "ochre_%d_clean" % order))


## Build the yard's trash bin on its marked spot, if it isn't there yet.
static func _yard_bin(site: int) -> void:
	var yard := FarYard.of(WalkOpening._w)
	await WalkOpening._wait(func() -> bool: return yard.spot_point(site, FarYard.BIN) is Vector3, 180.0)
	if FarYard.is_built(site, FarYard.BIN):
		return
	await Towns._walk(yard.spot_point(site, FarYard.BIN), "bin spot")
	await WalkOpening._tap("interact")
	await WalkOpening._secs(1.0)
	WalkOpening._check(yard.depot(site) != null, "E builds the trash bin")


## --walk-opening-drive=restart from the six-block save. Pay both
## local bills with the same interaction and debit checks as Verdance.
static func _restart_yard(order: int) -> void:
	var hp := WalkOpening._so.sites.purpose
	var site := WalkOpening._ob.plan_site(order)
	var landmark := HubPlan.landmark_name(hp.planet, site)
	var yard := FarYard.of(WalkOpening._w)
	WalkOpening._check(hp.site == site, "continue at " + landmark)
	if not WalkOpening._fails.is_empty():
		return
	await _yard_bin(site)
	if hp.current_step(site).get("do") == "build" and not FarYard.is_built(site, "bench"):
		var at: Variant = yard.spot_point(site, "bench")
		WalkOpening._check(at is Vector3 and hp.current_step(site).get("id") == "bench", "the card points to a buildable workbench")
		if not WalkOpening._fails.is_empty():
			return
		await Towns._walk(at, "workbench")
		await Towns._pay(FarYard.cost(hp.planet, "bench"), "workbench")
		WalkOpening._check(FarYard.is_built(site, "bench"), "built the local bench")
	WalkOpening._check(hp.can_wake(site), landmark + " is ready to restart")
	if not WalkOpening._fails.is_empty():
		return
	var bill := HubPlan.wake_cost(hp.planet)
	# Later stacks can cost more than six blocks yield. Keep playing before
	# approaching the console so a short wallet cannot masquerade as a lost debit.
	if not GameState.can_afford_all(bill):
		await Towns._clean_until(func() -> bool: return GameState.can_afford_all(bill), "saving for " + landmark, true)
		if not WalkOpening._fails.is_empty():
			return
	# A gantry can be behind solid machinery. Stop when the named
	# interaction is offered, even if the walker cannot reach its foot.
	var target: Vector3 = hp.landmark(site)["pos"]
	var at_console := func() -> bool:
		return (hp.site == site and WalkOpening._input_on()
			and WalkOpening._p.global_position.distance_to(target) <= HubPurpose.LANDMARK_REACH_M
			and WalkOpening._shown_prompt().contains(landmark))
	await WalkOpening._walk_to(func() -> Vector3: return target, at_console, landmark, 4.8, 150.0)
	if not WalkOpening._fails.is_empty():
		return
	var parts := GameState.get_currency("parts").to_float()
	await Towns._pay(bill, landmark)
	var gift := float(HubPlan.entry(hp.planet, site).get("gift", {}).get("parts", 0))
	if gift > 0.0:
		var net := GameState.get_currency("parts").to_float() - parts
		WalkOpening._check(net >= gift - float(bill.get("parts", 0)), "%s paid the promised %d Parts after repair costs" % [landmark, gift])
	await WalkOpening._secs(6.0)
	WalkOpening._check(HubPlan.woken(site), landmark + " is awake")
	print("%s %s restarted | %s | %s" % [TAG, landmark, WalkOpening._card(), WalkOpening._card(true)])
	if hp.planet in ["tidewell", "rime", "anvil"]:
		WalkOpening._check(WalkOpening._card() != "" and WalkOpening._ob.current().get("id") != "hub_wake_%d" % order, "repair advances to a new task")
		_save("%s_%d_restarted" % [hp.planet, order])
		return
	_save({2: "wheel_restarted", 3: "dome_restarted", 4: "pump_restarted"}.get(order, "ochre_%d_restarted" % order))
