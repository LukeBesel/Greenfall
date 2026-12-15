extends RefCounted
## [F061] A small world for the story from the crash to Garden Row. The story rules are the game's
## own: the real Objectives (current, value_of, complete, the load migrations and _catch_up), the
## real Bellford crossing rules on real SphereCells, BenchTiers.buy, YardBuilds.build,
## Research.check_story and HubPlan. Only the player's hands are modelled: each move below is one
## thing a player can do, allowed by the same gate the game checks. Money is never short here (the
## search is about order and flags, not prices).
##
## A state is the saved dictionaries (flags, stats, world, orbit, upgrades) plus where Lumi stands,
## how many blocks of each bank are clean and how many robots work. snapshot() / restore() copy it.

const WEST := "west"
const EAST := "east"
const GARDEN := "garden"
## Garden Row is on the home side by construction: JourneyGround.choose_shore only takes a shore
## whose straight line from the home pad crosses no water, the carved river included.
const GARDEN_BANK := WEST
const HEX_MARKS: Array[int] = [0, 1, 3, 4, 10, 20]
const MOVES: Array[String] = ["repair_bench", "dump", "buy_chest", "buy_baler", "sell", "tower", "juno", "clean",
	"bot_bay", "scoopie", "haulbug", "wait", "base2", "west_bank", "bridge", "cross", "east_bank", "walk", "walk_home",
	"garden_work", "wake", "rocket", "other_town", "mk2", "reload"]


class CrewCount extends Node:
	var robots := {"scoopie": 0, "haulbug": 0}
	func robot_total() -> int:
		return int(robots.scoopie) + int(robots.haulbug)
	func count(type_id: String) -> int:
		return int(robots.get(type_id, 0))


class Yard extends Node:
	var fleet: Node
	var hub: Node
	var goals: Node
	var hud: Node
	var patch: Node3D
	var depot: Node3D
	var modal := false
	func any_modal_open() -> bool:
		return modal


var world: Yard
var town: Bellford
var cells: SphereCells
var ob: Objectives
var loc := WEST
var west := 0
var east := 0
var west_total := 1600
var east_total := 600
var river := true
var garden_site := 1  # the site the plan gives hub order 2 (set in open)
var other_sites: Array[int] = []  # the next two towns of the plan: a walker can wake them first
var garden_clean := 0  # hexes cleaned at Garden Row since arriving
var garden_robots := 0  # robots built at Garden Row's own Bot Bay
var guard: GDScript = null  # systems/fable/f061/plans_guard.gd, or null for the game as it is
var inland := true
var _saved: Array = []
var _old_town: Bellford
var _old_planet := ""
var _drawn := Vector2i.ZERO


func open(parent: Node, p_west: int = 1600, p_east: int = 600) -> void:
	west_total = p_west
	east_total = p_east
	for e: Dictionary in HubPlan.entries("verdance"):
		if int(e.get("order", 0)) == 2:
			garden_site = int(e.get("site", 1))
		elif int(e.get("order", 0)) in [3, 4]:
			other_sites.append(int(e.get("site", -1)))
	_saved = [GameState.flags, GameState.stats, GameState.world, GameState.orbit, GameState.upgrades, GameState.currencies]
	_old_town = Bellford.inst
	_old_planet = PlanetCfg.current
	PlanetCfg.current = "verdance"
	world = Yard.new()
	parent.add_child(world)
	world.fleet = CrewCount.new()
	world.add_child(world.fleet)
	var mast := Node.new()
	mast.name = "SignalTower"
	world.add_child(mast)
	town = Bellford.new()
	town.so = SliceOrbit.new()
	town.so.globe = OrbitPlanet.new()
	town.bridge = BellfordBridge.new()
	town._registered = true
	cells = SphereCells.new(west_total + east_total)
	town.so.globe.cells = cells
	town.west_cells = PackedInt32Array(range(west_total))
	town.east_cells = PackedInt32Array(range(west_total, west_total + east_total))


