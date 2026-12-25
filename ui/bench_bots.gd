class_name BenchBots
extends RefCounted
## [ui7] Rows for the workbench Bots tab, in the same list + detail pattern as Upgrades / Build /
## Research (ui/list_detail.gd). Categories:
##   Build      - one row per robot type: build the next one (cubes + Parts); locked types are
##                "? ?" rows that name the research. The Multibot job board once there are any.
##   Tiers      - the next Mk step of each robot type you have.
##   Fleet      - the fleet upgrades (speed, hopper, ...): the cheapest few you can buy soon plus
##                at most two locked rows.
##   Fabricator - plans at Gantry, then automatic orders and the next arm upgrade.

# l10n:begin
const CATS: Array = [["build", "Build"], ["tiers", "Models"], ["fleet", "Upgrades"], ["crew", "Crew"], ["fabricator", "Fabricator"]]
# l10n:end
const ROLE_ICON: Dictionary = {"clean": "scoop", "haul": "cube", "plant": "plant", "water": "water", "skim": "water", "any": "star"}
const LaunchJobs := preload("res://story/launch_jobs.gd")
const CrewBoard := preload("res://ui/crew_board.gd")
const PICKUP_SPEED := "bot_scoopie_scoop_rate"

static var _fabricator: Callable


## orbC: register the Fabricator's rows (its build queue). Pass an invalid Callable to remove.
static func set_fabricator(provider: Callable) -> void:
	_fabricator = provider


static func _tr(s: String) -> String:
	return TranslationServer.translate(s)


static func _model_price(req: Dictionary) -> Dictionary:
	return {"cubes": (req.cost as BigNum).to_float(), "parts": (req.parts as BigNum).to_float()}


static func _drive_reserve() -> Dictionary:
	if Homeward.current_planet() == 0 and Homeward.drive() < 5:
		var bill: Dictionary = Homeward.next_drive().get("cost", {})
		if Homeward.cost_ok(bill):
			return bill
	return {}


## Quote a real Models row. Keep menu order when several match, but prefer
## one the player can use now. Leave an already funded drive untouched.
static func tier_offer(fleet: Fleet, goal: Dictionary) -> Dictionary:
	var key := str(goal.get("key", "any"))
	var reserve := _drive_reserve() if goal.get("id") == "tier_1" else {}
	var fallback := {}
	for id: String in Economy.robot_order:
		if key != "any" and key != id:
			continue
		var n := fleet.count(id)
		if n < 1 or not PlanetRobots.allowed_here(id, n):
			continue
		var req := fleet.tier_requirements(id)
		if req.get("maxed", false):
			continue
		var price := _model_price(req)
		var saving := not reserve.is_empty() and not LaunchJobs.spare(reserve, price)
		var offer := {"row": ["bots", "" if saving else "tier_" + id], "price": price, "saving": saving}
		if req.ok and not saving:
			return offer
		if fallback.is_empty():
			fallback = offer
	return fallback


## Some objectives point to the Bots tab without a row. Resolve the actual
## model requested before falling back to the two early cleaner missions.
static func mission_row(fleet: Fleet, goal: Dictionary) -> Array:
	var key: String = str(goal.get("_partner", goal.get("key", "any")))
	if goal.get("type") == "tier":
		return tier_offer(fleet, goal).get("row", ["bots", ""])
	elif goal.get("type") == "robot" and key != "any" and Economy.robots.has(key):
		return ["bots", "build_" + key]
	elif Research.robot_unlocked("scoopie") and fleet.join_crew("scoopie") != "":
		return ["bots", "build_scoopie"]
	return ["bots", ""]


## The second robot can be either job. If Lumi stayed out until the plans
## came in, avoid spending the only funded driver's Parts on another cleaner
## while a reachable pile waits. Leave the usual order when both are funded.
static func driver_as_partner(fleet: SphereFleet) -> bool:
	if not fleet or not fleet.crew or not BotBay.built() or not Research.robot_unlocked("haulbug"):
		return false
	if fleet.robot_total() != 1 or fleet.count("scoopie") != 1 or fleet.here_hub() != fleet.crew.hub_cell:
		return false
	if not fleet.can_build("haulbug"):
		return false
	if GameState.can_afford_all({
		"cubes": fleet.build_cost("scoopie").to_float() + fleet.build_cost("haulbug").to_float(),
		"parts": fleet.build_parts("scoopie").to_float() + fleet.build_parts("haulbug").to_float()}):
		return false
	var need := CrewTalk.PILE_NO_HAULER
	return fleet.crew.first_driver_waiting(fleet.crew.hub_cell, need) >= need


## A Speed level over the road limit buys fork space. Show both outcomes
## for the player's actual model, including research and whole-bale rounding.
static func _haul_stats(rid: String, tier: int, upgrade: String = "", count: int = 1) -> Dictionary:
	var levels: Variant = null
	if upgrade != "":
		levels = GameState.upgrades.duplicate()
		levels[upgrade] = GameState.level_of(upgrade) + count
	return {"speed": SphereRobotKinds.speed(rid, tier, levels),
		"load": SphereRobotKinds.bale_limit(rid, tier, levels)}


static func _change(now: float, after: float) -> String:
	if is_equal_approx(now, after):
		return BenchLists._num(now)
	return "%s → %s" % [BenchLists._num(now), BenchLists._num(after)]


