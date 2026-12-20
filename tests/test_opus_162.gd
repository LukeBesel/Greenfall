extends GutTest
## O162 · Upgrade the crew limit while an over-cap order awaits release; audit reservations.
##
## Prior: opus/O104-6762a034 (f334b0f4) showed one level-up absorbs a standing overflow (direct
## GameState.world.hub_level write). New boundary here: the real Hub.upgrade() (pays, raises
## world.hub.level) lands while a paid Bay order is READY and over the limit (label Release-as-
## overflow, or Refund), with the Bay row quoted before the upgrade, Continue in between, and a
## seeded storm of upgrades among fills, rides and releases. "Reservations": a Bay order holds no
## crew slot (no reservation state exists besides GameState.flags.bay_orders_<planet>); the audit
## checks the order book is untouched by the upgrade and every outcome matches an independent spec.
##
## Fixture: as tests/test_opus_161.gd (O104 rig), plus a real Hub node (visuals off) as world.hub.

const CrewRide := preload("res://robots/sphere/crew_ride.gd")
const TYPES: Array[String] = ["scoopie", "haulbug", "multibot"]
const SEEDS: Array[int] = [162, 1620, 2718, 31337, 4242, 777, 9001, 65537, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]
const STEPS := 200

var _g: SphereGrid
var _t: SphereTerrain


class RolloutYard extends Node3D:
	var launching := false
	var fleet: SphereFleet
	var _ruin_bits := {}
	var hub: Hub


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


func _row(r: Rig, i: int, rid: String) -> Dictionary:
	var item := {"table": [], "price": {}, "reason": "", "requires": "", "desc": "", "state": "", "tag": "", "action": ""}
	BenchBots._assembly_row(item, r.fleet, r.bays[i], rid)
	return item


func _upgrade(r: Rig) -> Dictionary:
	var cost: Dictionary = r.yard.hub.level_def(r.yard.hub.level + 1).get("cost", {})
	var c0 := _cubes()
	var p0 := _parts()
	var book := JSON.stringify(r.fleet.bay_orders())
	assert_true(r.yard.hub.upgrade(), "real Hub.upgrade")
	assert_almost_eq(c0 - _cubes(), float(cost.get("cubes", 0)), 0.01, "upgrade charges its own price only")
	assert_almost_eq(p0 - _parts(), float(cost.get("parts", 0)), 0.01)
	assert_eq(JSON.stringify(r.fleet.bay_orders()), book, "the upgrade leaves the order book untouched")
	return cost


## Case a: the yard filled during assembly, so the ready order would be the Bay's one overflow.
## The upgrade lands before release: the robot takes a normal slot and the overflow stays unused.
func test_upgrade_while_ready_overflow_turns_into_a_normal_slot() -> void:
	var r := _rig(100)
	var cap := r.fleet.crew_cap()
	_go(r, 1)
	var w0 := [_cubes(), _parts()]
	assert_true(r.fleet.start_order(r.bays[1], "scoopie"))
	var paid: Dictionary = r.fleet.bay_orders()[r.bays[1].key].paid.duplicate()
	_fill(r, r.hubs[1], "clean", cap)
	r.fleet.advance_orders(60.0)
	assert_string_contains(str(_row(r, 1, "scoopie").action), "Release")
	assert_eq(r.fleet.join_crew("scoopie"), "", "before: no normal slot, the overflow would be used")
	var cost := _upgrade(r)
	var cap2 := r.fleet.crew_cap()
	assert_gt(cap2, cap)
	assert_eq(r.fleet.join_crew("scoopie"), "clean", "after: a normal slot")
	assert_true(r.fleet.release_order(r.bays[1], "scoopie"))
	assert_false(r.fleet.release_order(r.bays[1], "scoopie"))
	assert_eq(int(_counts(r, r.hubs[1]).clean), cap + 1)
	assert_eq(_excess(r, r.hubs[1]), 0, "no one over the new limit: the overflow is still free")
	assert_almost_eq(w0[0] - _cubes(), float(paid.cubes) + float(cost.get("cubes", 0)), 0.01, "one Bay charge + the upgrade")
	assert_almost_eq(w0[1] - _parts(), float(paid.parts) + float(cost.get("parts", 0)), 0.01)
	# The overflow is still available: fill to the new limit during the next order.
	assert_true(r.fleet.start_order(r.bays[1], "scoopie"))
	_fill(r, r.hubs[1], "clean", cap2 - int(_counts(r, r.hubs[1]).clean))
	r.fleet.advance_orders(60.0)
	assert_true(r.fleet.release_order(r.bays[1], "scoopie"))
	assert_eq(int(_counts(r, r.hubs[1]).clean), cap2 + 1, "a second paid overflow over the life of this Bay")
	_drop(r)


