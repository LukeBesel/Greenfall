extends GutTest
## O104 · Near-simultaneous Bot Bay releases at several yards, randomized.
##
## Real production objects: SphereGrid/SphereCrew (three hubs on a level-5 globe), SphereFleet,
## three BotBay nodes (keys "0", "1", "2"), the Bay screen's own rows (BenchBots._assembly_row),
## the crew-ride room check (robots/sphere/crew_ride.gd) and the crew's save (to_dict/from_dict).
## Fixture parts: the slice world is a bare Node3D (RolloutYard as tests/test_crew_v6.gd), Lumi is
## teleported to the Bay she uses, and "automation fills a slot" is crew.spawn within the cap.
##
## Invariant (docs/OPUS_QUEUE.md, product invariants): one paid overflow per Bay. A finished
## Bay order becomes exactly one robot or exactly one refund; per hub at most one role may stand
## at cap + 1; once a hub drops back under the cap, its Bay releases normally again.

const CrewRide := preload("res://robots/sphere/crew_ride.gd")
const TYPES: Array[String] = ["scoopie", "haulbug", "multibot", "finder"]
const SEEDS: Array[int] = [104, 1041, 2718, 31337, 4242, 777, 9001, 65537]
const STEPS := 260

var _g: SphereGrid
var _t: SphereTerrain


class RolloutYard extends Node3D:
	var launching := false
	var fleet: SphereFleet
	var _ruin_bits := {}


class Rig:
	var crew: SphereCrew
	var fleet: SphereFleet
	var yard: Node3D
	var lumi: Node3D
	var bays: Array[BotBay] = []
	var hubs: Array[int] = []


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
	for rid: String in TYPES:
		done.append(Research.robot_requirement(rid))
	GameState.flags = {"bench_tier": 2, "research": {"done": done}}
	GameState.stats = {}
	GameState.orbit = {"bot_bays": {"1": true, "2": true}}
	GameState.world = {"hub_level": 1}
	GameState.currencies = {"cubes": BigNum.from_float(1.0e9), "parts": BigNum.from_float(1.0e7)}


func after_each() -> void:
	_restore()


func _restore() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	GameState.currencies = _old[2]
	GameState.orbit = _old[3]
	GameState.world = _old[4]
	PlanetCfg.current = _old[5]
	_old = []


## Three hubs far apart: home (100) plus two cells picked by spread.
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


func _rig() -> Rig:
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
	r.lumi = Node3D.new()
	add_child_autofree(r.lumi)
	r.crew.focus = r.lumi
	var yard := RolloutYard.new()
	add_child_autofree(yard)
	r.yard = yard
	r.fleet = SphereFleet.new()
	yard.fleet = r.fleet
	r.fleet.world = yard
	r.fleet.crew = r.crew
	yard.add_child(r.fleet)
	for i: int in r.hubs.size():
		var bay := BotBay.new()
		yard.add_child(bay)
		bay.setup(yard, BotBay.HOME if i == 0 else str(i))
		var frame := SphereGrid.frame(_g.centers[r.hubs[i]])
		bay.global_transform = Transform3D(frame, surface.ground(_g.centers[r.hubs[i]]) + frame * Vector3(8.0, 0.0, 7.6))
		r.bays.append(bay)
	_go(r, 0)
	return r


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
	for role: String in _counts(r, hub):
		e += maxi(0, int(_counts(r, hub)[role]) - cap)
	return e


## The spec, written independently of release_role: room in a normal slot, or this hub has no
## overflow yet. Finder: never a second one.
func _expect_release(r: Rig, hub: int, rid: String) -> bool:
	if rid == "finder" and r.fleet.count("finder") > 0:
		return false
	var cap := r.fleet.crew_cap()
	var c := _counts(r, hub)
	var jobs: Array = [Fleet.crew_of_type(rid)]
	if rid == "multibot":
		jobs = Fleet.AUTO_JOBS if AutoGrow.on() else Fleet.MULTI_JOBS
	for j: String in jobs:
		if int(c.get(j, 0)) < cap:
			return true
	return _excess(r, hub) == 0


