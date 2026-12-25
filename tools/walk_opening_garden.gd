extends RefCounted
## Continue a copy of the save made by --walk-opening-full --walk-opening-crew:
## --orbit --no-intro --walk-opening --walk-opening-full --walk-opening-garden --save-dir=...
## Add --walk-opening-garden-tools on a second copy of the same pre-Workshop save
## to buy Scoop Size II and Chest Size IV before the bridge and compare both banks.
## --walk-opening-gantry continues a copy of the Windpump save through the
## rocket, attempted climb to orbit, hard landing and repair at the crane.
## On the way it presses E at the wreck: no flight list until the repair.
## No staging. The ordinary autosaves can also resume at a later checkpoint.
## Play clock deltas include time working alongside the crew, excluding loads and menus.

const LaunchJobs = preload("res://story/launch_jobs.gd")
const Rusher := preload("res://tools/rusher.gd")
const TAG := "[opening-garden]"
static var _last_t: float
static var _home_sales := 0
static var _local_sales := 0
static var _site := -1
static var _local_cell := -1
static var _town: String


static func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


static func _mark(label: String) -> void:
	var bf := Bellford.inst
	var fleet := WalkOpening._w.get("fleet") as SphereFleet
	var t := _now()
	var clean := WalkOpening._so.sites.sm.planet_counts()
	print("%s %s +%.1f game s (%.1f min total) | %d cubes, %d Parts | west %d east %d | home sales %d | %s clean %d robots %d sales %d | card %s | planet %d/%d" % [
		TAG, label, t - _last_t, t / 60.0, WalkOpening._wallet("cubes"), WalkOpening._wallet("parts"),
		bf.totals.west.x if bf else 0, bf.totals.east.x if bf else 0, _home_sales, _town, WalkOpening._so.sites.purpose.cleaned_here(_site),
		fleet.crew.hub_robots(_local_cell).size(), _local_sales, WalkOpening._ob.current().get("id", ""), clean.x, clean.y])
	_last_t = t


static func run(order: int = 2, onward: Callable = Callable(), after_wake: bool = false) -> void:
	var fleet := WalkOpening._w.get("fleet") as SphereFleet
	var so := WalkOpening._so
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and WalkOpening._ob.revealed, 45.0)
	_site = WalkOpening._ob.plan_site(order)
	_town = HubPlan.hub_name(so.sites.purpose.planet, _site)
	var home_size := fleet.crew.hub_robots(fleet.crew.hub_cell).size()
	var fab := BotFabricator.of(WalkOpening._w) if DevHooks.has("walk-opening-fabricator") else null
	var produced := fab.built_count() if fab else 0
	WalkOpening._check(_site > 0 and WalkOpening._full and Bellford.active() and WalkOpening._input_on()
		and home_size >= 3 and home_size <= 4 + produced and HubPlan.woken(_site) == after_wake,
		"continued an earned Bellford crew %s the wake at %s" % ["after" if after_wake else "before", _town])
	if not WalkOpening._fails.is_empty():
		return
	_local_cell = int(so.globe.sites[_site]["cell"])
	_last_t = _now()
	_mark("Continue")
	var report := func(hub: int, value: float) -> void:
		if hub == fleet.crew.hub_cell:
			_home_sales += 1
		elif hub == _local_cell and value > 0.0:
			_local_sales += 1
			if _local_sales == 1:
				print("%s %s Haul Bug sold a load for %.2f cubes" % [TAG, _town, value])
	fleet.crew.hub_bale_cashed.connect(report)
	if onward.is_valid():
		await onward.call(fleet)
	elif order == 3:
		await _gantry(fleet)
	else:
		await _play(fleet)
	fleet.crew.hub_bale_cashed.disconnect(report)
	_mark("stop")
	if WalkOpening._fails.is_empty():
		WalkOpening._check(SaveManager.save_game(), "saved the paid crew and the wake at " + _town)


static var before_walk := Callable()  # tools/full_run.gd: what the player buys at home before the long walk


static func _play(fleet: SphereFleet) -> void:
	var hub := WalkOpening._w.get("hub") as Hub
	var compare := DevHooks.has("walk-opening-garden-tools")
	if compare and hub.level >= 2:
		WalkOpening._check(false, "the tool comparison needs a copy from before the Workshop purchase")
		return
	if hub.level < 2:
		if not await WalkOpening._on_step("base2"):
			WalkOpening._check(false, "the Workshop is the next purchase")
			return
		await WalkOpening._earn_parts(hub.level_def(2)["cost"])
		if not WalkOpening._fails.is_empty():
			return
		_mark("Workshop price earned")
		await WalkOpening._open_bench()
		await WalkOpening._click_tag("hub_level")
		WalkOpening._check(hub.level == 2, "the price button buys the Workshop")
		# Mixed blocks contain fridges. Buy both lift levels before crossing.
		await _improve({"lift_strength": 2, "scoop_speed": 2, "compartment_size": 3})
		if compare and WalkOpening._fails.is_empty():
			await _compare_tools(2, 4)
		await WalkOpening._close_bench()
		await WalkOpening._done("base2")
		_mark("Workshop and tools")
		if not WalkOpening._fails.is_empty():
			return
	if Bellford.crossing_due():
		await _banks()
		if not WalkOpening._fails.is_empty():
			return
	if WalkOpening._so.sites.purpose.site != _site:
		if not await WalkOpening._on_step("hub_fly_2"):
			WalkOpening._check(false, "the route leads out of Bellford")
			return
		if before_walk.is_valid():
			await before_walk.call()
			if not WalkOpening._fails.is_empty():
				return
		var trip := await WalkJourney.walk_there(WalkOpening._so, false)
		_mark("walk to Garden Row")
		WalkOpening._check(bool(trip.get("arrived", false)) and WalkJourney._fails.is_empty(),
			"Garden Row reached on foot without a staged chest, %s" % str(trip))
		if not WalkOpening._fails.is_empty():
			return
		await WalkOpening._done("hub_fly_2")
		await WalkOpening._secs(1.0)
	WalkOpening._check(fleet.here_hub() == _local_cell, "a new hire will belong to Garden Row")
	if WalkOpening._fails.is_empty():
		await _station(fleet)


