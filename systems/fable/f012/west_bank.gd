extends "res://systems/fable/f011/opening_loop.gd"
## F012. The first 100 West Bank hexes as a closed loop: the F011 opening
## carried on through the second Scoopie, the first driver, the Workshop and
## the Wend, on the same wallet and clock, for three kinds of player. The
## sites, the river and the crew are the game's own (SiteManager, Bellford,
## SphereCrew.run_far, OrbitCrews, HubPurpose); the stand-ins below only
## drop meshes, as tests/test_verdance_departure.gd does.
##
## Every ten game seconds the bench and the Bot Bay are read as the player
## would see them, so the report can say how long nothing was affordable,
## how long nothing new came into reach and how long the wallet sat on
## money no row would take.

const PLANET := "verdance"
const WEST_STAGES: Array[String] = ["robot2", "haulbug", "base2", "lift", "west", "bridged"]


class FlightScene extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch
	var interactables: Interactables


class Yard extends HubPurpose:
	func _refresh() -> void:
		pass  # no 3D landmark or guide

	func show_title(_i: int, _first: bool = false) -> void:
		pass


class Bridge extends BellfordBridge:
	func set_fixed(on: bool, _animate: bool) -> void:
		fixed = on


class YardCrew extends OrbitCrews:
	func work_cell(c: int, left: float) -> void:
		SphereWork.write_cell(globe.cells, globe.field, c, left)


var river: Bellford
var samples: Array[Dictionary] = []
## Tuning under test: a multiplier per price family, applied to the game's
## tables in memory for one run and put back by close().
var tuning: Dictionary = {}

var _old: Array = []
var _scene: FlightScene
var _sm: SiteManager
var _yard: Yard
var _focus: Node3D
var _seen_ready: Dictionary = {}
var _sample_due := 0.0
var _undo: Array[Callable] = []
var _world_seed := 4471


func open(parent: Node, world_seed: int = 4471) -> void:
	_world_seed = world_seed
	_old = [parent.get_tree().current_scene, HubPlan.active_planet, Bellford.inst, CradleMode.persist,
		Homeward.hud_override, Objectives.quiet_until_ms]
	CradleMode.persist = false
	Homeward.hud_override = -1.0
	HubPlan.active_planet = PLANET
	Bellford.inst = null
	super(parent, world_seed)
	GameState.flags["verdance_repair_route"] = true
	_apply_tuning()


func close() -> void:
	if not _open:
		return
	var tree := host.get_tree()
	for undo: Callable in _undo:
		undo.call()
	_undo.clear()
	tree.current_scene = _old[0]
	HubPlan.active_planet = _old[1]
	Bellford.inst = _old[2]
	CradleMode.persist = _old[3]
	Homeward.hud_override = _old[4]
	Objectives.quiet_until_ms = _old[5]
	Hub.invalidate_trade_cache()
	if _scene:
		_scene.free()
		_scene = null
	_yard = null
	super()


## Prices are read from Economy's tables at the moment of purchase, so a
## change here is a change to what the bench and the Bay charge.
func _apply_tuning() -> void:
	for key: String in tuning:
		var mult := float(tuning[key])
		match key:
			"robot_cost":
				for id: String in ["scoopie", "haulbug"]:
					_scale(Economy.robots[id], "cost", mult)
			"robot_parts":
				for id: String in ["scoopie", "haulbug"]:
					_scale(Economy.robots[id], "parts", mult)
			"crew_base":
				var cap: Dictionary = Economy.robot_cfg["crew_cap"]
				var was: Variant = cap.get("base", 3)
				cap["base"] = int(tuning[key])
				_undo.append(func() -> void: cap["base"] = was)


func _scale(table: Dictionary, key: String, mult: float) -> void:
	var was: Variant = table[key]
	table[key] = ceilf(float(was) * mult)
	_undo.append(func() -> void: table[key] = was)


