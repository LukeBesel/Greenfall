extends RefCounted
## C236-C240 (Claude 2, Timing model): one rig for the five IDs.
##
##   RefTimeline   the reference model: what every world clock should read after a list of real
##                 frames (length, Engine.time_scale, tree paused, loading screen, launch film).
##                 Integer arithmetic only, so it cannot drift.
##   partition()   the same elapsed time cut into frames eight ways (seeded).
##   PlayClock     drives the production play clock (GameState._physics_process) by hand, with the
##                 engine's own calls to it switched off, and counts EventBus.sim_tick.
##   CrewTown      a real SphereCrew on a real SphereGrid with seeded junk (after opus/O050's
##                 fleet_ledger.gd, ea48eaf3), played as far records or sent away (the real
##                 OrbitCrews.catch_up / RemoteProgress.arrive).
##   BayYard       a real SphereFleet + BotBay (after opus/O105's rig, 7544bb2f) whose _process is
##                 called by hand, so a Bay order meets its boundary on a chosen frame.
##
## Nothing here names a file outside res:// except through SaveManager's dev_dir.

const HZ := 120
## One model unit = 1 / (HZ * 1000) s of game time: a physics step at time scale 1.000 is 1000.
const UNITS_PER_S := 120000
const TICK_UNITS := 12000  # one 0.1 s play tick (GameState.SIM_HZ = 10)


class RefTimeline:
	var hz := 120
	var max_steps := 8
	var accum := 0  # real time not yet turned into physics steps, in us * hz
	var sim_units := 0  # play time not yet turned into ticks
	var ticks := 0  # play ticks: stats.time_played = ticks / 10
	var physics_steps := 0
	var frame_us := 0.0  # game time handed to a pausable node's _process
	var work_us := 0.0  # game time handed to the crew and the Bay orders (Loader / launching gates)
	var real_us := 0
	var dropped_us := 0.0  # real time the engine's step limit threw away
	var max_ticks_in_frame := 0

	## One real frame. scale_pm = Engine.time_scale x 1000. Returns the physics steps it ran.
	func frame(us: int, scale_pm: int = 1000, paused: bool = false, loader: bool = false, launching: bool = false) -> int:
		real_us += us
		accum += us * hz
		@warning_ignore("integer_division")
		var steps: int = accum / 1000000
		accum -= steps * 1000000
		var process_us := float(us)
		if steps > max_steps:
			var extra := steps - max_steps
			process_us -= extra * 1.0e6 / hz
			dropped_us += extra * 1.0e6 / hz
			steps = max_steps
		physics_steps += steps
		if paused:
			return steps
		var game_us := process_us * scale_pm / 1000.0
		frame_us += game_us
		if not loader and not launching:
			work_us += game_us
		if not loader:
			var before := ticks
			sim_units += steps * scale_pm
			@warning_ignore("integer_division")
			var n: int = sim_units / TICK_UNITS
			sim_units -= n * TICK_UNITS
			ticks += n
			max_ticks_in_frame = maxi(max_ticks_in_frame, ticks - before)
		return steps


## `total_us` of real time cut into frames. Every kind sums to total_us exactly.
static func partition(total_us: int, kind: String, rng: RandomNumberGenerator) -> PackedInt64Array:
	var out := PackedInt64Array()
	var left := total_us
	while left > 0:
		var f := 16667
		match kind:
			"u240": f = 4167
			"u144": f = 6944
			"u60": f = 16667
			"u30": f = 33333
			"u15": f = 66667
			"jit": f = rng.randi_range(4000, 40000)
			"spiky": f = 16667 if rng.randf() > 0.05 else rng.randi_range(50000, 250000)
			"crawl": f = rng.randi_range(90000, 400000)
		f = mini(f, left)
		out.append(f)
		left -= f
	return out


const KINDS: Array[String] = ["u240", "u144", "u60", "u30", "u15", "jit", "spiky", "crawl"]


## The production play clock, stepped by hand.
class PlayClock:
	var ticks := 0
	var _keep: Array = []
	var _was := true

	func take() -> void:
		_was = GameState.is_physics_processing()
		GameState.set_physics_process(false)
		_keep = [GameState._sim_accum, GameState._clock, GameState.stats.get("time_played", 0.0)]
		GameState._sim_accum = 0.0
		ticks = 0
		EventBus.sim_tick.connect(_on_tick)

	func give() -> void:
		if EventBus.sim_tick.is_connected(_on_tick):
			EventBus.sim_tick.disconnect(_on_tick)
		GameState._sim_accum = _keep[0]
		GameState._clock = _keep[1]
		GameState.set_physics_process(_was)

	func _on_tick(_dt: float) -> void:
		ticks += 1

	## `steps` physics steps of one frame at `scale` (what the engine does: step x time_scale each).
	func steps(n: int, scale: float = 1.0, hz: int = 120) -> void:
		for i: int in n:
			GameState._physics_process(scale / hz)

	func played() -> float:
		return float(GameState.stats.get("time_played", 0.0))


