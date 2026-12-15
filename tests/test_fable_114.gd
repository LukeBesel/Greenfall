extends GutTest
## F114 · Several Skimmers and waters that do not join: the game's nearest-first claims against a
## one-cove-per-boat plan. Real Verdance ground (seed 4471): the home yard reaches the Wend (73
## hexes), a second arm (15) and three ponds (2, 1, 1).

const CovePlan := preload("res://systems/fable/f114/cove_plan.gd")


class JointCrew extends SphereCrew:
	## The plan applied in a subclass: a boat claims inside its cove first.
	var plan: RefCounted
	var reach: PackedInt32Array
	var _plan_t: float = 0.0

	func tick(delta: float) -> void:
		_plan_t += delta
		if _plan_t >= 1.0:
			plan.age(self, _plan_t)
			_plan_t = 0.0
		super(delta)

	func claim_dirty(from: int, hub: int, p_rings: int = -1, role: String = "clean", who: String = "", use_zone: bool = true) -> int:
		if role == "skim" and zone_for(role, hub).is_empty():
			var idx: int = plan.choose(self, who, from, CrewRate.unit_rate("skimmer", 0), Economy.robot_stat("skimmer", "speed", 0))
			if idx >= 0:
				var c := _claim_in(from, hub, region_m(), role, who, plan.coves[idx]["cells"])
				if c >= 0:
					return c
				plan.assigned.erase(who)  # every hex of its cove is claimed: help elsewhere this once
		return super(from, hub, p_rings, role, who, use_zone)

var globe: OrbitPlanet
var town: Bellford
var crew: SphereCrew
var home: int
var river: PackedInt32Array  # water cells in the home region, nearest first
var _flags: Dictionary
var _stats: Dictionary
var _money: Dictionary
var _income: Array[Vector2]
var _active: SphereCrew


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
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
	crew.hub_cell = home
	crew.depot_cell = home
	crew.hubs = PackedInt32Array([home, globe.planet.hubs[1]])
	crew.set_banks(5, town)
	river = PackedInt32Array()
	for c: int in globe.grid.cells_within(globe.grid.centers[home], crew.region_m() - 1.0, home):
		if globe.cells.state[c] == 5:
			river.append(c)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _money
	GameState._income_log = _income
	SphereCrew.active = _active



var plan: RefCounted


func _use_joint() -> void:
	var c2 := JointCrew.new()
	c2.visuals = false
	add_child_autofree(c2)
	c2.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
	c2.hub_cell = home
	c2.depot_cell = home
	c2.hubs = crew.hubs
	c2.set_banks(5, town)
	c2.plan = CovePlan.new()
	c2.plan.survey(c2, river)
	crew.queue_free()
	crew = c2


## Plays to clean. `dirty`: cove index -> fraction of its hexes that start dirty.
func _play(boats_n: int, joint: bool, dirty: Dictionary) -> Dictionary:
	seed(114)
	globe.cells.junk.fill(0.0)
	plan = CovePlan.new()
	plan.survey(crew, river)
	if joint:
		_use_joint()
	var rng := RandomNumberGenerator.new()
	rng.seed = 114
	var sizes: Array = []
	for i: int in plan.coves.size():
		var n := 0
		for c: int in plan.coves[i]["cells"]:
			if rng.randf() < float(dirty.get(i, 1.0)):
				globe.cells.set_junk(c, 1.0)
				n += 1
		sizes.append(n)
	var boats: Array = []
	for b: int in boats_n:
		boats.append(crew.spawn("skimmer", 0, home, home))
	var out := {"done": -1.0, "metres": 0.0, "dry_m": 0.0, "left_dirty": 0, "revisits": 0, "worst_wait": 0.0, "first": [], "clean": [], "sizes": sizes}
	var first: Array = []
	var clean: Array = []
	var unserved: Array = []
	for i: int in plan.coves.size():
		first.append(-1.0 if int(sizes[i]) > 0 else 0.0)
		clean.append(-1.0 if int(sizes[i]) > 0 else 0.0)
		unserved.append(0.0)
	var last_cove: Array = []
	var left_cove: Array = []  # per boat: coves it left while still dirty
	var pos: Array = []
	for u: Dictionary in boats:
		last_cove.append(-1)
		left_cove.append({})
		pos.append(crew.unit_dir(u))
	var t := 0.0
	var dt := 0.25
	while t < 9000.0:
		crew.tick(dt)
		t += dt
		var served := {}
		for b: int in boats.size():
			var u: Dictionary = boats[b]
			var d: Vector3 = crew.unit_dir(u)
			var step: float = (pos[b] as Vector3).angle_to(d) * globe.surface.radius
			out["metres"] = float(out["metres"]) + step
			if globe.cells.state[crew.unit_cell(u)] != 5:
				out["dry_m"] = float(out["dry_m"]) + step
			pos[b] = d
			var j := int(u["job"])
			if j < 0 or not plan.cove_of.has(j):
				continue
			var cv := int(plan.cove_of[j])
			served[cv] = true
			if float(first[cv]) < 0.0 and str(u["mode"]) == "work":
				first[cv] = t
			if cv != int(last_cove[b]):
				var prev := int(last_cove[b])
				if prev >= 0 and plan.units_left(crew, prev) > 0.0:
					out["left_dirty"] = int(out["left_dirty"]) + 1
					left_cove[b][prev] = true
				if (left_cove[b] as Dictionary).has(cv):
					out["revisits"] = int(out["revisits"]) + 1
					(left_cove[b] as Dictionary).erase(cv)
				last_cove[b] = cv
		var all := true
		for i: int in plan.coves.size():
			if float(clean[i]) >= 0.0:
				continue
			if plan.units_left(crew, i) <= 0.0:
				clean[i] = t
				continue
			all = false
			if served.has(i):
				unserved[i] = 0.0
			else:
				unserved[i] = float(unserved[i]) + dt
				out["worst_wait"] = maxf(float(out["worst_wait"]), float(unserved[i]))
		if all:
			out["done"] = t
			break
	out["first"] = first
	out["clean"] = clean
	return out