static func _haul_table(now: Dictionary, after: Dictionary) -> Array:
	return [[_tr("Speed"), _change(now.speed, after.speed) + _tr(" m/s")],
		[_tr("Bales carried"), _change(now.load, after.load)]]


## The generic upgrade rows quote Mk I stats. On a globe the model,
## capped road speed and time to pick up a piece all affect the result.
static func _quote_fleet(item: Dictionary, rid: String, tier: int) -> void:
	var id: String = item.id
	var count := int(item.get("count", 1))
	var maxed := Economy.is_maxed(id)
	if rid == "haulbug":
		var now := _haul_stats(rid, tier)
		var after := now if maxed else _haul_stats(rid, tier, id, count)
		item.table = [item.table[0]] + _haul_table(now, after) + [item.table.back()]
		if id == "bot_haulbug_speed" and not maxed and now.speed == after.speed:
			item.desc += "\n" + (_tr("More bales per trip at the same speed.") if after.load > now.load else _tr("No extra bale fits at this level."))
		return
	var levels := GameState.upgrades.duplicate()
	if not maxed:
		levels[id] = GameState.level_of(id) + count
	var d: Dictionary = Economy.upgrade_defs[id]
	var stat := str(d.stat).get_slice(".", 1)
	var unit := _tr(str(d.get("unit", "")))
	if stat == "speed":
		var road := _change(SphereRobotKinds.speed(rid, tier), SphereRobotKinds.speed(rid, tier, levels))
		var sweep := _change(SphereRobotKinds.stat_speed(rid, tier), SphereRobotKinds.stat_speed(rid, tier, levels))
		item.table[1] = [_tr("Travel speed"), road + unit]
		item.table[2] = [_tr("Top sweep speed"), sweep + unit]
		if rid == "multibot":
			var bales := _change(SphereRobotKinds.bale_limit(rid, tier), SphereRobotKinds.bale_limit(rid, tier, levels))
			item.table.insert(3, [_tr("Bales carried"), bales])
		return
	for i: int in 2:
		var quote: Variant = null if i == 0 else levels
		var value := CrewRate.unit_rate(rid, tier, quote) if stat == "scoop_rate" else Economy.robot_stat(rid, stat, tier, 0.0, quote)
		item.table[i + 1][1] = BenchLists._num(value) + unit
	if maxed:
		item.table.remove_at(2)


## When another hire is blocked, an affordable fleet upgrade can still help.
## A distant driver's upgrade won't help a local crew of Multibots.
static func _haul_upgrade(fleet: SphereFleet, here: int, budget: float = INF) -> String:
	if not fleet.crew.units.any(func(u: Dictionary) -> bool: return u.hub == here and u.type == "haulbug"):
		return ""
	var tier := fleet.tier_of("haulbug")
	var now := _haul_stats("haulbug", tier)
	var reserve := _drive_reserve()
	var best := ""
	var cheapest := INF
	for id: String in ["bot_haulbug_speed", "bot_haulbug_carry"]:
		if Economy.is_maxed(id) or not Economy.is_unlocked(id):
			continue
		var price := Economy.upgrade_cost(id).to_float()
		if price <= budget and price < cheapest and LaunchJobs.spare(reserve, {"cubes": price}) and _haul_stats("haulbug", tier, id) != now:
			best = id
			cheapest = price
	return best


## During the long save at Fairground, use Juno's local hire limits for a
## cubes-only upgrade. Leave the last tenth to the rocket or base upgrade.
static func _fairground_budget(fleet: SphereFleet, here: int) -> float:
	var site := fleet.crew.hubs.find(here)
	if fleet.crew.planet_id != "verdance":
		return 0.0  # Fairground and Stack Works are Verdance's towns.
	if site < 0 or not HubPlan.woken(site) or HubPlan.entry("verdance", site).get("id") != "fairground":
		return 0.0
	var next := HubPlan.next_site("verdance")
	if next < 0 or HubPlan.entry("verdance", next).get("id") != "stack_works":
		return 0.0
	var obj := fleet.world.get("objectives") as Objectives if fleet.world else null
	if not obj:
		return 0.0
	var task := obj.current()
	if task.get("id") not in ["rocket_tier_3", "base_5"] or task.has("_launch_work"):
		return 0.0
	var goal := float(obj.step_price(task).get("cubes", 0))
	var cash := GameState.get_currency("cubes").to_float()
	return 0.1 * minf(cash, goal - cash) if cash < goal * 0.9 else 0.0