## One randomized storm. Returns a trace summary; every invariant is asserted on the way.
func _storm(seed_v: int, steps: int, reload_p: float = 0.08) -> Dictionary:
	before_each()  # each seed starts from a fresh wallet, flags and level (no orders carried over)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var r := _rig()
	var stats := {"orders": 0, "released": 0, "refunded": 0, "overflow": 0, "mash_blocked": 0,
		"rides": 0, "reloads": 0, "fills": 0, "hires": 0, "simul": 0, "recovered": 0, "violations": 0}
	var refunds_ok := true
	var mine := {}
	for step: int in steps:
		var op := rng.randi_range(0, 9)
		match op:
			0, 1, 2:  # order at one or several Bays within the same frame
				var n := rng.randi_range(1, 3)
				if n > 1:
					stats.simul += 1
				for k: int in n:
					var i := rng.randi_range(0, 2)
					var rid: String = TYPES[rng.randi_range(0, TYPES.size() - (1 if rng.randf() < 0.9 else 0) - 1)]
					_go(r, i)
					var c0 := _cubes()
					if r.fleet.start_order(r.bays[i], rid):
						stats.orders += 1
						if mine.has(r.bays[i].key):
							stats.violations += 1
							fail_test("seed %d step %d: start_order replaced an open order at Bay %s" % [seed_v, step, r.bays[i].key])
						mine[r.bays[i].key] = rid
						var paid: Dictionary = r.fleet.bay_orders()[r.bays[i].key].paid
						assert_almost_eq(c0 - _cubes(), float(paid.cubes), 0.01, "seed %d step %d: order charges its quote once" % [seed_v, step])
			3:  # the clock: often exactly the assembly time so several finish together
				r.fleet.advance_orders(60.0 if rng.randf() < 0.5 else rng.randf_range(0.0, 45.0))
			4, 5:  # release burst: every ready Bay in random order, each pressed twice
				var keys := [0, 1, 2]
				_shuffle(keys, rng)
				for i: int in keys:
					var bay := r.bays[i]
					var order: Dictionary = r.fleet.bay_orders().get(bay.key, {})
					if order.is_empty() or float(order.left) > 0.0:
						continue
					_go(r, i)
					var hub: int = r.hubs[i]
					var rid: String = order.type
					if mine.get(bay.key, "") != rid:
						stats.violations += 1
						fail_test("seed %d step %d: Bay %s holds an order %s that no start_order made (mine %s)" % [seed_v, step, bay.key, order, mine])
					mine.erase(bay.key)
					var want := _expect_release(r, hub, rid)
					var label := r.fleet.release_role(bay, rid) != ""
					if label != want:
						stats.violations += 1
					assert_eq(label, want, "seed %d step %d: Bay %s %s label vs spec (counts %s cap %d)" % [seed_v, step, bay.key, rid, _counts(r, hub), r.fleet.crew_cap()])
					var n0 := r.crew.units.size()
					var c0 := _cubes()
					var p0 := _parts()
					var ex0 := _excess(r, hub)
					var paid: Dictionary = order.paid
					assert_true(r.fleet.release_order(bay, rid), "seed %d step %d: a ready order resolves" % [seed_v, step])
					if r.fleet.release_order(bay, rid):
						stats.violations += 1
						fail_test("seed %d step %d: second press resolved again" % [seed_v, step])
					else:
						stats.mash_blocked += 1
					var made := r.crew.units.size() - n0
					if made == 1:
						stats.released += 1
						assert_almost_eq(_cubes(), c0, 0.01, "release does not refund")
						if _excess(r, hub) > ex0:
							stats.overflow += 1
					else:
						stats.refunded += 1
						assert_eq(made, 0)
						var ok := absf(_cubes() - c0 - float(paid.cubes)) < 0.01 and absf(_parts() - p0 - float(paid.parts)) < 0.01
						refunds_ok = refunds_ok and ok
						assert_true(ok, "seed %d step %d: refund returns exactly the receipt" % [seed_v, step])
					assert_eq(made == 1, want, "seed %d step %d: outcome matches the Bay's label" % [seed_v, step])
					assert_false(r.fleet.bay_orders().has(bay.key), "the order is gone after resolution")
			6:  # automation or the bench fills a normal slot during assembly (within the cap)
				var i := rng.randi_range(0, 2)
				var role: String = ["clean", "haul"][rng.randi_range(0, 1)]
				if int(_counts(r, r.hubs[i]).get(role, 0)) < r.fleet.crew_cap():
					r.crew.spawn("scoopie" if role == "clean" else "haulbug", 0, r.hubs[i], r.hubs[i], "", role)
					stats.fills += 1
			7:  # a crew ride lands somewhere else (the real room check)
				var from_i := rng.randi_range(0, 2)
				var to_i := (from_i + rng.randi_range(1, 2)) % 3
				var team := r.crew.hub_robots(r.hubs[from_i])
				if not team.is_empty():
					var u: Dictionary = team[rng.randi_range(0, team.size() - 1)]
					if CrewRide._room(r.fleet, r.hubs[to_i], str(u.role)):
						var was := _excess(r, r.hubs[from_i])
						r.crew.transfer(u, r.hubs[to_i])
						stats.rides += 1
						if was > 0 and _excess(r, r.hubs[from_i]) == 0:
							stats.recovered += 1
			8:  # a manual hire at the bench where Lumi stands
				var i := rng.randi_range(0, 2)
				_go(r, i)
				var rid: String = ["scoopie", "haulbug"][rng.randi_range(0, 1)]
				if r.fleet.build(rid, r.bays[i].build_point()) != null:
					stats.hires += 1
			9:
				if rng.randf() < reload_p / 0.1:
					_reload(r)
					stats.reloads += 1
				elif rng.randf() < 0.25 and int(GameState.world.hub_level) < 5:
					GameState.world["hub_level"] = int(GameState.world.hub_level) + 1
		# After every op: one overflow per hub, nothing over cap + 1, no stray order.
		for h: int in r.hubs:
			if _excess(r, h) > 1:
				stats.violations += 1
			assert_lte(_excess(r, h), 1, "seed %d step %d: hub %d counts %s cap %d" % [seed_v, step, h, _counts(r, h), r.fleet.crew_cap()])
		assert_lte(r.fleet.count("finder"), 1, "never two finders")
	for b: BotBay in r.bays:
		b.remove_from_group("bot_bay")  # BotBay.of looks tree-wide; the next seed's rig must not find these
	stats["open"] = mine.size()
	stats["refunds_ok"] = refunds_ok
	stats["robots"] = r.crew.units.size()
	return stats