## Ten regions on the small globe and Bellford's two banks at their
## measured sizes, as the departure test lays them out.
func attach_bellford() -> void:
	GameState.flags["wend_local_route"] = true
	var so := world.orbit
	var globe := so.globe
	globe.grid = grid
	globe.terrain = field.terrain
	globe.surface = crew.surface
	globe.shore_v = 5
	var n := HubPlan.entries(PLANET).size()
	var sites: Array[Dictionary] = []
	var hubs := PackedInt32Array()
	var rot := Quaternion(Vector3.UP, grid.centers[HOME])
	for i: int in n:
		var theta := PI * (3.0 - sqrt(5.0)) * i
		var y := 1.0 - 2.0 * i / n
		var r := sqrt(1.0 - y * y)
		var cell := grid.cell_at(rot * Vector3(r * cos(theta), y, r * sin(theta)))
		hubs.append(cell)
		sites.append({"cell": cell})
		globe.cells.flags[cell] |= SphereCells.F_HUB
	crew.hubs = hubs
	crew.max_near = 0
	crew.rings = SphereWork.REGION_RINGS
	_focus = Node3D.new()
	host.add_child(_focus)
	crew.focus = _focus
	_sm = SiteManager.new()
	_owned.append(_sm)
	_sm.setup(globe, PLANET, sites, _world_seed)
	globe.site_manager = _sm
	so.sites = OrbitSites.new()
	_owned.append(so.sites)
	so.sites.sm = _sm
	so.sites.so = so
	so.crews = YardCrew.new()
	_owned.append(so.crews)
	so.crews.setup(globe)
	so.crews.crew = crew
	_yard = Yard.new()
	_owned.append(_yard)
	_yard.so = so
	_yard.sm = _sm
	_yard.sites = so.sites
	so.sites.purpose = _yard
	_scene = FlightScene.new()
	_scene.orbit = so
	host.get_tree().root.add_child(_scene)
	host.get_tree().current_scene = _scene
	Hub.invalidate_trade_cache()
	river = Bellford.new()
	_owned.append(river)
	river.so = so
	river.bridge = Bridge.new()
	_owned.append(river.bridge)
	for cell: int in grid.cells_around(HOME, 30):
		if globe.cells.has_flag(cell, SphereCells.F_HUB):
			continue
		if river.west_cells.size() < 1599:
			river.west_cells.append(cell)
		elif river.east_cells.size() < 445:
			river.east_cells.append(cell)
	Bellford.inst = river
	river._measure()
	_sm.nearest = 0
	_yard.site = 0
	_focus.global_position = grid.centers[crew.hubs[0]] * grid.radius_m
	_work_cells(_sm.regions[0].slice(1))
	world.objectives.revealed = true


func west_clean() -> int:
	if river == null:
		return 0
	river._measure()
	return int(river.totals["west"].x)


func stage() -> String:
	var early := super()
	if early != "hired" or river == null:
		return early
	if fleet.count("scoopie") < 2:
		return "robot2"
	if fleet.count("haulbug") < 1:
		return "haulbug"
	if world.hub.level < 2:
		return "base2"
	if Pace.lift_class() < Pace.SIZE_LARGE:
		return "lift"
	return "bridged" if Bellford.bridge_fixed() else "west"


## The opening, then the West Bank until `target` hexes are clean there and
## the bridge is paid for, or the time limit.
func run_west(p: Dictionary, target: int = 100) -> Dictionary:
	var first := run(p)
	if not first["hired"]:
		return report()
	attach_bellford()
	_note("west bank")
	var guard := 0
	while stage() != "bridged" and now() < float(_policy["limit_s"]) and guard < 20000:
		guard += 1
		if west_clean() >= target and stage() == "west" and not river._can_repair() and not _can_work():
			break
		if _lumi_works():
			if not _field_trip():
				_note("out of junk")
				break
		else:
			_advance(30.0)
		_yard_visit()
	return report()


func report() -> Dictionary:
	var r := super()
	r["west_clean"] = west_clean()
	r["robots"] = fleet.robot_total()
	r["gaps"] = gaps()
	r["bridged"] = river != null and Bellford.bridge_fixed()
	return r


## An automation-first player puts the scoop down once a driver sells for
## the crew, and only watches the bench.
func _lumi_works() -> bool:
	if not _policy.get("hands_off_after_driver", false) or fleet.count("haulbug") == 0 or super.stage() != "hired":
		return true
	# He picks the scoop up again only for Parts the crew cannot bring.
	var bill := _story_bill()
	return not bill.is_empty() and Currencies.missing("parts", float(bill["cost"].get("parts", 0.0))) > 0.0


