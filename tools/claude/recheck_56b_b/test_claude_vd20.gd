extends GutTest
## VD20 (issue #98, Verdance queue): the Bot Fabricator's last fleet slot is filled by hand at the
## workbench (SphereFleet.build) while a paid Fabricator order is halfway done. Expected: the
## Fabricator never takes the fleet past its cap, charges each order once, and after a save/load
## (state through JSON, a new crew and a new Fabricator, as a reload rebuilds them) neither pays
## again nor delivers twice. When space returns it starts exactly one new paid order.
## Fixture as tests/test_bot_fabricator.gd (cap 6, scoopie only). SIMULATED: the first robots are
## spawned free (crew.spawn) to fill the fleet, and "space returns" erases crew units by hand: at
## c11b84d9 no game path removes a robot from the globe crew.
## Notes and measured numbers: docs/qa/claude/vd20.md.

const PID: String = "vd20_planet"
const CAP: int = 6

var _g5: SphereGrid
var _t5: SphereTerrain
var _flags: Dictionary
var _cur: Dictionary
var _stats: Dictionary


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = {}
	for id: String in ["cubes", "parts"]:
		_cur[id] = GameState.get_currency(id).to_float()


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	for id: String in _cur:
		GameState.currencies[id] = BigNum.from_float(float(_cur[id]))


func _crew() -> SphereCrew:
	var cells := SphereCells.new(_g5.cell_count())
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	crew.hubs = PackedInt32Array([100, 3000])
	crew.set_process(false)
	return crew


func _fab(crew: SphereCrew) -> BotFabricator:
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = PID
	f.set_process(false)
	BotFabricator.state(PID)["built"] = true
	f.cap = CAP
	f.only_types = ["scoopie"]
	f.set_mix({"scoopie": 1})
	var sites: Array = [{"cell": 100}, {"cell": 3000}]
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, sites, t, tier)
	return f


func _bench(crew: SphereCrew) -> SphereFleet:
	var sf := SphereFleet.new()
	sf.crew = crew
	add_child_autofree(sf)
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = crew.surface.ground(_g5.centers[100])
	crew.focus = lumi
	return sf


func _money() -> Vector2:
	return Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())


## Five robots (simulated, free): four at hub 3000, one at the home hub 100, so the bench's
## per-base crew cap (3 + 3 x hub level) still lets Lumi build one at home.
func _fill(crew: SphereCrew) -> void:
	for i: int in 4:
		crew.spawn("scoopie", 0, 3000, 3000)
	crew.spawn("scoopie", 0, 100, 100)


## The shared start: a paid order halfway, then the last slot built by hand. Returns the wallet
## steps {"start": Vector2 debit of the order, "bench": Vector2 debit of the bench build}.
func _halfway_then_bench(crew: SphereCrew, f: BotFabricator, sf: SphereFleet) -> Dictionary:
	Research.grant("salvage_logic")
	GameState.currencies["cubes"] = BigNum.from_float(1e7)
	GameState.currencies["parts"] = BigNum.from_float(1e6)
	_fill(crew)
	var bs: float = float(BotFabricator.cfg()["build_s"])
	var m0: Vector2 = _money()
	f.tick(0.01)
	var m1: Vector2 = _money()
	assert_eq(str(BotFabricator.state(PID)["cur"]), "scoopie", "a paid order is running")
	f.tick(bs * 0.5 - 0.01)
	assert_almost_eq(float(BotFabricator.state(PID)["t"]), 0.5, 0.001, "halfway")
	assert_eq(sf.build_block_reason("scoopie"), "", "the bench can build the last slot")
	var r: Robot = sf.build("scoopie", Vector3.ZERO)
	assert_not_null(r, "built by hand")
	var m2: Vector2 = _money()
	assert_eq(crew.robots().size(), CAP, "the fleet is full: %d / %d" % [crew.robots().size(), CAP])
	return {"start": m0 - m1, "bench": m1 - m2}