static var _crossing: bool = false


static func _walk(at: Vector3, label: String, radius: float = 1.5) -> void:
	# The other bank of the Wend: over the bridge first, as the guide leads a player. Straight at it
	# he stands pushing into the river (east shore, 23 December).
	var here: Vector3 = WalkOpening._p.global_position
	if not _crossing and Bellford.active() and Bellford.bridge_fixed() and here.distance_to(at) < 500.0 and Bellford.on_east(here) != Bellford.on_east(at):
		_crossing = true
		await _cross("east" if Bellford.on_east(at) else "west")
		_crossing = false
	await WalkOpening._walk_to(func() -> Vector3: return at,
		func() -> bool: return WalkOpening._flat(at - WalkOpening._p.global_position).length() < radius,
		label, radius * 0.8, 150.0)
	await WalkOpening._secs(0.4)
	for again: int in 2:  # a fast arrival slides past the spot: step back to it, as a player does
		if WalkOpening._flat(at - WalkOpening._p.global_position).length() < radius or not WalkOpening._fails.is_empty():
			break
		await WalkOpening._walk_to(func() -> Vector3: return at,
			func() -> bool: return WalkOpening._flat(at - WalkOpening._p.global_position).length() < radius * 0.6,
			label, radius * 0.5, 30.0)
		await WalkOpening._secs(0.6)


## Same buttons and normal prices. Count actual debits so a sale made by a
## working Haul Bug between clicks cannot mask a wrong charge.
static func _compare_tools(scoop: int, chest: int) -> void:
	var plan := {"multi_lock": scoop, "compartment_size": chest}
	var price := 0
	for id: String in plan:
		var steps := int(plan[id]) - GameState.level_of(id)
		if steps <= 0 or not Economy.is_unlocked(id):
			WalkOpening._check(false, "the comparison needs an available upgrade to %s %d" % [id, plan[id]])
			return
		price += roundi(Economy.cost_for_n(id, steps).to_float())
	var parts := WalkOpening._wallet("parts")
	var cubes := WalkOpening._wallet("cubes")
	if cubes < price:
		WalkOpening._check(false, "the earned wallet has %d cubes, %d needed for both tools" % [cubes, price])
		return
	var ledger := {"balance": GameState.get_currency("cubes").to_float(), "spent": 0.0}
	var record := func(currency: String, balance: BigNum) -> void:
		if currency == "cubes":
			ledger.spent += maxf(0.0, ledger.balance - balance.to_float())
			ledger.balance = balance.to_float()
	EventBus.currency_changed.connect(record)
	await _improve(plan)
	EventBus.currency_changed.disconnect(record)
	WalkOpening._check(GameState.level_of("multi_lock") == scoop and GameState.level_of("compartment_size") == chest
		and is_equal_approx(ledger.spent, float(price)) and WalkOpening._wallet("parts") >= parts,
		"Scoop Size %d and Chest Size %d cost %.0f/%d cubes from %d, kept %d Parts" % [scoop, chest, ledger.spent, price, cubes, parts])


static func _improve(plan: Dictionary, reserve: float = 0.0) -> void:
	for id: String in plan:
		var goal := mini(Economy.upgrade_max(id), int(plan[id]))
		while GameState.level_of(id) < goal and WalkOpening._fails.is_empty():
			var before := GameState.level_of(id)
			if WalkOpening._wallet("cubes") < reserve + Economy.upgrade_cost(id).to_float():
				break
			# The price button filters double clicks in real milliseconds.
			var panel := WalkOpening._ld()
			while panel != null and panel._did_id == id and Time.get_ticks_msec() - panel._did_ms < ListDetail.REACT_MS:
				await WalkOpening._tree.process_frame
			await WalkOpening._click_tag(id)
			WalkOpening._check(GameState.level_of(id) == before + 1, "bought %s %d" % [id, before + 1])


## The crossing can leave a full queue of bales. Hire another home hauler
## before pricing Garden Row because the next robot costs more planet-wide.
static func _return_shop() -> void:
	var planet := WalkOpening._so.sites.purpose.planet
	var fleet := WalkOpening._w.get("fleet") as SphereFleet
	await _walk(WalkOpening._w.call("bench_pos"), "the Workshop after crossing back", 4.0)
	if fleet.crew_size("haul") == 1 and fleet.can_build("haulbug"):
		var cubes := fleet.build_cost("haulbug").to_float()
		var parts := fleet.build_parts("haulbug").to_float()
		var waiting := fleet.crew.bales_waiting(fleet.crew.hub_cell)
		await WalkOpening._open_bay()
		await WalkOpening._click_tag("build_haulbug")
		await WalkOpening._collect_order("haulbug")
		await WalkOpening._close_bay()
		WalkOpening._check(fleet.here_hub() == fleet.crew.hub_cell and fleet.crew_size("haul") == 2,
			"second home hauler bought for %.0f cubes and %.0f Parts, %d bales waiting" % [cubes, parts, waiting])
		_mark("second home Haul Bug")
	var reserve := float(HubPlan.wake_cost(planet).get("cubes", 0))
	for id: String in ["bench", "bot_bay"]:
		reserve += float(FarYard.cost(planet, id).get("cubes", 0))
	for model: String in ["scoopie", "haulbug"]:
		reserve += fleet.build_cost(model).to_float()
	if WalkOpening._wallet("cubes") <= reserve or GameState.level_of("multi_lock") >= 3:
		return
	await WalkOpening._open_bench()
	await _improve({"multi_lock": 3, "scoop_speed": 5, "compartment_size": 6, "scoop_width": 3, "tread_speed": 2}, reserve)
	await WalkOpening._close_bench()
	WalkOpening._check(WalkOpening._wallet("cubes") >= reserve, "kept %.0f cubes for Garden Row" % reserve)
	_mark("second Workshop visit")


