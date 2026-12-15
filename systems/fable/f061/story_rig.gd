extends RefCounted
## F061: the Verdance story from the crash to the first rocket at Garden Row, as a small state
## machine whose every decision is asked of the game's own code.
##
## What is real here: Objectives (the migrations, catch-up, current(), value_of, complete()),
## Bellford (bank shares, thresholds, crossing_task, the banks flag from _measure), BenchTiers,
## Research.check_story, HubPlan (seen, woken, story_progress, wake), FarYard.rocket_wanted, Pace,
## YardBuilds. The state is the real GameState.
##
## What is modelled: the player's moves (below, each with the guard the game enforces), money
## (the wallet is kept full: earning is always possible while junk is left), the two river banks
## as WEST + EAST blocks with the real proportional thresholds, and Garden Row's own job list as a
## counter (clean, bench, Bot Bay, robot, then the wake).
##
## Nothing here is read by the game. No save is touched: snapshot() / restore() hold everything.

const SliceWorld := preload("res://scenes/slice.gd")
## The real bank sizes on the starter ground (tools/fable/f061/geo_probe.tscn).
const WEST := 1606
const EAST := 445
const GARDEN_STEPS := 4  # clean 4 hexes, bench, Bot Bay, one robot (data/planets.json hub_defaults)
const FULL_WALLET := 1.0e9


class StubFleet extends Fleet:
	var have: Dictionary = {}

	func robot_total() -> int:
		var n := 0
		for k: String in have:
			n += int(have[k])
		return n

	func count(type_id: String) -> int:
		return int(have.get(type_id, 0))

	func crew_size(role_id: String) -> int:
		return count("haulbug") if role_id == "haul" else robot_total() - count("haulbug")


var world: SliceWorld
var o: Objectives
var town: Bellford
var fleet: StubFleet
var cells: SphereCells
var garden: int = -1  # Garden Row's site

## Where Lumi stands: "home" (the home bank, the yard), "east" (the far bank), "garden" (Garden Row,
## on the home side: 1,867 m straight and dry from the pad on the real ground).
var at: String = "home"
var garden_jobs: int = 0
var inland: bool = true
var _west_now := 0
var _east_now := 0
## F063: a Bellford subclass to try a proposed rule without touching the game's file.
var town_script: GDScript = Bellford
var _saved: Dictionary = {}
var _profile: Dictionary
var _planet: String
var _old_inst: Bellford


func open() -> void:
	_saved = GameState.to_dict()
	_profile = CradleMode.profile
	_planet = PlanetCfg.current
	_old_inst = Bellford.inst
	PlanetCfg.current = "verdance"
	garden = FarYard.rocket_base("verdance")
	world = SliceWorld.new()
	fleet = StubFleet.new()
	world.fleet = fleet
	town = town_script.new()
	town.so = SliceOrbit.new()
	town.so.globe = OrbitPlanet.new()
	town.bridge = BellfordBridge.new()
	town.west_cells = PackedInt32Array(range(WEST))
	town.east_cells = PackedInt32Array(range(WEST, WEST + EAST))
	Bellford.inst = town


func close() -> void:
	Bellford.inst = _old_inst
	if o:
		o.free()
	town.bridge.free()
	town.so.globe.free()
	town.so.free()
	town.free()
	fleet.free()
	world.free()
	GameState.from_dict(_saved)
	CradleMode.profile = _profile
	PlanetCfg.current = _planet
	Research.reload()


## A crash landing. `p_inland` false is a globe from before the river; `local_route` false is an
## inland profile from before the "finish the home side first" route.
func fresh(p_inland: bool = true, local_route: bool = true) -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Research.reload()
	GameState.flags["onboard_brief"] = true  # the card is up: the brief itself is not under test
	if p_inland and local_route:
		GameState.flags["wend_local_route"] = true
	inland = p_inland
	at = "home"
	garden_jobs = 0
	fleet.have = {}
	_ground(0, 0)
	_fill_wallet()
	load_story()


