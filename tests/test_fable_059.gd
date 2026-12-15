extends GutTest
## [F059] Swarm assignment (systems/fable/f059/swarm_assign.gd) on a real new game's Bellford:
## painted patches of the West Bank that take in river hexes with floating junk, worked by real
## robot types (their roles and top speeds from the game's data) through a real SphereCrew's
## wants(), against nearest-first dispatch on the same seeds.

const SwarmAssign := preload("res://systems/fable/f059/swarm_assign.gd")
const Sim := preload("res://tools/fable/f059/dispatch_sim.gd")

var _globe: OrbitPlanet
var _town: Bellford
var _crew: SphereCrew
var _home: int
var _wants: Callable
var _assign: SwarmAssign
var _active: SphereCrew


func before_all() -> void:
	var spec: Dictionary = GlobeSpec.of("verdance")
	_globe = OrbitPlanet.new()
	_globe.shore_v = JourneyGround.VERSION
	_globe.bellford_v = BellfordRiver.VERSION
	add_child(_globe)
	_town = Bellford.new()
	_globe.build(int(spec.get("seed", 4471)), spec, -1, {}, {}, PackedInt32Array(), func(p: OrbitPlanet) -> void:
		_home = int(p.sites[0]["cell"])
		_town.so = SliceOrbit.new()
		_town.so.globe = p
		_town.geo = p.bellford
		_town._split_banks())
	_active = SphereCrew.active
	_crew = SphereCrew.new()
	_crew.visuals = false
	_crew.max_near = 0
	add_child(_crew)
	_crew.setup(_globe.grid, _globe.cells, null, SphereSurface.new(_globe.grid.radius_m))
	_wants = func(role: String, c: int) -> bool: return _crew.wants(role, c)  # the game's own rule
	_assign = SwarmAssign.new(_globe.grid)


func after_all() -> void:
	SphereCrew.active = _active
	_crew.free()
	_town.so.free()
	_town.free()
	_globe.queue_free()


## A connected patch of `size` hexes grown from a West Bank hex, river hexes included.
func _patch(rng: RandomNumberGenerator, size: int) -> PackedInt32Array:
	var start: int = _town.west_cells[rng.randi_range(0, _town.west_cells.size() - 1)]
	return _globe.grid.cells_around(start, 12).slice(0, size)


func _worker(id: String, type: String, at: Vector3) -> Dictionary:
	return {"id": id, "dir": at, "role": SphereRobotKinds.role_of(type), "speed": SphereRobotKinds.top_speed(type), "type": type}


## A mixed crew: Scoopies and a Multibot (clean) and Skimmers (lake and river junk). `spread`:
## standing about the patch instead of parked together at the yard.
func _team(rng: RandomNumberGenerator, patch: PackedInt32Array, spread: bool) -> Array:
	var types: Array[String] = ["scoopie", "scoopie", "scoopie", "scoopie", "multibot", "skimmer", "skimmer"]
	var out: Array = []
	for i: int in types.size():
		var at: Vector3 = _globe.grid.centers[_home]
		if spread:
			var near: PackedInt32Array = _globe.grid.cells_around(patch[0], 20)
			at = _globe.grid.centers[near[rng.randi_range(0, near.size() - 1)]]
		else:
			at = (at + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.002).normalized()
		out.append(_worker("unit:%d" % i, types[i], at))
	return out


func _connected(part: PackedInt32Array) -> bool:
	var inside: Dictionary = {}
	for c: int in part:
		inside[c] = false
	var q: Array[int] = [part[0]]
	inside[part[0]] = true
	var n: int = 1
	while not q.is_empty():
		for nb: int in _globe.grid.neighbors(q.pop_back()):
			if inside.get(nb, true) == false:
				inside[nb] = true
				n += 1
				q.append(nb)
	return n == part.size()


func test_the_games_data_gives_a_mixed_crew() -> void:
	assert_eq(SphereRobotKinds.role_of("scoopie"), "clean")
	assert_eq(SphereRobotKinds.role_of("skimmer"), "skim")
	assert_eq(SphereRobotKinds.role_of("multibot"), "clean")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5900
	var land: int = 0
	var water: int = 0
	for _n: int in 20:
		for c: int in _patch(rng, 150):
			if _wants.call("clean", c):
				land += 1
			if _wants.call("skim", c):
				water += 1
	print("[f059] 20 real patches of 150 hexes: %d hexes of cleaner work, %d of skimmer work" % [land, water])
	assert_gt(land, 1000)
	assert_gt(water, 50, "the patches take in river hexes with floating junk")