## A busy distant yard can benefit from one fleet purchase at this bay.
## Require a covered local crew and a funded flight, except at Fairground.
## Claimed loads and piles across impassable water don't count.
static func _remote_offer(fleet: SphereFleet, allow_early: bool = true) -> Dictionary:
	var crew := fleet.crew
	if not crew or not crew.smart():
		return {}
	if crew.hubs.size() < 2 or crew.bales.size() < CrewTalk.PILE_NO_HAULER + CrewTalk.PILE_PER_HAULER:
		return {}
	var here := fleet.here_hub()
	if here < 0:
		return {}
	var budget := INF
	if Homeward.drive() < 5 and _drive_reserve().is_empty():
		budget = _fairground_budget(fleet, here) if allow_early else 0.0
		if budget <= 0.0:
			return {}
	if fleet.crew_size("clean") == 0 or fleet.crew_size("haul") == 0 or CrewTalk.needs_hauler(crew, here):
		return {}
	var drivers := {}
	for u: Dictionary in crew.units:
		if u.type == "haulbug" and u.hub != here:
			drivers[u.hub] = true
	var most := 0
	var yard := -1
	for h: int in drivers:
		var waiting := crew.bales_waiting(h)
		if waiting > most and CrewTalk.needs_hauler(crew, h, waiting):
			most = waiting
			yard = h
	var site := crew.hubs.find(yard)
	if site < 0:
		return {}
	var id := _haul_upgrade(fleet, yard, budget)
	if id == "":
		return {}
	var place := HubPlan.hub_name(crew.planet_id, site)
	return {"id": id, "place": place if place != "" else _tr("Base %d") % (site + 1), "waiting": most}


## A landing crew can fill the cleaner slots before its Bay even opens.
## Offer one level for the existing Scoopies while the first town is still
## ahead. Leave enough for its required buildings and wake.
static func _landing_upgrade(fleet: SphereFleet, here: int) -> bool:
	var planet := fleet.crew.planet_id
	if planet == "verdance" or here != fleet.crew.hub_cell or fleet.join_crew("scoopie") != "":
		return false
	var carried: Variant = GameState.flags.get("arrival_crew_levels")
	if not carried is Dictionary or GameState.level_of(PICKUP_SPEED) != int(carried.get(PICKUP_SPEED, 0)):
		return false
	if not fleet.crew.units.any(func(u: Dictionary) -> bool: return u.hub == here and u.type == "scoopie"):
		return false
	if Economy.is_maxed(PICKUP_SPEED) or not Economy.is_unlocked(PICKUP_SPEED) or HubPlan.woken_count(planet) > 0:
		return false
	var site := HubPlan.next_site(planet)
	if site < 0:
		return false
	var reserve := HubPlan.wake_cost(planet).duplicate()
	for task: Dictionary in HubPlan.chain(planet, site):
		if task["do"] != "build" or FarYard.is_built(site, task.id):
			continue
		var cost := FarYard.cost(planet, task.id)
		for key: String in cost:
			reserve[key] = float(reserve.get(key, 0)) + float(cost[key])
	return LaunchJobs.spare(reserve, {"cubes": Economy.upgrade_cost(PICKUP_SPEED).to_float()})


static func _local_skimming_work(fleet: Fleet) -> bool:
	var sf := fleet as SphereFleet
	if not sf or not sf.crew or not sf.crew.grid or not sf.crew.cells or not sf.crew.surface:
		return true  # No local survey available. Keep the usual price fallback.
	var hub := sf.here_hub()
	return hub < 0 or sf.crew.can_employ_at(hub, "skim")


## The first worker at an empty Verdance yard can do any job. A cleaner
## comes first when affordable, but a driver can sell Lumi's own bales.
## Use planet-wide hire prices here. The new yard has room for every role.
static func local_hire_offer(fleet: Fleet, planet: String) -> Dictionary:
	if not fleet:
		return {}
	var sites := OrbitSites.of(fleet.world) if fleet.world else null
	if sites and sites.purpose and sites.purpose.planet == planet:
		var kind := str(sites.purpose.current_step(sites.purpose.site).get("kind", ""))
		if kind != "":  # the base's own step names the robot it needs
			return {"id": kind, "price": {"cubes": fleet.build_cost(kind).to_float(), "parts": fleet.build_parts(kind).to_float()}}
	var first := {}
	var affordable := {}
	for id: String in Economy.robot_order:
		# The specialist cannot clean a yard or deliver its bales.
		if id == "finder":
			continue
		if not Research.robot_unlocked(id) or not PlanetRobots.allowed_here(id, fleet.count(id), planet):
			continue
		var price := {"cubes": fleet.build_cost(id).to_float(), "parts": fleet.build_parts(id).to_float()}
		var offer := {"id": id, "price": price}
		if not BotFabricator.feature(planet, "crew_smarts"):
			return offer
		if first.is_empty():
			first = offer
		if GameState.can_afford_all(price):
			if Fleet.crew_of_type(id) == "clean":
				return offer
			if affordable.is_empty():
				affordable = offer
	if affordable.get("id") == "skimmer" and not _local_skimming_work(fleet):
		return first
	return first if affordable.is_empty() else affordable


