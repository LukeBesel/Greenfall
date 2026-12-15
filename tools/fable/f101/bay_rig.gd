extends RefCounted
## F101. A manual Bot Bay order on the real code: SphereFleet.start_order / advance_orders /
## release_order, the real SphereCrew on a bare globe, real BotBay nodes at two yards, the real
## wallet, and every other way a robot can join a yard while the paid one waits on the pad:
##   build     the instant purchase (SphereFleet.build, the robot card and bench row)
##   fab       a Bot Fabricator delivery (BotFabricator.spawn_on_globe)
##   kit       an arrival kit robot (SphereFleet.spawn_kit)
##   ride      a worker shipped in from the other yard (SphereCrew.transfer)
##   level     the base gains a level (crew cap +2)
##   continue  the save goes through JSON and back
##   tick      one frame of the order clock
##   release   Lumi presses Release at the Bay
## run(events) plays one order of those events from the same start and returns the ledger.
## `fleet_script` swaps in a SphereFleet subclass (the F101 candidate) with nothing else changed.

const HOME_CELL := 100

class Yard extends Node3D:
	var fleet: SphereFleet
	var _ruin_bits := {}

var fleet_script: Script = SphereFleet
var grid: SphereGrid
var terrain: SphereTerrain
var host: Node
var yard: Yard
var crew: SphereCrew
var fleet: SphereFleet
var lumi: Node3D
var bay: BotBay
var away_bay: BotBay
var away_cell := -1
var _saved: Array = []
var _nodes: Array[Node] = []


func _init(p_host: Node) -> void:
	host = p_host
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	terrain = SphereTerrain.new(grid, 7)
	var far := 0.0
	for c: int in range(0, grid.cell_count(), 37):
		var d: float = grid.distance_m(HOME_CELL, c)
		if d > far:
			far = d
			away_cell = c


func keep() -> void:
	_saved = [GameState.flags, GameState.stats, GameState.currencies, GameState.world, GameState.orbit]


func give_back() -> void:
	free_nodes()
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.currencies = _saved[2]
	GameState.world = _saved[3]
	GameState.orbit = _saved[4]


func free_nodes() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


## A fresh yard: `cleaners` Scoopies and `drivers` Haul Bugs at home, a base of `level`
## (crew cap 1 + 2 x level per job), two built Bays, a full wallet.
func start(cleaners: int, drivers: int = 0, level: int = 1) -> void:
	free_nodes()
	seed(101)
	GameState.flags = {"bench_tier": 2, "research": {"done": [Research.robot_requirement("scoopie"), Research.robot_requirement("haulbug")]}}
	GameState.stats = {}
	GameState.world = {"hub_level": level}
	GameState.orbit = {"bot_bays": {"1": true}}
	GameState.currencies = {"cubes": BigNum.from_float(1.0e6), "parts": BigNum.from_float(1.0e6)}
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	_nodes.append(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME_CELL
	crew.depot_cell = HOME_CELL
	crew.hubs = PackedInt32Array([HOME_CELL, away_cell])
	lumi = Node3D.new()
	host.add_child(lumi)
	_nodes.append(lumi)
	crew.focus = lumi
	yard = Yard.new()
	host.add_child(yard)
	_nodes.append(yard)
	fleet = fleet_script.new()
	yard.fleet = fleet
	fleet.world = yard
	fleet.crew = crew
	fleet.set_process(false)  # the rig owns the order clock
	yard.add_child(fleet)
	bay = _bay(BotBay.HOME, HOME_CELL)
	away_bay = _bay("1", away_cell)
	stand(HOME_CELL)
	for i: int in cleaners:
		crew.spawn("scoopie", 0, HOME_CELL, HOME_CELL, "", "clean")
	for i: int in drivers:
		crew.spawn("haulbug", 0, HOME_CELL, HOME_CELL, "", "haul")
	crew.spawn("scoopie", 0, away_cell, away_cell, "Rider", "clean")
	crew.spawn("haulbug", 0, away_cell, away_cell, "Driver", "haul")


func _bay(key: String, cell: int) -> BotBay:
	var b := BotBay.new()
	yard.add_child(b)
	b.setup(yard, key)
	var frame := SphereGrid.frame(grid.centers[cell])
	b.global_transform = Transform3D(frame * Basis(Vector3.UP, -PI * 0.5),
		crew.surface.ground(grid.centers[cell]) + frame * Vector3(8.0, 0.0, 7.6))
	return b


## Lumi stands at a yard (the fleet reads the yard from her position).
func stand(cell: int) -> void:
	lumi.global_position = crew.surface.ground(grid.centers[cell])


func money() -> Dictionary:
	return {"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float()}


func price(rid: String) -> Dictionary:
	return {"cubes": fleet.build_cost(rid).to_float(), "parts": fleet.build_parts(rid).to_float()}


## Robots of one job that belong to a yard.
func at_yard(cell: int, role: String) -> int:
	var n := 0
	for u: Dictionary in crew.robots():
		if int(u["hub"]) == cell and str(u["role"]) == role:
			n += 1
	return n


func do_continue() -> void:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))