func _ground(west: int, east: int) -> void:
	if cells == null:
		cells = SphereCells.new(WEST + EAST)
		for c: int in WEST + EAST:
			cells.set_junk(c, 1.0)
		town.so.globe.cells = cells
		_west_now = 0
		_east_now = 0
	# Only the blocks that differ from the ground as it stands are touched.
	for c: int in range(mini(west, _west_now), maxi(west, _west_now)):
		_block(c, c < west)
	for c: int in range(mini(east, _east_now), maxi(east, _east_now)):
		_block(WEST + c, c < east)
	_west_now = west
	_east_now = east
	town.so.globe.shore_v = JourneyGround.VERSION if inland else 0
	town._measure()


func _block(c: int, clean: bool) -> void:
	if clean:
		cells.set_junk(c, 0.0)
	else:
		cells.set_state(c, 0)  # set_junk alone never turns a clean block back
		cells.set_junk(c, 1.0)


func _fill_wallet() -> void:
	for id: String in ["cubes", "parts"]:
		var short := FULL_WALLET - GameState.get_currency(id).to_float()
		if short > 0.0:
			GameState.add_currency(id, BigNum.from_float(short))


func west_clean() -> int:
	return town.totals.west.x


func east_clean() -> int:
	return town.totals.east.x


## Continue: a new Objectives over the saved state, through the same steps as Objectives._ready
## (without the nodes it adds for drawing).
func load_story() -> void:
	if o:
		o.free()
	o = Objectives.new()
	o.world = world
	world.objectives = o
	o.chain = PlanetSteps.objectives(Economy.read_json(Objectives.PATH)["objectives"])
	o.step = int(GameState.flags.get("objective_step", 0))
	if not GameState.flags.has("objectives_v2"):
		if GameState.flags.has("objective_step") and (o.step > 0 or int(GameState.stats.get("cubes_cashed", 0)) > 0):
			o.step += Objectives.EARLY_ADDED
			GameState.flags["objective_step"] = o.step
		GameState.flags["objectives_v2"] = true
	o._drop_zone_step()
	o._late_rocket_steps()
	o._drop_planting_steps()
	o._journey_steps()
	o._uncount_grant()
	if not GameState.flags.get("onboard_brief", false) and o._veteran():
		GameState.flags["onboard_brief"] = true
	o.revealed = true
	o._catch_up()
	settle()


## What the game does by itself between two player moves: story unlocks, the banks flag, a step
## that opens something as it starts, and finished steps completing.
func settle() -> void:
	for _i: int in 64:
		_fill_wallet()
		Research.check_story(world)
		town._measure()
		var def := o.current()
		var sf := str(def.get("sets_flag", ""))
		if sf != "" and not GameState.flags.get(sf, false):
			GameState.flags[sf] = true
			continue
		if def.is_empty() or def.has("_ending") or def.has("_assembly"):
			return
		if o.value_of(def) >= o.target_of(def):
			var before := o.step
			o.complete()
			o._hold = 0.0
			if o.step == before:
				return
			continue
		return


func card() -> Dictionary:
	return o.current()


func card_id() -> String:
	return str(o.current().get("id", ""))


## The story through "Build the rocket" is done.
func finished() -> bool:
	return Hub.rocket_built() and o.step > _index("shuttle")


func _index(id: String) -> int:
	for i: int in o.chain.size():
		if o.chain[i].get("id") == id:
			return i
	return -1


# --- Moves ------------------------------------------------------------------------------------------

const MOVES: Array[String] = ["dump", "buy_chest", "buy_baler", "sell", "tower", "juno", "bay", "hire", "hire_haul",
	"wait", "base2", "clean", "repair", "cross", "walk_round", "go_home", "to_garden", "garden_job", "wake", "rocket"]


