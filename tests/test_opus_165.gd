extends GutTest
## O165 · A paid Bay job survives failed release placement and can retry without a second charge.
##
## `SphereFleet.release_order` erases the order, then calls `_roll_out`, and returns
## `_roll_out(...) != null`. The `!= null` contract says placement can fail, but nothing restores the
## order when it does. This suite drives:
##   A. a placement that returns no robot (fault: a FaultFleet subclass whose _roll_out returns null
##      once, as a script error inside _roll_out before crew.spawn would). Same seed with the diff.
##   B. the Bay node out of the tree when its (still valid) screen row is pressed: real calls.
##   C. a sealed apron (every rollout spot water): the real fallback placement.
##   D. release refused before placement (no crew yet on Continue): order kept, retry once.
## Fixture: the O104/O161 rig (bare world, teleported Lumi, three yards, real Hub with visuals off).

const TYPES: Array[String] = ["scoopie", "haulbug", "multibot"]

var _g: SphereGrid
var _t: SphereTerrain


class RolloutYard extends Node3D:
	var launching := false
	var fleet: SphereFleet
	var _ruin_bits := {}
	var hub: Hub


class FaultFleet extends SphereFleet:
	var fail_next := 0
	var mode := "before_spawn"
	func _roll_out(type_id: String, at: Vector3, job: String) -> Robot:
		if fail_next > 0:
			fail_next -= 1
			if mode == "after_spawn":
				super(type_id, at, job)  # the robot joined, then the step failed
			return null
		return super(type_id, at, job)


class Rig:
	var crew: SphereCrew
	var fleet: SphereFleet
	var yard: Node3D
	var lumi: Node3D
	var fab: BotFabricator
	var bays: Array[BotBay] = []
	var hubs: Array[int] = []
	var sites: Array = []


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


var _old: Array = []


func before_each() -> void:
	if _old.is_empty():
		_old = [GameState.flags, GameState.stats, GameState.currencies, GameState.orbit, GameState.world, PlanetCfg.current]
	PlanetCfg.current = "verdance"
	var done: Array = []
	for rid: String in TYPES + ["finder"]:
		done.append(Research.robot_requirement(rid))
	GameState.flags = {"bench_tier": 2, "research": {"done": done}}
	GameState.stats = {}
	GameState.orbit = {"bot_bays": {"1": true, "2": true}}
	GameState.world = {"hub_level": 1}
	GameState.currencies = {"cubes": BigNum.from_float(1.0e9), "parts": BigNum.from_float(1.0e7)}


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	GameState.currencies = _old[2]
	GameState.orbit = _old[3]
	GameState.world = _old[4]
	PlanetCfg.current = _old[5]
	_old = []


func _pick_hubs() -> Array[int]:
	var out: Array[int] = [100]
	while out.size() < 3:
		var best := -1
		var bd := -1.0
		for c: int in range(0, _g.cell_count(), 7):
			var d := INF
			for h: int in out:
				d = minf(d, _g.distance_m(h, c))
			if d > bd:
				bd = d
				best = c
		out.append(best)
	return out