## Case b: the overflow is already standing (another role at cap + 1) and the ready order's own
## role filled, so the row says Refund. The upgrade lands: the stale Refund row press builds the
## robot (paid once, no refund); a fresh row says Release.
func test_upgrade_turns_a_pending_refund_into_a_release() -> void:
	var r := _rig(100)
	var cap := r.fleet.crew_cap()
	_go(r, 2)
	assert_true(r.fleet.start_order(r.bays[2], "haulbug"))
	var paid: Dictionary = r.fleet.bay_orders()[r.bays[2].key].paid.duplicate()
	_fill(r, r.hubs[2], "clean", cap + 1)  # the yard's overflow (an older Bay robot)
	_fill(r, r.hubs[2], "haul", cap)
	r.fleet.advance_orders(60.0)
	var stale := _row(r, 2, "haulbug")
	assert_string_contains(str(stale.action), "Refund", "before: Crew full, Refund order")
	_upgrade(r)
	assert_string_contains(str(_row(r, 2, "haulbug").action), "Release", "a fresh row after the upgrade")
	var c0 := _cubes()
	var n0 := r.crew.units.size()
	assert_true(stale.act.call(), "the row quoted before the upgrade is pressed")
	assert_eq(r.crew.units.size(), n0 + 1, "the robot rolls out")
	assert_almost_eq(_cubes(), c0, 0.01, "no refund and no second charge")
	assert_eq(_excess(r, r.hubs[2]), 0)
	gut.p("O162 case b: receipt %s kept, haul %d / cap %d" % [paid, int(_counts(r, r.hubs[2]).haul), r.fleet.crew_cap()])
	_drop(r)


## Upgrade, then Continue before the release: the new limit is the saved one (hub_level in
## GameState.world, a new Hub reads it), the ready order comes back once and releases normally.
func test_upgrade_then_continue_before_release() -> void:
	var r := _rig(100)
	var cap := r.fleet.crew_cap()
	_go(r, 1)
	assert_true(r.fleet.start_order(r.bays[1], "multibot"))
	for role: String in ["clean", "haul"]:
		_fill(r, r.hubs[1], role, cap)
	r.fleet.advance_orders(60.0)
	_upgrade(r)
	var lvl: int = r.yard.hub.level
	GameState.world = JSON.parse_string(JSON.stringify(GameState.world))
	_reload(r)
	r.yard.hub.queue_free()
	var hub := Hub.new()
	hub.visuals = false
	r.yard.add_child(hub)
	r.yard.hub = hub
	assert_eq(hub.level, lvl, "Continue restores the upgraded level")
	assert_eq(r.fleet.crew_cap(), Fleet.crew_cap_at(lvl))
	assert_eq(r.fleet.bay_orders().size(), 1, "the ready order comes back once")
	var c0 := _cubes()
	assert_eq(r.fleet.release_role(r.bays[1], "multibot"), "clean", "a Multibot takes the first job with room")
	assert_true(r.fleet.release_order(r.bays[1], "multibot"))
	assert_eq(_excess(r, r.hubs[1]), 0)
	assert_almost_eq(_cubes(), c0, 0.01)
	_drop(r)