## Choose a useful first row when opening this bay. Never move the selection
## after a purchase, or switch away from a robot requested by the mission.
static func opening_row(fleet: Fleet, requested: Array, first_open: bool = true) -> Array:
	if not fleet is SphereFleet:
		return requested
	var sf := fleet as SphereFleet
	var here: int = sf.here_hub()
	if here < 0:
		return requested
	if requested.size() >= 2:
		if requested[0] == "bots" and requested[1] == "":
			var obj: Objectives = fleet.world.get("objectives") as Objectives if fleet.world else null
			return mission_row(fleet, obj.current() if obj else {})
		return requested
	if fleet.crew_size("clean") == 0:
		if sf.crew.smart() and here != sf.crew.hub_cell and sf.crew.hub_robots(here).is_empty():
			var local := local_hire_offer(fleet, sf.crew.planet_id)
			if not local.is_empty():
				return ["bots", "build_" + str(local.id)]
		for id: String in Fleet.types_for_role("clean"):
			if fleet.can_build(id):
				return ["bots", "build_" + id]
		if Research.robot_unlocked("scoopie"):
			return ["bots", "build_scoopie"]
	elif Research.robot_unlocked("haulbug"):
		if fleet.crew_size("haul") == 0:
			return ["bots", "build_haulbug"]
		if CrewTalk.needs_hauler(sf.crew, here):
			if not fleet.can_build("haulbug"):
				var upgrade := _haul_upgrade(sf, here)
				if upgrade != "":
					return ["bots", upgrade]
			if fleet.join_crew("haulbug") != "":
				return ["bots", "build_haulbug"]
		else:
			var offer := _remote_offer(sf, first_open)
			if not offer.is_empty():
				return ["bots", offer.id]
			if first_open and _landing_upgrade(sf, here):
				return ["bots", PICKUP_SPEED]
	return requested


static func _assembly_row(item: Dictionary, fleet: SphereFleet, bay: BotBay, rid: String) -> void:
	var order: Dictionary = fleet.bay_orders().get(bay.key, {})
	if order.is_empty():
		item.table.append([_tr("Build time"), _tr("%ds") % int(SphereFleet.ASSEMBLY_SECONDS)])
		item.act = func() -> bool: return fleet.start_order(bay, rid)
		return
	item.price = {}
	item.reason = ""
	item.requires = ""
	var left := ceili(float(order.left))
	var model := _tr(str(Economy.robots[order.type].name))
	item.desc = _tr("Keep cleaning. Come back when your robot is ready.") if left > 0 else _tr("%s is ready.") % model
	item.table = [[model, _tr("%ds") % left if left else _tr("Ready")]]
	if rid == order.type and left == 0:
		item.state = "ready"
		item.tag = _tr("Ready")
		item.action = _tr("Release %s") % model if fleet.release_role(bay, rid) != "" else _tr("Crew full · Refund order")
		item.act = func() -> bool: return fleet.release_order(bay, rid)
	else:
		item.state = "busy"
		item.tag = _tr("%ds") % left if left else model
		item.action = ""
		item.reason = item.desc
		item.erase("act")


