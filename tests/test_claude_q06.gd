extends GutTest
## [claude Q06] Crew sales through unload, travel, pause, Quit and Continue: the wallet only moves
## when a Haul Bug cashes a bale, by exactly that bale's value, and a save round trip neither pays
## nor loses anything. Value in play = wallet + bales lying + bales in Haul Bugs' cargo.
## Issue 98 Q06. Station inventory and Depot sales have their own regression
## coverage. See docs/qa/claude/q06.md and tests/test_sale_feedback.gd.

var _g: SphereGrid
var _t: SphereTerrain
var _wallet0: Dictionary
var _flags0: Dictionary
var _stats0: Dictionary
var _income0: Array[Vector2]


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_wallet0 = GameState.currencies.duplicate(true) if GameState.get("currencies") is Dictionary else {}
	_flags0 = GameState.flags.duplicate(true)
	_stats0 = GameState.stats
	_income0 = GameState._income_log
	GameState.currencies = {"cubes":BigNum.zero()}
	GameState.flags = {}
	GameState.stats = {}
	GameState._income_log = []


func after_each() -> void:
	if GameState.get("currencies") is Dictionary:
		GameState.currencies = _wallet0
	GameState.flags = _flags0
	GameState.stats = _stats0
	GameState._income_log = _income0


func _crew(focus_hub: int = 100) -> SphereCrew:
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[focus_hub])
	crew.focus = lumi
	return crew


func _run(crew: SphereCrew, seconds: float, dt: float = 0.1) -> void:
	for i: int in int(seconds / dt):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)


func _wallet() -> float:
	return GameState.get_currency("cubes").to_float()


## Value not yet paid: bales lying (claimed or not) plus every Haul Bug's cargo.
func _unpaid(crew: SphereCrew) -> float:
	var v: float = 0.0
	for b: Dictionary in crew.bales:
		v += float(b["value"])
	for u: Dictionary in crew.robots():
		for x: Variant in (u["carry"] as Array):
			v += float(x)
	return v


## Quit and Continue: the save as written to disk (JSON) into a fresh crew.
func _reload(crew: SphereCrew) -> SphereCrew:
	var d: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	var c2: SphereCrew = _crew()
	c2.from_dict(d)
	return c2


func test_the_wallet_moves_only_by_what_is_cashed() -> void:
	var crew: SphereCrew = _crew()
	crew.spawn("scoopie", 0, 100)
	crew.spawn("haulbug", 0, 100)
	var w0: float = _wallet()
	_run(crew, 240.0)
	assert_gt(crew.cashed, 0.0, "the Haul Bug sold something in four minutes")
	assert_almost_eq(_wallet() - w0, crew.cashed, maxf(0.01, crew.cashed * 1e-6), "wallet = what the crew cashed, no more")


func test_quit_and_continue_keeps_unpaid_value_and_pays_nothing() -> void:
	var crew: SphereCrew = _crew()
	crew.spawn("scoopie", 0, 100)
	crew.spawn("scoopie", 0, 100)
	crew.spawn("haulbug", 0, 100)
	var checked: int = 0
	var mid_haul: int = 0
	for leg: int in 12:
		_run(crew, 17.3)  # odd step: saves land mid-fetch, mid-haul, mid-work
		var hauling: bool = false
		for u: Dictionary in crew.robots():
			hauling = hauling or not (u["carry"] as Array).is_empty() or int(u["bale"]) >= 0
		var w: float = _wallet()
		var unpaid: float = _unpaid(crew)
		var c2: SphereCrew = _reload(crew)
		assert_eq(_wallet(), w, "loading a save pays nothing (leg %d)" % leg)
		assert_almost_eq(_unpaid(c2), unpaid, 0.001, "bales and cargo survive Quit and Continue (leg %d)" % leg)
		assert_almost_eq(c2.cashed, crew.cashed, 0.001)
		crew.queue_free()
		crew = c2
		checked += 1
		mid_haul += 1 if hauling else 0
	assert_eq(checked, 12)
	assert_gt(mid_haul, 0, "at least one save landed while a Haul Bug had a bale claimed or in cargo")


func test_a_claimed_bale_is_never_both_lying_and_in_cargo() -> void:
	var crew: SphereCrew = _crew()
	crew.spawn("scoopie", 0, 100)
	crew.spawn("haulbug", 0, 100)
	for i: int in 2400:
		_run(crew, 0.1)
		# A claim must point at a lying bale (taken bales leave the list as they go into cargo).
		for u: Dictionary in crew.robots():
			if int(u["bale"]) >= 0 and str(u["mode"]) != "to_bale":
				assert_true(false, "bale %d still claimed in mode %s" % [int(u["bale"]), str(u["mode"])])
				return
	pass_test("no claim outlives its fetch")