## Seeded storm: upgrades (real, paid) among orders, fills, rides, releases and Continue.
func _storm(seed_v: int) -> Dictionary:
	before_each()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var r := _rig(100000)
	var s := {"orders": 0, "released": 0, "refunded": 0, "overflow": 0, "upgrades": 0, "upgrade_ready": 0,
		"flipped_to_release": 0, "absorbed": 0, "fills": 0, "rides": 0, "reloads": 0, "violations": 0,
		"bay_lifetime_overflows_max": 0}
	var wallet := [_cubes(), _parts()]
	var robots := r.crew.units.size()
	var lifetime := {}
	for step: int in STEPS:
		var op := rng.randi_range(0, 9)
		var i := rng.randi_range(0, 2)
		var hub := r.hubs[i]
		match op:
			0, 1:
				_go(r, i)
				var rid: String = TYPES[rng.randi_range(0, TYPES.size() - 1)]
				if r.fleet.start_order(r.bays[i], rid):
					var p: Dictionary = r.fleet.bay_orders()[r.bays[i].key].paid
					wallet[0] -= float(p.cubes)
					wallet[1] -= float(p.parts)
					s.orders += 1
			2:
				r.fleet.advance_orders(60.0 if rng.randf() < 0.6 else rng.randf_range(0.0, 40.0))
			3, 4:
				var role: String = ["clean", "haul"][rng.randi_range(0, 1)]
				var k := rng.randi_range(1, 6)
				for n: int in k:
					if int(_counts(r, hub).get(role, 0)) < r.fleet.crew_cap():
						_fill(r, hub, role, 1)
						robots += 1
						s.fills += 1
			5:
				var team := r.crew.hub_robots(hub)
				if not team.is_empty():
					var u: Dictionary = team[rng.randi_range(0, team.size() - 1)]
					var to := r.hubs[(i + rng.randi_range(1, 2)) % 3]
					if CrewRide._room(r.fleet, to, str(u.role)):
						r.crew.transfer(u, to)
						s.rides += 1
			6:
				if r.yard.hub.level < 5 and rng.randf() < 0.35:
					var ready_over := {}
					for b: int in 3:
						var o: Dictionary = r.fleet.bay_orders().get(r.bays[b].key, {})
						if not o.is_empty() and float(o.left) == 0.0:
							ready_over[b] = _no_room(r, b, o.type)
					var ex := {}
					for h: int in r.hubs:
						ex[h] = _excess(r, h)
					var cost := _upgrade(r)
					wallet[0] -= float(cost.get("cubes", 0))
					wallet[1] -= float(cost.get("parts", 0))
					s.upgrades += 1
					for b: int in ready_over:
						s.upgrade_ready += 1
						if ready_over[b] and not _no_room(r, b, r.fleet.bay_orders()[r.bays[b].key].type):
							s.flipped_to_release += 1
					for h: int in r.hubs:
						if ex[h] > 0 and _excess(r, h) == 0:
							s.absorbed += 1
			7, 8:
				var o: Dictionary = r.fleet.bay_orders().get(r.bays[i].key, {})
				if o.is_empty() or float(o.left) > 0.0:
					continue
				_go(r, i)
				var rid: String = o.type
				var want := _expect_release(r, hub, rid)
				var ex0 := _excess(r, hub)
				var n0 := r.crew.units.size()
				var paid: Dictionary = o.paid.duplicate()
				var c0 := _cubes()
				assert_true(r.fleet.release_order(r.bays[i], rid))
				assert_false(r.fleet.release_order(r.bays[i], rid))
				var made := r.crew.units.size() - n0
				if made != (1 if want else 0):
					s.violations += 1
					fail_test("seed %d step %d: Bay %d %s made %d, spec %s, counts %s cap %d" % [seed_v, step, i, rid, made, want, _counts(r, hub), r.fleet.crew_cap()])
				if made == 1:
					robots += 1
					s.released += 1
					if _excess(r, hub) > ex0:
						s.overflow += 1
						lifetime[i] = int(lifetime.get(i, 0)) + 1
				else:
					s.refunded += 1
					wallet[0] += float(paid.cubes)
					wallet[1] += float(paid.parts)
					assert_almost_eq(_cubes() - c0, float(paid.cubes), 0.01)
			9:
				if rng.randf() < 0.5:
					_reload(r)
					GameState.world = JSON.parse_string(JSON.stringify(GameState.world))
					s.reloads += 1
		for h: int in r.hubs:
			if _excess(r, h) > 1:
				s.violations += 1
				fail_test("seed %d step %d: hub %d is %d over" % [seed_v, step, h, _excess(r, h)])
		if r.crew.units.size() != robots:
			s.violations += 1
			fail_test("seed %d step %d: robots %d vs ledger %d" % [seed_v, step, r.crew.units.size(), robots])
			robots = r.crew.units.size()
		if absf(_cubes() - wallet[0]) > 0.01 or absf(_parts() - wallet[1]) > 0.01:
			s.violations += 1
			fail_test("seed %d step %d: wallet off" % [seed_v, step])
			wallet = [_cubes(), _parts()]
	for b: int in lifetime:
		s.bay_lifetime_overflows_max = maxi(int(s.bay_lifetime_overflows_max), int(lifetime[b]))
	s["open"] = r.fleet.bay_orders().size()
	_drop(r)
	return s


func _no_room(r: Rig, b: int, rid: String) -> bool:
	var cap := r.fleet.crew_cap()
	var c := _counts(r, r.hubs[b])
	var jobs: Array = [Fleet.crew_of_type(rid)]
	if rid == "multibot":
		jobs = Fleet.AUTO_JOBS if AutoGrow.on() else Fleet.MULTI_JOBS
	for j: String in jobs:
		if int(c.get(j, 0)) < cap:
			return false
	return true


func test_seeded_upgrade_storm() -> void:
	var total := {}
	for sd: int in SEEDS:
		var s := _storm(sd)
		gut.p("O162 seed %d: %s" % [sd, s])
		assert_eq(s.violations, 0, "seed %d" % sd)
		assert_eq(s.orders, s.released + s.refunded + s.open, "seed %d: every paid order is one robot, one refund or open" % sd)
		for k: String in s:
			if k == "bay_lifetime_overflows_max":
				total[k] = maxi(int(total.get(k, 0)), int(s[k]))
			else:
				total[k] = int(total.get(k, 0)) + int(s[k])
		after_each()
	gut.p("O162 total: %s" % total)
	assert_gt(int(total.flipped_to_release), 0, "an upgrade landed on a ready over-cap order")
	assert_gt(int(total.overflow), 0)
	before_each()
	await get_tree().process_frame
