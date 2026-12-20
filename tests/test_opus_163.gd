extends GutTest
## O163 · Move a Bay between completion and release with a full crew.
##
## How a Bay moves on base 6762a034: `BotBay.place(xf)` from SliceOrbit._seat_builds when the start
## site's anchors settle (sp0.anchors_moved -> reseat_yard), and FarYard re-creating the far yard's
## BotBay node for the same key (new node, setup(world, key), reseat) when its models are rebuilt.
## The order book is keyed by Bay key (GameState.flags.bay_orders_<planet>), the overflow decision
## by the yard nearest the Bay's build point, the rollout pad by BotBay.of(world, key-of-that-yard).
##
## Fixture: the O104/O161 rig (bare world, teleported Lumi, three yards), a real Hub (visuals off).
## Every case starts from a READY order at a yard whose crew is full (the paid overflow case).

const TYPES: Array[String] = ["scoopie", "haulbug", "multibot"]
const SEEDS: Array[int] = [163, 1630, 2718, 31337, 4242, 777, 9001, 65537]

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


## Metres between a robot's spawn spot and a world point, along the ground.
func _gap_m(r: Rig, u: Dictionary, at: Vector3) -> float:
	return r.crew.unit_dir(u).angle_to(r.crew.surface.up_at(at)) * r.crew.surface.radius


func _ready_full(r: Rig, i: int, rid: String = "scoopie") -> Dictionary:
	var cap := r.fleet.crew_cap()
	_go(r, i)
	assert_true(r.fleet.start_order(r.bays[i], rid), r.fleet.build_block_reason(rid))
	var paid: Dictionary = r.fleet.bay_orders()[r.bays[i].key].paid.duplicate()
	_fill(r, r.hubs[i], Fleet.crew_of_type(rid), cap - int(_counts(r, r.hubs[i]).get(Fleet.crew_of_type(rid), 0)))
	r.fleet.advance_orders(60.0)
	return paid


func _bay_xf(r: Rig, i: int, offset: Vector3, yaw: float) -> Transform3D:
	var frame := SphereGrid.frame(_g.centers[r.hubs[i]])
	var b := frame * Basis(Vector3.UP, yaw)
	return Transform3D(b, r.crew.surface.ground(_g.centers[r.hubs[i]]) + frame * offset)


func _release_once(r: Rig, bay: BotBay, rid: String) -> int:
	var n0 := r.crew.units.size()
	var c0 := _cubes()
	assert_true(r.fleet.release_order(bay, rid))
	assert_false(r.fleet.release_order(bay, rid), "second press")
	assert_almost_eq(_cubes(), c0, 0.01, "release neither refunds nor charges")
	return r.crew.units.size() - n0


## 1. The start site's anchors settle after completion: place() moves the Bay a few metres and turns it.
func test_anchor_settle_move_keeps_the_order_and_rolls_out_at_the_new_pad() -> void:
	var r := _rig(100)
	var cap := r.fleet.crew_cap()
	var w0 := _cubes()
	var paid := _ready_full(r, 0)
	var old_pad := r.bays[0].build_point()
	r.bays[0].place(_bay_xf(r, 0, Vector3(11.5, 0.0, 4.0), 0.7))
	var new_pad := r.bays[0].build_point()
	gut.p("O163 move: pad moved %.2f m" % old_pad.distance_to(new_pad))
	assert_gt(old_pad.distance_to(new_pad), 2.0)
	_go(r, 0)
	r.lumi.global_position = r.bays[0].stand_point()
	assert_eq(r.fleet.release_role(r.bays[0], "scoopie"), "clean", "the yard's overflow")
	assert_eq(_release_once(r, r.bays[0], "scoopie"), 1)
	assert_eq(int(_counts(r, r.hubs[0]).clean), cap + 1)
	var u: Dictionary = r.crew.units[-1]
	var d_new := _gap_m(r, u, new_pad)
	var d_old := _gap_m(r, u, old_pad)
	gut.p("O163 move: robot %.2f m from the new pad, %.2f m from the old" % [d_new, d_old])
	assert_lt(d_new, 8.0, "rolls out of the moved Bay's apron")
	assert_lt(d_new, d_old)
	assert_almost_eq(w0 - _cubes(), float(paid.cubes), 0.01, "one charge")
	_drop(r)