func test_a_reload_frees_claims_so_bales_are_fetched_once() -> void:
	var crew: SphereCrew = _crew()
	crew.spawn("scoopie", 0, 100)
	crew.spawn("haulbug", 0, 100)
	_run(crew, 30.0)
	for i: int in 6:  # a pile, one of them claimed by the Haul Bug as the save is written
		crew._bale_seq += 1
		crew.bales.append({"id": crew._bale_seq, "cell": 100, "dir": _g.centers[100], "value": 7.0, "units": 10.0, "claimed": ""})
	crew.bales[-1]["claimed"] = str(crew.robots()[1]["name"])
	var unpaid: float = _unpaid(crew)
	var d: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	var c2: SphereCrew = _crew()
	c2.from_dict(d)
	for b: Dictionary in c2.bales:
		assert_eq(str(b["claimed"]), "", "a loaded bale is free for any Haul Bug")
	assert_almost_eq(_unpaid(c2), unpaid, 0.001, "the claimed bale is saved once, as a lying bale")
	var ids: Dictionary = {}
	for b: Dictionary in c2.bales:
		assert_false(ids.has(int(b["id"])), "bale ids are unique after a load")
		ids[int(b["id"])] = true


func test_pause_moves_nothing() -> void:
	var crew: SphereCrew = _crew()
	crew.spawn("scoopie", 0, 100)
	crew.spawn("haulbug", 0, 100)
	_run(crew, 60.0)
	var w: float = _wallet()
	var unpaid: float = _unpaid(crew)
	var cashed: float = crew.cashed
	for i: int in 600:  # a paused tree steps nothing; a zero step must not either
		crew.tick(0.0)
	assert_eq(_wallet(), w, "no pay while paused")
	assert_almost_eq(_unpaid(crew), unpaid, 0.001)
	assert_eq(crew.cashed, cashed)


func test_a_far_hub_sells_into_the_same_wallet_once() -> void:
	# Travel: Lumi is at the far hub, the home crew runs unwatched (run_far), then she flies home.
	var far: int = 0
	var bd: float = 0.0
	for c: int in range(0, _g.cell_count(), 37):
		if _g.distance_m(100, c) > bd:
			bd = _g.distance_m(100, c)
			far = c
	var crew: SphereCrew = _crew(far)
	crew.hubs = PackedInt32Array([100, far])
	crew.spawn("scoopie", 0, 100, 100)
	crew.spawn("haulbug", 0, 100, 100)
	var w0: float = _wallet()
	crew.run_far(600.0, 0.5)
	var paid_far: float = _wallet() - w0
	assert_almost_eq(paid_far, crew.cashed, maxf(0.01, crew.cashed * 1e-6), "unwatched sales pay once, as they happen")
	assert_almost_eq(float(crew.hub_log[100]["cubes"]), crew.cashed, maxf(0.01, crew.cashed * 1e-6), "the hub's away log says the same amount")
	var c2: SphereCrew = _reload(crew)
	assert_almost_eq(_wallet() - w0, paid_far, 0.001, "Continue after travel pays nothing more")
	assert_almost_eq(float(c2.hub_log[100]["cubes"]), float(crew.hub_log[100]["cubes"]), 0.001, "the away note's money survives a save")


func test_remote_away_count_cannot_pay_twice() -> void:
	# Unload to another planet: the away count only grows with play steps and is capped.
	var w: Dictionary = {}
	RemoteProgress.add_away(w, 0.0)
	assert_false(w.has("away_s"), "a zero step (pause) adds no away time")
	RemoteProgress.add_away(w, -5.0)
	assert_false(w.has("away_s"), "a clock going back adds nothing")
	RemoteProgress.add_away(w, RemoteProgress.CAP_S * 2.0)
	assert_eq(RemoteProgress.away_s(w), RemoteProgress.CAP_S, "capped at a day of play")
	var a: Dictionary = RemoteProgress.compute([{"type": "scoopie", "tier": 0}, {"type": "haulbug", "tier": 0}], 600.0)
	var b: Dictionary = RemoteProgress.compute([{"type": "scoopie", "tier": 0}, {"type": "haulbug", "tier": 0}], 600.0)
	assert_eq(a, b, "the catch-up maths is pure")
	assert_eq(float(a["waiting_value"]), 0.0, "with a Haul Bug nothing is counted twice as waiting")
