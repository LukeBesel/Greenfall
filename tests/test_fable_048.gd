extends GutTest
## [F048] One price boundary for a sale: a bale is priced by the multipliers in force at the
## instant a scale claims it (Depot._swallow) or its driver unloads (SphereCrew._arrive), never
## split inside one unload. Large mixed batches (Lumi's own bales and robot bales) are sold
## while a far base wakes (trade route, x3.5) and the home base levels up (scale bonus), in
## every order around the change. Real Depot, Hub, SiteManager.set_built, SphereCrew.

const HOME := 100


class Yard extends Node3D:
	var launching := false
	var hub := Hub.new()
	var depot := Depot.new()
	var outposts: Outposts = null


class Scene extends Node3D:
	var orbit: SliceOrbit


class Pilot extends Node3D:
	var stack: Array[JunkCube] = []

	func pop_carried_cube() -> JunkCube:
		return null if stack.is_empty() else stack.pop_back()


var crew: SphereCrew
var yard: Yard
var sm: SiteManager
var _scene: Scene
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.upgrades, GameState.stats, GameState.currencies,
		GameState._income_log, SphereCrew.active, JunkCube.planet_radius, GameState.world,
		get_tree().current_scene, Settings.reduced_motion]
	GameState.world = {}
	GameState.flags = {}
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	Settings.reduced_motion = true  # no intake tween: the sale itself is what is measured
	var grid := SphereGrid.for_freq(32, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	JunkCube.planet_radius = grid.radius_m
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	yard = Yard.new()
	add_child_autofree(yard)
	crew.world = yard
	yard.hub.visuals = false
	yard.add_child(yard.hub)
	yard.hub.level = 2
	yard.depot.bare = true
	yard.depot.world = yard
	yard.add_child(yard.depot)
	yard.depot.global_position = crew.surface.ground(grid.centers[HOME])
	# Four bases, the home one built: SiteManager.set_built is the game's own wake switch.
	var so: SliceOrbit = autofree(SliceOrbit.new())
	so.sites = autofree(OrbitSites.new())
	sm = autofree(SiteManager.new())
	sm.built = PackedByteArray([1, 0, 0, 0])
	so.sites.sm = sm
	_scene = Scene.new()
	_scene.orbit = so
	get_tree().root.add_child(_scene)
	get_tree().current_scene = _scene
	Hub.invalidate_trade_cache()


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.upgrades = _old[1]
	GameState.stats = _old[2]
	GameState.currencies = _old[3]
	GameState._income_log = _old[4]
	SphereCrew.active = _old[5]
	JunkCube.planet_radius = _old[6]
	GameState.world = _old[7]
	get_tree().current_scene = _old[8]
	Settings.reduced_motion = _old[9]
	Hub.invalidate_trade_cache()
	_scene.free()


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


## Changes of price a sale can meet: "wake" a far base (trade route), "level" the home base.
func _change(what: String) -> void:
	if what == "wake":
		for i: int in sm.built.size():
			if sm.built[i] == 0:
				sm.set_built(i)
				return
	elif what == "level":
		yard.hub.level += 1


func _reset_prices() -> void:
	sm.built = PackedByteArray([1, 0, 0, 0])
	Hub.invalidate_trade_cache()
	yard.hub.level = 2


## A driver at the pad with `n` bales aboard, every third one of Lumi's with its bare price.
func _loaded(n: int, salt: int) -> Dictionary:
	var u := crew.spawn("haulbug", 3, HOME, HOME)
	var raw := {}
	var cargo: Array = []
	for i: int in n:
		var v := 9.0 + 0.41 * i + 1.7 * salt
		if i % 3 == 0:
			raw[str(i)] = v * 0.75
		cargo.append(v)
	u["carry"] = cargo
	u["manual_raw"] = raw
	u["mode"] = "to_depot"
	u["drop"] = ""
	return u


func _unload(u: Dictionary) -> float:
	var before := _cubes()
	crew._arrive(u)
	return _cubes() - before


## What one load is worth with `changes` already applied (a control sale of the same load).
func _price(n: int, salt: int, changes: Array) -> float:
	_reset_prices()
	for c: String in changes:
		_change(c)
	var paid := _unload(_loaded(n, salt))
	_reset_prices()
	return paid


func test_trade_route_and_level_really_change_the_price() -> void:
	var base := _price(24, 1, [])
	assert_gt(base, 0.0)
	assert_almost_eq(_price(24, 1, ["wake"]) / base, float(Hub.far_cfg().get("sell_growth", 1.0)), 0.0001, "a woken base multiplies every sale")
	assert_gt(_price(24, 1, ["level"]), base * 1.01, "a base level raises the scale's share")
	assert_gt(_price(24, 1, ["wake", "level", "wake"]), _price(24, 1, ["wake", "level"]) * 2.0)


func test_every_unload_in_a_tick_is_priced_whole_on_one_side_of_the_change(order: Array = use_parameters([
		["A", "B", "C"], ["wake", "A", "B", "C"], ["A", "wake", "B", "C"], ["A", "B", "wake", "C"], ["A", "B", "C", "wake"],
		["A", "level", "B", "wake", "C"], ["A", "wake", "level", "B", "C"], ["wake", "A", "wake", "B", "wake", "C"],
		["level", "A", "wake", "B", "level", "C"], ["A", "wake", "B", "level", "wake", "C"]])) -> void:
	# Three drivers reach the pad in the same tick (48, 31 and 7 bales, a third of them Lumi's).
	var sizes := {"A": 48, "B": 31, "C": 7}
	var salts := {"A": 1, "B": 2, "C": 3}
	var expect := {}
	var applied: Array = []
	for step: String in order:
		if sizes.has(step):
			expect[step] = _price(int(sizes[step]), int(salts[step]), applied)
		else:
			applied.append(step)
	var drivers := {}
	for id: String in sizes:
		drivers[id] = _loaded(int(sizes[id]), int(salts[id]))
	var start := _cubes()
	var book := crew.cashed  # the control sales above went through the same book
	var total := 0.0
	for step: String in order:
		if not sizes.has(step):
			_change(step)
			continue
		var paid := _unload(drivers[step])
		assert_almost_eq(paid, float(expect[step]), 0.000001 * float(expect[step]), "load %s is paid whole at the prices of its own moment" % step)
		assert_true((drivers[step]["carry"] as Array).is_empty())
		total += float(expect[step])
	assert_almost_eq(_cubes() - start, total, 0.000001 * total)
	assert_almost_eq(crew.cashed - book, total, 0.000001 * total, "the crew's receipt book agrees with the wallet")
	# Continue: nothing is paid again, nothing is owed.
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	crew.run_far(5.0, 0.5)
	assert_almost_eq(_cubes() - start, total, 0.000001 * total)


func test_lumis_stack_is_priced_bale_by_bale_as_each_one_is_claimed(change_at: int = use_parameters([0, 1, 7, 19, 20])) -> void:
	# 20 mixed bales fed from his back one at a time; the base wakes after `change_at` of them.
	var pad := yard.depot
	var pilot := Pilot.new()
	yard.add_child(pilot)
	pilot.global_position = pad.global_position
	pad.patch = pilot
	var values: Array[float] = []
	for i: int in 20:
		values.append(6.0 + 1.3 * i)
		var bale := JunkCube.create(BigNum.from_float(values[i]), {"perfect": i % 4 == 0})
		yard.add_child(bale)
		bale.set_carried(true)
		pilot.stack.push_front(bale)  # fed in this order
	var old := pad.sell_factor()
	var fed := 0
	var guard := 0
	while fed < 20 and guard < 400:
		guard += 1
		if fed == change_at and sm.built[1] == 0:
			_change("wake")
			_change("level")
		var before := _cubes()
		var factor := pad.sell_factor()
		pad._physics_process(0.2)
		if pad.cashed > fed:
			assert_eq(pad.cashed, fed + 1, "one bale a feed")
			assert_almost_eq(_cubes() - before, values[fed] * factor, 0.000001 * values[fed] * factor, "bale %d at the price of its own claim" % fed)
			if fed < change_at:
				assert_almost_eq(factor, old, 0.000001)
			else:
				assert_gt(factor, old * 3.0, "the first bale claimed after the wake already has the new price")
			fed += 1
	assert_eq(fed, 20)
	assert_true(pilot.stack.is_empty())
	# The intake has no second say: stepping on pays nothing more.
	var settled := _cubes()
	for i: int in 20:
		pad._physics_process(0.2)
	assert_eq(_cubes(), settled)


func test_a_loose_pile_on_the_pad_is_claimed_and_priced_in_one_step() -> void:
	# 30 loose bales on the plate are all swallowed in the same physics step: one price for all.
	var pad := yard.depot
	var sum := 0.0
	for i: int in 30:
		var bale := JunkCube.create(BigNum.from_float(5.0 + i), {})
		yard.add_child(bale)
		bale.global_position = pad.global_position
		if i % 2 == 0:
			bale.set_meta("crew_delivery", true)
		sum += 5.0 + i
	var old := pad.sell_factor()
	pad._physics_process(0.016)
	assert_eq(pad.cashed, 30)
	assert_almost_eq(_cubes(), sum * old, 0.000001 * sum * old)
	_change("wake")
	pad._physics_process(0.016)
	assert_almost_eq(_cubes(), sum * old, 0.000001 * sum * old, "a wake after the claim changes nothing already sold")
	await get_tree().process_frame


func test_the_trade_cache_cannot_hold_an_old_price_past_a_wake() -> void:
	# Hub.far_restored() is read once a frame. SiteManager.set_built is the only writer of the
	# woken list after setup, and it drops the cache: a sale later in the same frame is new.
	var before := Hub.trade_mult()
	sm.set_built(2)
	assert_almost_eq(Hub.trade_mult(), before * float(Hub.far_cfg().get("sell_growth", 1.0)), 0.0001)
	var writers := 0
	var text := FileAccess.get_file_as_string("res://planet/sites/site_manager.gd")
	for line: String in text.split("\n"):
		var code := line.strip_edges()
		if code.begins_with("built[") and "=" in code and not "==" in code and not code.begins_with("built[0]"):
			writers += 1
	assert_eq(writers, 1, "one writer of built[i] past the home base (set_built); a new one must drop the trade cache too")
	assert_string_contains(text, "Hub.invalidate_trade_cache()")


func test_report_conveyor_and_scale_pay_a_robot_bale_differently() -> void:
	# Seen, not changed (a price decision): the same robot bale unloaded at the scale pays
	# value x trade route; set on the conveyor hopper by the same driver it later reaches the
	# same scale as a cube and pays value x Depot.sell_factor(), which adds the base bonus.
	var u := _loaded(1, 5)
	u.erase("manual_raw")
	var value := float((u["carry"] as Array)[0])
	var direct := _unload(u)
	var cube := JunkCube.create(BigNum.from_float(value), SphereBales.bale_info(10.0))
	cube.set_meta("crew_delivery", true)
	yard.add_child(cube)
	var before := _cubes()
	yard.depot._swallow(cube)
	var belt := _cubes() - before
	assert_almost_eq(direct, value * Hub.trade_mult(), 0.0001)
	assert_almost_eq(belt, value * yard.depot.sell_factor(), 0.0001)
	gut.p("[f048] robot bale %.2f: scale %.4f, conveyor then scale %.4f (x%.3f) at base level %d" % [value, direct, belt, belt / direct, yard.hub.level])
	if absf(belt / direct - 1.0) > 0.0001:
		pending("robot bale pays x%.3f by the conveyor against the scale at base level %d (docs/fable/F048.md, a price decision)" % [belt / direct, yard.hub.level])
	await get_tree().process_frame
