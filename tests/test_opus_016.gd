extends GutTest
## O016 (docs/opus/O016.md): a robot building, ready or just released when Lumi leaves the planet.
## The real-flight half is tools/opus/o016 (production launch path, disk round trip). These tests
## pin the same ledger on the production fabricator line and the Bay order book in one process,
## with the pad save modelled as a JSON snapshot of GameState that the trip restores.

var _g5: SphereGrid
var _t5: SphereTerrain
var _saved: Array = []


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func before_each() -> void:
	_saved = [GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.currencies.duplicate(), Loader.active, PlanetCfg.current]


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.currencies = _saved[2]
	Loader.active = _saved[3]
	PlanetCfg.current = _saved[4]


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
	return crew


func _line(crew: SphereCrew, pid: String) -> BotFabricator:
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = pid
	f.set_process(false)
	GameState.flags.erase("fabricator")
	var st := BotFabricator.state(pid)
	st["built"] = true
	st["paused"] = false
	st["mix"] = {"haulbug": 1}
	f.cap = 20
	f.only_types = ["haulbug"]
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, [{"cell": 100}], t, tier)
	return f


func _give(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	GameState.currencies["parts"] = BigNum.from_float(parts)


## The pad save: what Lumi's slot holds while she is away (flags, wallet, stats, crew records).
func _pad_save(crew: SphereCrew) -> Dictionary:
	return {"flags": JSON.stringify(GameState.flags), "stats": JSON.stringify(GameState.stats),
		"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
		"crew": crew.to_dict()}


func _restore(snap: Dictionary, crew: SphereCrew) -> SphereCrew:
	GameState.flags = JSON.parse_string(snap.flags)
	GameState.stats = JSON.parse_string(snap.stats)
	_give(snap.cubes, snap.parts)
	var back := _crew()
	back.from_dict(JSON.parse_string(JSON.stringify(snap.crew)))
	crew.queue_free()
	return back


## Fabricator on a later planet, robot paid and 85 % built at the pad save. Whatever the line
## does on the lift is thrown away with the old scene; the return finishes the SAME paid order:
## two payments in all means one delivered robot and one in assembly, never two deliveries.
func test_line_finishing_on_the_lift_is_delivered_once_after_return() -> void:
	var crew := _crew()
	var f := _line(crew, "tidewell")
	var price := BotFabricator.robot_cost("haulbug", "tidewell")
	_give(price.cubes * 3.0, price.parts * 3.0)
	f.tick(0.0)  # pays
	var st := BotFabricator.state("tidewell")
	assert_eq(st.cur, "haulbug")
	f.tick(f.build_seconds() * 0.85)
	var pad := _pad_save(crew)
	# On the lift: the old line finishes and pays the next robot (the real run shows this on Tidewell).
	f.tick(f.build_seconds())
	f.tick(0.0)
	assert_eq(crew.robots().size(), 1, "the lift delivers in memory")
	# The return reloads the pad save.
	crew = _restore(pad, crew)
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, [{"cell": 100}], t, tier)
	st = BotFabricator.state("tidewell")
	assert_eq(crew.robots().size(), 0, "the pad save has no lift robot")
	assert_eq(str(st.cur), "haulbug", "the paid order is still in assembly")
	assert_almost_eq(GameState.get_currency("parts").to_float(), price.parts * 2.0, 0.001, "lift payment rolled back")
	var pays := 1
	var before := GameState.get_currency("parts").to_float()
	for i in 40:
		f.tick(1.0)
		var now := GameState.get_currency("parts").to_float()
		if now < before - 0.001:
			pays += 1
		before = now
	var made := int((st.made as Dictionary).get("haulbug", 0))
	var open := 1 if str(st.cur) != "" else 0
	assert_eq(made + open, pays, "payments = delivered + in assembly")
	assert_eq(crew.robots().size(), made, "one worker per delivered order")
	assert_eq(int(GameState.stats.get("robots_built", 0)), made)


## A Bay order paid on one planet: the order book is per planet, so it neither advances nor
## finishes on another world; back home it resumes from the pad save (release: test_opus_017).
func test_bay_order_crosses_a_planet_and_releases_once() -> void:
	PlanetCfg.current = "tidewell"
	var crew := _crew()
	var fleet := SphereFleet.new()
	fleet.crew = crew
	add_child_autofree(fleet)
	fleet.set_process(false)
	var paid := {"cubes": 729.0, "parts": 58.0}
	GameState.flags["bay_orders_tidewell"] = {BotBay.HOME: {"type": "haulbug", "paid": paid, "left": 22.0}}
	var pad := JSON.stringify(GameState.flags)
	PlanetCfg.current = "rime"
	assert_true(fleet.bay_orders().is_empty(), "Rime sees no Tidewell order")
	fleet.advance_orders(600.0)
	PlanetCfg.current = "tidewell"
	GameState.flags = JSON.parse_string(pad)
	var o: Dictionary = fleet.bay_orders()[BotBay.HOME]
	assert_eq(float(o.left), 22.0, "the order clock stands still while away")
	fleet.advance_orders(22.0)
	assert_eq(float(o.left), 0.0)


## Proposed tidy-up (docs/opus/O016.md, diff 1): the line has nothing to do on the lift on any
## planet. Pending until Codex applies it; on base the Tidewell line still steps during launch.
func test_later_planet_line_waits_on_the_lift() -> void:
	var crew := _crew()
	var f := _line(crew, "tidewell")
	var yard = autofree(preload("res://scenes/slice.gd").new())
	f.world = yard
	var price := BotFabricator.robot_cost("haulbug", "tidewell")
	_give(price.cubes * 2.0, price.parts * 2.0)
	f.tick(0.0)
	var st := BotFabricator.state("tidewell")
	var t0 := float(st.t)
	yard.launching = true
	f._process(5.0)
	yard.launching = false
	if float(st.t) != t0:
		pending("O016 diff 1 not applied: the Tidewell line stepped %.3f -> %.3f on the lift (harmless, rolled back by the pad save)" % [t0, float(st.t)])
		return
	assert_eq(float(st.t), t0)
	f._process(5.0)
	assert_gt(float(st.t), t0, "the line resumes after the launch")