func test_no_two_workers_share_a_hex_and_every_share_is_one_fair_piece() -> void:
	var rng := RandomNumberGenerator.new()
	var plans: int = 0
	var uneven: int = 0
	for seed_value: int in 30:
		rng.seed = 5910 + seed_value
		var patch: PackedInt32Array = _patch(rng, rng.randi_range(40, 200))
		var team: Array = _team(rng, patch, seed_value % 2 == 1)
		var plan: Dictionary = _assign.assign(patch, team, team.size(), _wants)
		plans += 1
		var targets: Dictionary = {}
		var owned: Dictionary = {}
		var sizes: Dictionary = {}
		for o: Dictionary in plan["orders"]:
			var share: PackedInt32Array = o["share"]
			if targets.has(o["target"]) or not share.has(o["target"]):
				fail_test("seed %d: target %d is shared or outside its share" % [seed_value, o["target"]])
				return
			targets[o["target"]] = true
			if not _wants.call(o["role"], o["target"]):
				fail_test("seed %d: %s was sent to a hex with no work for a %s" % [seed_value, o["id"], o["role"]])
				return
			for c: int in share:
				if owned.has(c) or not patch.has(c) or not _wants.call(o["role"], c):
					fail_test("seed %d: hex %d is in two shares, off the patch or not this role's work" % [seed_value, c])
					return
				owned[c] = true
			if not sizes.has(o["role"]):
				sizes[o["role"]] = []
			(sizes[o["role"]] as Array).append(share.size())
			if not _connected(share):
				uneven += 1  # an island of work joined to the nearest share: allowed, counted
		for c: int in patch:
			var has_work: bool = _wants.call("clean", c) or _wants.call("skim", c)
			var served: bool = owned.has(c)
			var unserved: Dictionary = plan["unserved"]
			if has_work and not served and unserved.is_empty():
				fail_test("seed %d: hex %d has work and is in no share (clean %s skim %s state %d) plan split %s" % [seed_value, c, _wants.call("clean", c), _wants.call("skim", c), _globe.cells.state[c], plan["split"]])
				return
	print("[f059] %d real plans: every target unique, every share inside the patch and its role's work; %d shares took in an island of work" % [plans, uneven])
	assert_eq(plans, 30)


func test_the_answer_does_not_depend_on_list_order_and_is_the_lowest_total() -> void:
	var rng := RandomNumberGenerator.new()
	for seed_value: int in 12:
		rng.seed = 5950 + seed_value
		var patch: PackedInt32Array = _patch(rng, 90)
		var team: Array = _team(rng, patch, true)
		var want: String = str(_assign.assign(patch, team, 5, _wants))
		var mixed: Array = Array(patch)
		mixed.shuffle()
		team.shuffle()
		mixed.append(mixed[0])  # a repeat
		assert_eq(str(_assign.assign(PackedInt32Array(mixed), team, 5, _wants)), want, "seed %d" % seed_value)
	# The exact assignment against every way of pairing 6 workers with 6 shares.
	for seed_value: int in 40:
		rng.seed = 5990 + seed_value
		var cost: Array = []
		for i: int in 6:
			var row: Array = []
			for j: int in 6 + seed_value % 3:
				row.append(float(rng.randi_range(1, 40)))
			cost.append(row)
		var cols: PackedInt32Array = SwarmAssign.lowest_total(cost)
		var got: float = 0.0
		var used: Dictionary = {}
		for i: int in 6:
			got += float(cost[i][cols[i]])
			used[cols[i]] = true
		assert_eq(used.size(), 6, "six different workers")
		assert_eq(got, _best_total(cost, 0, {}), "seed %d: the lowest total there is" % seed_value)


func _best_total(cost: Array, row: int, used: Dictionary) -> float:
	if row == cost.size():
		return 0.0
	var best: float = INF
	for j: int in (cost[row] as Array).size():
		if used.has(j):
			continue
		used[j] = true
		best = minf(best, float(cost[row][j]) + _best_total(cost, row + 1, used))
		used.erase(j)
	return best


