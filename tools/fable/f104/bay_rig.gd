extends Node3D
## F104 rig. The real SphereFleet orders, the real BenchBots rows and a real
## ListDetail panel on a small real crew, driven by scripted presses.
##
## Time is virtual: wait() advances the order clock, the panel's own refresh
## cadence (0.25 s) and the panel's double-press guard together, so thousands of
## bursts run in seconds. test_fable_104 checks one burst against the wall clock.

const PressGate := preload("res://systems/fable/f104/press_gate.gd")
const ROW := "build_scoopie"
const REFRESH_MS := 250


class Yard extends Node3D:
	var fleet: SphereFleet
	var _ruin_bits := {}


var grid: SphereGrid
var terrain: SphereTerrain
var crew: SphereCrew
var fleet: SphereFleet
var bay: BotBay
var yard: Yard
var panel: ListDetail
var gate: RefCounted  # null = the game as it is
## The proposed one-line hook in ListDetail._do: the gate hears every press.
## false = the gate only wraps the row's action (what new files alone can do).
var hook_panel: bool = true
var now_ms: int = 0
var _since_refresh: int = 0
var _saved: Array = []
var _lumi: Node3D
var _so: Node

# The ledger of one run.
var finished: int = 0  # orders whose clock reached zero
var starts: int = 0  # accepted paid orders
var releases: int = 0  # accepted releases that put a robot in the crew
var refunds: int = 0  # accepted releases that paid the order back
var burst_buys: int = 0  # a paid order accepted in the same burst as a release
var trace: Array[String] = []
var _burst_released: bool = false
var _last_press: int = -1000000000
## Gap that ends a burst for the ledger (same as the gate's default).
var burst_gap_ms: int = PressGate.QUIET_MS


func prepare() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	terrain = SphereTerrain.new(grid, 7)
	_saved = [GameState.flags, GameState.stats, GameState.currencies]


func restore() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.currencies = _saved[2]


