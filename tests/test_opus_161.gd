extends GutTest
## O161 · Race a paid extra slot with two Bays completing in the same tick.
##
## Boundary (distinct from O104, opus/O104-6762a034 f334b0f4, which raced three Bays alone):
## two Bay orders and a paid Bot Fabricator order reach their deadline in the SAME tick, and the
## Fabricator delivery, both Bay releases, an automatic fill and Continue are interleaved in every
## order. The Bay's paid overflow ("one paid overflow robot per Bay may go one over the crew
## limit", Lucas) must never be lost, doubled or charged twice, and the Fabricator's planet-cap
## refund (`_roll_out` -> `BotFabricator.refund_full_order`) must happen at most once.
##
## Real production objects: SphereGrid/SphereCrew (three hubs on a level-5 globe), SphereFleet
## (start_order / advance_orders / release_role / release_order / _roll_out), BotBay nodes,
## BotFabricator (tick, _pay_robot, refund_full_order, spawn_on_globe, dispatch_target).
## Fixture parts (as O104 and tests/test_crew_v6.gd): the slice world is a bare Node3D, Lumi a
## teleported Node3D, the Fabricator's count/spawn adapters are wired to the crew by hand (the
## same lambdas `_wire` builds on a globe), its planet cap is set directly, automation fills are
## crew.spawn within the cap, Continue is flags + crew through JSON.

const TYPES: Array[String] = ["scoopie", "haulbug", "multibot"]
const SEEDS: Array[int] = [161, 1610, 2718, 31337, 4242, 777, 9001, 65537, 8, 99]
const ROUNDS := 60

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
	r.fleet = SphereFleet.new()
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


## Deterministic minimum 1. The Fabricator's paid order and both Bays finish in one tick. The
## Fabricator delivers first into hub A's last cleaner slot, then A and B are released. A takes
## its one paid overflow, B its own. One more robot would fill the planet cap: nothing refunds.
func test_fabricator_takes_the_last_slot_in_the_same_tick_each_bay_keeps_its_overflow() -> void:
	var r := _rig(100)
	var cap := r.fleet.crew_cap()
	var w0 := [_cubes(), _parts()]
	_go(r, 1)
	assert_true(r.fleet.start_order(r.bays[1], "scoopie"), r.fleet.build_block_reason("scoopie"))
	_go(r, 2)
	assert_true(r.fleet.start_order(r.bays[2], "scoopie"))
	var quote: Dictionary = r.fleet.bay_orders()[r.bays[1].key].paid
	assert_almost_eq(w0[0] - _cubes(), 2.0 * float(quote.cubes), 0.01, "two Bay quotes charged once each")
	# Hub 1 one short of full, hub 2 full; the Fabricator pays for a Scoopie now.
	_fill(r, r.hubs[1], "clean", cap - 1)
	_fill(r, r.hubs[2], "clean", cap)
	r.fab.tick(0.01)
	var st := BotFabricator.state("verdance")
	assert_eq(st.cur, "scoopie", "the line paid for a robot")
	var fab_paid: Dictionary = st.paid.duplicate()
	# Route the delivery to hub 1 (the only yard with a free cleaner slot gets priority on Verdance
	# only with live work; force it so the race is exact).
	r.fab.spawn_fn = func(type_id: String, tier: int) -> bool:
		r.crew.spawn(type_id, tier, r.hubs[1], r.hubs[1], "", "clean")
		return true
	st.t = 1.0 - SphereFleet.ASSEMBLY_SECONDS / r.fab.build_seconds()
	var n0 := r.crew.units.size()
	# The same tick: Fabricator then the Bay clock.
	r.fab.tick(SphereFleet.ASSEMBLY_SECONDS)
	r.fleet.advance_orders(SphereFleet.ASSEMBLY_SECONDS)
	assert_eq(r.crew.units.size(), n0 + 1, "Fabricator delivered")
	assert_eq(int(_counts(r, r.hubs[1]).clean), cap, "hub 1 now full")
	for i: int in [1, 2]:
		assert_eq(float(r.fleet.bay_orders()[r.bays[i].key].left), 0.0, "Bay %d ready in the same tick" % i)
	for i: int in [2, 1]:
		_go(r, i)
		assert_eq(r.fleet.release_role(r.bays[i], "scoopie"), "clean", "Bay %d offers its overflow" % i)
		assert_true(r.fleet.release_order(r.bays[i], "scoopie"))
		assert_false(r.fleet.release_order(r.bays[i], "scoopie"), "second press")
		assert_eq(int(_counts(r, r.hubs[i]).clean), cap + 1, "Bay %d: one over the limit" % i)
	var spent_cubes := 2.0 * float(quote.cubes) + float(fab_paid.cubes)
	var spent_parts := 2.0 * float(quote.parts) + float(fab_paid.parts)
	assert_almost_eq(w0[0] - _cubes(), spent_cubes, 0.01, "wallet: two Bay quotes + one Fabricator receipt, nothing twice")
	assert_almost_eq(w0[1] - _parts(), spent_parts, 0.01)
	_drop(r)