static func _banks() -> void:
	var bf := Bellford.inst
	if not Bellford.bridge_fixed():
		await WalkOpening._earn_parts(bf.cost())
		if not WalkOpening._fails.is_empty():
			return
		_mark("bridge price earned")
		await _clean_until(func() -> bool: return Bellford.share("west") >= bf.west_needed(), "bridge approach")
		if not WalkOpening._fails.is_empty():
			return
		await _walk(Bellford.repair_spot(), "the west bridge controls")
		await WalkOpening._tap("interact")
		await WalkOpening._secs(3.0)
		WalkOpening._check(Bellford.bridge_fixed(), "E repairs the Wend Bridge with earned Parts")
		_mark("repaired bridge")
		if not Bellford.bridge_fixed():
			return
	if Bellford.share("east") < bf.bank_goal():
		await _cross("east")
		await _clean_until(func() -> bool: return Bellford.share("east") >= bf.bank_goal(), "east bank")
		if not WalkOpening._fails.is_empty():
			return
	if Bellford.on_east(WalkOpening._p.global_position):
		await _cross("west")
	if Bellford.crossing_due() and GameState.level_of("multi_lock") < 3:
		var before: int = bf.totals.west.x
		await _clean_until(func() -> bool: return bf.totals.west.x > before, "west after crossing")
		if not WalkOpening._fails.is_empty():
			return
		await _return_shop()
	await _clean_until(func() -> bool: return not Bellford.crossing_due(), "west bank")
	if not Bellford.crossing_due():
		_mark("both banks")


static func _cross(bank: String) -> void:
	var p := WalkOpening._p
	# The marker moves as he walks. Follow it live, as a player does: one old point past the far ramp
	# led him down beside the deck and into the bank (24 December).
	var marker := func() -> Vector3:
		var guide := Bellford.inst.crossing_target({"bank": bank}, p.global_position)
		return guide.pos if guide.to == "place" else p.global_position
	var over := func() -> bool:
		return Bellford.on_east(p.global_position) == (bank == "east") and not Bellford.deck_at(p.global_position) \
			and Bellford.inst.crossing_target({"bank": bank}, p.global_position).to != "place"
	await WalkOpening._walk_to(marker, over, "bridge toward the " + bank + " bank", 0.0, 240.0)
	WalkOpening._check(Bellford.on_east(p.global_position) == (bank == "east") and not Bellford.deck_at(p.global_position),
		"the guide led Lumi clear of the deck on the %s bank" % bank)