## A fresh yard, crew, Bay and wallet. `wallet` = how many Scoopies it can pay.
func reset(wallet: float = 20.0, with_gate: bool = false) -> void:
	for c: Node in get_children():
		remove_child(c)
		c.free()
	GameState.flags = {"bench_tier": 2, "research": {"done": [Research.robot_requirement("scoopie")]}}
	GameState.stats = {}
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = SphereCrew.new()
	crew.visuals = false
	add_child(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	_lumi = Node3D.new()
	add_child(_lumi)
	_lumi.global_position = surface.ground(grid.centers[100])
	crew.focus = _lumi
	yard = Yard.new()
	add_child(yard)
	fleet = SphereFleet.new()
	yard.fleet = fleet
	fleet.world = yard
	fleet.crew = crew
	fleet.set_process(false)  # the rig owns the order clock
	yard.add_child(fleet)
	GameState.currencies = {"cubes": fleet.build_cost("scoopie").mul_f(wallet), "parts": fleet.build_parts("scoopie").mul_f(wallet)}
	var frame := SphereGrid.frame(grid.centers[100])
	bay = BotBay.new()
	yard.add_child(bay)
	bay.setup(yard)
	bay.global_transform = Transform3D(frame * Basis(Vector3.UP, -PI * 0.5),
		_lumi.global_position + frame * Vector3(8.0, 0.0, 7.6))
	var so := SliceOrbit.new()
	yard.add_child(so)
	so.w = yard
	so.crews = OrbitCrews.new()
	so.add_child(so.crews)
	so.crews.crew = crew
	so._queue_home_obstacles()
	gate = PressGate.new() if with_gate else null
	now_ms = 0
	_since_refresh = 0
	finished = 0
	starts = 0
	releases = 0
	refunds = 0
	burst_buys = 0
	paid_cubes = 0.0
	trace.clear()
	_burst_released = false
	_last_press = -1000000000
	panel = null
	open_panel()
	_start_cubes = GameState.get_currency("cubes").to_float()


func order() -> Dictionary:
	return fleet.bay_orders().get(bay.key, {})


## A paid order with `left_s` on its clock (0 = ready), made by the real calls.
func seed_order(left_s: float) -> void:
	assert(fleet.start_order(bay, "scoopie"))
	starts += 1
	paid_cubes += float(order().paid.cubes)
	_tick(SphereFleet.ASSEMBLY_SECONDS - left_s)
	panel.refresh()


## A new panel, as after the Bots list is rebuilt. Its press guard starts empty.
func open_panel() -> void:
	if panel:
		remove_child(panel)
		panel.free()
	panel = ListDetail.new()
	panel.world = yard
	var point: Callable = bay.build_point
	if gate:
		panel.provider = func() -> Array: return PressGate.rows(fleet, point, gate, func() -> int: return now_ms)
	else:
		panel.provider = func() -> Array: return BenchBots.rows(fleet, point)
	panel.categories = BenchBots.CATS
	panel.modules = true
	panel.set_process(false)  # the rig owns the refresh cadence
	add_child(panel)
	panel.refresh()
	_since_refresh = 0
	trace.append("open")


func _tick(seconds: float) -> void:
	var was := float(order().get("left", 0.0))
	fleet.advance_orders(seconds)
	if was > 0.0 and float(order().get("left", 1.0)) == 0.0:
		finished += 1


func wait(ms: int) -> void:
	var left := ms
	while left > 0:
		var step := mini(left, REFRESH_MS - _since_refresh)
		_tick(step / 1000.0)
		now_ms += step
		panel._did_ms -= step  # the panel's guard reads the wall clock
		_since_refresh += step
		left -= step
		if _since_refresh >= REFRESH_MS:
			_since_refresh = 0
			panel.refresh()
	trace.append("wait %d" % ms)


## One press of the action button on the Scoopie row. Returns what it did:
## "start", "release", "refund" or "" (nothing accepted).
func press() -> String:
	if now_ms - _last_press >= burst_gap_ms:
		_burst_released = false
	_last_press = now_ms
	var had := not order().is_empty()
	var price := float(order().paid.cubes) if had else 0.0
	var robots := crew.robots().size()
	if gate and hook_panel:
		gate.touch(bay.key, now_ms)
	panel._do(ROW)
	var has := not order().is_empty()
	var did := ""
	if had and not has:
		did = "release" if crew.robots().size() > robots else "refund"
		if did == "release":
			releases += 1
		else:
			refunds += 1
			paid_cubes -= price
		_burst_released = true
	elif not had and has:
		did = "start"
		starts += 1
		paid_cubes += float(order().paid.cubes)
		if _burst_released:
			burst_buys += 1
	trace.append("press" + ("" if did == "" else " = " + did))
	return did


## Cubes the ledger says were paid and not returned.
var paid_cubes: float = 0.0
var _start_cubes: float = 0.0


func wallet_spent() -> float:
	return _start_cubes - GameState.get_currency("cubes").to_float()


## Runs a script of "P" (press), "a" (wait 100 ms), "b" (wait 500 ms),
## "c" (wait 1 s), "O" (rebuild the panel).
func play(script: String) -> void:
	for ch: String in script:
		match ch:
			"P": press()
			"a": wait(100)
			"b": wait(500)
			"c": wait(1000)
			"O": open_panel()
			"S": GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))  # Continue


## What must hold after any script. Returns the broken rules ("" = none).
func audit() -> Array[String]:
	var bad: Array[String] = []
	if releases + refunds > finished:
		bad.append("more releases (%d) than finished orders (%d)" % [releases + refunds, finished])
	if crew.robots().size() != releases:
		bad.append("robots %d, accepted releases %d" % [crew.robots().size(), releases])
	if absf(wallet_spent() - paid_cubes) > 0.001:
		bad.append("wallet is down %.2f cubes, orders account for %.2f" % [wallet_spent(), paid_cubes])
	if starts != releases + refunds + (0 if order().is_empty() else 1):
		bad.append("starts %d do not match" % starts)
	return bad
