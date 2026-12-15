extends GutTest
## F044: one bale's raw value followed to its receipt on every way to the home scale
## (Lumi's hands, a Haul Bug straight to the scale, a Haul Bug onto the belt), with the
## scale's rate changing during the trip and a Continue in the middle. Receipts are
## compared per bale against raw value x the rate at the sale, never as wallet totals.

const HOME := 100
const KINDS := {
	"plain": {"value": 20.0, "info": {"dominant": "metal", "volume": 12.0}},
	"pure": {"value": 40.0, "info": {"dominant": "glass", "volume": 12.0, "pure": true}},
	"perfect": {"value": 30.0, "info": {"dominant": "plastic", "volume": 18.0, "perfect": true}},
	"lumpy": {"value": 16.0, "info": {"dominant": "rubber", "volume": 9.0, "lumpy": true}},
}
const ROUTES: Array[String] = ["hand", "direct", "belt"]
const CHANGES: Array[String] = ["none", "rate_up", "continue", "continue_rate_up"]


class Yard extends Node3D:
	var launching := false
	var hub := Hub.new()
	var depot := Depot.new()
	var _cubes_root := Node3D.new()

	func add_cube(c: JunkCube) -> void:
		_cubes_root.add_child(c)


var crew: SphereCrew
var yard: Yard
var pickup: int
var receipts: Array[float] = []
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.upgrades, GameState.stats, GameState.currencies,
		GameState._income_log, SphereCrew.active, JunkCube.planet_radius, GameState.world]
	GameState.world = {}
	GameState.flags = {}
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	receipts.clear()
	var grid := SphereGrid.for_freq(32, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var surface := SphereSurface.new(grid.radius_m)
	JunkCube.planet_radius = grid.radius_m
	yard = Yard.new()
	add_child_autofree(yard)
	yard._cubes_root.name = "Cubes"
	yard.add_child(yard._cubes_root)
	crew = SphereCrew.new()
	crew.visuals = false
	yard.add_child(crew)
	crew.setup(grid, cells, null, surface)
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.bale_view = SphereBales.new()
	crew.bale_view.crew = crew
	crew.bale_view.set_process(false)
	crew.add_child(crew.bale_view)
	crew.world = yard
	yard.hub.visuals = false
	yard.add_child(yard.hub)
	yard.hub.level = 2
	yard.depot.bare = true
	yard.depot.world = yard
	yard.depot.value_bonus = 0.25  # stands in for the bin's level: the scale's own rate
	yard.depot.set_physics_process(false)
	yard.add_child(yard.depot)
	var origin := grid.centers[HOME]
	yard.depot.global_transform = Transform3D(SphereGrid.frame(origin), surface.ground(origin))
	pickup = grid.cell_at(SphereMath.advance(origin, SphereGrid.frame(origin).x, 60.0 / grid.radius_m)[0])
	EventBus.cube_cashed.connect(_scale_receipt)
	crew.bale_cashed.connect(_crew_receipt)


func after_each() -> void:
	EventBus.cube_cashed.disconnect(_scale_receipt)
	GameState.flags = _old[0]
	GameState.upgrades = _old[1]
	GameState.stats = _old[2]
	GameState.currencies = _old[3]
	GameState._income_log = _old[4]
	SphereCrew.active = _old[5]
	JunkCube.planet_radius = _old[6]
	GameState.world = _old[7]


func _scale_receipt(v: BigNum, _at: Vector3) -> void:
	receipts.append(v.to_float())


func _crew_receipt(v: float) -> void:
	receipts.append(v)


## One bale at the pickup spot, as the crew's record. Returns its raw value.
func _make(kind: String) -> float:
	if kind == "robot":
		var cleaner := crew.spawn("scoopie", 0, pickup, HOME)
		cleaner.hopper = 10.0
		crew._drop_bale(cleaner)
		crew.units.erase(cleaner)
		return float(crew.bales[0].value)
	var def: Dictionary = KINDS[kind]
	var info := SphereBales.bale_info(float(def.info.volume))
	info.merge(def.info, true)
	var cube := JunkCube.create(BigNum.from_float(def.value), info)
	yard.add_cube(cube)
	cube.freeze = true
	cube.global_position = crew.surface.ground(crew.grid.centers[pickup])
	crew.bale_view.adopt(cube)
	return float(def.value)


func _change(change: String, when: String) -> void:
	if change.begins_with("continue") and when == "mid":
		crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	if change.ends_with("rate_up") and when == "mid":
		yard.depot.value_bonus = 0.6
		yard.hub.level = 4


## Sells the one bale by `route` and returns its receipt.
func _sell(route: String, change: String) -> float:
	if route == "hand":
		# Lumi stands beside it: the record becomes a cube, he lifts it (the crew lets
		# go at the next sync) and the scale takes it from his hands.
		var focus := Node3D.new()
		yard.add_child(focus)
		focus.global_position = crew.surface.ground(crew.grid.centers[pickup])
		crew.focus = focus
		_change(change, "mid")
		crew.bale_view.sync()
		var cube := crew.bale_view.cube_of(int(crew.bales[0].id))
		cube.set_carried(true)
		cube.reparent(yard._cubes_root, true)
		crew.bale_view.sync()
		assert_true(crew.bales.is_empty(), "the crew let go")
		cube.set_carried(false)
		yard.depot._swallow(cube)
		return receipts[0] if receipts.size() == 1 else -1.0
	var hauler := crew.spawn("haulbug", 0, pickup, HOME)
	for tick: int in 60:
		crew.run_far(0.5)
		if hauler.mode == "to_depot":
			break
	assert_eq(hauler.mode, "to_depot")
	_change(change, "mid")
	if route == "direct":
		crew.run_far(90.0, 0.5)
		return receipts[0] if receipts.size() == 1 else -1.0
	# The belt: the Haul Bug sets its load on the hopper, the belt rolls it onto the
	# scale plate and the scale weighs it.
	crew.run_far(0.1, 0.1)
	var u := crew.units[0]
	crew._promote(u)
	GameState.world["stations"] = {"conveyor": true}
	var machines := Stations.new()
	machines.world = yard
	yard.add_child(machines)
	machines.global_position = (u.bot as SphereBot).global_position - Stations.HOPPER_POS
	var cubes: Array[JunkCube] = []
	crew.add_cube_fn = func(c: JunkCube) -> void:
		yard.add_cube(c)
		cubes.append(c)
	crew._haul_target(u)
	assert_eq(u.drop, "conveyor")
	crew._arrive(u)
	assert_eq(cubes.size(), 1)
	assert_true(receipts.is_empty(), "nothing is paid at the hopper")
	for c: JunkCube in cubes:
		yard.depot._swallow(c)
	machines.free()
	return receipts[0] if receipts.size() == 1 else -1.0


func _factor(kind: String, route: String, change: String) -> Array[float]:
	var raw := _make(kind)
	var paid := _sell(route, change)
	return [paid / raw, yard.depot.sell_factor(), Hub.trade_mult()]


## Lumi's own bales: raw value x the scale's rate at the moment of the sale, on every
## route, whatever the grade or material, through a rate change and a Continue.
func test_lumis_bale_pays_the_scales_rate_at_the_sale_on_every_route(p: Array = use_parameters(_grid_of(KINDS.keys()))) -> void:
	var f := _factor(p[0], p[1], p[2])
	assert_almost_eq(f[0], f[1], 0.0001, "%s %s %s" % p)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), receipts[0], 0.0001, "the wallet got the one receipt")