func test_capabilities_and_requests_are_respected() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5977
	var patch: PackedInt32Array = _patch(rng, 120)
	var team: Array = _team(rng, patch, true)
	var all: Dictionary = _assign.assign(patch, team, 7, _wants)
	for o: Dictionary in all["orders"]:
		for c: int in o["share"]:
			assert_eq(_globe.cells.state[c] == 5, o["role"] == "skim", "skimmers on water, cleaners on land") if c == o["target"] else null
	var three: Dictionary = _assign.assign(patch, team, 3, _wants)
	assert_eq((three["orders"] as Array).size(), 3, "three asked, three sent")
	assert_eq((three["idle"] as Array).size(), 4)
	assert_eq((_assign.assign(patch, team, 0, _wants)["orders"] as Array).size(), 0)
	assert_eq((_assign.assign(patch, team, 50, _wants)["orders"] as Array).size() <= 7, true, "never more than there are")
	assert_eq((_assign.assign(PackedInt32Array(), team, 5, _wants)["orders"] as Array).size(), 0)
	# Land only: the skimmers stay home and are not counted as sent.
	var land := PackedInt32Array()
	for c: int in patch:
		if _globe.cells.state[c] != 5:
			land.append(c)
	var dry: Dictionary = _assign.assign(land, team, 7, _wants)
	assert_eq(dry["split"].get("skim", 0), 0)
	assert_eq((dry["orders"] as Array).size(), 5)
	# A worker that cannot get there (the far bank before the bridge) is never sent.
	var cut := func(w: Dictionary, c: int) -> float:
		return INF if str(w["id"]) in ["unit:0", "unit:1"] else _globe.grid.great_circle_m(w["dir"], _globe.grid.centers[c])
	var plan: Dictionary = _assign.assign(land, team, 5, _wants, cut)
	for o: Dictionary in plan["orders"]:
		assert_false(str(o["id"]) in ["unit:0", "unit:1"])
	assert_eq((plan["orders"] as Array).size(), 3, "the three cleaners that can reach it")
	var covered: int = 0
	for o: Dictionary in plan["orders"]:
		covered += (o["share"] as PackedInt32Array).size()
	assert_eq(covered, land.size(), "and those three share all of it")
	var nobody := func(_w: Dictionary, _c: int) -> float: return INF
	var none: Dictionary = _assign.assign(land, team, 5, _wants, nobody)
	assert_eq((none["orders"] as Array).size(), 0)
	assert_eq(int(none["unserved"].get("clean", 0)), land.size(), "work nobody can reach is reported, not dropped")


func test_against_nearest_first_on_the_same_seeds() -> void:
	var rng := RandomNumberGenerator.new()
	var sum: Dictionary = {}
	for policy: String in ["nearest", "claim", "shares"]:
		sum[policy] = {"finish_s": 0.0, "travel_m": 0.0, "duplicates": 0, "wasted_trips": 0, "first_wave_s": 0.0}
	var runs: int = 0
	for seed_value: int in 24:
		rng.seed = 6000 + seed_value
		var patch: PackedInt32Array = _patch(rng, rng.randi_range(60, 180))
		var team: Array = _team(rng, patch, seed_value % 2 == 1)
		runs += 1
		for policy: String in ["nearest", "claim", "shares"]:
			var r: Dictionary = Sim.run(policy, _globe.grid, patch, team, _wants)
			if int(r["left"]) != 0:
				fail_test("seed %d %s: %d hexes never done" % [seed_value, policy, r["left"]])
				return
			for key: String in sum[policy]:
				sum[policy][key] += r[key]
	for policy: String in ["nearest", "claim", "shares"]:
		var s: Dictionary = sum[policy]
		print("[f059] %-7s over %d real patches: duplicate targets %4d, wasted trips %4d, travel %6.0f m, all done after %5.0f s on average, first wave arrives within %4.0f s" % [
			policy, runs, s["duplicates"], s["wasted_trips"], s["travel_m"], float(s["finish_s"]) / runs, float(s["first_wave_s"]) / runs])
	assert_gt(int(sum["nearest"]["duplicates"]), 0, "nearest-first on its own does double up")
	assert_eq(int(sum["shares"]["duplicates"]) + int(sum["shares"]["wasted_trips"]), 0)
	assert_lt(float(sum["shares"]["travel_m"]), float(sum["nearest"]["travel_m"]), "less travel than nearest-first")
	assert_lt(float(sum["shares"]["finish_s"]), float(sum["nearest"]["finish_s"]), "and done sooner")
	assert_lt(float(sum["shares"]["travel_m"]), float(sum["claim"]["travel_m"]), "less travel than nearest-first with claims too")
	assert_lte(float(sum["shares"]["finish_s"]), float(sum["claim"]["finish_s"]) * 1.01, "at no cost in time")