func close() -> void:
	if ob:
		ob.free()
	Bellford.inst = _old_town
	PlanetCfg.current = _old_planet
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.world = _saved[2]
	GameState.orbit = _saved[3]
	GameState.upgrades = _saved[4]
	GameState.currencies = _saved[5]
	town.bridge.free()
	town.so.globe.free()
	town.so.free()
	town.free()
	world.free()


# --- States ------------------------------------------------------------------------------------

## The first second after WREN's crash message on a new landing.
func fresh() -> Dictionary:
	return start({"flags": {"wend_local_route": true, "verdance_repair_route": true, "onboard_brief": true}})


## A state from saved dictionaries (missing ones are empty) and model fields, loaded like Continue.
func start(d: Dictionary) -> Dictionary:
	GameState.flags = (d.get("flags", {}) as Dictionary).duplicate(true)
	GameState.stats = (d.get("stats", {}) as Dictionary).duplicate(true)
	GameState.world = (d.get("world", {}) as Dictionary).duplicate(true)
	GameState.orbit = (d.get("orbit", {"hub_plan": {}}) as Dictionary).duplicate(true)
	GameState.upgrades = (d.get("upgrades", {}) as Dictionary).duplicate(true)
	loc = str(d.get("loc", WEST))
	river = bool(d.get("river", true))
	inland = bool(d.get("inland", true))
	(world.fleet as CrewCount).robots = (d.get("robots", {"scoopie": 0, "haulbug": 0}) as Dictionary).duplicate()
	garden_clean = int(d.get("garden_clean", 0))
	garden_robots = int(d.get("garden_robots", 0))
	_place()
	_banks(int(d.get("west", 0)), int(d.get("east", 0)))
	load_objectives()
	settle()
	return snapshot()


func snapshot() -> Dictionary:
	return {"flags": GameState.flags.duplicate(true), "stats": GameState.stats.duplicate(true),
		"world": GameState.world.duplicate(true), "orbit": GameState.orbit.duplicate(true),
		"upgrades": GameState.upgrades.duplicate(true), "loc": loc, "west": west, "east": east,
		"river": river, "inland": inland, "robots": (world.fleet as CrewCount).robots.duplicate(), "step": ob.step,
		"garden_clean": garden_clean, "garden_robots": garden_robots}


func restore(s: Dictionary) -> void:
	GameState.flags = (s.flags as Dictionary).duplicate(true)
	GameState.stats = (s.stats as Dictionary).duplicate(true)
	GameState.world = (s.world as Dictionary).duplicate(true)
	GameState.orbit = (s.orbit as Dictionary).duplicate(true)
	GameState.upgrades = (s.upgrades as Dictionary).duplicate(true)
	loc = s.loc
	river = s.river
	inland = s.inland
	(world.fleet as CrewCount).robots = (s.robots as Dictionary).duplicate()
	garden_clean = int(s.garden_clean)
	garden_robots = int(s.garden_robots)
	_place()
	_banks(int(s.west), int(s.east))
	_wallet()
	ob.step = int(s.step)
	ob._hold = 0.0


func _place() -> void:
	town.so.globe.shore_v = 5 if inland else 4
	Bellford.inst = town if river else null
	_wallet()


func _wallet() -> void:
	GameState.currencies = {"cubes": BigNum.from_float(1.0e9), "parts": BigNum.from_float(1.0e9)}


## Clean the first `w` west blocks and the first `e` east blocks, the rest dirty, then count them
## the way the town does.
func _banks(w: int, e: int) -> void:
	for c: int in range(mini(w, _drawn.x), maxi(w, _drawn.x)):
		_block(c, c < w)
	for c: int in range(mini(e, _drawn.y), maxi(e, _drawn.y)):
		_block(west_total + c, c < e)
	_drawn = Vector2i(w, e)
	west = w
	east = e
	if river:
		town._measure()


func _block(c: int, clean: bool) -> void:
	if not clean:
		cells.set_state(c, 0)  # set_junk alone leaves a once-clean block clean
	cells.set_junk(c, 0.0 if clean else 1.0)