## One event. Returns what it did: "" nothing, "berth", "refund", "refused", "built", "joined".
func event(e: String, rid: String) -> String:
	var role := Fleet.crew_of_type(rid)
	match e:
		"release":
			var had := fleet.bay_orders().has(bay.key)
			var before := fleet.count(rid)
			if not fleet.release_order(bay, rid):
				return "refused"
			if not had:
				return "refused"
			return "berth" if fleet.count(rid) == before + 1 else "refund"
		"build":
			return "built" if fleet.build(rid, bay.build_point()) != null else "refused"
		"fab":
			BotFabricator.spawn_on_globe(crew, [{"cell": HOME_CELL}], rid, 0)
			return "joined"
		"kit":
			return "joined" if not fleet.spawn_kit(rid, "Kit").is_empty() else "refused"
		"ride":
			for u: Dictionary in crew.hub_robots(away_cell):
				if str(u["role"]) == role:
					crew.transfer(u, HOME_CELL)
					return "joined"
			return "refused"
		"level":
			GameState.world["hub_level"] = int(GameState.world["hub_level"]) + 1
		"continue":
			do_continue()
		"tick":
			fleet.advance_orders(1.0 / 60.0)
	return ""


## Pays for `rid` at the home Bay with `free` berths left in its job, waits the build out, then
## plays `events` in order. The ledger: {paid, got: berth|refund|waiting|unpaid, spent, robots,
## over (robots of the job past the cap), second (a second release went through), results}.
func run(rid: String, events: Array, free: int = 1, level: int = 1, ready: bool = true) -> Dictionary:
	var cap := Fleet.crew_cap_at(level)
	var role := Fleet.crew_of_type(rid)
	start(cap - free if role == "clean" else 0, cap - free if role == "haul" else 0, level)
	var wallet := money()
	var cost := price(rid)
	var out := {"paid": cost, "got": "unpaid", "results": [], "second": false, "bought": 0}
	if not fleet.start_order(bay, rid):
		return out
	out.got = "waiting"
	fleet.advance_orders(SphereFleet.ASSEMBLY_SECONDS if ready else SphereFleet.ASSEMBLY_SECONDS - 0.5)
	var owed := {"cubes": cost.cubes, "parts": cost.parts}
	for e: String in events:
		var before := price(rid)
		var r := event(e, rid)
		(out.results as Array).append(r)
		if r == "built":
			out.bought += 1
			owed.cubes += before.cubes
			owed.parts += before.parts
		elif r in ["berth", "refund"]:
			if out.got != "waiting":
				out.second = true
			out.got = r
			if r == "refund":
				owed.cubes -= cost.cubes
				owed.parts -= cost.parts
	var now := money()
	out["spent"] = {"cubes": wallet.cubes - now.cubes, "parts": wallet.parts - now.parts}
	out["owed"] = owed
	out["robots"] = at_yard(HOME_CELL, role)
	out["over"] = maxi(0, at_yard(HOME_CELL, role) - Fleet.crew_cap_at(int(GameState.world["hub_level"])))
	out["order_left"] = fleet.bay_orders().has(bay.key)
	return out


## Every order of every subset of `pool` (each event at most once).
static func orders(pool: Array) -> Array:
	var out: Array = [[]]
	var grow: Array = [[]]
	for depth: int in pool.size():
		var next: Array = []
		for seq: Array in grow:
			for e: String in pool:
				if not seq.has(e):
					next.append(seq + [e])
		out.append_array(next)
		grow = next
	return out
