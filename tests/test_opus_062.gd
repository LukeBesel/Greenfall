extends GutTest
## O062 · Tidewell islands after the water is clean: which counted land no crew can ever take.
##
## The real-game ledger is tools/opus/o062 (docs/opus/O062.md). These fixtures pin the two
## production mechanisms it found, on SphereCrew's own job search:
## 1. Tern Rocks' 144 cells: land 170 m from a base's scale whose only land link runs beyond
##    SphereCrew.haul_land's horizon ((max(region_m, 600) + 300) m). The crew never claims it,
##    though it is inside the base's work radius and the planet % counts it. Lumi must do it.
## 2. The counted region (SiteManager.REGION_RINGS rings) is wider than the crew's work radius on
##    Ochre (and Verdance's home yard): those cells are left to Lumi too (characterised).

const WATER := 5

var grid: SphereGrid
var cells: SphereCells
var crew: SphereCrew
var hub: int
var target: int
var _old: Array


func before_each() -> void:
	_old = [SphereCrew.active, JunkCube.planet_radius]
	grid = SphereGrid.for_freq(128, 10.0)  # Verdance's grid: radius 1,840 m, about 17 m a cell
	cells = SphereCells.new(grid.cell_count())
	cells.state.fill(WATER)
	cells.junk.fill(0.0)
	hub = grid.cell_at(Vector3(0.2, 1.0, 0.1).normalized())
	_disc(hub, 60.0)
	target = _at(170.0, 0.0)  # 170 m east of the scale, inside the 286 m work radius
	_disc(target, 25.0)
	for c: int in _cells_within(target, 25.0):
		cells.junk[c] = 1.0  # dirty land: the only work on the globe


func after_each() -> void:
	SphereCrew.active = _old[0]
	JunkCube.planet_radius = _old[1]


func _crew() -> void:
	var surface := SphereSurface.new(grid.radius_m)
	JunkCube.planet_radius = grid.radius_m
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, cells, null, surface)
	crew.hub_cell = hub
	crew.depot_cell = hub


## The cell at `dist` metres from the hub on bearing `bearing` (radians, 0 = east).
func _at(dist: float, bearing: float) -> int:
	return grid.cell_at(_dir(dist, bearing))


func _dir(dist: float, bearing: float) -> Vector3:
	var h: Vector3 = grid.centers[hub]
	var f := SphereGrid.frame(h)
	var a := dist / grid.radius_m
	return (h * cos(a) + (f.x * cos(bearing) + f.z * sin(bearing)) * sin(a)).normalized()


func _cells_within(c: int, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for k: int in grid.cells_around(c, int(ceil(r / 15.0)) + 2):
		if grid.distance_m(k, c) <= r:
			out.append(k)
	return out


func _disc(c: int, r: float) -> void:
	for k: int in _cells_within(c, r):
		cells.state[k] = 0


## A land strip three cells wide along the polyline (each point [metres from the hub, bearing]).
func _strip(points: Array) -> void:
	for i: int in points.size() - 1:
		var a := _dir(float(points[i][0]), float(points[i][1]))
		var b := _dir(float(points[i + 1][0]), float(points[i + 1][1]))
		var n := int(ceil(a.angle_to(b) * grid.radius_m / 4.0)) + 1
		for k: int in n + 1:
			var c := grid.cell_at(a.slerp(b, float(k) / n))
			cells.state[c] = 0
			for nb: int in grid.neighbors(c):
				cells.state[nb] = 0


func _land_joined(from: int, to: int) -> bool:
	var seen := {from: true}
	var q := PackedInt32Array([from])
	var i := 0
	while i < q.size():
		var c: int = q[i]
		i += 1
		if c == to:
			return true
		for nb: int in grid.neighbors(c):
			if not seen.has(nb) and cells.state[nb] != WATER:
				seen[nb] = true
				q.append(nb)
	return false


func _claim() -> int:
	return crew._free_target(hub, hub, crew.region_m(), "clean")


func test_land_joined_only_beyond_the_horizon_is_never_claimed() -> void:
	# Out west to 1,200 m, round the hub at 1,200 m, back in from the east to the target.
	var arc: Array = [[50.0, PI], [1200.0, PI]]
	for k: int in range(1, 17):
		arc.append([1200.0, PI - PI * k / 16.0])
	arc.append([170.0, 0.0])
	_strip(arc)
	_crew()
	assert_lt(grid.distance_m(target, hub), crew.region_m(), "inside the base's work radius")
	assert_true(_land_joined(hub, target), "one land mass: a land path exists")
	assert_false(crew.haul_land(hub, target).has(target), "but not within the %d m horizon" % int(maxf(crew.region_m(), 600.0) + 300.0))
	assert_eq(_claim(), -1, "so the crew never takes the job (Tern Rocks: 144 counted cells)")


func test_the_same_land_with_a_short_link_is_claimed() -> void:
	_strip([[50.0, 0.0], [160.0, 0.0]])
	_crew()
	assert_true(crew.haul_land(hub, target).has(target))
	var c := _claim()
	assert_gte(c, 0)
	assert_true(cells.is_dirty(c), "the crew takes a target cell")


func test_counted_rings_reach_past_the_crew_on_ochre_and_verdance() -> void:
	# Counted: SiteManager.REGION_RINGS rings round each base. Crew: SphereWork.rings_for.
	var crew_rings := {}
	for pid: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		var f := int(GlobeSpec.of(pid)["frequency"])
		crew_rings[pid] = SphereWork.region_rings(10 * f * f + 2, SphereWork.hub_count(pid))
	assert_eq(SiteManager.REGION_RINGS, 18)
	assert_eq(crew_rings, {"verdance": 16, "ochre": 15, "tidewell": 19, "rime": 20, "anvil": 23})