static func rows(fleet: Fleet, build_at: Callable) -> Array:
	var out: Array = []
	if fleet == null:
		return out
	var world: Node = fleet.world
	var tiers_n: int = Economy.robot_tiers.size()
	for rid: String in Economy.robot_order:
		var def: Dictionary = Economy.robots[rid]
		if not PlanetRobots.allowed_here(rid, fleet.count(rid)):
			continue  # [planets] another planet's own robot: its workbench builds it
		var name_: String = _tr(str(def.get("name", rid)))
		var icon: String = str(ROLE_ICON.get(str(def.get("role", "clean")), "star"))
		var n: int = fleet.count(rid)
		var t: int = fleet.tier_of(rid)
		var crew: String = fleet.join_crew(rid)
		var full := crew == ""
		if full:
			crew = Fleet.crew_of_type(rid)
		var cap: int = fleet.crew_cap()
		var in_crew: int = fleet.crew_size(crew)
		# Build.
		if not Research.robot_unlocked(rid) and n == 0:
			out.append({"id": "build_" + rid, "cat": "build", "state": "locked", "name": name_, "icon": icon,
				"requires": Research.robot_lock_text(rid)})  # [v4bots] research, or "comes later"
		else:
			var cost: Dictionary = {"cubes": fleet.build_cost(rid).to_float(), "parts": fleet.build_parts(rid).to_float()}
			var why: String = fleet.build_block_reason(rid)
			var short: bool = why == _tr("Not enough Parts") or why == _tr("Not enough %s") % Currencies.local_unit()
			if rid == "finder":
				cap = 1
				in_crew = n
			var job: String = _tr("Finders") if rid == "finder" else _tr("Cleaners") if crew == "clean" else (_tr("Haulers") if crew == "haul" else _tr("Working here"))
			var table: Array = [[_tr("You have"), str(n)], [job, _slots(in_crew, cap, true)],
				[_tr("Model"), Economy.tier_name(t)], [_tr("Cost"), Currencies.cost_text(cost)]]
			if str(def.get("role", "")) == "water" and fleet.water_net:
				table.insert(2, [_tr("Tanks"), "%d / %d" % [fleet.water_net.tanks.size(), int(WaterNet.cfg().get("max", 6))]])
			var desc := _tr(str(def.get("desc", "")))
			var own_kinds := PlanetRobots.types_for(PlanetSteps.planet())
			if str(def.get("role", "")) in ["clean", "skim", "any"] and fleet is SphereFleet and (fleet as SphereFleet).crew and not own_kinds.is_empty():
				var pace := (fleet as SphereFleet).crew.ground_pace(rid)
				if pace < 1.0:  # why a planet's own robot is worth its Parts
					desc += "\n" + _tr("The trash here is tougher, so it cleans at %d%% speed. The %s is built for it and works at full speed.") % [roundi(pace * 100.0), _tr(str(Economy.robots[own_kinds[0]].get("name", "")))]
			if str(def.get("role", "")) in ["clean", "skim", "any"] and fleet is SphereFleet and (fleet as SphereFleet).crew and (fleet as SphereFleet).crew.late_pace_of({"bot": true}) < 1.0:  # in sight
				desc += "\n" + _tr("The trash left here lies deeper, so every robot works slower now.")
			if rid == "haulbug" and why == "" and fleet is SphereFleet:
				var sf := fleet as SphereFleet
				var here := sf.here_hub()
				if here >= 0 and sf.crew != null and CrewTalk.needs_hauler(sf.crew, here):
					desc = CrewTalk.pile_line(sf.crew, here)
			var item := {"id": "build_" + rid, "cat": "build", "icon": icon, "picture": ItemPicture.robot(rid, t), "name": name_, "desc": desc,
				"lv": mini(in_crew, cap), "max": cap if cap <= 10 else 0, "price": cost,
				"state": "ready" if why == "" else ("short" if short or n > 0 else "locked"),  # owned types keep their name
				"table": table, "requires": "" if short else why, "reason": "" if short else why,
				"purchase_sound": false,  # MusicHooks plays the build cue on EventBus.robot_built.
				"action": _tr("Build a %s") % name_ if n > 0 else _tr("Build your first %s") % name_,
				"act": func() -> bool: return fleet.build(rid, build_at.call() if build_at.is_valid() else Vector3.ZERO) != null}
			if full and Research.robot_unlocked(rid):
				# Display the cause directly. A filled job has no price shortfall.
				item.merge({"state": "busy", "tag": _tr("Full").to_upper(), "desc": why, "requires": "", "action": ""}, true)
			if fleet is SphereFleet and build_at.is_valid() and build_at.get_object() is BotBay:
				_assembly_row(item, fleet, build_at.get_object(), rid)
			out.append(item)
		# Tiers (only for types you have).
		if n > 0:
			var req: Dictionary = fleet.tier_requirements(rid)
			if not req.get("maxed", false):
				var nt: Dictionary = req["next"]
				var tc := _model_price(req)
				var desc := _tr("Every %s gets the new look and works faster.") % name_
				var table := [[_tr("Model"), "%s → %s" % [Economy.tier_name(t), _tr(str(nt["name"]))]]]
				var drives: bool = fleet is SphereFleet and rid in ["haulbug", "multibot"]
				if drives:
					desc = TranslationServer.translate_plural("Upgrades %d robot on this planet", "Upgrades %d robots on this planet", n) % n
					table.append_array(_haul_table(_haul_stats(rid, t), _haul_stats(rid, t + 1)))
				if not drives or rid == "multibot":
					table.append([_tr("Work speed"), "x%s → x%s" % [str(snappedf(float(Economy.robot_tiers[t].get("mult", 1.0)), 0.1)), str(snappedf(float(nt["mult"]), 0.1))]])
				if not drives:
					table.append([_tr("Robots"), str(n)])
				table.append([_tr("Cost"), Currencies.cost_text(tc)])
				out.append({"id": "tier_" + rid, "cat": "tiers", "icon": icon, "picture": ItemPicture.robot(rid, t + 1), "name": "%s  ·  %s" % [name_, _tr(str(nt["name"]))],
					"desc": desc, "lv": t + 1, "max": tiers_n, "price": tc, "table": table,
					"state": "ready" if bool(req["ok"]) else "short",
					"requires": "", "action": _tr("Upgrade to %s") % _tr(str(nt["name"])),
					"act": func() -> bool: return fleet.upgrade_tier(rid)})
	# Multibot jobs: a custom detail (the allocation board) once there are multibots.
	if fleet.count("multibot") > 0 and not AutoGrow.on():  # [v13goals] a Multibot finds its own job now
		out.append({"id": "multibot_jobs", "cat": "build", "icon": "star", "name": _tr("Multibot jobs"), "desc": "",
			"state": "done", "table": [], "action": "", "custom": func(_w: Node) -> Control:
				var ab := AllocationBoard.new()
				ab.fleet = fleet
				ab.world = world
				return ab})
	# Fleet upgrades: per type, only types you have; the cheapest few + two locked.
	var fleet_rows: Array = []
	var offer := _remote_offer(fleet) if fleet is SphereFleet else {}
	for id: String in Economy.upgrade_order:
		var rid2: String = str(Economy.upgrade_defs[id].get("robot", ""))
		var count := fleet.count(rid2) if rid2 != "" else 0
		if count == 0:
			continue
		var it: Dictionary = BenchLists._upgrade_item(id, "fleet")
		for u: Dictionary in Economy.robots[rid2].get("upgrades", []):  # in the language of now, not of the game's start
			if "%s.%s" % [rid2, u.stat] == str(Economy.upgrade_defs[id].stat):
				it["name"] = _tr("%s: %s") % [_tr(str(Economy.robots[rid2].name)), _tr(str(u.name))]
		if it["state"] == "ready":
			it["desc"] = TranslationServer.translate_plural("Upgrades %d robot on this planet", "Upgrades %d robots on this planet", count) % count
		if fleet is SphereFleet:
			_quote_fleet(it, rid2, fleet.tier_of(rid2))
			if offer.get("id") == id:
				it.desc += "\n%s · %s" % [offer.place, CrewTalk.waiting_line(offer.waiting)]
		var carried := int(GameState.flags.get("arrival_crew_levels", {}).get(id, 0))
		if carried > 0:
			it["table"].append([_tr("Levels from earlier crews"), "+%d" % carried])
		it["icon"] = str(ROLE_ICON.get(str(Economy.robots[rid2].get("role", "clean")), "star"))
		it["icon_set"] = "hud"
		fleet_rows.append(it)
	out.append_array(BenchLists._trim(fleet_rows))
	if fleet is SphereFleet:
		out.append_array(CrewBoard.rows(fleet))
	# Keep the paid upgrade separate from the live controls. The ordinary
	# purchase row shows the price and shortfall, and guards against repeats.
	var fab: BotFabricator = BotFabricator.of(world) if world else null
	if fab:
		var summary := _tr("Robots built") + "  %d" % fab.built_count()
		var next := fab.upcoming(1)
		var current := str(BotFabricator.state(fab.planet_id).get("cur", ""))
		var image := ItemPicture.robot(current, fleet.tier_of(current)) if ItemPicture.texture(current) else "bot_fabricator"
		if not next.is_empty() and fab.fleet_size() + int(current != "") < fab.cap_now():
			summary += "  ·  " + _tr("Next") + "  " + _tr(str(Economy.robots[next[0]].name))
		out.append({"id": "fabricator", "counter": summary.to_upper(), "cat": "fabricator", "icon": "fab_line", "icon_set": "ui", "picture": image, "name": _tr("Bot Fabricator"),
			"desc": "", "state": "busy", "tag": fab.display_status()["tag"], "footer": func() -> Control: return Deliveries.new(fab),
			"table": [[_tr("Level"), _fabricator_time(fab, fab.level())]], "action": "", "custom": func(_w: Node) -> Control:
				var fp := FabricatorPanel.new()
				fp.fab = fab
				return fp})
		if fab.max_level() > 1:
			var speed := _fabricator_upgrade(fab)
			speed["counter"] = summary.to_upper()
			out.append(speed)
		if fab.shuttle_available() or fab.shuttle_on():
			out.append(_shuttle_row(fab))
		if BotFabricator.local_orders(fab.planet_id):
			var waiting := fab.queue()
			var badge := "%d / %d" % [waiting.size(), maxi(1, waiting.size())]
			out.append({"id": "priority", "counter": summary.to_upper(), "cat": "fabricator",
				"icon": "fab_next", "icon_set": "ui", "name": _tr("Build next"),
				"desc": "", "state": "busy", "tag": badge, "action": "",
				"custom": func(_w: Node) -> Control: return FabricatorPanel.Priority.new(fab)})
	elif world and GameState.flags.get("rocket_piece_plates", false) and BotFabricator.planet_of(world) == "verdance" \
			and HubBuilds.listed(world, "bot_fabricator"):
		# Keep the plans accessible even when the player missed the crane
		# caption and is still saving. Only the workbench sells the table.
		var price := BotFabricator.cost("verdance")
		var shortfall := Currencies.need_text(price, true)
		var quote := BenchLists.fabricator_quote(world, price, shortfall.is_empty())
		var note: String = quote.warning if quote.warning != "" else quote.ready
		var table := [[_tr("Build"), Currencies.cost_text(price, 1.0, true), price, "cost"]]
		table.append_array(quote.rows)
		var path := " → ".join([_tr("Workbench"), _tr("Upgrades"), _tr("Base")])
		out.append({"id": "fabricator_preview", "counter": _tr("Verdance"), "cat": "fabricator", "icon": "fab_line", "icon_set": "ui",
			"picture": "bot_fabricator", "name": _tr("Bot Fabricator"), "tag": _tr("Workbench"),
			"desc": path + "\n" + _tr("Start automatic orders at any Bot Bay on Verdance."),
			"table": table, "state": "busy", "action": "", "read_only": true,
			"desc_color": UITheme.CREAM, "note": shortfall if not shortfall.is_empty() else note,
			"note_color": BenchKit.OK if not quote.ready.is_empty() else UITheme.GOLD})
	# Anything else plugged in through set_fabricator().
	if _fabricator.is_valid():
		var fr: Variant = _fabricator.call(world)
		if fr is Array:
			out.append_array(fr)
	return out