## A stable text for a state: equal states give equal keys whatever order they were reached in.
func key(s: Dictionary) -> String:
	var f: Dictionary = (s.flags as Dictionary).duplicate(true)
	for noise: String in ["chapters_seen", "walk_from_m"]:
		f.erase(noise)
	var st: Dictionary = (s.stats as Dictionary).duplicate(true)
	if f.has("first_robot_t"):
		f["first_robot_t"] = "waited" if float(st.get("time_played", 0.0)) - float(f["first_robot_t"]) >= 420.0 else "new"
	st.erase("time_played")
	return _canon([f, st, s.world, s.orbit, s.upgrades, s.loc, s.west, s.east, s.robots, s.step, s.garden_clean, s.garden_robots])


func _canon(v: Variant) -> String:
	if v is Dictionary:
		var ks: Array = (v as Dictionary).keys()
		ks.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		var parts: PackedStringArray = []
		for k: Variant in ks:
			parts.append(str(k) + ":" + _canon(v[k]))
		return "{" + ",".join(parts) + "}"
	if v is Array:
		var parts: PackedStringArray = []
		for e: Variant in v:
			parts.append(_canon(e))
		return "[" + ",".join(parts) + "]"
	if v is float and float(v) == floorf(float(v)):
		return str(int(v))
	return str(v)


# --- The game's own rules ---------------------------------------------------------------------

## What Objectives._ready does to a save before the first frame, without the scene.
func load_objectives() -> void:
	if ob:
		ob.free()
	ob = Objectives.new()
	ob.world = world
	var cfg: Dictionary = Economy.read_json(Objectives.PATH)
	ob.chain = PlanetSteps.objectives(cfg.get("objectives", []))
	ob.step = int(GameState.flags.get("objective_step", 0))
	if not GameState.flags.has("objectives_v2"):
		if GameState.flags.has("objective_step") and (ob.step > 0 or int(GameState.stats.get("cubes_cashed", 0)) > 0):
			ob.step += Objectives.EARLY_ADDED
			GameState.flags["objective_step"] = ob.step
		GameState.flags["objectives_v2"] = true
	ob._drop_zone_step()
	ob._late_rocket_steps()
	ob._drop_planting_steps()
	ob._journey_steps()
	ob._uncount_grant()
	if guard != null:
		guard.apply(ob)
	if not GameState.flags.get("onboard_brief", false) and ob._veteran():
		GameState.flags["onboard_brief"] = true
	if GameState.flags.get("onboard_brief", false):
		ob.revealed = true
		ob._catch_up()


## The frames after a move: Juno's build opens with the tower, story plans arrive, the banks are
## counted, and the card completes what holds (Objectives._refresh without its drawing).
func settle() -> void:
	for i: int in 64:
		if not GameState.flags.get("glim_ready", false) and SignalTower.tier() >= 1:
			GameState.flags["glim_ready"] = true
		Research.check_story(world)
		if river:
			town._measure()
		var def: Dictionary = ob.current()
		if def.is_empty():
			return
		var flag := str(def.get("sets_flag", ""))
		if flag != "" and not GameState.flags.get(flag, false):
			GameState.flags[flag] = true
			continue
		if ob.value_of(def) < ob.target_of(def) or def.has("_home_route"):
			return
		ob._hold = 0.0
		ob.complete()
	push_error("[F061] the card never settled")


func card() -> Dictionary:
	return ob.current()


func card_id() -> String:
	return str(card().get("id", ""))


func step_id() -> String:
	return str(ob.chain[ob.step].get("id", "")) if ob.step < ob.chain.size() else "past the chain"


func index_of(id: String) -> int:
	for i: int in ob.chain.size():
		if str(ob.chain[i].get("id", "")) == id:
			return i
	return -1


## Past "Recover the lift coil": the stretch this search covers is over.
func arrived() -> bool:
	return ob.step > index_of("hub_wake_2")