## Deterministic minimum 2. The Fabricator holds a paid order one slot below its planet cap. Two
## Bays release in the same tick: the first fills the planet cap and must refund the Fabricator
## exactly once; the second still rolls out (Bay robots are not bound by the Fabricator cap), and
## neither the second release nor later line ticks refund or charge again.
func test_two_bay_releases_at_the_planet_cap_refund_the_fabricator_once() -> void:
	var r := _rig(0)
	var cap := r.fleet.crew_cap()
	var w0 := [_cubes(), _parts()]
	for i: int in [1, 2]:
		_go(r, i)
		assert_true(r.fleet.start_order(r.bays[i], "scoopie"))
	# Automation fills both yards during assembly (orders can only start with room).
	_fill(r, r.hubs[1], "clean", cap)
	_fill(r, r.hubs[2], "clean", cap)
	r.fab.cap = r.crew.units.size() + 2  # room for two
	var quote: Dictionary = r.fleet.bay_orders()[r.bays[1].key].paid
	r.fab.tick(0.01)
	var st := BotFabricator.state("verdance")
	assert_eq(st.cur, "scoopie")
	var fab_paid: Dictionary = st.paid.duplicate()
	var refunds := []
	var on_refund := func(t: String, p: Dictionary) -> void: refunds.append([t, p])
	EventBus.fabricator_order_refunded.connect(on_refund)
	r.fleet.advance_orders(SphereFleet.ASSEMBLY_SECONDS)
	r.fab.tick(1.0)  # still building, below the cap: nothing happens
	assert_eq(refunds.size(), 0)
	_go(r, 1)
	assert_true(r.fleet.release_order(r.bays[1], "scoopie"))
	assert_eq(refunds.size(), 0, "one slot left: the Fabricator keeps its order")
	_go(r, 2)
	assert_true(r.fleet.release_order(r.bays[2], "scoopie"))
	assert_eq(refunds.size(), 1, "the release that fills the planet cap refunds the Fabricator once")
	r.fab.tick(1.0)
	r.fab.tick(r.fab.build_seconds())
	EventBus.fabricator_order_refunded.disconnect(on_refund)
	assert_eq(refunds.size(), 1, "no second refund on later ticks")
	assert_eq(st.cur, "", "the line stays empty at the cap")
	for i: int in [1, 2]:
		assert_eq(int(_counts(r, r.hubs[i]).clean), cap + 1)
	assert_almost_eq(w0[0] - _cubes(), 2.0 * float(quote.cubes), 0.01, "net: only the two Bay robots are paid")
	assert_almost_eq(w0[1] - _parts(), 2.0 * float(quote.parts), 0.01)
	gut.p("O161 refund receipt %s, Bay quote %s" % [fab_paid, quote])
	_drop(r)