## Clear marked blocks and leave pressed bales for the hauler. When a bot
## beats Lumi to a target, wait for the objective to mark its next block.
static func _clean_until(done: Callable, label: String, deliver_local: bool = false) -> void:
	var f := WalkOpening._w.get("field") as SphereField
	var p := WalkOpening._p
	var hp := WalkOpening._so.sites.purpose
	var local := hp.site
	var bank := "east" if Bellford.on_east(p.global_position) else "west"
	var start := _now()
	var deadline := WalkOpening._gt() + 2400.0
	var bales := int(GameState.stats.get("cubes_made", 0))
	var sales := _home_sales
	var last_progress := start
	var last_delivery := start
	var longest := 0.0
	var last_count := -1
	var compare := local > 0 or (DevHooks.has("walk-opening-garden-tools") or DevHooks.has("walk-opening-assist"))
	var last_target := -1
	var bites := int(GameState.stats.get("junk_scooped", 0))
	var next_log := start + 60.0
	var zero := 0
	# The opening crew can hire a driver before this script's run() installs
	# the town sale listener. Count deliveries while Lumi finishes block ten.
	var home_crew: SphereCrew = (WalkOpening._w.get("fleet") as SphereFleet).crew if _site < 0 else null
	var receipt := func(hub: int, value: float) -> void:
		if hub == home_crew.hub_cell and value > 0.0:
			_home_sales += 1
	if home_crew:
		home_crew.hub_bale_cashed.connect(receipt)
	WalkOpening._skip.clear()
	while WalkOpening._gt() < deadline and WalkOpening._fails.is_empty():
		var h := WalkOpening._ob.target_hex
		var count: int = hp.cleaned_here(local) if local > 0 else Bellford.inst.totals[bank].x
		longest = maxf(longest, _now() - last_progress)
		if count != last_count:
			if compare and last_count >= 0:
				# The outline may already have moved on. Report the block Lumi
				# was working on, even if a robot finished a different one.
				var target := "no target"
				if last_target >= 0:
					target = "target %d, %.3f junk left" % [last_target, 1.0 - f.removed_fraction(last_target)]
				print("%s %s %d clean at %.1f s (%.1f since last), %d scoops, %d bales, %d home sales, %s" % [
					TAG, label, count, _now() - start, _now() - last_progress,
					int(GameState.stats.get("junk_scooped", 0)) - bites,
					int(GameState.stats.get("cubes_made", 0)) - bales, _home_sales - sales, target])
			last_progress = _now()
			last_count = count
		last_target = h
		if not WalkOpening._answered and done.call():
			break
		if _now() >= next_log:
			print("%s %s %.1f s in | target %d, %d local clears, %.1f s since last, %d Parts, %d home sales, %d bales pressed" % [
				TAG, label, _now() - start, h, count, _now() - last_progress, WalkOpening._wallet("parts"), _home_sales - sales,
				int(GameState.stats.get("cubes_made", 0)) - bales])
			if local > 0 and h >= 0:
				print("%s block %d has %.1f of %.1f junk left, %d scoops since cleanup began" % [
					TAG, h, f.hex_left[h], f.hex_total[h], int(GameState.stats.get("junk_scooped", 0)) - bites])
				var partial := PackedStringArray()
				for cell: int in hp.sm.regions[local]:
					if f.hex_left[cell] > 0.0 and f.hex_left[cell] < f.hex_total[cell]:
						partial.append("%d %.1f/%.1f" % [cell, f.hex_left[cell], f.hex_total[cell]])
				print("%s partly cleared %d | %s" % [TAG, partial.size(), ", ".join(partial.slice(0, 12))])
			next_log += 60.0
		if _now() - maxf(last_progress, last_delivery) > 300.0:
			break
		# A fresh depot can have a scale but no crew. Follow the selling
		# prompt using the local pad, not the scale at the starting base.
		if deliver_local and not WalkOpening._answered:
			if p.prompt == "pick_up" and p.pickup_target():
				await WalkOpening._tap("interact")
				await WalkOpening._secs(0.4)
			if not p.carried.is_empty():
				var scale := FarYard.of(WalkOpening._w).depot(local)
				if not is_instance_valid(scale):
					WalkOpening._check(false, "the local scale is available for " + label)
					break
				var balance := WalkOpening._wallet("cubes")
				var before := scale.cashed
				await WalkOpening._walk_to(func() -> Vector3: return scale.global_position,
					func() -> bool: return p.carried.is_empty() or scale.pad_contains(p.global_position),
					"the local scale", 0.0, 150.0)
				await WalkOpening._wait(func() -> bool: return p.carried.is_empty(), 6.0)
				var sold := p.carried.is_empty() and scale.cashed > before
				WalkOpening._check(sold, "local sale, wallet %d to %d" % [balance, WalkOpening._wallet("cubes")])
				if sold:
					last_delivery = _now()
				continue
		if Pace.automatic_press() and not p.compartment.can_accept(p.capacity()):
			# Let the automatic hatch finish in real time, without a manual input.
			await WalkOpening._frames(3)
			continue
		# The visible prompt includes pieces in flight. After releasing
		# Scoop, send the actual press before walking toward another piece.
		# Otherwise the next movement can restart the tool and spoil it.
		if WalkOpening._answered or (not Pace.automatic_press() and p.compartment.fill >= p.capacity() * 0.9):
			await WalkOpening._tap("cube")
			await WalkOpening._secs(2.0)
			if WalkOpening._answered:
				WalkOpening._check(false, "the timed press did not eject a bale")
				break
			continue
		var pid := -1
		if h >= 0 and f.materialized[h] != 0:
			pid = WalkOpening._liftable(f, h)
			# Follow the actual outline even when it is more than 9 m away.
			# Divert only if the target has no reachable candidate this pass.
			if local > 0 and hp.planet != "verdance" and pid < 0:
				var nearby := WalkOpening._liftable(f, -1, true)
				if nearby >= 0 and f.piece_hex[nearby] in hp.sm.regions[local]:
					pid = nearby
		if pid < 0:
			if WalkOpening._ob.situation.contains("Too heavy") and GameState.level_of("lift_strength") < 2 \
					and WalkOpening._wallet("cubes") >= Economy.upgrade_cost("lift_strength").to_float():
				# The card says "Too heavy" and points to the bench: do what it says.
				print("%s %s: the card says '%s'" % [TAG, label, WalkOpening._ob.situation])
				await WalkOpening._open_bench()
				await _improve({"lift_strength": 2})
				await WalkOpening._close_bench()
				continue
			zero += 1
			if zero == 2 or zero % 8 == 0:
				var ob := WalkOpening._ob
				var step := ob.step_target(ob.current())
				var at := p.global_position
				# Inside a nearby outline Juno can point to a patch of litter
				# even when the distant beacon has folded away.
				var guide: Variant = ob.waypoint.shown_pos() if ob.waypoint and ob.waypoint.wants() else null
				var sweep: Variant = ob.guide_target() if h >= 0 and step.get("to") == "hex" else null
				print("%s %s no visible piece | target %d, step %s, marker %s, prompt '%s', at %s, bridge deck %s, Juno %s, skipped %d" % [
					TAG, label, h, str(step), str(guide), p.prompt, WalkOpening._yard(at), Bellford.deck_at(at),
					str(sweep), WalkOpening._skip.size()])
				if zero == 2 and ob.is_local_sweep(sweep) and at.distance_to(sweep) > 2.5 and not WalkOpening._across_water(sweep):
					await _walk(sweep, "follow Juno inside the outline", 2.0)
					continue
				# Head toward the displayed marker until another outline appears.
				# A river step with a fixed goal still walks to the dry bank.
				if h < 0 and step.get("pos") is Vector3:
					var goal: Vector3 = step["pos"]
					if goal.distance_to(at) > 2.5:
						await _walk(goal, "follow the cleanup marker", 2.0)
						continue
				elif h < 0 and step.get("to") == "hex" and guide is Vector3 and guide.distance_to(at) > 14.0:
					await _walk(guide, "follow Juno to the next block", 10.0)
					continue
			if zero % 4 == 0:
				# Look for a visible alternative before retrying stuck pieces.
				var near := WalkOpening._liftable(f, -1, true)
				WalkOpening._skip.clear()
				if near >= 0:
					await WalkOpening._scoop_piece(f, near)
					continue
			if h >= 0 and p.global_position.distance_to(f.hex_center(h)) > 14.0:
				await _walk(f.hex_center(h), "the next marked block", 10.0)
			else:
				await WalkOpening._secs(1.0)
			continue
		zero = 0
		await WalkOpening._scoop_piece(f, pid)
	if home_crew:
		home_crew.hub_bale_cashed.disconnect(receipt)
	longest = maxf(longest, _now() - last_progress)
	WalkOpening._check(done.call(), "%s after %.1f game s, longest %.1f s between local clears, %d bales pressed, %d home sales" % [
		label, _now() - start, longest, int(GameState.stats.get("cubes_made", 0)) - bales, _home_sales - sales])
	if _site >= 0:  # the first Bot Bay walk has no destination town yet
		_mark(label)


## hub_log is the away report, reset while Lumi is standing at the base.
## The individual Scoopie keeps the lifetime bale count even when watched.
static func _produced(crew: SphereCrew) -> bool:
	for robot: Dictionary in crew.hub_robots(_local_cell):
		if robot["role"] == "clean" and float(robot["log"].get("bales", 0.0)) > 0.0:
			return true
	return false


## Optional crews can be hired after the local story has finished.
static func staff_woken_yard(order: int) -> void:
	var so := WalkOpening._so
	var hp := so.sites.purpose
	var fleet := WalkOpening._w.get("fleet") as SphereFleet
	_site = WalkOpening._ob.plan_site(order)
	WalkOpening._check(_site > 0 and hp.site == _site and HubPlan.woken(_site), "continue at a restored base")
	if not WalkOpening._fails.is_empty():
		return
	_town = HubPlan.hub_name(hp.planet, _site)
	_local_cell = int(so.globe.sites[_site]["cell"])
	_local_sales = 0
	_last_t = _now()
	var yard := FarYard.of(WalkOpening._w)
	await WalkOpening._wait(func() -> bool: return yard.spot_point(_site, FarYard.BIN) is Vector3 and fleet.here_hub() == _local_cell, 180.0)
	var report := func(hub: int, value: float) -> void:
		if hub == _local_cell and value > 0.0:
			_local_sales += 1
	fleet.crew.hub_bale_cashed.connect(report)
	await _station(fleet, true)
	fleet.crew.hub_bale_cashed.disconnect(report)


