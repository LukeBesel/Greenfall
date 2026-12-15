extends GutTest
## [f035] Loaded return traffic against outgoing cleaners at both ramps of the Wend Bridge: real
## SphereBots, the crew's own routes and pull_path, the real river and bridge (the setup of
## tests/test_bellford_crew.gd). docs/fable/F035.md has the numbers.


var globe: OrbitPlanet
var town: Bellford
var crew: SphereCrew
var home: int
var target: int
var _flags: Dictionary
var _stats: Dictionary
var _money: Dictionary
var _income: Array[Vector2]
var _active: SphereCrew
var use_road: bool = false
var yard_flow: bool = false


func before_all() -> void:
	globe = OrbitPlanet.new()
	globe.shore_v = 5
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(4471, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	var p := globe.planet
	p.generate()
	home = p.hubs[0]
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, home, sea, 5)
	var geo := BellfordRiver.carve(p, home, sea, Array(p.hubs.slice(1)))
	globe.terrain = SphereTerrain.new(globe.grid, 4471)
	globe.terrain.set_cell_elevation(p.elevation, 14.0, sea)
	globe.surface = SphereSurface.new(globe.grid.radius_m)
	globe.surface.height_fn = globe.terrain.height
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.cells.state = p.state.duplicate()
	town = Bellford.new()
	town.so = SliceOrbit.new()
	town.so.globe = globe
	town.geo = geo
	town._split_banks()
	town.bridge = BellfordBridge.new()
	add_child(town.bridge)
	town.bridge.setup(globe, geo, true)
	var center := BellfordRiver.to_dir(geo, BellfordRiver.east_core(geo))
	var best := INF
	for c: int in town.east_cells:
		var d := center.angle_to(globe.grid.centers[c])
		if d < best and globe.grid.distance_m(c, home) > 348.0:
			best = d
			target = c


func after_all() -> void:
	town.bridge.free()
	town.so.free()
	town.free()
	globe.free()


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_money = GameState.currencies
	_income = GameState._income_log
	_active = SphereCrew.active
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	globe.cells.junk.fill(0.0)
	globe.cells.state[target] = 0
	globe.cells.junk[target] = 0.15
	town.shares = {"west": 0.25, "east": 0.0}
	_new_crew()


func _new_crew() -> void:
	crew = SphereCrew.new()
	crew.visuals = false
	add_child(crew)
	crew.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
	crew.hub_cell = home
	crew.depot_cell = home
	crew.hubs = PackedInt32Array([home, globe.planet.hubs[1]])
	crew.set_banks(5, town)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _money
	GameState._income_log = _income
	SphereCrew.active = _active
	crew.free()




func _bl(d: Vector3) -> Vector3:
	return town.bridge.to_local(d * globe.grid.radius_m)


