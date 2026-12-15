extends RefCounted
## F011. Closed-loop simulation of the Verdance opening, from the crash to
## the first hired Scoopie, on the game's own rules: SphereField pieces and
## bites, Compartment, Economy.evaluate_cube, Pace dumps, Depot sales,
## Goals and Objectives rewards, SignalTower, HubBuilds, BenchTiers' kit,
## the bench's own rows (BenchLists, BenchBots) and the Bot Bay's hire.
##
## The loop is closed over a player policy: every second of scooping,
## waiting on the Perfect cue, pressing, walking to the yard and shopping
## advances the same game clock that pays the crew and the goals, and every
## purchase is the bench row's own action. The simulation never credits a
## currency itself (tests/test_fable_011.gd reads this file to prove it).
##
## What is modelled, not played: walking is distance over Lumi's real
## move_speed between a block's centre and the yard, the press is decided
## from a reaction time against the real perfect_window_s, and shopping is
## a fixed pause. tools/fable/f011/compare_walk.py measures that error
## against the real-input walk (--walk-opening-full).

const SliceWorld := preload("res://scenes/slice.gd")
const BillGuard := preload("res://systems/fable/f011/bill_guard.gd")
const HOME := 100
const STAGES: Array[String] = ["chest", "baler", "power", "tower", "juno", "bay", "hire", "hired"]
## Sources that may raise a balance. "setup" is the new game itself.
const CREDIT_SOURCES: Array[String] = ["setup", "scoop", "dump", "sale", "story", "tick", "build", "buy", "dig", "haul"]

var world: SliceWorld
var field: SphereField
var crew: SphereCrew
var fleet: SphereFleet
var player: Patch
var grid: SphereGrid
var host: Node

var events: Array[Dictionary] = []
var ledger: Dictionary = {}
var purchases: Array[Dictionary] = []
var lowest := {"cubes": 0.0, "parts": 0.0}
var start := {"cubes": 0.0, "parts": 0.0}
var bad_credits: Array[String] = []
var presses := {"perfect": 0, "early": 0, "late_ok": 0, "late_penalized": 0, "other": 0}
var loads := 0
var trips := 0
var walk_s := 0.0
var work_s := 0.0
var wait_s := 0.0
var shop_s := 0.0

var _policy: Dictionary
var _rng := RandomNumberGenerator.new()
var _saved: Dictionary
var _restore: Dictionary
var _owned: Array[Object] = []
var _cells := PackedInt32Array()
var _here := HOME
var _carried: Array[Dictionary] = []
var finds := 0
var sold := 0
var digs := 0
var _left: Array[Dictionary] = []
var _left_cell := HOME
var _left_at := Vector3.ZERO
var _source := "setup"
var _balance := {"cubes": 0.0, "parts": 0.0}
var _stage_t: Dictionary = {}
var _open := false


static func policy(overrides: Dictionary = {}) -> Dictionary:
	var p := {
		"name": "thrifty",
		## Median delay between the Perfect cue and the press, and its
		## log-normal spread. perfect_window_s (0.74) is the game's pause.
		"reaction_ms": 320.0,
		"reaction_sigma": 0.0,
		## Share of bales where attention lapses and the press comes late.
		"lapse": 0.0,
		"lapse_ms": 1500.0,
		## Share of bales pressed before the band (an impatient press).
		"early": 0.0,
		## Share of Lumi's move_speed used on the way to the yard and back.
		"walk": 1.0,
		"shop_s": 5.0,
		## Press Juno's first block in place and carry only afterwards.
		"press_in_place": true,
		## Buried robot parts. "never"; "pinged": dig one when the detector
		## sounds where Lumi works (parts.json detector.range); "hunt": also
		## walk up to 150 m for one while the story bill is short of Parts,
		## as tools/walk_opening.gd does.
		"dig": "hunt",
		## Seconds before the first scoop: the walk to the broken workbench
		## and its repair, which the fixture starts after (the real walk
		## buys Chest Size 29.9 s in, this loop's first load takes 9.7 s).
		"intro_s": 20.0,
		## Handling the rules do not time: stepping between pieces and
		## aiming (per load), and lifting a bale onto the scale (per sale).
		## Both are FITTED to the 320 ms real walk, not derived, and checked
		## against the 900 ms walk (docs/fable/F011.md, "Model error").
		"handle_s": 2.0,
		"sale_s": 4.0,
		## thrifty: story purchases only. perks: Carry Stack and Bale
		## Pressure. juno: her Lantern and Scanner. impulsive: any row the
		## bench shows as ready.
		"spend": "thrifty",
		## Optional rows are bought before the story purchase.
		"optional_first": false,
		## The first stage in which optional rows are bought at all.
		"optional_from": "chest",
		## Proposed rule: an optional row is refused while it would put an
		## affordable story bill out of reach.
		"protect_bill": false,
		## Proposed rule: the kit is the first Scoopie, prepaid. The hire
		## happens with the Bay, before anything else can spend the kit.
		"kit_voucher": false,
		## Stages after which the save is written and read back.
		"reload_after": [],
		"seed": 1,
		"limit_s": 3600.0,
	}
	p.merge(overrides, true)
	return p