static func _station(fleet: SphereFleet, optional := false) -> void:
	var hp := WalkOpening._so.sites.purpose
	var yard := FarYard.of(WalkOpening._w)
	if not FarYard.is_built(_site, FarYard.BIN):
		if not optional:
			WalkOpening._check(hp.current_step(_site).get("id") == FarYard.BIN, "the trash bin is the first job at " + _town)
		await _walk(yard.spot_point(_site, FarYard.BIN), "bin spot")
		await WalkOpening._tap("interact")
		await WalkOpening._secs(1.0)
		WalkOpening._check(FarYard.is_built(_site, FarYard.BIN) and yard.depot(_site) != null, "E builds the trash bin at %s, for free" % _town)
		_mark(FarYard.BIN)
	if not WalkOpening._fails.is_empty():
		return
	var next := hp.current_step(_site)
	if str(next.get("do")) == "clean" and int(next.get("need")) == 1:
		await _clean_until(func() -> bool: return hp.cleaned_here(_site) >= 1, _town + " first block")
	for id: String in ["bench", "bot_bay"]:
		if not WalkOpening._fails.is_empty():
			return
		if FarYard.is_built(_site, id):
			continue
		var price := FarYard.cost(hp.planet, id)
		await _save_for(price, id)
		if not WalkOpening._fails.is_empty():
			return
		if not optional:
			WalkOpening._check(hp.current_step(_site).get("id") == id, "%s is the indicated next machine" % id)
		WalkOpening._check(yard.spot_point(_site, id) is Vector3, "the " + id + " has a build spot")
		if not WalkOpening._fails.is_empty():
			return
		await _walk(yard.spot_point(_site, id), id)
		await _pay(price, id)
		await WalkOpening._secs(1.0)
		WalkOpening._check(FarYard.is_built(_site, id), "E builds %s at %s for %s" % [id, _town, str(price)])
		_mark(id)
	if not WalkOpening._fails.is_empty():
		return
	# The card offers whichever local robot the wallet covers. Take the driver first when only it does.
	if fleet.crew_size("clean") < 1 and fleet.crew_size("haul") < 1 \
			and WalkOpening._wallet("parts") < fleet.build_parts("scoopie").to_float() \
			and GameState.can_afford_all({"cubes": fleet.build_cost("haulbug").to_float(), "parts": fleet.build_parts("haulbug").to_float()}):
		await _hire(fleet, "haulbug", "haul")
	if not WalkOpening._fails.is_empty():
		return
	if fleet.crew_size("clean") < 1:
		await _hire_offered(fleet)
		if not WalkOpening._fails.is_empty():
			return
	if fleet.crew_size("clean") < 1 and not _enough(fleet, "scoopie"):
		await _hire(fleet, "scoopie", "clean")
	if WalkOpening._fails.is_empty() and fleet.crew_size("clean") < 1:  # the card's offer came first: that one, then a cleaner
		await _hire_offered(fleet)
		if WalkOpening._fails.is_empty() and not _enough(fleet, "scoopie"):
			await _hire(fleet, "scoopie", "clean")
	if not WalkOpening._fails.is_empty():
		return
	if fleet.crew_size("haul") < 1 and not _enough(fleet, "haulbug"):
		await _hire(fleet, "haulbug", "haul")
	if not WalkOpening._fails.is_empty():
		return
	# Observe independent cleaning and selling here. Sales by Bellford's
	# hauler, or by Lumi at the local scale, cannot satisfy this check.
	var start := _now()
	var crew := fleet.crew
	var pair := fleet.crew_size("clean") > 0 and fleet.crew_size("haul") > 0  # without both, nobody bales and sells alone here
	while _now() - start < 300.0 and pair and not Rusher.on():
		if _local_sales > 0 and _produced(crew):
			break
		await WalkOpening._secs(1.0)
	WalkOpening._check(Rusher.on() or not pair or _local_sales > 0 and _produced(crew),
		"the local Scoopie makes bales and the local Haul Bug sells independently within %.1f game s" % (_now() - start))
	_mark("automated delivery")
	if optional or not WalkOpening._fails.is_empty():
		return
	var landmark := HubPlan.landmark_name(hp.planet, _site)
	await _clean_until(func() -> bool: return hp.current_step(_site).get("do") != "clean", landmark + " blocks")
	if not WalkOpening._fails.is_empty():
		return
	if hp.current_step(_site).get("do") == "outposts":
		await _repair_outpost()
	WalkOpening._check(hp.can_wake(_site), "the next goal is to wake the " + landmark)
	if not WalkOpening._fails.is_empty():
		return
	var wake_price := HubPlan.wake_cost(hp.planet)
	await _save_for(wake_price, landmark)
	if not WalkOpening._fails.is_empty():
		return
	var at: Vector3 = hp.landmark(_site)["pos"]
	var from := WalkOpening._p.global_position
	var walk_start := _now()
	await _walk(at, landmark, 6.0)
	var gap := at.distance_to(WalkOpening._p.global_position)
	WalkOpening._check(gap <= HubPurpose.LANDMARK_REACH_M,
		"%s from %s, %.1f to %.1f m in %.1f game s by keyboard" % [
			landmark, WalkOpening._yard(from), at.distance_to(from), gap, _now() - walk_start])
	if not WalkOpening._fails.is_empty():
		return
	await _pay(wake_price, landmark)
	await Rusher.burst("the wake at " + _town)
	await WalkOpening._secs(1.0)
	WalkOpening._check(HubPlan.woken(_site), "E wakes the %s after a working local crew" % landmark)
	_mark(landmark)