## 2. A far yard rebuilds its models: the old Bay node is freed, a new one with the same key stands
## elsewhere in the yard. The order survives by key; the row of a screen bound to the old node is gone.
func test_far_yard_rebuild_new_node_same_key() -> void:
	var r := _rig(100)
	var cap := r.fleet.crew_cap()
	var paid := _ready_full(r, 1, "haulbug")
	var old := r.bays[1]
	var stale_at := Callable(old, "build_point")
	old.remove_from_group("bot_bay")
	old.free()
	assert_false(stale_at.is_valid(), "a screen built on the old node loses its Bay row")
	var bay := BotBay.new()
	r.yard.add_child(bay)
	bay.setup(r.yard, "1")
	bay.place(_bay_xf(r, 1, Vector3(-6.0, 0.0, 9.0), -1.1))
	r.bays[1] = bay
	r.lumi.global_position = bay.stand_point()
	assert_eq(r.fleet.bay_orders().size(), 1, "the order is still there")
	assert_eq(r.fleet.release_role(bay, "haulbug"), "haul")
	assert_eq(_release_once(r, bay, "haulbug"), 1)
	assert_eq(int(_counts(r, r.hubs[1]).haul), cap + 1)
	assert_lt(_gap_m(r, r.crew.units[-1], bay.build_point()), 8.0)
	assert_false(r.fleet.bay_orders().has("1"))
	gut.p("O163 rebuild: receipt %s kept once" % [paid])
	_drop(r)


## 3. Both nodes alive in the same frame (the old one queued for deletion, not yet freed): BotBay.of
## returns the first in the group. Pressing either node's row resolves the order exactly once.
func test_old_and_new_node_alive_together_resolve_once() -> void:
	var r := _rig(100)
	var cap := r.fleet.crew_cap()
	_ready_full(r, 2)
	var old := r.bays[2]
	var bay := BotBay.new()
	r.yard.add_child(bay)
	bay.setup(r.yard, "2")
	bay.place(_bay_xf(r, 2, Vector3(-7.0, 0.0, 10.0), 2.0))
	old.queue_free()
	assert_true(is_same(BotBay.of(r.yard, "2"), old), "the lookup still finds the old node this frame")
	r.lumi.global_position = bay.stand_point()
	var n0 := r.crew.units.size()
	assert_true(r.fleet.release_order(bay, "scoopie"))
	assert_false(r.fleet.release_order(old, "scoopie"), "the other node's row cannot release again")
	assert_false(r.fleet.release_order(bay, "scoopie"))
	assert_eq(r.crew.units.size(), n0 + 1)
	assert_eq(int(_counts(r, r.hubs[2]).clean), cap + 1)
	var u: Dictionary = r.crew.units[-1]
	gut.p("O163 twin nodes: robot %.2f m from the pressed Bay's pad, %.2f m from the old pad" % [_gap_m(r, u, bay.build_point()), _gap_m(r, u, old.build_point())])
	r.bays[2] = bay
	await get_tree().process_frame
	_drop(r)


## 4. Extreme fixture (not reachable by anchors settling): the Bay ends nearer another full yard.
## The decision follows the yard the Bay now stands in. Each yard still holds at most one overflow.
func test_bay_moved_into_another_full_yard() -> void:
	var r := _rig(100)
	var cap := r.fleet.crew_cap()
	_ready_full(r, 1)
	_ready_full(r, 2)  # yard 2 full, its own Bay ready too
	r.bays[1].place(_bay_xf(r, 2, Vector3(-9.0, 0.0, -6.0), 0.0))
	r.lumi.global_position = r.bays[1].stand_point()
	assert_eq(r.fleet.here_hub(), r.hubs[2])
	assert_eq(r.fleet.release_role(r.bays[1], "scoopie"), "clean", "first Bay in yard 2 takes yard 2's overflow")
	assert_eq(_release_once(r, r.bays[1], "scoopie"), 1)
	assert_eq(int(_counts(r, r.hubs[2]).clean), cap + 1)
	assert_eq(int(_counts(r, r.hubs[1]).clean), cap, "yard 1 unchanged")
	r.lumi.global_position = r.bays[2].stand_point()
	var c0 := _cubes()
	var paid: Dictionary = r.fleet.bay_orders()["2"].paid.duplicate()
	assert_eq(r.fleet.release_role(r.bays[2], "scoopie"), "", "yard 2's own Bay: overflow used, refund")
	assert_true(r.fleet.release_order(r.bays[2], "scoopie"))
	assert_almost_eq(_cubes() - c0, float(paid.cubes), 0.01, "exact refund")
	assert_eq(_excess(r, r.hubs[2]), 1)
	_drop(r)


