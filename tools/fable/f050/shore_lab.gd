extends RefCounted
## [F050] Skimmers or Dredgers working a dirty lake beside a base while Haul Bugs clear the
## shore. Real SphereGrid, SphereCells, SphereCrew (far records). Samples every 10 s.

const ShoreState := preload("res://systems/fable/f050/shore_state.gd")
const HOME: int = 100
const FREQ: int = 64

var crew: SphereCrew
var frame: Basis
var lake: PackedInt32Array
var _saved: Array


## `pond`: a 50 m pond (a short waterfront that fills) instead of the 160 x 240 m lake.
func build(pond: bool = false) -> void:
	_saved = [GameState.stats, GameState.upgrades, SphereCrew.active, JunkCube.planet_radius, GameState.currencies, GameState._income_log]
	GameState.stats = {}
	GameState.upgrades = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	var grid := SphereGrid.for_freq(FREQ, GlobeSpec.HEX_M)
	JunkCube.planet_radius = grid.radius_m
	crew = SphereCrew.new()
	crew.visuals = false
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.rings = SphereWork.REGION_RINGS
	frame = SphereGrid.frame(grid.centers[HOME])
	# A lake 120 m to the east of the scale: 160 m wide, 240 m long, floating junk on every hex.
	lake = PackedInt32Array()
	for c: int in grid.cells_within(grid.centers[HOME], 500.0, HOME):
		var p := metres(grid.centers[c])
		if (pond and p.x >= 120.0 and p.x <= 170.0 and absf(p.y) <= 25.0) or (not pond and p.x >= 120.0 and p.x <= 280.0 and absf(p.y) <= 120.0):
			cells.state[c] = 5
			cells.junk[c] = 1.0
			lake.append(c)


func close() -> void:
	GameState.stats = _saved[0]
	GameState.upgrades = _saved[1]
	SphereCrew.active = _saved[2]
	JunkCube.planet_radius = _saved[3]
	GameState.currencies = _saved[4]
	GameState._income_log = _saved[5]
	crew.free()


func metres(d: Vector3) -> Vector2:
	var l: Vector3 = d * frame
	return Vector2(atan2(l.x, l.y), atan2(l.z, l.y)) * crew.surface.radius


func point(east: float, south: float) -> Vector3:
	var r: float = crew.surface.radius
	return (frame * Vector3(tan(east / r), 1.0, tan(south / r))).normalized()


func add(type_id: String, n: int, tier: int = 0) -> void:
	for i: int in n:
		var at := point(110.0, -20.0 + 8.0 * i) if type_id != "haulbug" else point(4.0 * i, 6.0)
		crew.spawn(type_id, tier, crew.grid.cell_at(at), HOME, "%s%d_%d" % [type_id, crew.units.size(), i], "", at)


func totals() -> Dictionary:
	var pressed := 0.0
	var hauled := 0.0
	for u: Dictionary in crew.units:
		pressed += float(u["log"]["bales"])
		hauled += float(u["log"]["hauled"])
	return {"pressed": pressed, "hauled": hauled}


## Runs `seconds`; returns per-run figures and the state seen at each 10 s sample.
func run(seconds: float) -> Dictionary:
	var start := totals()
	var t := 0.0
	var peak := 0
	var peak_stacked := 0
	var first_full := -1.0
	var no_path_s := 0.0
	var states := {}
	var before := crew.bales.size()
	while t < seconds:
		crew.run_far(10.0, 0.5)
		t += 10.0
		# Recurring trash: a hex the boats emptied collects floating junk again.
		for c: int in lake:
			if not crew.water_dirty(c) and not crew.is_claimed(c):
				crew.cells.junk[c] = 1.0
		var s := ShoreState.read(crew, HOME)
		states[s.state] = int(states.get(s.state, 0)) + 1
		peak = maxi(peak, int(s.waiting))
		peak_stacked = maxi(peak_stacked, int(s.stacked))
		no_path_s += 10.0 * int(s.no_path)
		if first_full < 0.0 and s.state == ShoreState.STORAGE_FULL:
			first_full = t
	var end := totals()
	var dirty := 0
	for c: int in lake:
		dirty += int(crew.water_dirty(c))
	return {"pressed_per_min": (end.pressed - start.pressed) * 60.0 / seconds, "hauled_per_min": (end.hauled - start.hauled) * 60.0 / seconds,
		"waiting_start": before, "waiting_end": crew.bales.size(), "peak_waiting": peak, "peak_stacked": peak_stacked,
		"first_full_s": first_full, "no_path_s": no_path_s, "states": states, "lake_left": dirty, "last": ShoreState.read(crew, HOME)}
