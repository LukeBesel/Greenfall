extends GutTest
## VD22 (issue #98, Verdance queue): a paid Fabricator order is halfway. The player empties the mix
## (every weight to 0 with the panel's "-" buttons) and the one-off queue, presses Pause, then
## Resume. Expected: the paid robot finishes once, with no second debit and no refund. After that,
## no new order is paid ("Set a mix to start.") until a type is enabled again (the panel's "+"),
## and then exactly one order is paid. Also through a save/load (JSON, a new crew and a new
## Fabricator) taken while paused with the mix empty.
## Fixture as tests/test_bot_fabricator.gd. The queue has no panel control at c11b84d9:
## clear_queue() is the API call the panel would make. Notes: docs/qa/claude/vd22.md.

const PID: String = "vd22_planet"
const DT: float = 0.5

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


func _fab(crew: SphereCrew, made: Array) -> BotFabricator:
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = PID
	f.set_process(false)
	BotFabricator.state(PID)["built"] = true
	f.cap = 50
	f.only_types = ["scoopie", "haulbug"]
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, [{"cell": 100}], t, tier)
	f.robot_made.connect(func(t: String) -> void: made.append(t))
	return f


func _panel(f: BotFabricator) -> FabricatorPanel:
	for t: String in ["scoopie", "haulbug"]:  # rows exist for researched types
		Research.grant(Research.robot_requirement(t))
	var p := FabricatorPanel.new()
	p.fab = f
	add_child_autofree(p)
	return p


## The panel's "-" / "+" button for a type, and its Pause button (the last one).
func _btn(p: FabricatorPanel, t: String, plus: bool) -> Button:
	var types: Array[String] = BotFabricator.types()
	var i: int = types.find(t)
	if i < 0:
		return null
	var all: Array[Node] = p.find_children("*", "Button", true, false)
	return all[i * 2 + (1 if plus else 0)] as Button


func _pause_btn(p: FabricatorPanel) -> Button:
	var all: Array[Node] = p.find_children("*", "Button", true, false)
	return all[all.size() - 1] as Button


func _money() -> Vector2:
	return Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())


func _price(t: String) -> Vector2:
	var c: Dictionary = BotFabricator.robot_cost(t)
	return Vector2(float(c["cubes"]), float(c["parts"]))


func _ticks(f: BotFabricator, seconds: float) -> void:
	var n: int = int(seconds / DT)
	for i: int in n:
		f.tick(DT)


## Empties the mix with the panel's "-" (or set_weight for a type with no row) and the queue.
func _empty(f: BotFabricator, p: FabricatorPanel) -> void:
	for t: String in f.mix():
		var minus: Button = _btn(p, t, false)
		for k: int in 12:
			if f.weight(t) <= 0:
				break
			if minus != null:
				minus.pressed.emit()
			else:
				f.set_weight(t, f.weight(t) - 1)
	f.clear_queue()


## A paid Scoopie order halfway, a Haul Bug queued, mix scoopie 3 / haulbug 1. Returns the
## wallet right after the order was paid.
func _halfway(f: BotFabricator) -> Vector2:
	for t: String in ["scoopie", "haulbug"]:
		Research.grant(Research.robot_requirement(t))
	GameState.currencies["cubes"] = BigNum.from_float(1.0e6)
	GameState.currencies["parts"] = BigNum.from_float(1.0e5)
	f.set_mix({"scoopie": 3, "haulbug": 1})
	f.clear_queue()
	f.enqueue("haulbug")
	f.enqueue("scoopie")
	var m0: Vector2 = _money()
	f.tick(DT)
	assert_eq(str(BotFabricator.state(PID)["cur"]), "haulbug", "the queue head is being built")
	assert_eq(m0 - _money(), _price("haulbug"), "paid once at the start")
	var bs: float = float(BotFabricator.cfg()["build_s"])
	_ticks(f, bs * 0.5 - DT)
	assert_almost_eq(float(BotFabricator.state(PID)["t"]), 0.5, 0.02, "halfway")
	return _money()