## Short of Parts for a cleaner: any first robot does the base's job, so the player buys the one the goal
## card offers for what the wallet holds (at Fairground often the Skimmer).
static func _hire_offered(fleet: SphereFleet) -> void:
	if _offer_ready(fleet):
		var offer := BenchBots.local_hire_offer(fleet, WalkOpening._so.sites.purpose.planet)
		await _hire(fleet, str(offer.id), Fleet.crew_of_type(str(offer.id)))


static func _offer_ready(fleet: SphereFleet) -> bool:
	if not fleet.crew.hub_robots(_local_cell).is_empty():
		return false
	var offer := BenchBots.local_hire_offer(fleet, WalkOpening._so.sites.purpose.planet)
	return not offer.is_empty() and offer.id != "scoopie" and GameState.can_afford_all(offer.price)


## One robot here is all the goal asks. A rusher never waits for a second one it cannot pay, and nobody
## goes on saving for it once the card says "Wake" and the wallet covers that.
static func _enough(fleet: SphereFleet, model: String) -> bool:
	if fleet.crew.hub_robots(_local_cell).is_empty():
		return false
	var price := {"cubes": fleet.build_cost(model).to_float(), "parts": fleet.build_parts(model).to_float()}
	if Rusher.on() and not GameState.can_afford_all(price):
		return true
	var hp := WalkOpening._so.sites.purpose
	var wake := HubPlan.wake_cost(hp.planet)
	return hp.can_wake(_site) and GameState.can_afford_all(wake) and not LaunchJobs.spare(wake, price)


static func _hire(fleet: SphereFleet, model: String, role: String) -> void:
	var price := {"cubes": fleet.build_cost(model).to_float(), "parts": fleet.build_parts(model).to_float()}
	await _save_for(price, model, func() -> bool: return _enough(fleet, model) or _offer_ready(fleet))
	if not WalkOpening._fails.is_empty() or not GameState.can_afford_all(price):
		return
	var bay := BotBay.of(WalkOpening._w, str(_site))
	var before := fleet.crew_size(role)
	await WalkOpening._open_bay(_site)
	WalkOpening._check(bay != null and bay.is_open() and fleet.here_hub() == _local_cell, _town + " opens its own Bot Bay")
	if not WalkOpening._fails.is_empty():
		return
	if role == "haul" and before == 0:
		var summary := fleet.crew.hub_summary(_local_cell)
		var panel := WalkOpening._ld(_site)
		var note := str(summary.delivery).to_upper()
		var shown := panel._counter.text if panel and panel._counter.is_visible_in_tree() else ""
		# Loose bales have no ledger entry yet. Check the actual open
		# Bay, including when the previous yard already has a driver.
		if note != "":
			WalkOpening._check(note in shown, "%s driver preview: %s" % [_town, note])
		print("%s %s before hire | %d recorded, %d waiting, Bay '%s'" % [TAG, _town,
			fleet.crew.bales_waiting(_local_cell), summary.bales_waiting, shown.replace("\n", " / ")])
	var hires := []
	var record := func(cell: int, job: String) -> void: hires.append([cell, job])
	fleet.hired_at.connect(record)
	await _pay(price, model, WalkOpening._click_tag.bind("build_" + model, _site))
	await WalkOpening._collect_order(model, _site)
	fleet.hired_at.disconnect(record)
	WalkOpening._check(hires == [[_local_cell, role]], "the Bay reports the paid job at " + _town)
	await WalkOpening._close_bay(_site)
	WalkOpening._check(fleet.crew_size(role) == before + 1, "hired one local %s for %s" % [model, str(price)])
	_mark(model)


## `else_done`: also stop once this holds (the base can be woken without the second robot).
static func _save_for(price: Dictionary, label: String, else_done: Callable = Callable()) -> void:
	var done := func() -> bool: return GameState.can_afford_all(price) or (else_done.is_valid() and else_done.call())
	if not GameState.can_afford_all(price):
		print("%s saving for %s %s" % [TAG, label, str(price)])
		if DevHooks.has("walk-opening-route"):
			# A late upgrade can cost more than a yard has earned since the
			# last wake. Keep pressing for the active crew during that gap.
			await _clean_until(done, "saving for " + label)
		else:
			for i: int in 40:
				if done.call() or not WalkOpening._fails.is_empty():
					break
				await WalkOpening._secs(10.0)
			_mark("saving for " + label)
	WalkOpening._check(done.call(), "earned the price of %s" % label)


## The price must actually leave the wallet. Subtracting balances across an
## interaction can miss a debit when a crew sells during the same frames.
static func _pay(price: Dictionary, label: String, action: Callable = Callable()) -> void:
	var balances := {}
	var paid := {}
	for id: String in price:
		balances[id] = GameState.get_currency(id).to_float()
		paid[id] = 0.0
	var changed := func(id: String, amount: BigNum) -> void:
		if balances.has(id):
			paid[id] += maxf(0.0, float(balances[id]) - amount.to_float())
			balances[id] = amount.to_float()
	# The line can buy another worker during the same interaction. Its
	# receipt follows the wallet debits, even for a matching manual hire.
	var automatic := func(_model: String, bill: Dictionary) -> void:
		for id: String in paid:
			paid[id] -= float(bill.get(id, 0.0))
	EventBus.currency_changed.connect(changed)
	EventBus.fabricator_order_paid.connect(automatic)
	if action.is_valid():
		await action.call()
	elif Rusher.on():
		await Rusher.mash_use()
	else:
		var asked: String = WalkOpening._p.prompt
		await WalkOpening._tap("interact")
		await WalkOpening._secs(0.4)
		print("%s E for %s: prompt '%s' -> '%s', carrying %d, %.1f m/s" % [TAG, label, asked, WalkOpening._p.prompt, WalkOpening._p.carried.size(), WalkOpening._p.velocity.length()])
	await WalkOpening._secs(1.0)
	EventBus.fabricator_order_paid.disconnect(automatic)
	EventBus.currency_changed.disconnect(changed)
	for id: String in price:
		WalkOpening._check(is_equal_approx(float(paid[id]), float(price[id])),
			"%s paid %.0f of %.0f %s" % [label, paid[id], price[id], id])