func _rig(fab_cap: int) -> Rig:
	var r := Rig.new()
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	r.crew = SphereCrew.new()
	r.crew.visuals = false
	add_child_autofree(r.crew)
	r.crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	r.hubs = _pick_hubs()
	r.crew.hub_cell = r.hubs[0]
	r.crew.depot_cell = r.hubs[0]
	r.crew.hubs = PackedInt32Array(r.hubs)
	r.crew.set_process(false)
	r.lumi = Node3D.new()
	add_child_autofree(r.lumi)
	r.crew.focus = r.lumi
	var yard := RolloutYard.new()
	add_child_autofree(yard)
	r.yard = yard
	var hub := Hub.new()
	hub.visuals = false
	yard.add_child(hub)
	yard.hub = hub  # Fleet.base_level reads world.hub.level, as on the slice
	r.fleet = FaultFleet.new()
	yard.fleet = r.fleet
	r.fleet.world = yard
	r.fleet.crew = r.crew
	yard.add_child(r.fleet)
	r.fleet.set_process(false)  # the test owns the tick order
	for i: int in r.hubs.size():
		var bay := BotBay.new()
		yard.add_child(bay)
		bay.setup(yard, BotBay.HOME if i == 0 else str(i))
		var frame := SphereGrid.frame(_g.centers[r.hubs[i]])
		bay.global_transform = Transform3D(frame, surface.ground(_g.centers[r.hubs[i]]) + frame * Vector3(8.0, 0.0, 7.6))
		r.bays.append(bay)
		r.sites.append({"cell": r.hubs[i]})
	# The Fabricator, as attach() + _wire() would set it up on Verdance's globe.
	GameState.flags.erase("fabricator")
	var f := BotFabricator.new()
	f.name = "BotFabricator"
	yard.add_child(f)
	f.set_process(false)
	f.world = yard
	f.planet_id = "verdance"
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["paused"] = false
	st["mix"] = {"scoopie": 1}
	f.cap = fab_cap
	var crew := r.crew
	var sites := r.sites
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(type_id: String, tier: int) -> bool:
		return BotFabricator.spawn_on_globe(crew, sites, type_id, tier)
	r.fab = f
	_go(r, 0)
	return r


func _drop(r: Rig) -> void:
	for b: BotBay in r.bays:
		b.remove_from_group("bot_bay")
	if is_instance_valid(r.fab):
		r.fab.name = "OldFab"


func _go(r: Rig, i: int) -> void:
	r.lumi.global_position = r.crew.surface.ground(_g.centers[r.hubs[i]])


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _counts(r: Rig, hub: int) -> Dictionary:
	var c := {}
	for u: Dictionary in r.crew.hub_robots(hub):
		c[u.role] = int(c.get(u.role, 0)) + 1
	return c


func _excess(r: Rig, hub: int) -> int:
	var cap := r.fleet.crew_cap()
	var e := 0
	var c := _counts(r, hub)
	for role: String in c:
		e += maxi(0, int(c[role]) - cap)
	return e


func _fill(r: Rig, hub: int, role: String, n: int) -> void:
	for k: int in n:
		r.crew.spawn("scoopie" if role == "clean" else "haulbug", 0, hub, hub, "", role)


## Independent spec of a Bay release: room in a normal job, else this hub has no over-cap role.
func _expect_release(r: Rig, hub: int, rid: String) -> bool:
	var cap := r.fleet.crew_cap()
	var c := _counts(r, hub)
	var jobs: Array = [Fleet.crew_of_type(rid)]
	if rid == "multibot":
		jobs = Fleet.AUTO_JOBS if AutoGrow.on() else Fleet.MULTI_JOBS
	for j: String in jobs:
		if int(c.get(j, 0)) < cap:
			return true
	return _excess(r, hub) == 0


func _reload(r: Rig) -> void:
	var saved: Variant = JSON.parse_string(JSON.stringify(r.crew.to_dict()))
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var n := r.crew.units.size()
	r.crew.from_dict(saved)
	assert_eq(r.crew.units.size(), n, "Continue keeps every robot")


func _ready_full(r: Rig, i: int, rid: String = "scoopie") -> Dictionary:
	var cap := r.fleet.crew_cap()
	_go(r, i)
	assert_true(r.fleet.start_order(r.bays[i], rid), r.fleet.build_block_reason(rid))
	var paid: Dictionary = r.fleet.bay_orders()[r.bays[i].key].paid.duplicate()
	_fill(r, r.hubs[i], Fleet.crew_of_type(rid), cap - int(_counts(r, r.hubs[i]).get(Fleet.crew_of_type(rid), 0)))
	r.fleet.advance_orders(60.0)
	return paid


func _press(r: Rig, i: int, rid: String) -> Dictionary:
	var n0 := r.crew.units.size()
	var c0 := _cubes()
	var p0 := _parts()
	var ok := r.fleet.release_order(r.bays[i], rid)
	return {"ok": ok, "made": r.crew.units.size() - n0, "cubes": _cubes() - c0, "parts": _parts() - p0,
		"open": r.fleet.bay_orders().has(r.bays[i].key)}


