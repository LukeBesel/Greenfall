extends GutTest
## [bughunt] Random crew operations (transfers, job switches, paint, direct orders, Lumi taking a
## bale, save and Continue) must never leave a claim nobody holds, lose a bale from the count, or
## leave a robot idle beside work.

var _g: SphereGrid
var _t: SphereTerrain
var _old: Array


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, GameState.currencies]
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	GameState.currencies = _old[2]


func _crew(cells: SphereCells) -> SphereCrew:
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
	return crew


func _far_hub() -> int:
	var best: int = 0
	var bd: float = 0.0
	for c: int in range(0, _g.cell_count(), 37):
		var d: float = _g.distance_m(100, c)
		if d > bd:
			bd = d
			best = c
	return best


func _problems(crew: SphereCrew, taken: int) -> Array[String]:
	var out: Array[String] = []
	for c: int in crew._claimed:
		var held := false
		for u: Dictionary in crew.units:
			if int(u.job) == c:
				held = true
		if not held:
			out.append("cell %d is claimed by %s but no robot has that job" % [c, str(crew._claimed[c])])
	for b: Dictionary in crew.bales:
		if str(b.claimed) == "":
			continue
		var held := false
		for u: Dictionary in crew.units:
			if int(u.bale) == int(b.id):
				held = true
		if not held:
			out.append("bale %d is claimed by %s but no robot is going for it" % [int(b.id), str(b.claimed)])
	for u: Dictionary in crew.units:
		if int(u.job) >= 0 and u.role != "find" and SphereCrew.task(u) == str(u.role) and not crew._claimed.has(int(u.job)):
			out.append("%s works cell %d without a claim" % [u.name, int(u.job)])
	var pressed := 0.0
	var hauled := 0.0
	var aboard := 0
	for u: Dictionary in crew.units:
		pressed += float(u.log.bales)
		hauled += float(u.log.hauled)
		aboard += (u.carry as Array).size()
	if int(pressed) != crew.bales.size() + aboard + int(hauled) + taken:
		out.append("bales pressed %d != lying %d + aboard %d + delivered %d + taken by Lumi %d" % [int(pressed), crew.bales.size(), aboard, int(hauled), taken])
	return out


func test_random_crew_operations_keep_claims_and_bales(seed_v: int = use_parameters([11, 23, 47])) -> void:
	seed(seed_v)
	var cells := SphereCells.new(_g.cell_count())
	var crew := _crew(cells)
	var far := _far_hub()
	crew.hubs = PackedInt32Array([100, far])
	for hub: int in [100, far]:
		for kind: String in ["scoopie", "scoopie", "haulbug", "multibot", "multibot"]:
			crew.spawn(kind, 0, hub, hub, "", "haul" if kind == "multibot" and randf() < 0.5 else "")
	crew.spawn("finder", 0, 100, 100)
	var taken := 0
	var first: Array[String] = []
	for step: int in 240:
		var op := randi() % 9
		var u: Dictionary = crew.units[randi() % crew.units.size()]
		var near: PackedInt32Array = _g.cells_around(int(u.hub), 6)
		var cell := near[randi() % near.size()]
		var what := "run"
		match op:
			0:
				what = "transfer %s" % u.name
				if (u.carry as Array).is_empty():
					crew.transfer(u, far if int(u.hub) == 100 else 100)
			1:
				what = "job %s" % u.name
				crew.set_job(u, SphereRobotKinds.JOBS[randi() % 2])
			2:
				what = "paint %d" % cell
				if cells.is_dirty(cell):
					crew.set_zone_cell("clean", cell, true)
			3:
				what = "erase %d" % cell
				crew.set_zone_cell("clean", cell, false)
			4:
				what = "order %s to %d" % [u.name, cell]
				if u.role == "clean" and cells.is_dirty(cell):
					crew.order(u, cell)
			5:
				what = "Lumi takes a bale"
				if not crew.bales.is_empty():
					crew.bale_taken(crew.bales[randi() % crew.bales.size()])
					taken += 1
			6:
				what = "Lumi cleans %d" % cell
				cells.set_junk(cell, 0.0)
				cells.set_state(cell, 1)
			7:
				what = "save and Continue"
				var saved: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
				crew.from_dict(saved)
			8:
				what = "zone count"
				crew.set_zone_count("clean", randi() % 3, int(u.hub))
		crew.run_far(5.0, 0.5)
		var bad := _problems(crew, taken)
		if not bad.is_empty() and first.is_empty():
			first = bad
			first.append("after step %d (%s)" % [step, what])
	assert_eq(first, [] as Array[String], "\n".join(first))
	# With nothing left to clean, the drivers bring in every bale they may collect.
	crew.clear_zone("clean")
	for c: int in cells.n:
		if cells.is_dirty(c):
			cells.set_junk(c, 0.0)
			cells.set_state(c, 1)
	crew.run_far(3000.0, 0.5)
	for hub: int in [100, far]:
		var drivers: Array[String] = []
		for u: Dictionary in crew.hub_robots(hub):
			if u.role == "haul":
				drivers.append("%s %s %s/%s carry %d bale %d" % [u.name, u.type, u.mode, u.idle, (u.carry as Array).size(), int(u.bale)])
		if not drivers.is_empty():
			assert_eq(crew.bales_waiting(hub), 0, "no bale left waiting at hub %d: %s" % [hub, "; ".join(drivers)])
	assert_eq(_problems(crew, taken), [] as Array[String])