static func _gantry(fleet: SphereFleet) -> void:
	var so := WalkOpening._so
	var sites := so.sites
	var launch := FarYard.rocket_base(sites.purpose.planet)
	var garden := int(so.globe.sites[launch]["cell"])
	WalkOpening._check(HubPlan.woken(launch) and GameState.flags.get("rocket_piece_repair", false)
		and fleet.crew.hub_robots(garden).size() >= 2 and not DevHooks.has("hop-skip"),
		"continued the working Windpump crew with the lift coil")
	if not WalkOpening._fails.is_empty():
		return
	if not Hub.rocket_built():
		await _build_rocket(launch)
		if not WalkOpening._fails.is_empty():
			return
	if not HubPlan.seen(_site):
		await _flight(launch, 3)
		if not WalkOpening._fails.is_empty():
			return
	var ship := sites.hop.parked()
	WalkOpening._check(sites.rocket_site() == _site and sites.purpose.site == _site and fleet.here_hub() == _local_cell
		and bool(GameState.flags.get("rocket_frame_bent", false)) and not HubHop.first_diversion(sites.purpose.planet, launch, _site)
		and ship != null and ship.condition == ShipModel.COND_WRECK, "Lumi and the damaged ship reached Gantry Works")
	if not WalkOpening._fails.is_empty():
		return
	await _stay_grounded()
	if not WalkOpening._fails.is_empty():
		return
	await _station(fleet)
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._wait(func() -> bool:
		var parked := sites.hop.parked()
		return parked != null and parked.condition == ShipModel.COND_PATCHED, 10.0)
	ship = sites.hop.parked()
	WalkOpening._check(GameState.flags.get("rocket_piece_plates", false) and not GameState.flags.get("rocket_frame_bent", false)
		and ship != null and ship.condition == ShipModel.COND_PATCHED and "plates" in ship.pieces,
		"the Gantry Crane fits the plates and fixes the frame on the pad")
	WalkOpening._check(WalkOpening._ob.current().get("id") == "tower2", "the next goal is to boost the signal tower")


## The wreck names its repair, and E opens no flight list.
static func _stay_grounded() -> void:
	if Rusher.on():
		return
	var sites := WalkOpening._so.sites
	await _board(_site)
	if not WalkOpening._fails.is_empty():
		return
	WalkOpening._check(OrbitSites.grounded() and not sites.picker.is_open, "E at the wreck opens no flight list")
	WalkOpening._check(WalkOpening._p.input.enabled, "Lumi keeps the controls")


static func _build_rocket(launch: int) -> void:
	var sites := WalkOpening._so.sites
	var yard := FarYard.of(WalkOpening._w)
	# Right after a slow start the base may not have noticed Lumi yet: the goal's beam still moves then.
	await WalkOpening._wait(func() -> bool: return sites.purpose.site == launch, 10.0)
	WalkOpening._check(await WalkOpening._on_step("shuttle") and sites.purpose.site == launch, "the rocket is next at Garden Row")
	if not WalkOpening._fails.is_empty():
		return
	var price: Dictionary = YardBuilds.def("shuttle").get("cost", {})
	await _save_for(price, "the rocket")
	var marker: Variant = yard.spot_point(launch, FarYard.ROCKET)
	var arrow: Variant = WalkOpening._ob.waypoint_target()
	WalkOpening._check(not price.is_empty() and marker is Vector3 and arrow is Vector3 and (marker as Vector3).distance_to(arrow) < 1.0,
		"the guide points to the paid rocket spot")
	if not WalkOpening._fails.is_empty():
		return
	await _walk(marker, "Garden Row launch pad", 2.0)
	await _pay(price, "rocket")
	var assembly := WalkOpening._ob.current()
	WalkOpening._check(assembly.has("_assembly") and float(assembly._assembly) < 1.0
		and Hub.rocket_built() and WalkOpening._ob.step_price().is_empty(),
		"the paid rocket shows assembly progress before boarding")
	await WalkOpening._secs(ShuttleBuild.BUILD_S + 2.0)
	WalkOpening._check(Hub.rocket_built() and sites.rocket_site() == launch and sites.rocket_spot.visible,
		"E raises the paid rocket at Garden Row")
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._done("shuttle")
	_mark("rocket built")


static func _open_rocket(launch: int) -> void:
	await _board(launch)
	if WalkOpening._fails.is_empty():
		WalkOpening._check(WalkOpening._so.sites.picker.is_open, "E at the ramp opens the rocket's destination list")


static func _board(launch: int) -> void:
	var sites := WalkOpening._so.sites
	var p := WalkOpening._p
	var pad := sites.sm.pad_xf(launch)
	var ia := WalkOpening._w.get("interactables") as Interactables
	for side: Vector3 in [Vector3(4.5, 0, 3), Vector3(-4.5, 0, 3), Vector3(4.5, 0, -3)]:
		if ia.prompt(p.global_position) == sites.rocket_prompt():
			break
		# Stop as soon as Use boards the ship. Approaching a marked
		# ramp from the far side can put the hull across the direct path.
		var target: Vector3 = pad * side
		await WalkOpening._walk_to(func() -> Vector3: return target,
			func() -> bool: return ia.prompt(p.global_position) == sites.rocket_prompt() \
				or WalkOpening._flat(target - p.global_position).length() < 1.5,
			"the rocket boarding ramp", 1.2, 150.0)
		await WalkOpening._secs(0.4)
	WalkOpening._check(ia.prompt(p.global_position) == sites.rocket_prompt(), "the rocket prompt is available beside the ship")
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._tap("interact")
	await WalkOpening._frames(8)