# --- time and steps -------------------------------------------------------------

func _advance(seconds: float) -> void:
	if _yard == null:
		super(seconds)
		return
	_source = "tick"
	while seconds > 0.0:
		var dt := minf(seconds, 10.0)
		seconds -= dt
		GameState._physics_process(dt)
		crew.run_far(dt)
		world.hex_levels.step(dt)
		Research.update()
		Research.check_story(world)
		_check_steps()
		if now() >= _sample_due:
			_sample()
			_sample_due = now() + 10.0


func _check_steps() -> void:
	if _yard == null:
		super()
		return
	var previous := _source
	_source = "story"
	var o := world.objectives
	while o.step < o.chain.size():
		var task: Dictionary = o.chain[o.step]
		if task.has("sets_flag"):
			GameState.flags[task["sets_flag"]] = true
		if o.value_of(task) < o.target_of(task):
			break
		o.complete()
	if o.step < o.chain.size():
		o._fold_front()
	_source = previous


## With a driver the bales Lumi presses are left for it, as in play. The
## fixture weighs them at once and allows ten seconds a bale for moving on.
func _walk_s() -> float:
	if _yard != null and fleet.count("haulbug") > 0:
		return 5.0
	return super()


## Nor does he lift them onto the scale himself.
func _sale_handling_s() -> float:
	if _yard != null and fleet.count("haulbug") > 0:
		return 0.0
	return super()


# --- purchases ------------------------------------------------------------------

func _story_bill() -> Dictionary:
	match stage():
		"robot2":
			return _bay_bill("scoopie", int(GameState.stats["hexes_cleaned"]) >= 3)
		"haulbug":
			return _bay_bill("haulbug", true)
		"base2":
			var cost: Dictionary = world.hub.level_def(world.hub.level + 1)["cost"]
			return {"id": "home_level_2", "cost": cost, "ready": Hub.can_pay(cost), "act": func() -> bool: return world.hub.upgrade()}
		"lift":
			return _upgrade_bill("lift_strength", true)
		"west":
			var prompts: Array = _policy.get("crew_prompts", [])
			for i: int in prompts.size():
				if west_clean() >= int(prompts[i]) and fleet.count("scoopie") < 3 + i:
					return _bay_bill("scoopie", true)
			var cost := river.cost()
			return {"id": "wend_bridge", "cost": cost, "ready": river._can_repair() and Hub.can_pay(cost),
				"act": func() -> bool:
					river.use()
					return Bellford.bridge_fixed()}
	return super()


func _bay_bill(id: String, allowed: bool) -> Dictionary:
	var rows := BenchBots.rows(fleet, Callable()).filter(func(r: Dictionary) -> bool: return r["id"] == "build_" + id)
	var cost := {"cubes": fleet.build_cost(id).to_float(), "parts": fleet.build_parts(id).to_float()}
	if rows.is_empty():
		return {"id": id, "cost": cost, "ready": false, "act": Callable()}
	return {"id": id, "cost": cost, "ready": allowed and rows[0]["state"] == "ready", "act": rows[0].get("act", Callable())}


func _buy_story() -> bool:
	if _yard == null:
		return super()
	var bill := _story_bill()
	if bill.is_empty() or not bill["ready"]:
		return false
	var was := stage()
	_source = "buy:" + str(bill["id"])
	if not (bill["act"] as Callable).call():
		return false
	_spent(str(bill["id"]), bill["cost"], true)
	_check_steps()
	if stage() != was:
		_mark_stage(was)
	return true


## Every row a player could act on now: the workbench's upgrades and
## builds and the Bot Bay's builds and crew upgrades.
func shop_rows() -> Array:
	var rows: Array = BenchLists.upgrades(world)
	if BotBay.built():
		rows.append_array(BenchBots.rows(fleet, Callable()))
	return rows