## Randomized same-tick races. Each round: both Bays and (often) the Fabricator are aligned to
## finish in one tick; then the ops [fab tick, release A, release B, fill A, fill B, Continue]
## run in a seeded random order within that tick. Independent ledgers for money and robots.
func _round_storm(seed_v: int) -> Dictionary:
	before_each()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var r := _rig(0)
	var cap := r.fleet.crew_cap()
	# Start near full so overflows and refunds both happen.
	for i: int in [1, 2]:
		_fill(r, r.hubs[i], "clean", rng.randi_range(cap - 2, cap))
		_fill(r, r.hubs[i], "haul", rng.randi_range(cap - 1, cap))
	r.fab.cap = r.crew.units.size() + rng.randi_range(2, 12)
	var st := BotFabricator.state("verdance")
	var s := {"bay_orders": 0, "released": 0, "overflow": 0, "refunded": 0, "fab_paid": 0, "fab_made": 0,
		"fab_refunds": 0, "fills": 0, "reloads": 0, "same_tick": 0, "violations": 0}
	var wallet := [_cubes(), _parts()]  # independent ledger: start minus every receipt kept
	var robots := [r.crew.units.size()]  # an Array: lambdas capture locals by value
	var fab_open := {}
	var on_paid := func(_t: String, p: Dictionary) -> void:
		s.fab_paid += 1
		fab_open.clear()
		fab_open.merge(p)
		wallet[0] -= float(p.get("cubes", 0.0))
		wallet[1] -= float(p.get("parts", 0.0))
	var on_ref := func(_t: String, p: Dictionary) -> void:
		s.fab_refunds += 1
		wallet[0] += float(p.get("cubes", 0.0))
		wallet[1] += float(p.get("parts", 0.0))
	var on_made := func(_t: String) -> void:
		s.fab_made += 1
		robots[0] += 1
	EventBus.fabricator_order_paid.connect(on_paid)
	EventBus.fabricator_order_refunded.connect(on_ref)
	r.fab.robot_made.connect(on_made)
	for round_i: int in ROUNDS:
		# Rides to the home yard reopen room at both Bay yards (crew.transfer, as crew_ride does).
		for i: int in [1, 2]:
			for role: String in ["clean", "haul"]:
				var keep := rng.randi_range(maxi(0, cap - 2), cap + 1)  # cap and above: leave the role (and any overflow) standing
				for u: Dictionary in r.crew.hub_robots(r.hubs[i]):
					if u.role == role and int(_counts(r, r.hubs[i]).get(role, 0)) > keep:
						r.crew.transfer(u, r.hubs[0])
		# The planet cap sits just above or at the fleet, so the release can fill it.
		r.fab.cap = r.crew.units.size() + rng.randi_range(0, 3)
		# Orders at both Bays in one frame.
		var rids := {}
		for i: int in [1, 2]:
			if r.fleet.bay_orders().has(r.bays[i].key):
				continue
			var rid: String = TYPES[rng.randi_range(0, TYPES.size() - 1)]
			_go(r, i)
			if r.fleet.start_order(r.bays[i], rid):
				var p: Dictionary = r.fleet.bay_orders()[r.bays[i].key].paid
				wallet[0] -= float(p.cubes)
				wallet[1] -= float(p.parts)
				s.bay_orders += 1
				rids[i] = rid
		# Let the line pay, then align its deadline to the Bays' (same tick).
		r.fab.tick(0.001)
		st = BotFabricator.state("verdance")  # Continue replaces the flags dictionary
		if st.get("cur", "") != "" and rng.randf() < 0.8:
			st.t = maxf(0.0, 1.0 - SphereFleet.ASSEMBLY_SECONDS / r.fab.build_seconds())
		# The shared tick: the Fabricator and the Bay clock in either order.
		if rng.randf() < 0.5:
			r.fab.tick(SphereFleet.ASSEMBLY_SECONDS)
			r.fleet.advance_orders(SphereFleet.ASSEMBLY_SECONDS)
		else:
			r.fleet.advance_orders(SphereFleet.ASSEMBLY_SECONDS)
			r.fab.tick(SphereFleet.ASSEMBLY_SECONDS)
		if rids.size() == 2:
			s.same_tick += 1
		var ops: Array = ["release1", "release2", "fill1", "fill2", "fab", "reload"]
		for k: int in range(ops.size() - 1, 0, -1):
			var j := rng.randi_range(0, k)
			var tmp: Variant = ops[k]
			ops[k] = ops[j]
			ops[j] = tmp
		for op: String in ops:
			match op:
				"release1", "release2":
					var i := int(op.right(1))
					var order: Dictionary = r.fleet.bay_orders().get(r.bays[i].key, {})
					if order.is_empty() or float(order.left) > 0.0:
						continue
					_go(r, i)
					var hub := r.hubs[i]
					var rid: String = order.type
					var want := _expect_release(r, hub, rid)
					var label := r.fleet.release_role(r.bays[i], rid) != ""
					var ex0 := _excess(r, hub)
					var n0 := r.crew.units.size()
					var c0 := _cubes()
					var p0 := _parts()
					var paid: Dictionary = order.paid.duplicate()
					var fab_refs0: int = s.fab_refunds
					assert_true(r.fleet.release_order(r.bays[i], rid))
					assert_false(r.fleet.release_order(r.bays[i], rid), "second press")
					var made := r.crew.units.size() - n0
					var fab_back := [0.0, 0.0]
					if s.fab_refunds > fab_refs0:
						fab_back = [float(fab_open.get("cubes", 0.0)), float(fab_open.get("parts", 0.0))]
					if made == 1:
						s.released += 1
						robots[0] += 1
						if ex0 == 0 and _excess(r, hub) == 1:
							s.overflow += 1
						if ex0 > 0 and _excess(r, hub) > ex0:
							s.violations += 1
							fail_test("seed %d round %d: a second overflow at hub %d" % [seed_v, round_i, hub])
						assert_almost_eq(_cubes() - c0, fab_back[0], 0.01, "release keeps the Bay money")
					else:
						s.refunded += 1
						wallet[0] += float(paid.cubes)
						wallet[1] += float(paid.parts)
						assert_almost_eq(_cubes() - c0, float(paid.cubes), 0.01, "exact refund")
						assert_almost_eq(_parts() - p0, float(paid.parts), 0.01)
					if (made == 1) != want or label != want:
						s.violations += 1
						fail_test("seed %d round %d Bay %d %s: label %s, made %d, spec %s, counts %s cap %d" % [seed_v, round_i, i, rid, label, made, want, _counts(r, hub), cap])
					assert_false(r.fleet.bay_orders().has(r.bays[i].key))
				"fill1", "fill2":
					if rng.randf() < 0.85:
						var i := int(op.right(1))
						var role: String = ["clean", "haul"][rng.randi_range(0, 1)]
						if int(_counts(r, r.hubs[i]).get(role, 0)) < cap:
							_fill(r, r.hubs[i], role, 1)
							robots[0] += 1
							s.fills += 1
				"fab":
					r.fab.tick(0.5)
				"reload":
					if rng.randf() < 0.3:
						_reload(r)
						s.reloads += 1
			if r.crew.units.size() != robots[0]:
				s.violations += 1
				fail_test("seed %d round %d after %s: robots %d, ledger %d" % [seed_v, round_i, op, r.crew.units.size(), robots[0]])
				robots[0] = r.crew.units.size()
		# Occasionally open room: a ride away (removal from the yard) or a level-up.
		if rng.randf() < 0.04 and int(GameState.world.hub_level) < 2:
			GameState.world["hub_level"] = int(GameState.world.hub_level) + 1
			cap = r.fleet.crew_cap()
		if absf(_cubes() - wallet[0]) > 0.01 or absf(_parts() - wallet[1]) > 0.01:
			s.violations += 1
			fail_test("seed %d round %d: wallet %.2f/%.2f vs ledger %.2f/%.2f" % [seed_v, round_i, _cubes(), _parts(), wallet[0], wallet[1]])
			wallet = [_cubes(), _parts()]
	EventBus.fabricator_order_paid.disconnect(on_paid)
	EventBus.fabricator_order_refunded.disconnect(on_ref)
	s["open_bay"] = r.fleet.bay_orders().size()
	st = BotFabricator.state("verdance")
	s["fab_open"] = 1 if st.get("cur", "") != "" else 0
	s["robots"] = r.crew.units.size()
	_drop(r)
	return s


func test_randomized_same_tick_races_keep_one_charge_one_robot() -> void:
	var total := {}
	for sd: int in SEEDS:
		var s := _round_storm(sd)
		gut.p("O161 seed %d: %s" % [sd, s])
		assert_eq(s.violations, 0, "seed %d" % sd)
		assert_eq(s.bay_orders, s.released + s.refunded + s.open_bay, "seed %d: Bay ledger" % sd)
		assert_eq(s.fab_paid, s.fab_made + s.fab_refunds + s.fab_open, "seed %d: Fabricator ledger" % sd)
		for k: String in s:
			total[k] = int(total.get(k, 0)) + int(s[k])
		after_each()
	gut.p("O161 total: %s" % total)
	assert_gt(int(total.overflow), 0, "reached the paid overflow")
	assert_gt(int(total.refunded), 0, "reached the Bay refund")
	assert_gt(int(total.fab_refunds), 0, "reached the Fabricator cap refund")
	assert_gt(int(total.fab_made), 0, "reached a same-tick Fabricator delivery")
	before_each()
	await get_tree().process_frame
