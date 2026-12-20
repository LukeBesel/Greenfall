extends GutTest
## O251-O255 · worker roster at scale. Production SphereCrew on a level-5 grid (as
## tests/test_crew_scale.gd builds it): 98, 500 and 2000 synthetic workers (spawn, as the game's
## perf bench does) survive to_dict -> JSON text -> from_dict with the same count, names, types,
## tiers and hubs, no duplicate names or slots, and no two workers on one claimed job after
## running. The whole-game runs (tools/opus/o251/) measured the same through the real save file.

const SIZES: Array[int] = [98, 500, 2000]
const MIX: Array[String] = ["scoopie", "scoopie", "scoopie", "haulbug"]

var grid: SphereGrid
var _saved: Dictionary
var _active: SphereCrew


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_saved = {"c": GameState.currencies, "s": GameState.stats, "f": GameState.flags, "i": GameState._income_log}
	_active = SphereCrew.active
	GameState.currencies = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []


func after_each() -> void:
	GameState.currencies = _saved["c"]
	GameState.stats = _saved["s"]
	GameState.flags = _saved["f"]
	GameState._income_log = _saved["i"]
	SphereCrew.active = _active


func _crew(hubs: PackedInt32Array) -> SphereCrew:
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.set_process(false)
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, surface, SphereSwarm.new(surface))
	crew.hub_cell = hubs[0]
	crew.depot_cell = hubs[0]
	crew.hubs = hubs
	crew.rings = 6
	return crew


func _roster(crew: SphereCrew) -> Dictionary:
	var names: Dictionary = {}
	var slots: Dictionary = {}
	var dups := 0
	for u: Dictionary in crew.units:
		if names.has(u["name"]) or slots.has(int(u["slot"])):
			dups += 1
		names[u["name"]] = "%s|%d|%d" % [u["type"], int(u["tier"]), int(u["hub"])]
		slots[int(u["slot"])] = true
	return {"n": crew.units.size(), "names": names, "dups": dups}


func _claims_unique(crew: SphereCrew) -> bool:
	var seen: Dictionary = {}
	for u: Dictionary in crew.units:
		var j: int = int(u.get("job", -1))
		if j >= 0 and str(u.get("mode", "")) in ["work", "go"]:
			if seen.has(j):
				return false
			seen[j] = true
	return true


func test_roster_round_trip_at_scale() -> void:
	var hubs := PackedInt32Array([0, grid.cell_count() / 3, 2 * grid.cell_count() / 3])
	for n: int in SIZES:
		var crew := _crew(hubs)
		crew.cells.junk.fill(0.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = 251 + n
		for c: int in grid.cell_count():  # sparse junk so workers find and claim jobs
			if rng.randf() < 0.3:
				crew.cells.junk[c] = 1.0
		for k: int in n:
			var hub: int = hubs[k % hubs.size()]
			var around := grid.cells_around(hub, 2)
			crew.spawn(MIX[(k / hubs.size()) % MIX.size()], 0, around[(k + 1) % around.size()], hub, "O251-%04d" % k)
		crew.run_far(20.0, 0.25)
		assert_true(_claims_unique(crew), "n=%d: one worker per claimed job after running" % n)
		var before := _roster(crew)
		assert_eq(before["dups"], 0, "n=%d: no duplicate names or slots before saving" % n)
		var text := JSON.stringify(crew.to_dict())
		var other := _crew(hubs)
		other.cells = crew.cells
		other.from_dict(JSON.parse_string(text))
		var after := _roster(other)
		assert_eq(after["n"], n, "n=%d: every worker comes back" % n)
		assert_eq(after["dups"], 0, "n=%d: no duplicates after reload" % n)
		assert_true(after["names"] == before["names"], "n=%d: same names, types, tiers and hubs" % n)
		gut.p("O251 n=%d crew json %d bytes" % [n, text.length()])