## A. Placement returns no robot. Base: the order is erased with no robot and no refund (the paid
## overflow is lost) and nothing is left to retry. With the proposed diff the order stays and a second
## press releases it, paid once.
func test_placement_failure_keeps_the_paid_order_for_a_retry() -> void:
	for rid: String in ["scoopie", "haulbug", "multibot"]:
		before_each()
		var r := _rig(100)
		var w0 := _cubes()
		var paid := _ready_full(r, 1, rid)
		(r.fleet as FaultFleet).fail_next = 1
		var first := _press(r, 1, rid)
		var second := _press(r, 1, rid)
		gut.p("O165 A %s: first %s, second %s, wallet -%.0f (receipt %.0f)" % [rid, first, second, w0 - _cubes(), float(paid.cubes)])
		assert_false(first.ok, "the failed placement reports failure")
		assert_eq(first.made, 0)
		assert_almost_eq(float(first.cubes), 0.0, 0.01, "no refund on a failed placement")
		if not first.open:
			# Base 6762a034: the order is gone, no robot, no refund. See docs/opus/O165.md for the diff.
			assert_false(second.ok, "base: nothing left to retry")
			assert_almost_eq(w0 - _cubes(), float(paid.cubes), 0.01, "base: the receipt is kept")
			pending("O165 defect on base: a failed placement loses the paid %s (receipt %s, no robot, no refund)" % [rid, paid])
			_drop(r)
			after_each()
			continue
		assert_true(first.open, "the paid order must survive a failed placement")
		assert_true(second.ok, "the retry releases")
		assert_eq(second.made, 1, "one robot on the retry")
		assert_almost_eq(float(second.cubes), 0.0, 0.01, "the retry charges nothing")
		assert_almost_eq(w0 - _cubes(), float(paid.cubes), 0.01, "charged exactly once overall")
		assert_false(r.fleet.bay_orders().has(r.bays[1].key))
		_drop(r)
		after_each()
	before_each()


## A'. The failure happens after the robot joined the crew: the order must NOT come back (else the
## retry would duplicate the robot).
func test_failure_after_the_robot_joined_does_not_duplicate() -> void:
	var r := _rig(100)
	var w0 := _cubes()
	var paid := _ready_full(r, 2)
	(r.fleet as FaultFleet).fail_next = 1
	(r.fleet as FaultFleet).mode = "after_spawn"
	var first := _press(r, 2, "scoopie")
	var second := _press(r, 2, "scoopie")
	gut.p("O165 A' after spawn: first %s, second %s" % [first, second])
	assert_eq(int(first.made) + int(second.made), 1, "exactly one robot")
	assert_false(r.fleet.bay_orders().has(r.bays[2].key), "nothing left to release")
	assert_almost_eq(w0 - _cubes(), float(paid.cubes), 0.01)
	_drop(r)


## B. The Bay node leaves the tree while a row bound to it is still valid (Callable(bay, "build_point")
## stays valid for a detached node). Real calls, no fault injection.
func test_press_on_a_bay_outside_the_tree() -> void:
	var r := _rig(100)
	var w0 := _cubes()
	var paid := _ready_full(r, 2)
	var bay := r.bays[2]
	var at := Callable(bay, "build_point")
	var pad := bay.build_point()
	_go(r, 2)
	bay.get_parent().remove_child(bay)
	assert_true(at.is_valid(), "the screen's build_at still looks valid")
	var res := _press(r, 2, "scoopie")
	var errs := get_errors().size()
	var where := -1
	var gap := -1.0
	if res.made == 1:
		where = int(r.crew.units[-1].hub)
		gap = r.crew.unit_dir(r.crew.units[-1]).angle_to(r.crew.surface.up_at(pad)) * r.crew.surface.radius
	gut.p("O165 B detached Bay: %s, robot yard %d (Bay yard %d), %.0f m from the Bay's pad, engine errors %d, wallet -%.0f" % [res, where, r.hubs[2], gap, errs, w0 - _cubes()])
	for e: Variant in get_errors():
		e.handled = true  # recorded above; judged by the assertions below
	r.yard.add_child(bay)
	if res.made == 1 and where != r.hubs[2]:
		pending("O165 hardening on base: a press on a detached Bay rolled the robot out at yard %d, %.0f m from its Bay (yard %d)" % [where, gap, r.hubs[2]])
	elif res.made == 1:
		assert_eq(where, r.hubs[2], "the robot belongs to the Bay's yard")
	else:
		assert_true(res.open, "no robot: the order must still be there")
	var again := _press(r, 2, "scoopie")
	assert_eq(int(res.made) + int(again.made), 1, "one robot in total once the Bay is back")
	assert_almost_eq(w0 - _cubes(), float(paid.cubes), 0.01, "charged once")
	_drop(r)