func test_empty_pause_resume_finishes_once_then_spends_nothing() -> void:
	var crew: SphereCrew = _crew()
	var made: Array = []
	var f: BotFabricator = _fab(crew, made)
	var p: FabricatorPanel = _panel(f)
	await get_tree().process_frame
	var m_paid: Vector2 = _halfway(f)
	_empty(f, p)
	assert_eq(BotFabricator.next_type(f.mix(), BotFabricator.state(PID)["made"], f.only_types), "", "the mix is empty")
	assert_true(f.queue().is_empty(), "the queue is empty")
	_pause_btn(p).pressed.emit()
	assert_true(f.paused(), "Pause pressed")
	var t_paused: float = float(BotFabricator.state(PID)["t"])
	_ticks(f, 200.0)
	assert_eq(float(BotFabricator.state(PID)["t"]), t_paused, "no progress while paused")
	assert_eq(made.size(), 0, "nothing delivered while paused")
	assert_eq(_money(), m_paid, "no debit or refund while paused")
	assert_eq(str(BotFabricator.state(PID)["cur"]), "haulbug", "the paid order is kept while paused with an empty mix")
	_pause_btn(p).pressed.emit()
	assert_false(f.paused(), "Resume pressed")
	var bs: float = float(BotFabricator.cfg()["build_s"])
	_ticks(f, bs * 0.5 + DT)
	assert_eq(made, ["haulbug"], "the paid robot finishes once")
	assert_eq(crew.robots().size(), 1)
	assert_eq(_money(), m_paid, "no second debit, no refund")
	_ticks(f, 300.0)
	assert_eq(made.size(), 1, "nothing more with an empty mix")
	assert_eq(_money(), m_paid, "automatic spending stays off")
	assert_eq(f.status, "Set a mix to start.")
	# A type enabled again with the panel's "+": exactly one new paid order.
	var plus: Button = _btn(p, "scoopie", true)
	assert_not_null(plus, "the panel has a Scoopie row")
	if plus == null:
		return
	plus.pressed.emit()
	assert_eq(f.weight("scoopie"), 1)
	f.tick(DT)
	assert_eq(m_paid - _money(), _price("scoopie"), "one paid order once a type is enabled again")
	_ticks(f, bs)
	assert_eq(made, ["haulbug", "scoopie"])


func test_save_load_while_paused_and_empty() -> void:
	var crew: SphereCrew = _crew()
	var made: Array = []
	var f: BotFabricator = _fab(crew, made)
	var p: FabricatorPanel = _panel(f)
	await get_tree().process_frame
	var m_paid: Vector2 = _halfway(f)
	_empty(f, p)
	_pause_btn(p).pressed.emit()
	var flags_json: String = JSON.stringify(GameState.flags["fabricator"])
	var crew_json: String = JSON.stringify(crew.to_dict())
	GameState.flags["fabricator"] = JSON.parse_string(flags_json)
	var crew2: SphereCrew = _crew()
	crew2.from_dict(JSON.parse_string(crew_json))
	var f2: BotFabricator = _fab(crew2, made)
	assert_true(f2.paused(), "still paused after the load")
	assert_eq(str(BotFabricator.state(PID)["cur"]), "haulbug", "the paid order came back")
	assert_true(f2.queue().is_empty(), "the queue stays empty")
	_ticks(f2, 100.0)
	assert_eq(made.size(), 0, "nothing while paused after the load")
	f2.set_paused(false)
	_ticks(f2, 300.0)
	assert_eq(made, ["haulbug"], "the paid robot finishes once after the load")
	assert_eq(_money(), m_paid, "no second debit, no refund")
	assert_eq(f2.status, "Set a mix to start.")


func test_pause_with_empty_mix_and_no_order_spends_nothing() -> void:
	var crew: SphereCrew = _crew()
	var made: Array = []
	var f: BotFabricator = _fab(crew, made)
	GameState.currencies["cubes"] = BigNum.from_float(1.0e6)
	GameState.currencies["parts"] = BigNum.from_float(1.0e5)
	f.set_mix({})
	f.clear_queue()
	var m: Vector2 = _money()
	f.set_paused(true)
	_ticks(f, 60.0)
	f.set_paused(false)
	_ticks(f, 60.0)
	assert_eq(_money(), m, "empty mix, no order: nothing paid across pause / resume")
	assert_eq(made.size(), 0)
	f.enqueue("haulbug")
	f.tick(DT)
	assert_eq(m - _money(), _price("haulbug"), "a one-off order alone (mix empty) is paid once")
	_ticks(f, 60.0)
	assert_eq(made, ["haulbug"], "and built; the empty mix adds nothing after it")
	assert_eq(m - _money(), _price("haulbug"))