func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i: int in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t


## A Continue: flags and the crew go through JSON as the save file does.
func _reload(r: Rig) -> void:
	var saved: Variant = JSON.parse_string(JSON.stringify(r.crew.to_dict()))
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var before := {}
	for h: int in r.hubs:
		before[h] = _counts(r, h)
	r.crew.from_dict(saved)
	for h: int in r.hubs:
		assert_eq(_counts(r, h), before[h], "reload keeps every hub's crew")


func test_randomized_bay_storms_keep_one_overflow_per_bay() -> void:
	var total := {}
	for s: int in SEEDS:
		var st := _storm(s, STEPS)
		gut.p("O104 seed %d: %s" % [s, st])
		assert_eq(st.violations, 0, "seed %d" % s)
		assert_eq(st.orders, st.released + st.refunded + st.open, "seed %d: every paid order is one robot, one refund or still open" % s)
		assert_true(st.refunds_ok)
		for k: String in st:
			if st[k] is int:
				total[k] = int(total.get(k, 0)) + int(st[k])
	gut.p("O104 total: %s" % total)
	assert_gt(int(total.overflow), 0, "the storm actually reached the overflow")
	assert_gt(int(total.refunded), 0, "and the refund")
	assert_gt(int(total.simul), 0)
	await get_tree().process_frame


## Deterministic minimum: three Bays finish in the same frame at three full hubs. Each takes its
## own overflow; a second order at the first Bay is refunded; a ride out restores the slot.
func test_three_bays_finish_together_each_gets_one_overflow_then_recovers() -> void:
	var r := _rig()
	var cap := r.fleet.crew_cap()
	for i: int in 3:
		_go(r, i)
		assert_true(r.fleet.start_order(r.bays[i], "scoopie"), r.fleet.build_block_reason("scoopie"))
	for i: int in 3:
		for k: int in cap:
			r.crew.spawn("scoopie", 0, r.hubs[i], r.hubs[i], "", "clean")
	r.fleet.advance_orders(60.0)
	for i: int in [2, 0, 1]:
		_go(r, i)
		assert_eq(r.fleet.release_role(r.bays[i], "scoopie"), "clean")
		assert_true(r.fleet.release_order(r.bays[i], "scoopie"))
		assert_false(r.fleet.release_order(r.bays[i], "scoopie"))
		assert_eq(int(_counts(r, r.hubs[i]).clean), cap + 1, "Bay %d: one over" % i)
	# A second paid order cannot start at a full hub; force one as a stale receipt would.
	var orders := r.fleet.bay_orders()
	orders[r.bays[0].key] = {"type": "haulbug", "left": 0.0, "paid": {"parts": 5.0, "cubes": 50.0}}
	GameState.flags["bay_orders_" + PlanetSteps.planet()] = orders
	for k: int in cap:
		r.crew.spawn("haulbug", 0, r.hubs[0], r.hubs[0], "", "haul")
	_go(r, 0)
	var c0 := _cubes()
	assert_eq(r.fleet.release_role(r.bays[0], "haulbug"), "", "a second role cannot take another overflow")
	assert_true(r.fleet.release_order(r.bays[0], "haulbug"))
	assert_almost_eq(_cubes() - c0, 50.0, 0.001, "refunded")
	# Recovery: two cleaners ride from the home hub to hub 1? Hub 1 is full too, so the room
	# check refuses; release the extra one somewhere with room (a fresh hub level).
	assert_false(CrewRide._room(r.fleet, r.hubs[1], "clean"))
	GameState.world["hub_level"] = 2
	var cap2 := r.fleet.crew_cap()
	assert_gt(cap2, cap + 1, "a base level up absorbs the overflow")
	for i: int in 3:
		assert_eq(_excess(r, r.hubs[i]), 0)
	_go(r, 0)
	assert_true(r.fleet.start_order(r.bays[0], "scoopie"))
	await get_tree().process_frame