## Whether the game lets the player do `m` now.
func can(m: String) -> bool:
	match m:
		"dump":
			return at == "home" and Pace.dump_allowed() and int(GameState.stats.get("junk_dumps", 0)) < 3
		"buy_chest":
			return at == "home" and GameState.level_of("compartment_size") < 1 and Economy.is_unlocked("compartment_size")
		"buy_baler":
			return at == "home" and GameState.level_of("baler") < 1 and Economy.is_unlocked("baler")
		"sell":
			return at == "home" and Pace.baler_unlocked() and int(GameState.stats.get("cubes_cashed", 0)) < 3
		"tower":
			return at == "home" and SignalTower.tier() < 1
		"juno":
			return at == "home" and not GameState.flags.get("glim_repaired", false) and SignalTower.tier() >= 1
		"bay":
			return at == "home" and BenchTiers.tier() < 2 and BenchTiers.block_reason(world) == ""
		"hire":
			return at == "home" and BotBay.built() and Research.robot_unlocked("scoopie") and fleet.count("scoopie") < 2
		"hire_haul":
			return at == "home" and BotBay.built() and Research.robot_unlocked("haulbug") and fleet.count("haulbug") < 1
		"wait":
			return GameState.flags.has("first_robot_t") and not _waited() and card_id() == "haul"
		"base2":
			return at == "home" and int(GameState.world.get("hub_level", 1)) < 2
		"clean":
			if at == "garden":
				return false  # Garden Row's own ground is the garden_job counter
			return _clean_room() > 0
		"repair":
			return at == "home" and not Bellford.bridge_fixed() and Bellford.active() and town._can_repair()
		"cross":
			return at != "garden" and Bellford.bridge_fixed()
		"walk_round":
			return at != "garden" and not Bellford.bridge_fixed()
		"go_home":
			return at == "garden"
		"to_garden":
			return at == "home"  # Garden Row is a dry walk on the home side of the Wend
		"garden_job":
			return at == "garden" and not HubPlan.woken(garden) and garden_jobs < GARDEN_STEPS
		"wake":
			return at == "garden" and not HubPlan.woken(garden) and garden_jobs >= GARDEN_STEPS
		"rocket":
			return at == "garden" and FarYard.rocket_wanted("verdance", garden)
	return false


func do(m: String) -> void:
	match m:
		"dump":
			GameState.inc_stat("junk_dumps")
		"buy_chest":
			GameState.upgrades["compartment_size"] = 1
		"buy_baler":
			GameState.upgrades["baler"] = 1
		"sell":
			GameState.inc_stat("cubes_cashed")
		"tower":
			GameState.flags["signal_tower"] = 1
		"juno":
			GameState.flags["glim_repaired"] = true
			YardBuilds.mark_built("glim")
		"bay":
			BenchTiers.buy(world)
		"hire":
			fleet.have["scoopie"] = fleet.count("scoopie") + 1
			GameState.inc_stat("robots_built")
		"hire_haul":
			fleet.have["haulbug"] = 1
			GameState.inc_stat("robots_built")
		"wait":
			GameState.stats["time_played"] = float(GameState.stats.get("time_played", 0.0)) + 600.0
		"base2":
			GameState.world["hub_level"] = 2
		"clean":
			_clean()
		"repair":
			GameState.spend_all(town.cost())
			GameState.flags[Bellford.FLAG_FIXED] = true
			GameState.inc_stat("bellford_bridge")
		"cross", "walk_round":
			at = "east" if at == "home" else "home"
		"go_home":
			at = "home"
		"to_garden":
			at = "garden"
			if not HubPlan.seen(garden):
				HubPlan.state(garden)["seen"] = true
				GameState.inc_stat("hubs_seen")
		"garden_job":
			garden_jobs = GARDEN_STEPS  # the whole local list in one move
		"wake":
			HubPlan.wake("verdance", garden)
		"rocket":
			YardBuilds.mark_built("shuttle")
	settle()


func _waited() -> bool:
	return float(GameState.stats.get("time_played", 0.0)) - float(GameState.flags.get("first_robot_t", 0.0)) >= 420.0


## Counts the next clean must reach on this bank: the story's hex totals and the river's own
## thresholds. One "clean" move goes to the nearest of them, so the search stays small.
func _marks() -> Array[int]:
	var west := at == "home"
	var total := WEST if west else EAST
	var have := west_clean() if west else east_clean()
	var out: Array[int] = []
	var hexes := int(GameState.stats.get("hexes_cleaned", 0))
	for t: int in [1, 3, 4, 10]:
		if t > hexes:
			out.append(have + (t - hexes))
	if Bellford.active():
		var shares: Array[float] = [town.bank_goal()]
		if west:
			shares.append(town.west_needed())
		for s: float in shares:
			var need := town._blocks_needed(total, s)
			if need > have:
				out.append(need)
	var kept: Array[int] = []
	for n: int in out:
		if n <= total and n > have:
			kept.append(n)
	return kept