func _ring(center: int, lo: float, hi: float, bank: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for c: int in globe.grid.cells_within(globe.grid.centers[center], hi):
		var m := globe.grid.distance_m(c, center)
		if m >= lo and bank.has(c) and globe.cells.state[c] != 5:
			out.append(c)
	return out


func _len(b: SphereBot) -> float:
	var m := b.dir.angle_to(b.goal)
	var at := b.goal
	for w: Vector3 in b.path:
		m += at.angle_to(w)
		at = w
	return m * globe.grid.radius_m


## SphereCrew._go, with the one line F035 proposes: the lane's whole road, not its two deck points.
func _go(u: Dictionary, cell_path: PackedInt32Array) -> void:
	if not use_road:
		crew._go(u, cell_path)
		return
	var x := crew.crossing
	var dirs: Array[Vector3] = []
	for i: int in range(1, cell_path.size()):
		if x.lanes.has(cell_path[i]) and x.lanes.has(cell_path[i - 1]):
			for ramp: Vector3 in x.road(cell_path[i]):
				dirs.append(ramp)
		dirs.append(globe.grid.centers[cell_path[i]])
	var b: SphereBot = u["bot"]
	var on: Dictionary = {}
	for c: int in cell_path:
		on[c] = true
	u["path_cells"] = on
	b.go_via(crew.pull_path(b.dir, dirs, on, str(u["role"])))


## SphereBot.step's own test for the stretch it drives straight at a ramp point without steering
## round anything.
func _blind(b: SphereBot) -> bool:
	var x := crew.crossing
	return (x.ramps.has(b.goal) or x.on_deck(b.goal)) and (b.dir.angle_to(b.goal) * globe.grid.radius_m < 8.0 or x.on_deck(b.dir))


## `n` robots each way, one every `gap_s` a side: `kinds[0]` eastbound, `kinds[1]` westbound.
## The crew's waypoint rule (pass within 4 m or after 3 s without progress, never a ramp point;
## arrive within 2.5 m) is applied here, since crew.tick() would also hand out new jobs.
func _run(n: int, gap_s: float, dt: float, seed_v: int, kinds: Array) -> Dictionary:
	GameState.flags[Bellford.FLAG_FIXED] = true
	crew.focus = town.bridge
	var x := crew.crossing
	var br := town.bridge
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var wpool := _ring(home, 0.0, 40.0, x.west) if yard_flow else _ring(x.west_end, 20.0, 70.0, x.west)
	var epool := _ring(x.east_end, 20.0, 150.0 if yard_flow else 70.0, x.east)
	var jobs: Array = []
	for i: int in n:
		for east: bool in [true, false]:
			var from: int = (wpool if east else epool)[rng.randi() % (wpool.size() if east else epool.size())]
			var to: int = (epool if east else wpool)[rng.randi() % (epool.size() if east else wpool.size())]
			jobs.append({"from": from, "to": to, "east": east, "kind": kinds[0] if east else kinds[1], "t0": i * gap_s + (0.0 if east else gap_s * 0.5), "u": null, "done": -1.0})
	var res := {"n": jobs.size(), "arrived": 0, "rail": 0, "river": 0, "blind_overlap": 0, "seeing_overlap": 0, "slow": 0.0}
	var t := 0.0
	var live := jobs.size()
	while live > 0 and t < 400.0:
		var act: Array = []
		for j: Dictionary in jobs:
			if float(j.done) >= 0.0:
				continue
			if j.u == null:
				if t < float(j.t0):
					continue
				var u: Dictionary = crew.spawn(str(j.kind), 0, int(j.from), home)
				if u["bot"] == null:
					crew._promote(u)
				_go(u, crew.route(int(j.from), int(j.to), "clean" if j.kind == "scoopie" else "haul"))
				j.u = u
				j["len"] = _len(u["bot"])
			var b: SphereBot = j.u["bot"]
			b.step(dt)
			if not b.path.is_empty():
				var wd: float = b.dir.angle_to(b.goal) * globe.grid.radius_m
				if wd < float(j.get("wp_best", INF)) - 0.3:
					j["wp_best"] = wd
					j["wp_t"] = 0.0
				else:
					j["wp_t"] = float(j.get("wp_t", 0.0)) + dt
				if not x.ramps.has(b.goal) and (wd < 4.0 or float(j["wp_t"]) > 3.0):
					b.goal = b.path.pop_front()
					j["wp_best"] = INF
					j["wp_t"] = 0.0
			elif b.distance_to_goal() < 2.5:
				b.goal = Vector3.ZERO
			if not b.has_goal():
				j.done = t - float(j.t0)
				res.arrived += 1
				res.slow = maxf(res.slow, float(j.done) / (float(j.len) / b.speed))
				live -= 1
				crew.swarm.remove(b)
				continue
			act.append(j)
			# The railings run the length of the deck on both edges and end at its ends.
			var l := _bl(b.dir)
			var rail_m := Vector2(l.x - clampf(l.x, 0.0, br.length), absf(l.z) - br.width * 0.5).length()
			if rail_m < b.body_radius and not j.has("railed"):
				j["railed"] = true
				res.rail += 1
			if l.x > br.water_a and l.x < br.water_b and absf(l.z) > br.width * 0.5 and absf(l.z) < br.width * 0.5 + 4.0:
				res.river += 1
		for a: int in act.size():
			for c: int in range(a + 1, act.size()):
				if act[a].east == act[c].east:
					continue
				var ba: SphereBot = act[a].u["bot"]
				var bc: SphereBot = act[c].u["bot"]
				var l := _bl(ba.dir)
				if l.x < -22.0 or l.x > br.length + 22.0 or absf(l.z) > 22.0:
					continue  # starts and ends of trips, and the open street: not the ramps
				if ba.dir.angle_to(bc.dir) * globe.grid.radius_m < ba.body_radius + bc.body_radius:
					res["blind_overlap" if _blind(ba) or _blind(bc) else "seeing_overlap"] += 1
		t += dt
	return res


func _streams(road_on: bool, seeds: Array) -> Dictionary:
	use_road = road_on
	var tot := {}
	for flow: bool in [false, true]:
		yard_flow = flow
		for sd: int in seeds:
			for kinds: Array in [["scoopie", "haulbug"], ["haulbug", "haulbug"]]:
				var r := _run(8, 3.0, 1.0 / 30.0, sd, kinds)
				for k: String in r:
					tot[k] = maxf(float(tot.get(k, 0.0)), float(r[k])) if k == "slow" else float(tot.get(k, 0.0)) + float(r[k])
				crew.free()
				_new_crew()
	return tot


func test_the_two_deck_points_of_each_lane_are_as_they_were() -> void:
	var x := crew.crossing
	for k: int in [x.east_end, x.west_end]:
		var lane: Array = x.lanes[k]
		assert_eq(lane.size(), 2, "code that reads lanes[cell][1] as the way off the deck still does")
		var sign := 1.0 if k == x.east_end else -1.0
		for p: Vector3 in lane:
			assert_almost_eq(_bl(p).z, sign * 1.1, 0.01)
		var road: Array = x.road(k)
		assert_eq(road.size(), 4)
		assert_eq(road[1], lane[0])
		assert_eq(road[2], lane[1])
	assert_eq(x.road(home), [], "a cell that is not a bridge end has no road")


func test_gates_and_run_outs_sit_on_dry_ground_on_the_robots_own_side() -> void:
	var x := crew.crossing
	var br := town.bridge
	for k: int in [x.east_end, x.west_end]:
		var road: Array = x.road(k)
		var east := k == x.east_end
		var gate := _bl(road[0])
		var out := _bl(road[3])
		var sign := 1.0 if east else -1.0
		assert_gt(gate.z * sign, 1.1, "the gate is out to the right of its lane")
		assert_gt(out.z * sign, 0.5, "the run-out stays in its lane")
		assert_true(gate.x < -8.0 if east else gate.x > br.length + 8.0, "the gate is farther back than the 8 m a robot drives without looking")
		assert_true(out.x > br.length + 3.0 if east else out.x < -3.0, "the run-out ends past the railing")
		for p: Vector3 in [road[0], road[3]]:
			assert_true(x.ramps.has(p), "reached exactly, never skipped or passed at a distance")
			assert_false(x.on_deck(p))
			assert_ne(globe.cells.state[globe.grid.cell_at(p)], 5, "not in the river")
		# The opposite lane's run-out ends before this gate begins, and a body's width to the side.
		var other := _bl(x.road(x.west_end if east else x.east_end)[3])
		assert_gt(absf(gate.x - other.x), 3.0)
		assert_gt(absf(gate.z - other.z), 2.0 * 0.65 + 1.0, "two Scrap Cutters pass")


func test_opposing_streams_keep_off_the_railings_and_out_of_each_other() -> void:
	var now := _streams(false, [35, 36])
	var road := _streams(true, [35, 36])
	gut.p("deck points only: %s" % now)
	gut.p("gate and run-out: %s" % road)
	assert_eq(int(now.arrived), int(now.n))
	assert_eq(int(road.arrived), int(road.n), "every robot gets across")
	assert_gt(int(now.rail), 0, "today a robot coming along the bank cuts the end of the railing")
	assert_eq(int(road.rail), 0, "with a gate and a run-out none does")
	assert_eq(int(road.river), 0)
	assert_lt(float(road.blind_overlap), float(now.blind_overlap) * 0.4, "bodies overlap far less where one robot cannot steer")
	assert_lt(float(road.slow), 1.08, "and nobody is held up: the worst trip takes under 8% longer than its path at full speed")