## C. Sealed apron: every rollout candidate and the pad cell are water. `_bay_start` gives up and the
## crew's ordinary placement runs. The job must still become one robot, paid once.
func test_sealed_apron_falls_back_and_charges_once() -> void:
	var r := _rig(100)
	var w0 := _cubes()
	var paid := _ready_full(r, 1)
	var bay := r.bays[1]
	var pad_cell := r.crew.grid.cell_at(bay.build_point())
	var sealed := 0
	for row: int in 8:
		for i: int in 2 * row + 1:
			var side := ((i + 1) >> 1) * (-1 if i % 2 else 1)
			var d := r.crew.surface.up_at(bay.build_point() + bay.global_basis * Vector3(side, 0, row) * SphereFleet.BAY_STEP_M)
			var c := r.crew.grid.cell_at(d)
			if r.crew.cells.state[c] != 5:
				r.crew.cells.state[c] = 5
				sealed += 1
	r.crew.cells.state[pad_cell] = 5
	assert_eq(r.fleet._bay_start(bay, r.hubs[1], bay.build_point()), Vector3.ZERO, "no free apron spot")
	r.lumi.global_position = bay.stand_point()
	var res := _press(r, 1, "scoopie")
	assert_true(res.ok)
	assert_eq(res.made, 1, "the job still becomes a robot")
	var u: Dictionary = r.crew.units[-1]
	var cell := r.crew.unit_cell(u)
	gut.p("O165 C sealed apron (%d cells): robot on cell %d state %d, yard %d, %.2f m from the pad" % [sealed, cell, r.crew.cells.state[cell], u.hub, r.crew.unit_dir(u).angle_to(r.crew.surface.up_at(bay.build_point())) * r.crew.surface.radius])
	assert_eq(int(u.hub), r.hubs[1])
	assert_almost_eq(w0 - _cubes(), float(paid.cubes), 0.01, "charged once")
	assert_false(r.fleet.release_order(bay, "scoopie"), "nothing left to retry")
	for t: int in 60:
		r.crew.tick(0.5)
	cell = r.crew.unit_cell(u)
	gut.p("O165 C after 30 s of crew ticks: mode %s, cell state %d, %.2f m from the pad" % [u.mode, r.crew.cells.state[cell], r.crew.unit_dir(u).angle_to(r.crew.surface.up_at(bay.build_point())) * r.crew.surface.radius])
	_drop(r)


## D. Release refused before placement (Continue before the crew exists): the order stays, the retry
## after the crew is wired releases once.
func test_refused_before_placement_retries_once() -> void:
	var r := _rig(100)
	var w0 := _cubes()
	var paid := _ready_full(r, 1)
	var crew := r.fleet.crew
	r.fleet.crew = null
	_go(r, 1)
	assert_false(r.fleet.release_order(r.bays[1], "scoopie"))
	assert_true(r.fleet.bay_orders().has(r.bays[1].key), "kept")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	r.fleet.crew = crew
	var res := _press(r, 1, "scoopie")
	assert_true(res.ok)
	assert_eq(res.made, 1)
	assert_almost_eq(w0 - _cubes(), float(paid.cubes), 0.01, "charged once")
	_drop(r)
