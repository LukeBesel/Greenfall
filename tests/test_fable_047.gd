extends GutTest
## [F047] A driver saved with more bales aboard than today's fork allows (an upgraded Haul Bug
## carried up to 73 before SphereRobotKinds.LOAD_CAP): the load it has is unloaded once, at the
## price the same bales fetch in legal loads, and every later trip keeps to the new limit.
## Played on the game's own SphereCrew, Depot and save format, with a save and Continue at
## every few seconds of the drive (a Continue forgets the route and restarts the last hop from
## the pad hex centre: reloading faster than that hop takes, about 1.5 s, never arrives).

const HOME := 100
const SPEED := "bot_haulbug_speed"
const CARRY := "bot_haulbug_carry"


class Yard extends Node3D:
	var launching := false
	var hub := Hub.new()
	var depot := Depot.new()
	var outposts: Outposts = null


var crew: SphereCrew
var yard: Yard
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
	_build()


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.upgrades = _old[1]
	GameState.stats = _old[2]
	GameState.currencies = _old[3]
	GameState._income_log = _old[4]
	SphereCrew.active = _old[5]
	JunkCube.planet_radius = _old[6]
	GameState.world = _old[7]


func _build() -> void:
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
	yard.depot.value_bonus = 0.25
	yard.add_child(yard.depot)
	yard.depot.global_position = crew.surface.ground(grid.centers[HOME])


func _point(metres: float, side: float = 0.0) -> Vector3:
	var o := crew.grid.centers[HOME]
	var f := SphereGrid.frame(o)
	var d: Vector3 = SphereMath.advance(o, f.x, metres / crew.surface.radius)[0]
	return SphereMath.advance(d, f.z, side / crew.surface.radius)[0] if side != 0.0 else d


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


## Distinct prices, so a bale paid twice or dropped cannot hide behind another.
func _values(n: int) -> Array:
	var out: Array = []
	for i: int in n:
		out.append(7.0 + 0.37 * i + 0.011 * i * i)
	return out


## A save as an older build wrote it: one driver, `values` aboard (more than its fork holds),
## every `manual_every`th one of Lumi's own bales with its bare price kept beside it.
func _legacy_save(tier: int, values: Array, at: Vector3, manual_every: int, loose: Array[Vector3] = []) -> Dictionary:
	var u := crew.spawn("haulbug", tier, crew.grid.cell_at(at), HOME, "Legacy", "", at)
	(u["rec"] as Dictionary)["dir"] = at
	u["carry"] = values.duplicate()
	if manual_every > 0:
		var raw := {}
		for i: int in values.size():
			if i % manual_every == 0:
				raw[str(i)] = float(values[i]) * 0.8
		u["manual_raw"] = raw
	for d: Vector3 in loose:
		crew._bale_seq += 1
		crew.bales.append({"id": crew._bale_seq, "dir": d, "cell": crew.grid.cell_at(d), "value": 5.0, "units": 10.0, "claimed": ""})
	var save: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	crew.from_dict({})
	return save


## What the scale pays for the same bales brought in legal loads (the game's own arithmetic,
## no guessed price): each load put on a driver at the pad and unloaded by SphereCrew._arrive.
func _legal_price(tier: int, values: Array, manual_every: int) -> float:
	var cap := SphereRobotKinds.bale_limit("haulbug", tier)
	var before := _cubes()
	var u := crew.spawn("haulbug", tier, HOME, HOME, "Control")
	var i := 0
	while i < values.size():
		var raw := {}
		var cargo: Array = []
		while cargo.size() < cap and i < values.size():
			if manual_every > 0 and i % manual_every == 0:
				raw[str(cargo.size())] = float(values[i]) * 0.8
			cargo.append(values[i])
			i += 1
		u["carry"] = cargo
		if raw.is_empty():
			u.erase("manual_raw")
		else:
			u["manual_raw"] = raw
		u["mode"] = "to_depot"
		u["drop"] = ""
		crew._arrive(u)
		assert_true((u["carry"] as Array).is_empty())
	var paid := _cubes() - before
	crew.from_dict({})
	crew.cashed = 0.0
	crew.hub_log.clear()
	yard.depot.cashed = 0
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	return paid