## Builds the fixture under `parent`. Call close() when done: it restores
## every autoload this touches.
func open(parent: Node, world_seed: int = 4471) -> void:
	host = Node.new()
	parent.add_child(host)
	_saved = GameState.to_dict()
	_restore = {
		"profile": CradleMode.profile, "planet": PlanetCfg.current, "clock": GameState._clock,
		"accum": GameState._sim_accum, "income": GameState._income_log.duplicate(),
		"crew_sales": GameState._crew_sales.duplicate(),
	}
	PlanetCfg.current = "verdance"
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Research.reload()
	world = SliceWorld.new()
	_owned.append(world)
	world.hub = Hub.new()
	world.hub.visuals = false
	host.add_child(world.hub)
	world.depot = Depot.new()
	world.depot.world = world
	host.add_child(world.depot)
	player = Patch.new()
	_owned.append(player)
	world.orbit = SliceOrbit.new()
	_owned.append(world.orbit)
	world.orbit.w = world
	var globe := OrbitPlanet.new()
	_owned.append(globe)
	world.orbit.globe = globe
	grid = SphereGrid.for_hex_size(5, 10.0)
	var terrain := SphereTerrain.new(grid, world_seed)
	globe.cells = SphereCells.new(grid.cell_count())
	globe.cells.set_junk(HOME, 0.0)
	field = SphereField.new(grid, terrain, globe.cells, world_seed)
	globe.field = field
	world.field = field
	_cells = grid.cells_within(grid.centers[HOME], StartArea.radius_m(), HOME)
	for cell: int in _cells:
		field.small_only[cell] = true
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	crew.set_process(false)
	crew.setup(grid, globe.cells, field, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.cell_cleaned.connect(world.orbit.on_hex_clean.bind(true))
	fleet = SphereFleet.new()
	_owned.append(fleet)
	fleet.crew = crew
	fleet.world = world
	world.fleet = fleet
	world.hex_levels = HexLevels.new()
	_owned.append(world.hex_levels)
	world.hex_levels.world = world
	world.hex_levels.sparse = true
	world.hex_levels.celebrate = false
	world.hex_levels.setup()
	world.goals = Goals.new()
	world.goals.world = world
	world.goals.driven = true
	host.add_child(world.goals)
	world.objectives = Objectives.new()
	_owned.append(world.objectives)
	world.objectives.world = world
	world.objectives.chain = PlanetSteps.objectives(Economy.read_json(Objectives.PATH)["objectives"])
	world.lumi_level = LumiLevel.new()
	world.lumi_level.world = world
	host.add_child(world.lumi_level)
	world.tutorial = Tutorial.new()
	_owned.append(world.tutorial)
	world.tutorial.world = world
	_balance = {"cubes": _wallet("cubes"), "parts": _wallet("parts")}
	lowest = _balance.duplicate()
	start = _balance.duplicate()
	EventBus.currency_changed.connect(_on_currency)
	_open = true


func close() -> void:
	if not _open:
		return
	_open = false
	EventBus.currency_changed.disconnect(_on_currency)
	host.queue_free()
	for o: Object in _owned:
		if is_instance_valid(o) and not (o is RefCounted):
			if o is Node:
				(o as Node).queue_free()
			else:
				o.free()
	_owned.clear()
	CradleMode.profile = _restore["profile"]
	PlanetCfg.current = _restore["planet"]
	GameState.from_dict(_saved)
	GameState._clock = _restore["clock"]
	GameState._sim_accum = _restore["accum"]
	GameState._income_log = _restore["income"]
	GameState._crew_sales = _restore["crew_sales"]
	Research.reload()


func now() -> float:
	return float(GameState.stats["time_played"])


func stage() -> String:
	if GameState.level_of("compartment_size") == 0:
		return "chest"
	if GameState.level_of("baler") == 0:
		return "baler"
	if SignalTower.tier() == 0:
		return "power" if int(GameState.stats["cubes_cashed"]) < 3 else "tower"
	if not HubBuilds.is_built(world, "glim"):
		return "juno"
	if not BotBay.built():
		return "bay"
	return "hire" if fleet.robot_total() == 0 else "hired"


## Plays one policy to the first hire (or the time limit) and returns the
## report. One run per open().
func run(p: Dictionary) -> Dictionary:
	_policy = policy(p)
	_rng.seed = int(_policy["seed"])
	# The engine's own physics frames tick the play clock between open()
	# and here. Start on a whole tick at zero so two runs can be compared.
	GameState._sim_accum = 0.0
	GameState.stats["time_played"] = 0.0
	# The crew draws bale materials and rescans from the global generator.
	seed(int(_policy["seed"]) * 7919 + 17)
	Camp.set_bench_ok(true)
	world.tutorial._process(0.0)
	_note("start")
	_advance(float(_policy["intro_s"]))
	var guard := 0
	while stage() != "hired" and now() < float(_policy["limit_s"]) and guard < 5000:
		guard += 1
		if not _field_trip():
			_note("out of junk")
			break
		_yard_visit()
	return report()


func report() -> Dictionary:
	var bay := float(_stage_t.get("bay", -1.0))
	var hire := float(_stage_t.get("hire", -1.0))
	return {
		"policy": str(_policy.get("name", "")), "hired": stage() == "hired",
		"stage": stage(), "stage_t": _stage_t.duplicate(),
		"bay_s": bay, "hire_s": hire, "stall_s": hire - bay if bay >= 0.0 and hire >= 0.0 else -1.0,
		"loads": loads, "trips": trips, "presses": presses.duplicate(),
		"walk_s": walk_s, "work_s": work_s, "wait_s": wait_s, "shop_s": shop_s,
		"cubes": _wallet("cubes"), "parts": _wallet("parts"), "left_in_field": _left.size(),
		"finds": finds, "digs": digs, "sold": sold,
		"start": start.duplicate(), "lowest": lowest.duplicate(), "ledger": ledger.duplicate(true),
		"bad_credits": bad_credits.duplicate(), "purchases": purchases.duplicate(true),
		"clean": int(GameState.stats["hexes_cleaned"]),
		"earned": BigNum.from_serialized(GameState.stats["cubes_earned_total"]).to_float(),
	}


# --- the ledger ---------------------------------------------------------------

func _wallet(id: String) -> float:
	return GameState.get_currency(id).to_float()


func _on_currency(id: String, amount: BigNum) -> void:
	if not _balance.has(id):
		return
	var value := amount.to_float()
	var delta := value - float(_balance[id])
	_balance[id] = value
	lowest[id] = minf(float(lowest[id]), value)
	if is_zero_approx(delta):
		return
	var key := _source.get_slice(":", 0)
	if not ledger.has(_source):
		ledger[_source] = {"cubes": 0.0, "parts": 0.0, "spent_cubes": 0.0, "spent_parts": 0.0}
	if delta > 0.0:
		ledger[_source][id] += delta
		if not (key in CREDIT_SOURCES):
			bad_credits.append("%s +%.2f %s at %.1fs" % [_source, delta, id, now()])
	else:
		ledger[_source]["spent_" + id] -= delta


func _note(what: String) -> void:
	events.append({"t": now(), "what": what, "cubes": _wallet("cubes"), "parts": _wallet("parts"),
		"loads": loads, "clean": int(GameState.stats["hexes_cleaned"]), "walk": walk_s, "work": work_s})


func _mark_stage(done: String) -> void:
	if not _stage_t.has(done):
		_stage_t[done] = now()
		_note("done " + done)
		if done in (_policy["reload_after"] as Array):
			_reload()


## Continue: the save is written and read back through GameState, and the
## goal chain is rebuilt from it, as the title's Continue does.
func _reload() -> void:
	_source = "reload"
	GameState.from_dict(GameState.to_dict())
	world.goals.load_chain()
	_balance = {"cubes": _wallet("cubes"), "parts": _wallet("parts")}
	_note("continue")


# --- time ---------------------------------------------------------------------

func _advance(seconds: float) -> void:
	_source = "tick"
	while seconds > 0.0:
		var dt := minf(seconds, 10.0)
		seconds -= dt
		GameState._physics_process(dt)
		if fleet.robot_total() > 0:
			crew.run_far(dt, 0.5)
			Research.check_story(world)
		world.hex_levels.step(dt)
		_check_steps()


func _check_steps() -> void:
	var previous := _source
	_source = "story"
	var objectives := world.objectives
	while objectives.step < objectives.chain.size():
		var goal: Dictionary = objectives.chain[objectives.step]
		if goal["id"] == "base2" or objectives.value_of(goal) < objectives.target_of(goal):
			break
		objectives.complete()
	_source = previous


# --- field work ---------------------------------------------------------------

var _at := Vector3.ZERO
const RING := 6
var _ring := 0
var _order := PackedInt32Array()
var _ordered := false
var _next := 0
var _block := -1


## The next piece Lumi takes. Before Juno marks a block he works outward
## from the pad, nearest junk first, whatever hex it lies in (the real walk
## spreads its first loads over the hexes round the yard). For "clean one
## block" he stays on the block the card outlines: the hex he has cleaned
## most (Objectives picks the focus hex the same way).
func _pick() -> int:
	if not _ordered:
		_ordered = true
		_at = _drop_point()
		_ring = 0
		_order.clear()
		_next = 0
		var pad := _at
		var cells: Array = Array(_cells)
		cells.sort_custom(func(x: int, y: int) -> bool:
			return field.hex_center(x).distance_squared_to(pad) < field.hex_center(y).distance_squared_to(pad))
		_cells = PackedInt32Array(cells)
	if _policy["press_in_place"] and stage() == "bay" and int(GameState.stats["hexes_cleaned"]) < 1:
		if _block < 0:
			var best := -1.0
			for cell: int in _cells:
				if not field.is_clean(cell) and field.removed_fraction(cell) > best:
					best = field.removed_fraction(cell)
					_block = cell
		if _block >= 0:
			for pid: int in field.hex_pieces[_block]:
				if field.piece_alive[pid] != 0 and Pace.can_lift(field, pid):
					return pid
	while true:
		while _next < _order.size():
			var pid := _order[_next]
			if field.piece_alive[pid] != 0 and Pace.can_lift(field, pid):
				return pid
			_next += 1
		if _ring >= _cells.size():
			return -1
		# The next six hexes outward (a ring round the pad at the start),
		# their pieces taken nearest the bin first.
		var rows: Array = []
		for cell: int in _cells.slice(_ring, _ring + RING):
			for pid: int in field.materialize(cell):
				rows.append([field.piece_pos[pid].distance_squared_to(_drop_point()), pid])
		_ring += RING
		rows.sort()
		for row: Array in rows:
			_order.append(row[1])
	return -1


## Points the scoop at another list of hexes (F012 moves on to the West Bank).
func _work_cells(cells: PackedInt32Array) -> void:
	_cells = cells
	_ordered = false
	_block = -2


func _can_work() -> bool:
	return not _ordered or _next < _order.size() or _ring < _cells.size()


## One bite, as Patch._take_piece makes it. False when the starter area is
## empty.
func _scoop() -> bool:
	while true:
		var pid := _pick()
		if pid < 0:
			return false
		_here = field.piece_hex[pid]
		_at = field.piece_pos[pid]
		var cell := field.piece_hex[pid]
		var kind: String = Economy.junk_ids[field.piece_type[pid]]
		var volume := field.bite(pid)
		var clean := field.remove_piece(pid) if field.is_whole_take(pid, volume) else field.check_clean(cell)
		field.cells.set_junk(cell, 0.0 if clean else 1.0 - field.removed_fraction(cell))
		_source = "scoop"
		if clean:
			world.orbit.on_hex_clean(cell, true)
		player.compartment.reserve(volume)
		player.compartment.add(kind, volume)
		_maybe_part(kind)
		world.salvage_materials(kind, volume)
		GameState.add_junk_removed(kind, volume)
		EventBus.junk_scooped.emit(kind, Vector3.ZERO)
		world.tutorial._progress("scoop")
		return true
	return false


## Patch._maybe_salvage_part: electronics (and rarely metal) sometimes
## hold a usable robot part. The rolls come from the policy's generator.
func _maybe_part(kind: String) -> void:
	var chance := float(Economy.robot_cfg.get("part_drop", {}).get(kind, 0.0))
	if _rng.randf() >= chance:
		return
	var rarities: Array = Economy.parts.get("rarities", [])
	var roll := _rng.randf() * 100.0
	var rarity := 0
	var acc := 0.0
	for i: int in rarities.size():
		acc += float(rarities[i]["weight"])
		if roll <= acc:
			rarity = i
			break
	var type := _rng.randi() % (Economy.parts.get("types", [1]) as Array).size()
	RobotParts.salvage(type, rarity)
	finds += 1
	_note("find")


## Walks to the nearest buried part in reach and digs it up, as
## PartDetector.dig and Patch._on_part_found do. False when none is near.
func _dig() -> bool:
	var how := str(_policy["dig"])
	if how == "never":
		return false
	var cfg: Dictionary = Economy.parts.get("detector", {})
	var reach := float(cfg.get("range", 16.0))
	if how == "hunt":
		var bill := _story_bill()
		if bill.is_empty() or Currencies.missing("parts", float(bill["cost"].get("parts", 0.0))) <= 0.0:
			return false
		reach = 150.0
	var at := _at if _ordered else _drop_point()
	var idx := field.nearest_part(at, reach)
	if idx < 0 or field.part_found[idx] != 0:
		return false
	var seconds := 2.0 * field.part_distance(idx, at) / maxf(player.stat("move_speed") * float(_policy["walk"]), 0.1) \
		+ float(cfg.get("dig_time", 1.3))
	walk_s += seconds
	_advance(seconds)
	_source = "dig"
	field.part_found[idx] = 1
	GameState.inc_stat("parts_found")
	RobotParts.salvage(field.part_type[idx], field.part_rarity[idx])
	digs += 1
	_note("dig")
	_check_steps()
	return true


func _reaction_s() -> float:
	var ms := float(_policy["reaction_ms"])
	var sigma := float(_policy["reaction_sigma"])
	if sigma > 0.0:
		ms *= exp(_rng.randfn(0.0, sigma))
	if _rng.randf() < float(_policy["lapse"]):
		ms += float(_policy["lapse_ms"])
	return ms / 1000.0


## Fills the chest once. Before the Baler the chest is held to full. With
## it, the press comes from the policy's reaction to the real Perfect cue:
## inside perfect_window_s nothing more is scooped, past it the held scoop
## takes another bite per scoop period until the press lands.
func _fill() -> bool:
	var chest := player.compartment
	var capacity := player.capacity()
	var band: Array = Economy.cube_rules.get("perfect_band", [0.9, 1.0])
	var window := float(Economy.cube_rules.get("perfect_window_s", 0.74))
	var period := 1.0 / maxf(player.stat("scoop_rate"), 0.5)
	var baler := Pace.baler_unlocked()
	var early_at := -1.0
	if baler and _rng.randf() < float(_policy["early"]):
		early_at = _rng.randf_range(Pace.PRESS_SOON, float(band[0]))
	var pulses := 0
	var extra_wait := 0.0
	var how := "other"
	while chest.can_accept(capacity):
		var before := chest.reserved_fill()
		if not _scoop():
			if chest.is_empty():
				return false
			break
		pulses += 1
		if not baler:
			continue
		if chest.entered_band(before, capacity, band) and chest.can_accept(capacity):
			var react := _reaction_s()
			if react <= window:
				extra_wait += react
				how = "perfect"
				break
			# The pause is over: the held scoop keeps biting until the press.
			extra_wait += window
			var late := 1 + int(floor((react - window) / period))
			for bite: int in late:
				if not chest.can_accept(capacity) or not _scoop():
					break
				pulses += 1
			how = "late"
			break
		if early_at >= 0.0 and chest.ratio(capacity) >= early_at and chest.ratio(capacity) < float(band[0]):
			extra_wait += _reaction_s()
			how = "early"
			break
	loads += 1
	var seconds := ceilf(float(pulses) / player.stat("pickup_count")) * period + float(_policy["handle_s"])
	work_s += seconds
	wait_s += extra_wait
	if baler:
		seconds += Patch.CUBE_TIME
		work_s += Patch.CUBE_TIME
	_advance(seconds + extra_wait)
	if not baler:
		return true
	var info := Economy.evaluate_cube(chest.take_all(), capacity)
	if info["perfect"]:
		GameState.inc_stat("perfect_cubes")
		how = "perfect"
	elif info["lumpy"]:
		GameState.inc_stat("lumpy_cubes")
		how = "late_penalized" if info["penalized"] else "late_ok"
	elif how == "late":
		how = "late_ok"
	if info["pure"]:
		GameState.inc_stat("pure_cubes")
	GameState.inc_stat("cubes_made")
	presses[how] = int(presses.get(how, 0)) + 1
	EventBus.cube_made.emit(info)
	_carried.append(info)
	return true


## The walk between where Lumi last worked and the bin and scale. Both
## stand at the yard's edge, about yard (-8, 2) on the start pad (the spot
## tools/walk_opening.gd reports), not at the pad's centre.
func _walk_s() -> float:
	var metres := maxf(_at.distance_to(_drop_point()), 2.0)
	return metres / maxf(player.stat("move_speed") * float(_policy["walk"]), 0.1)


const YARD_DROP := Vector2(-8.0, 2.0)

func _drop_point() -> Vector3:
	var pad := field.hex_center(HOME)
	var frame := SphereGrid.frame(grid.centers[HOME])
	return pad + frame.x * YARD_DROP.x + frame.z * YARD_DROP.y


## Out to the junk, as many loads as Lumi can carry, and back to the yard
## where the chest is emptied or the bales are weighed.
func _field_trip() -> bool:
	_dig()
	# Juno's first marked block is pressed where Lumi stands, as the card
	# asks: the bales wait there and nothing is carried until it is clean.
	if _policy["press_in_place"] and stage() == "bay" and int(GameState.stats["hexes_cleaned"]) < 1:
		if not _fill():
			return false
		_left.append_array(_carried)
		_left_cell = _here
		_left_at = _at
		_carried.clear()
		_check_steps()
		return true
	if not _left.is_empty():
		# Fetch what was left there, a stack at a time.
		var cell := _at
		_at = _left_at
		while _carried.size() < maxi(1, player.carry_cap()) and not _left.is_empty():
			_carried.append(_left.pop_back())
		var fetch := 2.0 * _walk_s()
		_at = cell
		trips += 1
		walk_s += fetch
		_advance(fetch)
		_sell_carried()
		return true
	if not Pace.baler_unlocked():
		if not _fill():
			return false
	else:
		while _carried.size() < maxi(1, player.carry_cap()):
			if not _fill():
				if _carried.is_empty():
					return false
				break
	var there_and_back := 2.0 * _walk_s()
	trips += 1
	walk_s += there_and_back
	_advance(there_and_back)
	if Pace.dump_allowed() and not player.compartment.is_empty():
		_source = "dump"
		Pace.dump_compartment(player, Vector3.ZERO)
	_sell_carried()
	return true


func _sale_handling_s() -> float:
	return float(_policy["sale_s"])


func _sell_carried() -> void:
	if not _carried.is_empty():
		var handling := _sale_handling_s() * _carried.size()
		sold += _carried.size()
		work_s += handling
		_advance(handling)
	for info: Dictionary in _carried:
		_source = "sale"
		# The fixture has no intake animation to dispose of the bale.
		var bale := JunkCube.create(info["value"], info)
		world.depot._cash(bale)
		bale.free()
	_carried.clear()
	_check_steps()
	world.tutorial._process(0.0)


# --- the yard -----------------------------------------------------------------

## The next story purchase: {id, cost, ready, act}. "power" has none.
func _story_bill() -> Dictionary:
	match stage():
		"chest":
			return _upgrade_bill("compartment_size", int(GameState.stats.get("junk_dumps", 0)) >= 1)
		"baler":
			return _upgrade_bill("baler", true)
		"tower":
			var cost := SignalTower.next_cost()
			return {"id": "tower", "cost": cost, "ready": GameState.can_afford_all(cost), "act": _raise_tower}
		"juno":
			return _build_bill("glim", 0)
		"bay":
			return _build_bill("bot_bay", 1)
		"hire":
			var rows := BenchBots.rows(fleet, Callable()).filter(func(r: Dictionary) -> bool: return r["id"] == "build_scoopie")
			var cost := {"cubes": fleet.build_cost("scoopie").to_float(), "parts": fleet.build_parts("scoopie").to_float()}
			if rows.is_empty():
				return {"id": "scoopie", "cost": cost, "ready": false, "act": Callable()}
			return {"id": "scoopie", "cost": cost, "ready": rows[0]["state"] == "ready", "act": rows[0]["act"]}
	return {}


func _upgrade_bill(id: String, allowed: bool) -> Dictionary:
	var cost := {"cubes": Economy.upgrade_cost(id).to_float()}
	return {"id": id, "cost": cost, "ready": allowed and Economy.is_unlocked(id) and GameState.can_afford_all(cost),
		"act": func() -> bool: return Economy.buy_upgrade(id) == 1}


func _build_bill(id: String, min_hexes: int) -> Dictionary:
	var entry := HubBuilds.entry(world, id)
	var cost: Dictionary = entry["cost"]
	return {"id": id, "cost": cost,
		"ready": Hub.can_pay(cost) and int(GameState.stats["hexes_cleaned"]) >= min_hexes,
		"act": func() -> bool: return HubBuilds.build(world, id)}


var _tower: SignalTower
var _juno: GlimDirector

func _raise_tower() -> bool:
	if _tower == null:
		_tower = SignalTower.new()
		host.add_child(_tower)
	_tower._use()
	if SignalTower.tier() == 0:
		return false
	_juno = GlimDirector.new()
	_owned.append(_juno)
	YardBuilds.events.built.connect(_juno._on_yard_built)
	_juno._tick_repair()
	return true


func _buy_story() -> bool:
	var bill := _story_bill()
	if bill.is_empty() or not bill["ready"]:
		return false
	var was := stage()
	_source = "build:" + str(bill["id"]) if was in ["juno", "bay"] else "buy:" + str(bill["id"])
	if not (bill["act"] as Callable).call():
		return false
	_spent(str(bill["id"]), bill["cost"], true)
	if was == "juno":
		if _juno:
			YardBuilds.events.built.disconnect(_juno._on_yard_built)
		# GlimDirector does this when the repair's flight ends: from here
		# the bench lists Juno's own upgrades.
		Glim.set_found(true)
		GameState.flags.erase("glim_repair_pending")
	Research.check_story(world)
	_check_steps()
	world.tutorial._process(0.0)
	_mark_stage(was)
	if was == "bay" and _policy["kit_voucher"]:
		_buy_story()
	return true


func _spent(id: String, cost: Dictionary, story: bool) -> void:
	purchases.append({"t": now(), "id": id, "story": story, "cost": cost.duplicate(),
		"cubes": _wallet("cubes"), "parts": _wallet("parts")})
	shop_s += float(_policy["shop_s"])
	_advance(float(_policy["shop_s"]))


## Optional rows exactly as the workbench lists them.
func _optional_rows() -> Array:
	var kind := str(_policy["spend"])
	if kind == "thrifty" or STAGES.find(stage()) < STAGES.find(str(_policy["optional_from"])):
		return []
	var bill := _story_bill()
	var rows: Array = []
	for row: Dictionary in BenchLists.upgrades(world):
		if row.get("state", "") != "ready" or not row.has("act"):
			continue
		var id := str(row["id"])
		if kind == "perks" and not (id in ["carry_stack", "compactor_pressure"]):
			continue
		if kind == "juno" and not (id in ["glim_light", "glim_scan"]):
			continue
		if id in ["compartment_size", "baler"] and stage() in ["chest", "baler"]:
			continue  # the story purchase itself
		if _policy["protect_bill"] and not bill.is_empty() and not BillGuard.keeps(bill["cost"], row["price"]):
			continue
		rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["price"].get("cubes", 0.0)) < float(b["price"].get("cubes", 0.0)))
	return rows


func _buy_optional() -> bool:
	var rows := _optional_rows()
	if rows.is_empty():
		return false
	var row: Dictionary = rows[0]
	_source = "buy:" + str(row["id"])
	if not (row["act"] as Callable).call():
		return false
	_spent(str(row["id"]), row["price"], false)
	return true


func _yard_visit() -> void:
	if int(GameState.stats["cubes_cashed"]) >= 3:
		_mark_stage("power")
	var guard := 0
	while guard < 64:
		guard += 1
		if _policy["optional_first"]:
			if _buy_optional() or _buy_story():
				continue
		elif _buy_story() or _buy_optional():
			continue
		break


## Story rows only, stopping when `until` is reached (the tests use it to
## stand at a stage with the wallet the play produced).
func _yard_visit_until(until: String) -> void:
	if int(GameState.stats["cubes_cashed"]) >= 3:
		_mark_stage("power")
	while stage() != until and _buy_story():
		pass