class Yard extends Node3D:
	var launching := false
	var fleet: SphereFleet
	var _ruin_bits := {}


## A town's crew on a real globe with seeded junk in its region; everything else is clean.
class CrewTown:
	const HOME := 100
	var host: Node
	var grid: SphereGrid
	var crew: SphereCrew
	var focus: Node3D
	var surface: SphereSurface
	var region: PackedInt32Array
	var yard: Yard

	func _init(p_host: Node, p_grid: SphereGrid, terrain: SphereTerrain, p_seed: int, fleet: Array, lo: float = 0.4, hi: float = 1.0) -> void:
		host = p_host
		grid = p_grid
		seed(p_seed)
		var rng := RandomNumberGenerator.new()
		rng.seed = p_seed
		var cells := SphereCells.new(grid.cell_count())
		cells.state.fill(1)
		cells.junk.fill(0.0)
		surface = SphereSurface.new(grid.radius_m)
		surface.height_fn = terrain.height
		surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
		surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
		JunkCube.planet_radius = grid.radius_m
		crew = SphereCrew.new()
		crew.visuals = false
		host.add_child(crew)
		crew.set_process(false)  # the test steps it
		crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
		crew.hub_cell = HOME
		crew.depot_cell = HOME
		region = crew.filter_land(HOME, SphereWork.region(grid, cells, HOME, crew.rings))
		for c: int in region:
			cells.state[c] = 0
			cells.set_junk(c, rng.randf_range(lo, hi))
		cells.refresh_all()
		focus = Node3D.new()
		host.add_child(focus)
		crew.focus = focus
		focus.global_position = surface.ground(-grid.centers[HOME])  # Lumi at the antipode: far records
		for f: Array in fleet:
			crew.spawn(str(f[0]), int(f[1]), HOME, HOME)

	func close() -> void:
		crew.free()
		focus.free()
		if yard != null:
			yard.free()

	func on_ground() -> float:
		var s := 0.0
		for c: int in region:
			s += crew.cells.junk[c] * SphereWork.UNITS_PER_CELL
		return s

	## Units the crew holds that have left the ground and are not sold yet.
	func in_hand() -> float:
		var s := 0.0
		for u: Dictionary in crew.units:
			s += float(u.get("hopper", 0.0))
		return s

	## The real OrbitCrews on a bare OrbitPlanet (no junk view, no site manager, no world).
	func orbit_crews() -> OrbitCrews:
		var globe := OrbitPlanet.new()
		globe.grid = grid
		globe.cells = crew.cells
		var oc := OrbitCrews.new()
		oc.setup(globe)
		oc.crew = crew
		oc.set_meta("c236_globe", globe)
		return oc

	static func free_crews(oc: OrbitCrews) -> void:
		var globe: Object = oc.get_meta("c236_globe")
		oc.free()
		globe.free()


## Real SphereFleet and one BotBay at the town's hub. The fleet's _process is called by hand.
class BayYard:
	var town: CrewTown
	var fleet: SphereFleet
	var bay: BotBay
	var toasts: Array[String] = []

	func _init(p_town: CrewTown) -> void:
		town = p_town
		town.yard = Yard.new()
		town.host.add_child(town.yard)
		fleet = SphereFleet.new()
		town.yard.fleet = fleet
		fleet.world = town.yard
		fleet.crew = town.crew
		town.crew.world = town.yard
		town.yard.add_child(fleet)
		fleet.set_process(false)
		bay = BotBay.new()
		town.yard.add_child(bay)
		bay.setup(town.yard, BotBay.HOME)
		bay.set_process(false)
		var frame := SphereGrid.frame(town.grid.centers[CrewTown.HOME])
		bay.global_transform = Transform3D(frame, town.surface.ground(town.grid.centers[CrewTown.HOME]) + frame * Vector3(8.0, 0.0, 7.6))
		EventBus.toast.connect(_on_toast)

	func close() -> void:
		if EventBus.toast.is_connected(_on_toast):
			EventBus.toast.disconnect(_on_toast)

	func _on_toast(text: String, _kind: String = "") -> void:
		toasts.append(text)

	func ready_toasts() -> int:
		var n := 0
		for t: String in toasts:
			if t.contains("ready!"):
				n += 1
		return n

	func left() -> float:
		return float(fleet.bay_orders().get(bay.key, {}).get("left", -1.0))

	## One frame of the fleet, through its real gates.
	func frame(delta: float) -> void:
		fleet._process(delta)

	## The save format's effect on the order book (JSON, as SaveManager.write_dict).
	func save_load() -> void:
		var key := "bay_orders_" + PlanetSteps.planet()
		if GameState.flags.has(key):
			GameState.flags[key] = JSON.parse_string(JSON.stringify(GameState.flags[key]))


## Exact decimal check helper: |a - b| in ulps of b (0 when equal).
static func ulps(a: float, b: float) -> float:
	if a == b:
		return 0.0
	var e := absf(b) * 2.220446049250313e-16
	return absf(a - b) / maxf(e, 5.0e-324)