## Read-only rows. Keep the focus target alive when another worker arrives
## and the three most recent deliveries shift down one place.
class Delivery extends HBoxContainer:
	var image := TextureRect.new()
	var worker := BenchKit.body("", UITheme.CREAM)
	var model := BenchKit.body("", UITheme.MUTED, BenchKit.SMALL_SIZE)
	var destination := BenchKit.body("", UITheme.CREAM)
	var activity := BenchKit.body("", ObjectiveCard.ICE, BenchKit.SMALL_SIZE)

	func _init(pid: String) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_ALL
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		add_theme_constant_override("separation", 8)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2(56, 62)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(image)
		_stack(worker, model)
		add_child(UITheme.label("→", 18, Currencies.local_color(pid)))
		_stack(destination, activity).size_flags_stretch_ratio = 1.6

	func _stack(top: Label, bottom: Label) -> VBoxContainer:
		var stack := VBoxContainer.new()
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_theme_constant_override("separation", 0)
		stack.add_child(top)
		stack.add_child(bottom)
		add_child(stack)
		return stack

	func _draw() -> void:
		if has_focus():
			draw_rect(Rect2(Vector2.ZERO, size), Color(ObjectiveCard.ICE, 0.1))
			draw_rect(Rect2(0, 3, 3, size.y - 6), ObjectiveCard.ICE)

	func show_order(pid: String, order: Dictionary) -> void:
		image.texture = ItemPicture.texture(ItemPicture.robot(str(order.type), int(GameState.flags.get("tier_" + str(order.type), 0))))
		worker.text = str(order.name)
		model.text = HubPlan.hub_name(pid, int(order["from"])) if order.has("from") else tr(str(Economy.robots.get(str(order.type), {}).get("name", order.type)))
		destination.text = HubPlan.hub_name(pid, int(order.site))

	func show_activity(line: String) -> void:
		activity.text = line
		activity.visible = not line.is_empty()
		accessibility_name = "  ".join([worker.text, model.text, destination.text, line])