func test_order_paid_once_at_start() -> void:
	var crew: SphereCrew = _crew()
	var f: BotFabricator = _fab(crew)
	var sf: SphereFleet = _bench(crew)
	var d: Dictionary = _halfway_then_bench(crew, f, sf)
	var rc: Dictionary = BotFabricator.robot_cost("scoopie")
	assert_eq((d["start"] as Vector2), Vector2(float(rc["cubes"]), float(rc["parts"])), "one Fabricator debit at the start")


func test_completion_does_not_exceed_the_cap() -> void:
	var crew: SphereCrew = _crew()
	var f: BotFabricator = _fab(crew)
	var sf: SphereFleet = _bench(crew)
	_halfway_then_bench(crew, f, sf)
	var bs: float = float(BotFabricator.cfg()["build_s"])
	var m: Vector2 = _money()
	var made: Array = []
	f.robot_made.connect(func(t: String) -> void: made.append(t))
	f.tick(bs * 0.6)
	assert_eq(_money(), m, "no debit at completion")
	assert_lte(crew.robots().size(), CAP, "the Fabricator takes the fleet past its cap: %d / %d after the order finishes (it checks room only when an order starts)" % [crew.robots().size(), CAP])
	for i: int in 10:
		f.tick(bs)
	assert_lte(crew.robots().size(), CAP, "no more robots while full")
	assert_eq(_money(), m, "no more debits while full")
	assert_eq(f.status, "No room for more robots.")


func test_save_load_halfway_neither_pays_nor_delivers_twice() -> void:
	var crew: SphereCrew = _crew()
	var f: BotFabricator = _fab(crew)
	var sf: SphereFleet = _bench(crew)
	_halfway_then_bench(crew, f, sf)
	# The save: flags and the crew through JSON, as SaveManager writes them.
	var flags_json: String = JSON.stringify(GameState.flags["fabricator"])
	var crew_json: String = JSON.stringify(crew.to_dict())
	var m_saved: Vector2 = _money()
	var built0: int = int(GameState.stats.get("robots_built", 0))
	# The load: a new crew and a new Fabricator from the saved state.
	GameState.flags["fabricator"] = JSON.parse_string(flags_json)
	var crew2: SphereCrew = _crew()
	crew2.from_dict(JSON.parse_string(crew_json))
	var f2: BotFabricator = _fab(crew2)
	f2.set_mix({"scoopie": 1})
	assert_eq(crew2.robots().size(), CAP, "first look after the load: the crew as saved")
	assert_eq(_money(), m_saved, "first look after the load: the wallet as saved")
	assert_eq(str(BotFabricator.state(PID)["cur"]), "scoopie", "the paid order came back")
	assert_almost_eq(float(BotFabricator.state(PID)["t"]), 0.5, 0.001, "at its halfway point")
	var bs: float = float(BotFabricator.cfg()["build_s"])
	f2.tick(bs * 0.6)
	assert_eq(_money(), m_saved, "the reloaded order is not paid again")
	assert_eq(int(GameState.stats.get("robots_built", 0)) - built0, 1, "delivered once")
	assert_lte(crew2.robots().size(), CAP, "after the load the finished order takes the fleet past its cap: %d / %d" % [crew2.robots().size(), CAP])


func test_space_returns_one_new_paid_order() -> void:
	var crew: SphereCrew = _crew()
	var f: BotFabricator = _fab(crew)
	var sf: SphereFleet = _bench(crew)
	_halfway_then_bench(crew, f, sf)
	var bs: float = float(BotFabricator.cfg()["build_s"])
	f.tick(bs * 0.6)
	for i: int in 3:
		f.tick(bs)
	var over: int = crew.robots().size() - CAP
	# SIMULATED: robots leave (no game path does this at c11b84d9) until one slot is free.
	while crew.robots().size() >= CAP:
		crew.units.pop_back()
	var m: Vector2 = _money()
	f.tick(0.01)
	var rc: Dictionary = BotFabricator.robot_cost("scoopie")
	assert_eq(m - _money(), Vector2(float(rc["cubes"]), float(rc["parts"])), "space back: one new paid order (fleet had been %d over the cap)" % over)
	f.tick(bs)
	assert_eq(crew.robots().size(), CAP, "it fills the free slot and stops")
	f.tick(0.01)
	f.tick(bs)
	assert_eq(crew.robots().size(), CAP, "and builds no more")
