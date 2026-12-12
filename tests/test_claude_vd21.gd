extends GutTest
## VD21 (issue #98, Verdance queue): a paid Fabricator order is saved halfway with two unlike
## one-off jobs queued behind it (Haul Bug, Skimmer). The mix weights are then changed and the game
## is reloaded. All three are finished and compared with a run that was never interrupted: the
## delivery order, the game second of each delivery and the wallet after each step.
## Variants: "after" = weights changed after the save (the reload must bring the saved weights
## back), "before" = weights changed before the save (the queue still comes first). The save/load
## goes through JSON, with a new crew and a new Fabricator, as a reload rebuilds them. The real
## save path: tools/claude/vd21_probe.gd. Notes: docs/qa/claude/vd21.md.

const PID: String = "vd21_planet"
const DT: float = 0.25
const TYPES: Array[String] = ["scoopie", "haulbug", "skimmer", "multibot"]
const MIX0: Dictionary = {"scoopie": 3, "haulbug": 1}
const MIX1: Dictionary = {"scoopie": 0, "haulbug": 0, "skimmer": 0, "multibot": 9}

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
	crew.set_process(false)
	return crew


func _fab(crew: SphereCrew, lg: Array, clock: Array) -> BotFabricator:
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = PID
	f.set_process(false)
	BotFabricator.state(PID)["built"] = true
	f.cap = 50
	f.only_types = TYPES
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, [{"cell": 100}], t, tier)
	f.robot_made.connect(func(t: String) -> void: lg.append([t, snappedf(float(clock[0]), 0.01), _money()]))
	return f


func _ints(d: Dictionary) -> Dictionary:
	var o: Dictionary = {}
	for k: Variant in d:
		o[str(k)] = int(d[k])
	return o


func _money() -> Vector2:
	return Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())


func _price(t: String) -> Vector2:
	var c: Dictionary = BotFabricator.robot_cost(t)
	return Vector2(float(c["cubes"]), float(c["parts"]))


## A fresh line: wallet 1e6 / 1e5, mix MIX0, nothing built. The first order is started from the
## queue head (a Scoopie), and two unlike jobs stay queued behind it.
func _start(f: BotFabricator) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(1.0e6)
	GameState.currencies["parts"] = BigNum.from_float(1.0e5)
	var st: Dictionary = BotFabricator.state(PID)
	st["made"] = {}
	st["cur"] = ""
	st["t"] = 0.0
	f.set_mix(MIX0)
	f.clear_queue()
	f.enqueue("scoopie")
	f.enqueue("haulbug")
	f.enqueue("skimmer")


func _run(f: BotFabricator, clock: Array, lg: Array, until_n: int, max_s: float) -> void:
	var t0: float = float(clock[0])
	while lg.size() < until_n and float(clock[0]) - t0 < max_s:
		f.tick(DT)
		clock[0] = float(clock[0]) + DT


## Uninterrupted control: [lg, wallet at the end, mix at the end].
func _control() -> Array:
	var crew: SphereCrew = _crew()
	var lg: Array = []
	var clock: Array = [0.0]
	var f: BotFabricator = _fab(crew, lg, clock)
	_start(f)
	_run(f, clock, lg, 3, 400.0)
	return [lg, _money(), f.mix()]


## Saved halfway through the Scoopie; weights changed after (or before) the save; reloaded.
func _interrupted(change_before_save: bool) -> Array:
	var crew: SphereCrew = _crew()
	var lg: Array = []
	var clock: Array = [0.0]
	var f: BotFabricator = _fab(crew, lg, clock)
	_start(f)
	var bs: float = float(BotFabricator.cfg()["build_s"])
	while float(BotFabricator.state(PID)["t"]) < 0.5:
		f.tick(DT)
		clock[0] = float(clock[0]) + DT
	assert_eq(str(BotFabricator.state(PID)["cur"]), "scoopie", "the paid Scoopie is halfway")
	assert_eq(f.queue(), ["haulbug", "skimmer"], "two unlike jobs queued")
	if change_before_save:
		f.set_mix(MIX1)
	var flags_json: String = JSON.stringify(GameState.flags["fabricator"])
	var crew_json: String = JSON.stringify(crew.to_dict())
	var m_saved: Vector2 = _money()
	if not change_before_save:
		f.set_mix(MIX1)  # after the save: lost at the reload
	f.tick(bs * 0.2)  # some play after the save, also lost
	# Reload.
	GameState.flags["fabricator"] = JSON.parse_string(flags_json)
	GameState.currencies["cubes"] = BigNum.from_float(m_saved.x)
	GameState.currencies["parts"] = BigNum.from_float(m_saved.y)
	var crew2: SphereCrew = _crew()
	crew2.from_dict(JSON.parse_string(crew_json))
	var f2: BotFabricator = _fab(crew2, lg, clock)
	assert_eq(_money(), m_saved, "first look after the load: the wallet as saved")
	assert_almost_eq(float(BotFabricator.state(PID)["t"]), 0.5, DT / bs + 0.001, "the order's timer as saved")
	assert_eq(f2.queue(), ["haulbug", "skimmer"], "the queue as saved")
	assert_eq(_ints(f2.mix()), MIX1 if change_before_save else MIX0, "the weights as saved (JSON reads them back as floats; compared as ints)")
	_run(f2, clock, lg, 3, 400.0)
	return [lg, _money(), f2.mix()]


func _cmp_runs(a: Array, b: Array, label: String) -> void:
	var la: Array = a[0]
	var lb: Array = b[0]
	assert_eq(lb.size(), la.size(), "%s: same number of deliveries" % label)
	for i: int in mini(la.size(), lb.size()):
		assert_eq(str(lb[i][0]), str(la[i][0]), "%s: delivery %d is a %s (control %s)" % [label, i + 1, str(lb[i][0]), str(la[i][0])])
		assert_almost_eq(float(lb[i][1]), float(la[i][1]), DT + 0.001, "%s: delivery %d at %.2f s (control %.2f s)" % [label, i + 1, float(lb[i][1]), float(la[i][1])])
		assert_eq(lb[i][2] as Vector2, la[i][2] as Vector2, "%s: wallet after delivery %d %s (control %s)" % [label, i + 1, str(lb[i][2]), str(la[i][2])])
	gut.p("%s: %s" % [label, str(lb)])


func test_control_builds_queue_in_order_and_pays_each_once() -> void:
	var c: Array = _control()
	var lg: Array = c[0]
	assert_eq(lg.map(func(x: Array) -> String: return str(x[0])), ["scoopie", "haulbug", "skimmer"])
	var spent: Vector2 = Vector2(1.0e6, 1.0e5) - (c[1] as Vector2)
	var price: Vector2 = Vector2.ZERO
	for t: String in ["scoopie", "haulbug", "skimmer"]:
		price += _price(t)
	# The run stops at the third delivery; the next order would start on the next tick.
	assert_eq(spent, price, "three debits, each the type's price")
	gut.p("control: %s" % str(lg))


func test_weights_changed_after_the_save_then_reload_matches_control() -> void:
	_cmp_runs(_control(), _interrupted(false), "changed after save")


func test_weights_changed_before_the_save_queue_still_first() -> void:
	var a: Array = _control()
	var b: Array = _interrupted(true)
	_cmp_runs(a, b, "changed before save")
	assert_eq(_ints(b[2]), MIX1, "the new weights hold for what comes after the queue")