func _row(label: String, r: Dictionary) -> void:
	var firsts: Array = []
	for v: float in r["first"]:
		firsts.append(int(v))
	var cleans: Array = []
	for v: float in r["clean"]:
		cleans.append(int(v))
	print("[f114] %-22s done %5.0f s | %6.0f m (%4.0f dry) | left a dirty cove %2d, came back %2d | longest unserved %5.0f s | first %s clean %s" % [
		label, float(r["done"]), float(r["metres"]), float(r["dry_m"]), int(r["left_dirty"]), int(r["revisits"]), float(r["worst_wait"]), str(firsts), str(cleans)])


func _versus(label: String, boats_n: int, dirty: Dictionary) -> Array:
	var a := _play(boats_n, false, dirty)
	_row("%s game %d" % [label, boats_n], a)
	before_each()
	var b := _play(boats_n, true, dirty)
	_row("%s plan %d" % [label, boats_n], b)
	before_each()
	assert_gt(float(a["done"]), 0.0, "%s: the game finishes" % label)
	assert_gt(float(b["done"]), 0.0, "%s: the plan finishes" % label)
	return [a, b]


func test_coves_are_the_real_ones() -> void:
	plan = CovePlan.new()
	plan.survey(crew, river)
	var sizes: Array = []
	for cv: Dictionary in plan.coves:
		sizes.append((cv["cells"] as Dictionary).size())
	sizes.sort()
	print("[f114] coves in reach of home: ", sizes)
	assert_eq(sizes, [1, 1, 2, 15, 73])


func test_everything_dirty() -> void:
	for n: int in [2, 3, 4]:
		var r := _versus("all dirty,", n, {})
		assert_lte(int(r[0]["revisits"]), 1, "%d boats: the game itself almost never returns to a cove it left dirty" % n)
		assert_lt(float(r[1]["worst_wait"]), float(r[0]["worst_wait"]), "%d boats: the plan shortens the longest wait" % n)
		# MEASURED, not a win: the plan is slower overall. See docs/fable/F114.md.
		assert_lte(float(r[1]["done"]), float(r[0]["done"]) * 1.25, "%d boats: no more than a quarter slower" % n)


func test_river_nearly_clean_ponds_full() -> void:
	plan = CovePlan.new()
	plan.survey(crew, river)
	var big := 0
	for i: int in plan.coves.size():
		if (plan.coves[i]["cells"] as Dictionary).size() > (plan.coves[big]["cells"] as Dictionary).size():
			big = i
	for n: int in [2, 3]:
		var r := _versus("river 25%,", n, {big: 0.25})
		assert_lte(int(r[0]["revisits"]), 1)
		assert_lte(float(r[1]["done"]), float(r[0]["done"]) * 1.25)