## Plays a loaded save to the end of `seconds`, saving and continuing every `reload_s`
## (0: never) until the saved load is sold. Returns the most bales seen aboard after the first unload.
func _play(seconds: float, reload_s: float, n_legacy: int) -> int:
	var worst_after := 0
	var t := 0.0
	var since := 0.0
	var seen_max := 0
	while t < seconds:
		crew.run_far(0.5, 0.5)
		t += 0.5
		since += 0.5
		var u: Dictionary = crew.units[0]
		var aboard := (u["carry"] as Array).size()
		seen_max = maxi(seen_max, aboard)
		assert_lte(aboard, n_legacy, "never more aboard than the save held")
		if float(u["log"]["hauled"]) >= n_legacy:
			worst_after = maxi(worst_after, aboard)
		# Continues stop with the saved load: fetching the loose bales afterwards is ordinary play.
		if reload_s > 0.0 and since >= reload_s and float(u["log"]["hauled"]) < n_legacy:
			since = 0.0
			crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	return worst_after


func test_over_cap_cargo_is_paid_once_at_the_legal_price(p: Array = use_parameters([
		# [tier, speed level, carry level, bales aboard (0: one over the fork), every nth manual, metres from the pad, reload every s]
		[0, 0, 0, 0, 0, 0.0, 0.0], [0, 0, 0, 0, 0, 150.0, 3.0], [0, 0, 0, 12, 3, 150.0, 3.0], [0, 0, 0, 73, 0, 150.0, 3.0],
		[0, 0, 0, 73, 2, 60.0, 0.0], [1, 4, 2, 17, 3, 150.0, 3.0], [2, 8, 3, 73, 5, 200.0, 4.0], [3, 15, 5, 73, 1, 150.0, 3.0],
		[3, 15, 5, 0, 4, 3.0, 3.0], [1, 0, 0, 73, 7, 240.0, 3.5]])) -> void:
	GameState.upgrades = {SPEED: int(p[1]), CARRY: int(p[2])}
	var tier := int(p[0])
	var cap := SphereRobotKinds.bale_limit("haulbug", tier)
	var n := int(p[3]) if int(p[3]) > 0 else cap + 1
	if n <= cap:
		n = cap + 1
	var values := _values(n)
	var legal := _legal_price(tier, values, int(p[4]))
	assert_gt(legal, 0.0)
	var at := _point(float(p[5]))
	# Bales lying right beside the overloaded driver and on its way home: none may be added.
	var loose: Array[Vector3] = [_point(float(p[5]) + 1.0, 1.0), _point(float(p[5]) * 0.5, 2.0), _point(float(p[5]) + 30.0, -8.0)]
	var save := _legacy_save(tier, values, at, int(p[4]), loose)
	assert_eq((save["robots"][0]["carry"] as Array).size(), n, "the save holds the whole load")
	crew.from_dict(save)
	assert_eq((crew.units[0]["carry"] as Array).size(), n, "Continue keeps every bale aboard")
	var loose_price := 3 * 5.0 * Hub.trade_mult()
	var worst_after := _play(420.0, float(p[6]), n)
	var u: Dictionary = crew.units[0]
	assert_true((u["carry"] as Array).is_empty(), "everything unloaded")
	assert_true(crew.bales.is_empty(), "and the loose bales fetched afterwards")
	assert_eq(int(u["log"]["hauled"]), n + 3, "each bale counted once")
	assert_almost_eq(_cubes(), legal + loose_price, 0.0001 * legal, "cap %d, %d aboard: paid as the same bales in legal loads" % [cap, n])
	assert_almost_eq(crew.cashed, legal + loose_price, 0.0001 * legal)
	assert_lte(worst_after, cap, "later trips keep to the fork")
	assert_false(u.has("manual_raw"), "no stale price list left for the next load")
	# One more Continue and a minute: nothing is paid again.
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	crew.run_far(60.0, 0.5)
	assert_almost_eq(_cubes(), legal + loose_price, 0.0001 * legal, "a Continue after the unload pays nothing more")