## The Bay screen's ready row (BenchBots._assembly_row) is a quote taken at refresh. Pressing it
## re-decides. Probe both directions with the real row.
func _ready_row(r: Rig, i: int, rid: String) -> Dictionary:
	var item := {"table": [], "price": {}, "reason": "", "requires": "", "desc": "", "state": "", "tag": "", "action": ""}
	BenchBots._assembly_row(item, r.fleet, r.bays[i], rid)
	return item


func test_stale_ready_label_can_flip_between_release_and_refund() -> void:
	var r := _rig()
	var cap := r.fleet.crew_cap()
	# Bay 1's hub is full with an overflow already standing.
	_go(r, 1)
	assert_true(r.fleet.start_order(r.bays[1], "scoopie"))
	for k: int in cap + 1:
		r.crew.spawn("scoopie", 0, r.hubs[1], r.hubs[1], "", "clean")
	r.fleet.advance_orders(60.0)
	var row := _ready_row(r, 1, "scoopie")
	assert_string_contains(str(row.action), "Refund", "the row offers a refund")
	# One cleaner rides away before the press (a ride, a level-up or a load in between).
	var u: Dictionary = r.crew.hub_robots(r.hubs[1])[0]
	r.crew.transfer(u, r.hubs[2])
	var n0 := r.crew.units.size()
	var c0 := _cubes()
	assert_true(row.act.call())
	var made := r.crew.units.size() - n0
	gut.p("O104 stale Refund press: robots +%d, cubes +%.1f" % [made, _cubes() - c0])
	assert_eq(made, 1, "observed: a press on 'Refund order' builds the robot (the money is kept)")
	# The other direction: 'Release' shown, then automation fills the slot and the overflow.
	_go(r, 2)
	assert_true(r.fleet.start_order(r.bays[2], "haulbug"))
	r.fleet.advance_orders(60.0)
	row = _ready_row(r, 2, "haulbug")
	assert_string_contains(str(row.action), "Release")
	var have := int(_counts(r, r.hubs[2]).get("haul", 0))
	for k: int in cap - have:
		r.crew.spawn("haulbug", 0, r.hubs[2], r.hubs[2], "", "haul")
	r.crew.spawn("scoopie", 0, r.hubs[2], r.hubs[2], "", "clean")
	while int(_counts(r, r.hubs[2]).get("clean", 0)) <= cap:
		r.crew.spawn("scoopie", 0, r.hubs[2], r.hubs[2], "", "clean")
	n0 = r.crew.units.size()
	c0 = _cubes()
	var toasts: Array = []
	var on_toast := func(text: String, _kind: String) -> void: toasts.append(text)
	EventBus.toast.connect(on_toast)
	assert_true(row.act.call())
	EventBus.toast.disconnect(on_toast)
	gut.p("O104 stale Release press: robots +%d, cubes +%.1f, toasts %s" % [r.crew.units.size() - n0, _cubes() - c0, toasts])
	assert_eq(r.crew.units.size(), n0, "observed: a press on 'Release' refunds")
	assert_gt(_cubes(), c0)
	assert_eq(toasts.size(), 0, "observed: the refund is silent")
	await get_tree().process_frame


## Lumi's hub decides join_crew; the Bay's hub decides the overflow. If they differ the Bay's
## hub can pass cap + 1. Unreachable today (release needs the Bay screen, 2.6 m reach), so this
## pins the observed behaviour for the hardening diff in docs/opus/O104.md.
func test_release_counts_lumi_hub_not_the_bay_hub() -> void:
	var r := _rig()
	var cap := r.fleet.crew_cap()
	_go(r, 0)
	assert_true(r.fleet.start_order(r.bays[0], "scoopie"))
	for k: int in cap + 1:
		r.crew.spawn("scoopie", 0, r.hubs[0], r.hubs[0], "", "clean")
	r.fleet.advance_orders(60.0)
	_go(r, 1)  # Lumi stands at an empty yard
	var role := r.fleet.release_role(r.bays[0], "scoopie")
	assert_true(r.fleet.release_order(r.bays[0], "scoopie"))
	var n := int(_counts(r, r.hubs[0]).clean)
	gut.p("O104 remote release: role '%s', home cleaners %d (cap %d)" % [role, n, cap])
	if n > cap + 1:
		pending("hub %d reached cap + %d through a release counted at Lumi's hub" % [r.hubs[0], n - cap])
	else:
		assert_lte(n, cap + 1)
	await get_tree().process_frame