static func _flight(launch: int, order: int, survey := false) -> void:
	var sites := WalkOpening._so.sites
	var first := order == 3
	var id := "hub_fly_%d" % order
	if order <= 4:
		WalkOpening._check(await WalkOpening._on_step(id), "the next goal is to fly to " + _town)
	WalkOpening._check(HubHop.first_diversion(sites.purpose.planet, launch, _site) == first,
		"only the first orbital climb should trigger a diversion")
	if not WalkOpening._fails.is_empty():
		return
	await _open_rocket(launch)
	if not WalkOpening._fails.is_empty():
		return
	var button := WalkTravel._fly_button(sites.picker, _town)
	WalkOpening._check(sites.picker.is_open and button != null and not button.disabled, "E opens the list with a working Fly button for " + _town)
	if not WalkOpening._fails.is_empty():
		return
	if survey:
		var awake := 1 + HubPlan.woken_count("verdance")
		var total := HubPlan.entries("verdance").size()
		var label := TranslationServer.translate("Bases awake: %d of %d") % [awake, total]
		var map := WalkOpening._so.layers.survey.survey_progress()
		WalkOpening._check(sites.picker._planet_line.text.contains(label) and map.total == total,
			"the rocket and map include all %d towns, %d awake" % [total, awake])
	var mission := WalkOpening._ob.flight_destination(WalkOpening._ob.current())
	if (first or survey or mission == _town) and (WalkOpening._pad or WalkOpening._harvest_keys):
		# Clicking the row directly can hide a stale focus on Home.
		WalkOpening._check(button.has_focus(), "confirm selects " + _town)
		if not WalkOpening._fails.is_empty():
			return
		if WalkOpening._pad:
			await WalkOpening._tap_ui("ui_accept")
		else:
			await WalkOpening._key_tap(KEY_ENTER)
	else:
		await WalkOpening._click(button)
	await _landing(_site, first)
	if not WalkOpening._fails.is_empty():
		return
	if order <= 4:
		await WalkOpening._done(id)
	_mark("hard landing" if first else "touchdown")


## Local return flights share the launch and landing checks, without
## replaying the story goals for a town's first visit.
static func _landing(destination: int, first := false, bent := false) -> Dictionary:
	var so := WalkOpening._so
	var hop := so.sites.hop
	var p := WalkOpening._p
	WalkOpening._check(hop.flying and SaveManager.in_flight(), "clicking Fly starts the climb and protects the ground save")
	var hud := WalkOpening._w.get("hud") as CanvasLayer
	WalkOpening._check(hud != null and not hud.visible, "boarding clears the gameplay HUD")
	await WalkOpening._wait(func() -> bool: return not hop.flying, 150.0)
	await Rusher.burst("the landing")
	await WalkOpening._secs(1.0)
	# An earned Cradle transmission can start just after touchdown.
	# Let its translated lines finish before checking player control.
	await WalkOpening._wait(func() -> bool: return CradleAnswers.playing or (WalkOpening._input_on() and so.cam.target == p), 40.0)
	if CradleAnswers.playing:
		await WalkOpening._wait(func() -> bool: return not CradleAnswers.playing and WalkOpening._input_on(), 150.0)
		WalkOpening._check(Homeward.answered(), "the Cradle answered after touchdown")
	WalkOpening._check(not hop.flying and hop._divert == first and (Rusher.on() or not hop._skipped) and so.cam.target == p
		and p.visible and hud != null and hud.visible and WalkOpening._input_on(), "the full flight ends with Lumi back in control")
	if not WalkOpening._fails.is_empty():
		return {}
	SaveManager.finish_write()
	var checkpoint := SaveManager.read_save(SaveManager.slot_path())
	WalkOpening._check(int(checkpoint.get("orbit", {}).get("rocket_site", -1)) == destination
		and bool(checkpoint.get("flags", {}).get("rocket_frame_bent", false)) == (first or bent), "the landing saved the new pad and frame condition")
	return checkpoint


static func _repair_outpost() -> void:
	var ob := WalkOpening._ob
	var ops := WalkOpening._w.get("outposts") as Outposts
	await WalkOpening._wait(func() -> bool: return ob.current().has("_outpost"), 5.0)
	var marker: Variant = ob.current().get("_outpost", {}).get("pos")
	WalkOpening._check(ops != null and ops.hub_index == _site and marker is Vector3, "the guide names a ruined Gantry outpost")
	if not WalkOpening._fails.is_empty():
		return
	var k := -1
	for i: int in ops.items.size():
		if not is_instance_valid(ops.items[i]):
			continue
		var anchor: Node3D = ops.items[i].anchor if ops.items[i].anchor else ops.items[i]
		if ops.level_of(i) < 1 and anchor.global_position.distance_to(marker) < 0.5:
			k = i
			break
	WalkOpening._check(k >= 0, "the marked sign belongs to a ruined outpost")
	if k < 0:
		return
	var h := int(ops.spots[k]["hex"])
	print("%s outpost %d, hex %d at %.1f%%, needs %.1f%%" % [TAG, k, h, ops.clean_fraction(k) * 100, ops.clean_needed() * 100])
	await _walk(marker, "the marked Gantry outpost", 4.5)
	if ops.clean_fraction(k) < ops.clean_needed():
		await WalkOpening._wait(func() -> bool: return ob.target_hex == h or ops.clean_fraction(k) >= ops.clean_needed(), 5.0)
		WalkOpening._check(ob.target_hex == h or ops.clean_fraction(k) >= ops.clean_needed(), "the guide outlines the outpost's own block")
		await _clean_until(func() -> bool: return ops.clean_fraction(k) >= ops.clean_needed(), "outpost ground")
	if not WalkOpening._fails.is_empty():
		return
	var price := ops.repair_cost(k)
	await WalkOpening._wait(func() -> bool: return ob.current().get("_outpost", {}).has("price"), 5.0)
	WalkOpening._check(ob.current().get("_outpost", {}).get("price", {}) == price, "the card changes from clearing to the repair price")
	await _save_for(price, "outpost")
	var offer := ob.current()
	WalkOpening._check(not str(offer.get("_yard_offer", "")).is_empty() and ob.step_price(offer) == price,
		"the funded outpost quotes the full repair before reaching the sign")
	await _walk(marker, "the outpost sign", 1.6)
	await WalkOpening._wait(func() -> bool: return float(WalkOpening._p.get("_cubing")) <= 0.0, 5.0)
	WalkOpening._check(ops.repair_block(k) == "", "the cleared outpost accepts a paid repair")
	if not WalkOpening._fails.is_empty():
		return
	await _pay(price, "outpost")
	await WalkOpening._secs(3.0)
	WalkOpening._check(ops.level_of(k) >= 1 and GameState.flags.get("rocket_frame_bent", false),
		"E repairs the outpost and the ship still needs its plates")
	_mark("outpost repaired")