func _hexes() -> int:
	return int(GameState.stats.get("hexes_cleaned", 0))


func _clean_to(n: int) -> void:
	if n > _hexes():
		GameState.stats["hexes_cleaned"] = n


func _bench() -> bool:
	return Camp.bench_ok()


func _at_home() -> bool:
	return loc == WEST


func _bridge_ok() -> bool:
	return river and Bellford.bridge_fixed()


func west_marks() -> Array[int]:
	var out: Array[int] = [0]
	if river:
		for share: float in [town.west_needed(), town.bank_goal()]:
			var n := town._blocks_needed(west_total, share)
			if n not in out:
				out.append(n)
	out.sort()
	return out


func east_marks() -> Array[int]:
	var out: Array[int] = [0]
	if river:
		out.append(town._blocks_needed(east_total, town.bank_goal()))
	return out


func _next_mark(marks: Array[int], now: int) -> int:
	for m: int in marks:
		if m > now:
			return m
	return -1


## Whether a player in this state can make `move` at all (never about money).
func can(move: String) -> bool:
	match move:
		"repair_bench":
			return _at_home() and not _bench()
		"dump":
			return _at_home() and Pace.dump_allowed() and int(GameState.stats.get("junk_dumps", 0)) < 3
		"buy_chest":
			return _at_home() and _bench() and GameState.level_of("compartment_size") < 1
		"buy_baler":
			return _at_home() and _bench() and GameState.level_of("baler") < 1
		"sell":
			return _at_home() and Pace.baler_unlocked() and int(GameState.stats.get("cubes_cashed", 0)) < 3
		"tower":
			return _at_home() and SignalTower.tier() < 1
		"juno":
			return _at_home() and YardBuilds.listed("glim", _level()) and not YardBuilds.built("glim") \
				and YardBuilds.block_reason("glim", _level()) == ""
		"clean":
			return _at_home() and _next_mark(HEX_MARKS, _hexes()) > 0
		"bot_bay":
			return _at_home() and _bench() and BenchTiers.tier() < 2 and BenchTiers.can_buy(world)
		"scoopie":
			return _at_home() and BotBay.built() and Research.robot_unlocked("scoopie") and _robots("scoopie") - garden_robots < 2
		"haulbug":
			return _at_home() and BotBay.built() and Research.robot_unlocked("haulbug") and _robots("haulbug") < 1
		"wait":
			return GameState.flags.has("first_robot_t") \
				and float(GameState.stats.get("time_played", 0.0)) - float(GameState.flags["first_robot_t"]) < 420.0
		"base2":
			return _at_home() and _bench() and _level() < 2
		"west_bank":
			return river and _at_home() and _next_mark(west_marks(), west) > 0
		"bridge":
			return river and _at_home() and not Bellford.bridge_fixed() and town._can_repair()
		"cross":
			return _bridge_ok() and loc in [WEST, EAST]
		"east_bank":
			return river and loc == EAST and _next_mark(east_marks(), east) > 0
		"walk":
			return loc == GARDEN_BANK
		"walk_home":
			return loc == GARDEN
		"garden_work":
			return loc == GARDEN and not HubPlan.woken(garden_site) and not garden_next().is_empty()
		"wake":
			return loc == GARDEN and not HubPlan.woken(garden_site) and garden_next().is_empty() and not supply_short(garden_site)
		"rocket":
			return loc == GARDEN and FarYard.rocket_wanted("verdance", garden_site)
		"other_town":
			return loc != GARDEN and _next_other() >= 0 and not supply_short(_next_other())
		"mk2":
			return _at_home() and _bench() and RocketTiers.tier() < 2 and RocketTiers.can_refit()
		"reload":
			return true
	return false


