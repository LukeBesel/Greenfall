extends Node
## Reproduce with Godot 4.7.2. See docs/qa/crew_scaling.md for the fixture.
## godot --headless --path . res://tools/crew_scaling.tscn -- --fresh --no-steam
## Add --crew-stress to include 1,000 workers, above the Fabricator cap.

const SEED := 92413
const STEP := 0.05
const WARMUP := 20
const SAMPLES := 40


## Time the two land searches during first dispatch. The normal crew owns
## every assignment and path. No timing threshold depends on the machine.
class MeasuredCrew extends SphereCrew:
	var pocket_us := 0
	var haul_map_us := 0

	func _strict_way(from: int, to: int) -> bool:
		var start := Time.get_ticks_usec()
		var result := super._strict_way(from, to)
		pocket_us += Time.get_ticks_usec() - start
		return result

	func haul_land(hub: int, target: int = -1) -> Dictionary:
		var start := Time.get_ticks_usec()
		var result := super.haul_land(hub, target)
		haul_map_us += Time.get_ticks_usec() - start
		return result


var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveManager.enabled = false
	for planet: String in ["verdance", "anvil"]:
		var spec := GlobeSpec.of(planet)
		var grid := SphereGrid.for_freq(int(spec.frequency))
		var cells := SphereCells.new(grid.cell_count())
		var cap := BotFabricator.cap_for_cells(grid.cell_count())
		var sizes: Array[int] = [cap]
		if planet == "verdance":
			sizes.push_front(6)
		elif DevHooks.has("crew-stress"):
			sizes.append(1000)
		for n: int in sizes:
			var hubs := 1 if n == 6 else (6 if planet == "verdance" else int(spec.hub_count))
			var cases := [0, hubs >> 1, hubs] if hubs > 1 else [0, 1]
			for cleared: int in cases:
				_measure(planet, grid, cells, n, hubs, cleared)
				if planet == "verdance" and cleared > 0 and cleared < hubs:
					_measure(planet, grid, cells, n, hubs, cleared, true)
	print("[crew-scale] %s" % ("PASS" if failures == 0 else "FAIL %d" % failures))
	get_tree().quit(0 if failures == 0 else 1)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("[crew-scale] " + message)


func _fixture(planet: String, grid: SphereGrid, cells: SphereCells, n: int, hubs: int, cleared: int, late: bool) -> MeasuredCrew:
	seed(SEED)
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	cells.state.fill(0)
	cells.junk.fill(1.0)
	var crew := MeasuredCrew.new()
	crew.visuals = false
	add_child(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface), null, planet)
	var sites: Array = []
	for j: int in hubs:
		# Fibonacci sphere. Keep the yards apart on both grids.
		var lat := asin(2.0 * (j + 0.5) / float(hubs) - 1.0)
		var lon := j * PI * (3.0 - sqrt(5.0))
		var h := grid.cell_at(Vector3(cos(lon) * cos(lat), sin(lat), sin(lon) * cos(lat)))
		crew.hubs.append(h)
		sites.append({"cell": h})
		for c: int in grid.cells_around(h, 1):
			cells.junk[c] = 0.0
			cells.state[c] = 1
	crew.hub_cell = crew.hubs[0]
	crew.depot_cell = crew.hub_cell
	var focus := Node3D.new()
	crew.add_child(focus)
	focus.global_position = surface.ground(grid.centers[crew.hub_cell])
	crew.focus = focus
	# Compare a standing crew with new deliveries to the same half-clean map.
	if late:
		_clear_yards(crew, cleared)
	for j: int in n:
		BotFabricator.spawn_on_globe(crew, sites, "haulbug" if j % 4 == 1 else "scoopie", 0)
	if not late:
		_clear_yards(crew, cleared)
	return crew


func _clear_yards(crew: SphereCrew, cleared: int) -> void:
	if cleared == crew.hubs.size():
		crew.cells.state.fill(1)
		crew.cells.junk.fill(0.0)
		return
	for j: int in cleared:
		# Extra rings cover the corners of each search area.
		for c: int in crew.grid.cells_around(crew.hubs[j], crew.rings + 8):
			crew.cells.junk[c] = 0.0
			crew.cells.state[c] = 1


func _measure(planet: String, grid: SphereGrid, cells: SphereCells, n: int, hubs: int, cleared: int, late := false) -> void:
	var crew := _fixture(planet, grid, cells, n, hubs, cleared, late)
	var label := "%s n=%d hubs=%d cleared=%d" % [planet, n, hubs, cleared]
	if late:
		label += " late"
	var bodies: Array[SphereBot] = []
	var expected := 0
	var local_jobs := 0
	for u: Dictionary in crew.units:
		if late:
			_check(crew.hubs.find(int(u.hub)) >= cleared, label + " dispatch to active yard")
		if u.bot != null:
			bodies.append(u.bot)
		if u.role == "clean" and crew.hubs.find(int(u.hub)) >= cleared:
			expected += 1
			if u.bot != null:
				local_jobs += 1
	var local_count := 0 if late else mini(crew.max_near, ceili(float(n) / hubs))
	_check(crew.units.size() == n and bodies.size() == local_count, label + " deployment")
	var first := 0
	var cold := ""
	var total := 0
	var peak := 0
	for i: int in WARMUP + SAMPLES:
		var start := Time.get_ticks_usec()
		for body: SphereBot in bodies:
			body.step(STEP)
		crew.tick(STEP)
		var us := Time.get_ticks_usec() - start
		if i < 5:
			first = maxi(first, us)
			if i == 0:
				_check(crew._claimed.size() == local_jobs, label + " local dispatch on first tick")
			if i == 4:
				_check(crew._claimed.size() == expected, label + " far dispatch on first far tick")
				cold = "first=%.2f pockets=%.2f haul_map=%.2f" % [first / 1000.0, crew.pocket_us / 1000.0, crew.haul_map_us / 1000.0]
		if i >= WARMUP:
			total += us
			peak = maxi(peak, us)
	var jobs := PackedInt32Array()
	var unique := {}
	for u: Dictionary in crew.units:
		if int(u.job) >= 0:
			jobs.append(int(u.job))
			unique[int(u.job)] = true
	_check(jobs.size() == expected and unique.size() == expected, label + " distinct jobs")
	var work := "near=%d jobs=%d order=%d" % [bodies.size(), jobs.size(), hash(jobs)]
	var control := _new_work(crew, label) if cleared == hubs else ""
	print("[crew-scale] %s %s %s mean=%.2f peak=%.2f%s" % [label, work, cold, total / (1000.0 * SAMPLES), peak / 1000.0, control])
	crew.free()


func _new_work(crew: SphereCrew, label: String) -> String:
	_check(crew._land.is_empty(), label + " idle yards defer their haul maps")
	var ring := crew.grid.cells_around(crew.hub_cell, 2)
	var c := ring[-1]
	crew.cells.set_state(c, 0)
	crew.cells.set_junk(c, 1.0)
	var steps := 0
	while steps < 25 and not crew.is_claimed(c):
		crew.tick(STEP)
		steps += 1
	_check(crew.is_claimed(c), label + " new work")
	var z := ring[-2]
	crew.cells.set_state(z, 0)
	crew.cells.set_junk(z, 1.0)
	crew.set_zone_cell("clean", z, true)
	crew.tick(0.5)
	_check(crew.is_claimed(z), label + " painted work")
	return " fresh_s=%.2f painted=%s" % [steps * STEP, crew.is_claimed(z)]