## 5. Seeded: random moves (place, rebuild, twin nodes) between completion and release at full
## yards, random release order, Continue. Ledger: one robot or one refund per order.
func test_seeded_moves_between_completion_and_release() -> void:
	var tot := {"orders": 0, "released": 0, "refunded": 0, "moves": 0, "rebuilds": 0, "twins": 0, "reloads": 0, "far_spawns": 0}
	for sd: int in SEEDS:
		before_each()
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var r := _rig(100)
		var wallet := _cubes()
		for round_i: int in 25:
			var cap := r.fleet.crew_cap()
			# Reopen a slot per yard and role so orders can start.
			for i: int in 3:
				for role: String in ["clean", "haul"]:
					var keep := rng.randi_range(cap - 1, cap + 1)
					for u: Dictionary in r.crew.hub_robots(r.hubs[i]):
						if u.role == role and int(_counts(r, r.hubs[i]).get(role, 0)) > keep:
							r.crew.units.erase(u)  # a robot retired from this yard (fixture)
							r.crew.units = r.crew.units
			for k: int in r.crew.units.size():
				r.crew.units[k].slot = k
			var orders := {}
			for i: int in 3:
				var rid: String = TYPES[rng.randi_range(0, 2)]
				_go(r, i)
				if r.fleet.start_order(r.bays[i], rid):
					orders[i] = r.fleet.bay_orders()[r.bays[i].key].paid.duplicate()
					wallet -= float(orders[i].cubes)
					tot.orders += 1
					var role := Fleet.crew_of_type(rid)
					_fill(r, r.hubs[i], role, maxi(0, cap - int(_counts(r, r.hubs[i]).get(role, 0))))
			r.fleet.advance_orders(60.0)
			for i: int in 3:
				var kind := rng.randi_range(0, 3)
				var xf := _bay_xf(r, i, Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(4, 12)), rng.randf_range(-PI, PI))
				if kind == 1:
					r.bays[i].place(xf)
					tot.moves += 1
				elif kind >= 2:
					var old := r.bays[i]
					var bay := BotBay.new()
					r.yard.add_child(bay)
					bay.setup(r.yard, old.key)
					bay.place(xf)
					old.remove_from_group("bot_bay")
					if kind == 2:
						old.free()
						tot.rebuilds += 1
					else:
						old.queue_free()
						tot.twins += 1
					r.bays[i] = bay
			if rng.randf() < 0.3:
				_reload(r)
				tot.reloads += 1
			var keys := [0, 1, 2]
			keys.shuffle()
			for i: int in keys:
				var o: Dictionary = r.fleet.bay_orders().get(r.bays[i].key, {})
				if o.is_empty():
					continue
				r.lumi.global_position = r.bays[i].stand_point()
				var want := _expect_release(r, r.hubs[i], o.type)
				var n0 := r.crew.units.size()
				var c0 := _cubes()
				assert_true(r.fleet.release_order(r.bays[i], o.type))
				assert_false(r.fleet.release_order(r.bays[i], o.type))
				var made := r.crew.units.size() - n0
				assert_eq(made, 1 if want else 0, "seed %d round %d Bay %d" % [sd, round_i, i])
				if made == 1:
					tot.released += 1
					if _gap_m(r, r.crew.units[-1], r.bays[i].build_point()) > 8.0:
						tot.far_spawns += 1
				else:
					tot.refunded += 1
					wallet += float(o.paid.cubes)
					assert_almost_eq(_cubes() - c0, float(o.paid.cubes), 0.01)
			for h: int in r.hubs:
				assert_lte(_excess(r, h), 1)
			await get_tree().process_frame
		assert_almost_eq(_cubes(), wallet, 0.01, "seed %d wallet ledger" % sd)
		assert_eq(r.fleet.bay_orders().size(), 0, "every order resolved")
		_drop(r)
		after_each()
	gut.p("O163 seeded totals: %s" % tot)
	assert_eq(tot.orders, tot.released + tot.refunded)
	before_each()