## The first thing Garden Row's own list (HubPlan.chain) still asks for before the Windpump wakes,
## counted the way HubPurpose.steps counts it. {} when only the wake is left.
func garden_next() -> Dictionary:
	for step: Dictionary in HubPlan.chain("verdance", garden_site):
		match str(step.get("do", "")):
			"clean":
				if garden_clean < int(step.get("hexes", 8)):
					return step
			"build":
				if not FarYard.is_built(garden_site, str(step.get("id", "bench"))):
					return step
			"robot":
				if garden_robots < int(step.get("count", 1)):
					return step
	return {}


func _garden_step(step: Dictionary) -> void:
	match str(step.get("do", "")):
		"clean":
			_clean_to(_hexes() + int(step.hexes) - garden_clean)
			garden_clean = int(step.hexes)
		"build":
			FarYard.mark_built(garden_site, str(step.get("id", "bench")))
		"robot":
			garden_robots += 1
			(world.fleet as CrewCount).robots["scoopie"] = _robots("scoopie") + 1
			GameState.inc_stat("robots_built")


## HubPurpose.needs_supply_upgrade: one more wake needs a better rocket, except for the lift coil's
## own base while no rocket stands.
func supply_short(site: int) -> bool:
	return HubPlan.at_limit("verdance") and not (site == FarYard.rocket_base("verdance") and not Hub.rocket_built())


func _next_other() -> int:
	for site: int in other_sites:
		if not HubPlan.woken(site):
			return site
	return -1


func _level() -> int:
	return int(GameState.world.get("hub_level", 1))


func _robots(type_id: String) -> int:
	return int((world.fleet as CrewCount).robots.get(type_id, 0))


## Makes the move (the caller asked can() first), then lets the game settle.
func make(move: String) -> void:
	match move:
		"repair_bench":
			Camp.set_bench_ok(true)
			GameState.inc_stat("bench_repaired")
		"dump":
			GameState.inc_stat("junk_dumps")
		"buy_chest":
			_upgrade("compartment_size")
		"buy_baler":
			_upgrade("baler")
		"sell":
			GameState.inc_stat("cubes_cashed")
		"tower":
			GameState.flags["signal_tower"] = 1
			GameState.inc_stat("signal_tower_tiers")
		"juno":
			if YardBuilds.build("glim", _level()):
				GameState.flags["glim_repaired"] = true  # GlimDirector._on_yard_built
		"clean":
			_clean_to(_next_mark(HEX_MARKS, _hexes()))
		"bot_bay":
			BenchTiers.buy(world)
		"scoopie", "haulbug":
			(world.fleet as CrewCount).robots[move] = _robots(move) + 1
			GameState.inc_stat("robots_built")
		"wait":
			GameState.stats["time_played"] = float(GameState.flags["first_robot_t"]) + 420.0
		"base2":
			GameState.world["hub_level"] = 2
		"west_bank":
			_banks(_next_mark(west_marks(), west), east)
			_clean_to(west + east)
		"bridge":
			town.use()
		"cross":
			loc = EAST if loc == WEST else WEST
		"east_bank":
			_banks(west, _next_mark(east_marks(), east))
			_clean_to(west + east)
		"walk":
			loc = GARDEN
			HubPlan.state(garden_site)["seen"] = true
			GameState.stats["hubs_seen"] = maxi(1, int(GameState.stats.get("hubs_seen", 0)))
		"walk_home":
			loc = GARDEN_BANK
		"garden_work":
			_garden_step(garden_next())
		"wake":
			HubPlan.wake("verdance", garden_site)
		"rocket":
			GameState.orbit["rocket_site"] = garden_site  # FarYard.build_rocket
			YardBuilds.mark_built("shuttle")
		"other_town":
			var site := _next_other()
			HubPlan.state(site)["seen"] = true
			HubPlan.wake("verdance", site)
		"mk2":
			GameState.flags["rocket_tier"] = 2
		"reload":
			GameState.flags["objective_step"] = ob.step
			load_objectives()
	_wallet()
	settle()


func _upgrade(id: String) -> void:
	GameState.upgrades[id] = GameState.level_of(id) + 1
	GameState.inc_stat("upgrades_bought")