## A Scoopie's bale: measured, not judged. The table is the evidence for docs/fable/F044.md.
func test_measure_a_robot_bale_on_every_route() -> void:
	var rows: Array[String] = []
	var seen: Dictionary = {}
	for route: String in ROUTES:
		for change: String in CHANGES:
			before_each_again()
			var f := _factor("robot", route, change)
			assert_gt(f[0], 0.0, "%s %s sold once" % [route, change])
			rows.append("%-7s %-17s paid x%.4f of raw | scale rate %.4f | trade %.4f | x%.3f of the crew rate" % [route, change, f[0], f[1], f[2], f[0] / f[2]])
			seen[route] = f[0] / f[2]
	gut.p("F044 robot bale by route:\n" + "\n".join(rows))
	assert_almost_eq(float(seen["direct"]), 1.0, 0.0001, "straight to the home scale: the crew rate")
	gut.p("F044 belt / direct = x%.3f, hand / direct = x%.3f" % [seen["belt"] / seen["direct"], seen["hand"] / seen["direct"]])


func before_each_again() -> void:
	after_each()
	yard.free()
	before_each()


func _grid_of(kinds: Array) -> Array:
	var out: Array = []
	for kind: String in kinds:
		for route: String in ROUTES:
			for change: String in CHANGES:
				out.append([kind, route, change])
	return out