## Keep deliveries in the Bay. A busy fleet should never fill the play HUD with notices.
class Deliveries extends VBoxContainer:
	var _fab: BotFabricator
	var _clock := 0.0
	var _last_action: Button

	func _init(fab: BotFabricator) -> void:
		_fab = fab
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		fab.robot_made.connect(_refresh.unbind(1))
		fab.worker_moved.connect(_refresh)
		var title := BenchKit.caps(tr("Recent deliveries"), UITheme.MUTED)
		title.custom_minimum_size.y = 32
		title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		add_child(title)
		_refresh()

	func _ready() -> void:
		if get_index() > 0:
			_last_action = get_parent().get_child(get_index() - 1) as Button
		_wire()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_clock -= delta
		if _clock <= 0:
			_clock = 0.5
			_update_activity()

	func _update_activity() -> void:
		var orders: Array = BotFabricator.state(_fab.planet_id).get("deliveries", [])
		for i: int in mini(orders.size(), get_child_count() - 1):
			var row := get_child(i + 1) as Delivery
			row.show_activity(_fab.delivery_line(orders[i]))

	func _refresh() -> void:
		var orders: Array = BotFabricator.state(_fab.planet_id).get("deliveries", [])
		visible = not orders.is_empty()
		for i: int in orders.size():
			if get_child_count() == i + 1:
				var row := Delivery.new(_fab.planet_id)
				row.gui_input.connect(_back.bind(row))
				add_child(row)
			(get_child(i + 1) as Delivery).show_order(_fab.planet_id, orders[i])
		_update_activity()
		_wire()

	func _back(event: InputEvent, row: Delivery) -> void:
		if is_instance_valid(_last_action) and (Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause")):
			row.accept_event()
			_last_action.grab_focus()

	func _wire() -> void:
		if not is_instance_valid(_last_action) or get_child_count() <= 1:
			return
		var prev: Control = _last_action
		for i: int in range(1, get_child_count()):
			var row := get_child(i) as Delivery
			prev.focus_neighbor_bottom = prev.get_path_to(row)
			row.focus_neighbor_top = row.get_path_to(prev)
			row.focus_neighbor_left = row.get_path_to(row)
			row.focus_neighbor_right = row.get_path_to(row)
			prev = row
		prev.focus_neighbor_bottom = prev.get_path_to(prev)


static func _shuttle_row(fab: BotFabricator) -> Dictionary:
	var on := fab.shuttle_on()
	var seconds := int(BotFabricator.settings(fab.planet_id).get("shuttle_s", 60.0))
	var action := _tr("Use shuttle")
	var desc := _tr("Check every %ds for a spare robot to move for free. Paid work ends first. New orders wait.") % seconds
	if on:
		action = _tr("Resume hiring")
		desc = _tr("The Fabricator charges for each new robot as soon as work starts.")
		var st := BotFabricator.state(fab.planet_id)
		if fab.paused() or fab.fleet_size() + int(st.cur != "") >= fab.cap_now():
			action = _tr("Stop shuttle")
			desc = _tr("Paused.") if fab.paused() else fab.status_line() + "\n" + _tr("No room for more robots.")
		else:
			# Preview the saved queue and mix without switching modes or taking payment.
			var allowed := fab.only_types if not fab.only_types.is_empty() else BotFabricator.types()
			var order := fab._order(st, allowed)
			if not order.is_empty():
				var price := BotFabricator.robot_cost(order, fab.planet_id)
				# Income cannot switch off the shuttle. Quote the actual
				# shortfall for hiring, including any protected savings.
				var missing := fab.order_shortfall(order)
				if not missing.is_empty():
					desc = missing
					if fab.protected_funds() and GameState.can_afford_all(price):
						desc = _tr("Keep in reserve") + "  ·  " + missing
				desc = "%s  %s  ·  %s\n%s" % [_tr("Next"), _tr(str(Economy.robots[order].name)), Currencies.cost_text(price, 1.0, true), desc]
			elif st.cur == "":
				if BotFabricator.next_type(st.mix, st.made, allowed).is_empty():
					action = _tr("Stop shuttle")
					desc = _tr("Set a mix to start.")
				else:
					desc = _tr("Waiting for work.")
			if st.cur != "":
				desc = fab.status_line() + "\n" + desc
	else:
		var clear := fab._shuttle_clear_bases(OrbitSites.of(fab.world))
		if clear > 0:
			desc = _tr("%d of %d bases clean") % [clear, clear]
		if fab.paused():
			desc = _tr("Paused.") + " " + desc
	return {"id": "crew_shuttle", "cat": "fabricator", "icon": "fab_shuttle", "icon_set": "ui",
		"picture": "bot_fabricator", "name": _tr("Crew shuttle"), "tag": _tr("On") if on else _tr("Off"),
		"desc": desc,
		"state": "ready", "setting": true, "price": {}, "table": [], "act": fab.toggle_shuttle,
		"action": action}


static func _fabricator_time(fab: BotFabricator, level: int) -> String:
	return "%s  ·  %s" % [Economy.tier_name(level - 1), _tr("%ds") % roundi(fab.build_seconds(level))]


static func _fabricator_upgrade(fab: BotFabricator) -> Dictionary:
	var level := fab.level()
	var price := fab.upgrade_cost()
	var maxed := level >= fab.max_level()
	var table := [[_tr("Now"), _fabricator_time(fab, level)]]
	var row := {"id": "fabricator_upgrade", "cat": "fabricator", "icon": "fab_speed", "icon_set": "ui",
		"picture": "bot_fabricator", "name": _tr("Build speed"), "lv": level, "max": fab.max_level(),
		"table": table, "price": {}, "action": ""}
	if maxed:
		row.merge({"state": "done", "desc": _tr("Fully upgraded.")})
	elif fab.at_verdance_limit():
		var why := "%s  ·  %s" % [_tr("Bot Fabricator"), _tr("No room for more robots.")]
		table.append([_tr("Robots"), _slots(fab.fleet_size(), fab.cap_now(), true)])
		row.merge({"state": "busy", "tag": _tr("Full").to_upper(), "desc": why, "reason": why})
	else:
		table.append([_tr("Next"), _fabricator_time(fab, level + 1)])
		var description := _tr("An extra arm shortens the time to build each robot.")
		var line := BotFabricator.state(fab.planet_id)
		var model := str(line.get("cur", ""))
		var left := 1.0 - clampf(float(line.get("t", 0.0)), 0.0, 1.0)
		if left > 0.0 and Economy.robots.has(model):
			var now := RocketTiers.fmt_time(maxf(1.0, left * fab.build_seconds(level)))
			var faster := RocketTiers.fmt_time(maxf(1.0, left * fab.build_seconds(level + 1)))
			if now != faster:
				row["desc_color"] = ObjectiveCard.ICE
				description = "%s   %s → %s" % [_tr("Time left on %s") % _tr(str(Economy.robots[model].name)), now, faster]
		# A manual purchase can use savings. Quote what it would take to
		# restore them, without adding the reserve to the price of an arm.
		if fab.protected_funds() and GameState.can_afford_all(price):
			var keep := fab.reserve()
			var gaps := PackedStringArray()
			for id: String in keep:
				var gap := Currencies.missing(id, float(keep[id]) + float(price.get(id, 0.0)))
				if gap > 0.0:
					gaps.append(L10nFmt.amount(id, gap, false, "", true))
			if not gaps.is_empty():
				row["spend_warning"] = _tr("You’ll need %s to refill the reserve.") % ", ".join(gaps)
		var fit := func() -> bool: return is_instance_valid(fab) and fab.level() == level and fab.upgrade()
		row.merge({"state": BenchLists._state(price), "price": price, "act": fit,
			"desc": description, "action": _tr("Upgrade to %s") % Economy.tier_name(level)}, true)
	return row


## The local cap limits hiring. Show the whole crew when a Fabricator
## has already delivered additional workers here.
static func _slots(n: int, cap: int, detail: bool = false) -> String:
	if n > cap:
		return "%d (%s)" % [n, _tr("Full")]
	return ("%d / %d" if detail else "%d/%d") % [n, cap]


static func counter(fleet: Fleet) -> String:
	if fleet == null:
		return ""
	# A robot uses a spot in one job at one base. The planet total cannot
	# tell Lumi whether there is room to pair a cleaner with a hauler here.
	var cap: int = fleet.crew_cap()
	var haul: int = fleet.crew_size("haul")
	var line: String = "%s  ·  %s %s" % [_tr("This base"), _tr("Cleaners"), _slots(fleet.crew_size("clean"), cap)]
	if haul > 0 or Research.robot_unlocked("haulbug"):
		line += "  ·  %s %s" % [_tr("Haulers"), _slots(haul, cap)]
	if fleet is SphereFleet and (fleet as SphereFleet).crew != null:
		var sf := fleet as SphereFleet
		var hub: int = sf.here_hub()
		var summary: Dictionary = sf.crew.hub_summary(hub if hub >= 0 else sf.crew.hub_cell)
		var rate: float = float(summary["hexes_per_hour"])
		var waiting := int(summary["bales_waiting"])
		if str(summary.get("delivery", "")) != "":
			line += "\n" + str(summary["delivery"])
		elif waiting > 0:
			line += "\n" + CrewTalk.waiting_line(waiting)
		elif rate >= 1.0:
			line += "\n" + _tr("About %d hexes an hour") % roundi(rate)
	return line.to_upper()