func test_trips_after_the_unload_fill_to_the_new_limit_and_no_further() -> void:
	GameState.upgrades = {SPEED: 15, CARRY: 5}
	var cap := SphereRobotKinds.bale_limit("haulbug", 3)
	var values := _values(73)
	var legal := _legal_price(3, values, 0)
	var pile: Array[Vector3] = []
	for i: int in 2 * cap + 5:
		pile.append(_point(120.0 + 0.6 * (i % 9), 0.7 * (i / 9)))
	var save := _legacy_save(3, values, _point(80.0), 0, pile)
	crew.from_dict(save)
	var u: Dictionary = crew.units[0]
	var loads: Array[int] = []
	var last := 0.0
	var aboard_max := 0
	var t := 0.0
	while t < 600.0 and not (crew.bales.is_empty() and (crew.units[0]["carry"] as Array).is_empty()):
		crew.run_far(0.5, 0.5)
		t += 0.5
		u = crew.units[0]
		if float(u["log"]["hauled"]) > last:
			loads.append(int(float(u["log"]["hauled"]) - last))
			last = float(u["log"]["hauled"])
		if float(u["log"]["hauled"]) >= 73.0:
			aboard_max = maxi(aboard_max, (u["carry"] as Array).size())
	assert_eq(int(u["log"]["hauled"]), 73 + 2 * cap + 5)
	assert_eq(loads, [73, cap, cap, 5], "the saved load once, then full forks, then the rest")
	assert_eq(aboard_max, cap)
	assert_almost_eq(_cubes(), legal + (2 * cap + 5) * 5.0 * Hub.trade_mult(), 0.0001 * legal)


func test_a_pickup_already_under_way_at_the_save_is_not_added_to_an_over_cap_load() -> void:
	# The driver was heading for a bale when the old build saved. Continue forgets the route;
	# the bale stays on the ground with no owner and is fetched after the unload.
	var values := _values(20)
	var legal := _legal_price(0, values, 0)
	var target := _point(152.0)
	var u := crew.spawn("haulbug", 0, crew.grid.cell_at(_point(150.0)), HOME, "Legacy", "", _point(150.0))
	u["carry"] = values.duplicate()
	crew._bale_seq += 1
	crew.bales.append({"id": crew._bale_seq, "dir": target, "cell": crew.grid.cell_at(target), "value": 5.0, "units": 10.0, "claimed": "Legacy"})
	u["bale"] = crew._bale_seq
	u["mode"] = "to_bale"
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	u = crew.units[0]
	assert_eq(int(u["bale"]), -1)
	assert_eq(str(crew.bales[0]["claimed"]), "")
	crew.run_far(2.0, 0.5)
	assert_eq((u["carry"] as Array).size(), 20, "still the saved load, not 21")
	assert_eq(str(u["mode"]), "to_depot")
	crew.run_far(300.0, 0.5)
	assert_eq(int(u["log"]["hauled"]), 21)
	assert_almost_eq(_cubes(), legal + 5.0 * Hub.trade_mult(), 0.0001 * legal)


func test_in_one_session_a_live_pickup_that_lands_on_a_full_fork_is_still_paid_once() -> void:
	# No save involved: the fork fills to its limit and the driver goes home. Guards the
	# boundary the legacy case sits beyond (cap, not cap + 1, is where pickups stop).
	var cap := SphereRobotKinds.bale_limit("haulbug", 0)
	var u := crew.spawn("haulbug", 0, crew.grid.cell_at(_point(100.0)), HOME, "Now", "", _point(100.0))
	for i: int in cap + 2:
		crew._bale_seq += 1
		var d := _point(101.0 + 0.5 * i, 0.5)
		crew.bales.append({"id": crew._bale_seq, "dir": d, "cell": crew.grid.cell_at(d), "value": 5.0, "units": 10.0, "claimed": ""})
	var most := 0
	for k: int in 800:
		crew.run_far(0.5, 0.5)
		most = maxi(most, (u["carry"] as Array).size())
	assert_eq(most, cap)
	assert_eq(int(u["log"]["hauled"]), cap + 2)
	assert_almost_eq(_cubes(), (cap + 2) * 5.0 * Hub.trade_mult(), 0.001)