func _clean_room() -> int:
	var marks := _marks()
	if marks.is_empty():
		return 0
	return marks.min() - (west_clean() if at == "home" else east_clean())


func _clean() -> void:
	var n := _clean_room()
	if at == "home":
		_ground(_west_now + n, _east_now)
	else:
		_ground(_west_now, _east_now + n)
	GameState.stats["hexes_cleaned"] = int(GameState.stats.get("hexes_cleaned", 0)) + n


## The shortest honest play up to the walk step (the river jobs come up under it).
const TO_WALK: Array[String] = ["dump", "dump", "dump", "buy_chest", "buy_baler", "sell", "sell", "sell", "tower", "juno", "clean",
	"bay", "hire", "clean", "hire", "clean", "clean", "hire_haul", "base2"]


func play(moves: Array[String]) -> void:
	for m: String in moves:
		assert(can(m), "move not allowed here: " + m)
		do(m)


## Sets the river as an older save could hold it, then loads the story over it.
func set_river(west: int, east: int, fixed: bool, place: String) -> void:
	_ground(west, east)
	GameState.stats["hexes_cleaned"] = maxi(int(GameState.stats.get("hexes_cleaned", 0)), west + east)
	if fixed:
		GameState.flags[Bellford.FLAG_FIXED] = true
	else:
		GameState.flags.erase(Bellford.FLAG_FIXED)
	GameState.flags.erase(Bellford.FLAG_BANKS)
	at = place
	load_story()


# --- Snapshots --------------------------------------------------------------------------------------

func snapshot() -> Dictionary:
	return {"flags": GameState.flags.duplicate(true), "stats": GameState.stats.duplicate(true),
		"orbit": GameState.orbit.duplicate(true), "world": GameState.world.duplicate(true),
		"upgrades": GameState.upgrades.duplicate(true), "west": west_clean(), "east": east_clean(),
		"at": at, "garden_jobs": garden_jobs, "robots": fleet.have.duplicate(), "inland": inland,
		"step": o.step if o else 0}


func restore(s: Dictionary, reload: bool = false) -> void:
	GameState.flags = (s.flags as Dictionary).duplicate(true)
	GameState.stats = (s.stats as Dictionary).duplicate(true)
	GameState.orbit = (s.orbit as Dictionary).duplicate(true)
	GameState.world = (s.world as Dictionary).duplicate(true)
	GameState.upgrades = (s.upgrades as Dictionary).duplicate(true)
	Research._mods_size = -1
	at = s.at
	garden_jobs = s.garden_jobs
	fleet.have = (s.robots as Dictionary).duplicate()
	inland = s.inland
	_ground(int(s.west), int(s.east))
	_fill_wallet()
	if reload or o == null:
		load_story()
	else:
		o.step = int(s.step)
		o._hold = 0.0
		o._home_route = {}
		o._visiting_yard = -1


## The facts that decide what happens next, as one string. Play time, counters past their last
## threshold and one-off story bookkeeping are left out.
func key() -> String:
	var f := GameState.flags
	var bits: Array = [o.step, at, garden_jobs, west_clean(), east_clean(), fleet.count("scoopie"), fleet.count("haulbug"),
		mini(int(GameState.stats.get("junk_dumps", 0)), 3), mini(int(GameState.stats.get("cubes_cashed", 0)), 3),
		mini(int(GameState.stats.get("hexes_cleaned", 0)), 10), GameState.level_of("compartment_size"), GameState.level_of("baler"),
		SignalTower.tier(), bool(f.get("glim_repaired", false)), BenchTiers.tier(), Research.has("salvage_logic"), Research.has("haul_rig"),
		bool(f.get("haul_requested", false)), int(GameState.world.get("hub_level", 1)), Bellford.bridge_fixed(),
		bool(f.get(Bellford.FLAG_BANKS, false)), HubPlan.seen(garden), HubPlan.woken(garden), Hub.rocket_built(),
		bool(f.get("shuttle_plans", false)), f.has("first_robot_t"), _waited(), inland, bool(f.get("wend_local_route", false))]
	return str(bits)