func _optional_rows() -> Array:
	if _yard == null:
		return super()
	var kind := str(_policy["spend"])
	if kind == "thrifty":
		return []
	var bill := _story_bill()
	var story_id := "build_" + str(bill.get("id", "")) if not bill.is_empty() else ""
	var rows: Array = []
	for row: Dictionary in shop_rows():
		if row.get("state", "") != "ready" or not row.has("act") or not (row["act"] is Callable) or str(row["id"]) == story_id:
			continue
		var bay := str(row.get("cat", "")) in ["build", "crew", "bots"] or str(row["id"]).begins_with("build_") or str(row["id"]).begins_with("tier_")
		if kind == "robots" and not bay:
			continue
		if _policy["protect_bill"] and not bill.is_empty() and not BillGuard.keeps(bill["cost"], row["price"]):
			continue
		# Saving for the card: while its bill is out of reach, only small
		# rows are bought, and none that takes the Parts it is short of.
		var save := float(_policy.get("save_for_story", 0.0))
		if save > 0.0 and not bill.is_empty() and not GameState.can_afford_all(bill["cost"]):
			var price: Dictionary = row["price"]
			if float(price.get("cubes", 0.0)) > save * float(bill["cost"].get("cubes", 0.0)):
				continue
			if float(price.get("parts", 0.0)) > 0.0 and Currencies.missing("parts", float(bill["cost"].get("parts", 0.0))) > 0.0:
				continue
		rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["price"].get("cubes", 0.0)) < float(b["price"].get("cubes", 0.0)))
	return rows


# --- what the shop offers over time ---------------------------------------------

func _sample() -> void:
	var ready: Array[String] = []
	var short := 0
	var cheapest := INF
	for row: Dictionary in shop_rows():
		var state := str(row.get("state", ""))
		if state == "ready":
			ready.append(str(row["id"]))
		elif state == "short":
			short += 1
			cheapest = minf(cheapest, float((row.get("price", {}) as Dictionary).get("cubes", INF)))
	var bill := _story_bill()
	var fresh := 0
	for id: String in ready:
		var key := "%s %d" % [id, int(GameState.level_of(id)) if Economy.upgrade_defs.has(id) else fleet.robot_total()]
		if not _seen_ready.has(key):
			_seen_ready[key] = now()
			fresh += 1
	samples.append({"t": now(), "ready": ready.size(), "short": short, "fresh": fresh,
		"story_ready": not bill.is_empty() and bool(bill["ready"]), "stage": stage(),
		"cubes": _wallet("cubes"), "parts": _wallet("parts"), "west": west_clean(),
		"cheapest_short": cheapest, "robots": fleet.robot_total()})


## Longest stretches, in game seconds, each with where it began:
## nothing: no row could be bought. stale: no row came into reach that had
## not been there before. idle_money: the wallet could pay for the cheapest
## unaffordable-looking row twice over yet nothing was ready (prices are not
## what holds the player back). no_purchase: between two purchases.
func gaps() -> Dictionary:
	var out := {"nothing": [0.0, 0.0, ""], "stale": [0.0, 0.0, ""], "locked_rich": [0.0, 0.0, ""], "no_purchase": [0.0, 0.0, ""]}
	var open_since := {"nothing": -1.0, "stale": -1.0, "locked_rich": -1.0}
	var stage_at := {"nothing": "", "stale": "", "locked_rich": ""}
	for s: Dictionary in samples:
		var on := {
			"nothing": int(s["ready"]) == 0 and not s["story_ready"],
			"stale": int(s["fresh"]) == 0,
			"locked_rich": int(s["ready"]) == 0 and not s["story_ready"] and int(s["short"]) == 0 and float(s["cubes"]) >= 500.0,
		}
		for key: String in on:
			if on[key]:
				if float(open_since[key]) < 0.0:
					open_since[key] = float(s["t"])
					stage_at[key] = "%s, %d west" % [s["stage"], int(s["west"])]
				var length := float(s["t"]) - float(open_since[key]) + 10.0
				if length > float(out[key][0]):
					out[key] = [length, float(open_since[key]), stage_at[key]]
			else:
				open_since[key] = -1.0
	var last := float(_stage_t.get("hire", 0.0))
	var label := "first Scoopie"
	for p: Dictionary in purchases:
		if float(p["t"]) < last:
			continue
		if float(p["t"]) - last > float(out["no_purchase"][0]):
			out["no_purchase"] = [float(p["t"]) - last, last, "after " + label]
		last = float(p["t"])
		label = str(p["id"])
	if not samples.is_empty() and float(samples[-1]["t"]) - last > float(out["no_purchase"][0]):
		out["no_purchase"] = [float(samples[-1]["t"]) - last, last, "after " + label]
	return out
