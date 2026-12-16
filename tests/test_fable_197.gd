extends GutTest

class Span extends BellfordBridge:
	var calls := 0
	func set_fixed(_on: bool, _animate: bool) -> void:
		calls += 1

var old: Array
var town: Bellford
var cells := SphereCells.new(300)

func before_each() -> void:
	old = [GameState.flags,GameState.stats,GameState.currencies,Bellford.inst]
	GameState.stats = {}
	GameState.currencies = {}
	GameState.flags = {"wend_local_route":true}
	town = autofree(Bellford.new())
	Bellford.inst = town
	town.so = autofree(SliceOrbit.new())
	town.so.globe = autofree(OrbitPlanet.new())
	town.so.globe.shore_v = 5
	town.so.globe.cells = cells
	town.bridge = autofree(Span.new())
	town.west_cells = PackedInt32Array(range(200))
	town.east_cells = PackedInt32Array(range(200,300))
	cells.junk.fill(100.0)
	cells.refresh_all()

func after_each() -> void:
	GameState.flags = old[0]
	GameState.stats = old[1]
	GameState.currencies = old[2]
	Bellford.inst = old[3]

func test_finish_during_repair() -> void:
	town._measure()
	var need := int(town.crossing_task().need)
	for c in range(need-1): cells.set_junk(c,0)
	var bill := town.cost()
	for id in bill: GameState.currencies[id] = BigNum.from_float(bill[id]*2)
	town.use()
	assert_false(Bellford.bridge_fixed())
	cells.set_junk(need-1,0)
	town.use()
	for press in 5: town.use()
	assert_true(Bellford.bridge_fixed())
	assert_eq(town.bridge.get("calls"),1)
	assert_eq(GameState.stats.bellford_bridge,1)
	for id in bill: assert_eq(GameState.get_currency(id).to_float(),float(bill[id]))
	print("F197 threshold=",need," bill=",bill)
