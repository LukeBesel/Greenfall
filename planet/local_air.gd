class_name LocalAir
extends Node
## The air around Lumi follows the land around Lumi. The sky's haze used to follow only the
## planet-wide clean share, so a tidy patch and the dump next to it had the same dusty air and the
## first clear sky was hours away. Now the cleaned share of the land within REACH_M of Lumi
## (near cells count more) lifts part of the haze where she stands. Walking back into the junk brings
## the dust back: the planet-wide share still has to be earned for clear air everywhere.
##
## Nothing here is saved. One call from OrbitLayers: LocalAir.attach(world, grid, cells, sky).
## Renders and tests: --local-air=0..1 holds the value.

const REACH_M: float = 75.0
const SAMPLE_S: float = 0.8
## How much of the haze a spotless neighbourhood lifts by itself (the planet-wide share, the air
## scrubbers and restored districts add to it; together they stop at HAZE_FLOOR_LIFT).
const LOCAL_LIFT: float = 0.6
const HAZE_FLOOR_LIFT: float = 0.85

var grid: SphereGrid
var cells: SphereCells
var sky: SkyDirector
## 0 = junk all round .. 1 = everything in reach is clean. Eased, so air never pops.
var value: float = 0.0
var target: float = 0.0
var _t: float = 0.0
var _hint: int = -1
var _held: bool = false


static func attach(world: Node, p_grid: SphereGrid, p_cells: SphereCells, p_sky: SkyDirector) -> LocalAir:
	var a := LocalAir.new()
	a.name = "LocalAir"
	a.grid = p_grid
	a.cells = p_cells
	a.sky = p_sky
	world.add_child(a)
	if DevHooks.has("local-air"):
		a._held = true
		a.value = clampf(DevHooks.get_f("local-air", 1.0), 0.0, 1.0)
		a.target = a.value
	p_sky.local_clean_fn = func() -> float: return a.value
	return a


## The haze the sky eases toward (1 dusty .. 0.15 clear). `planet_clean` is the cleaned share of
## the whole planet, `scrubbed` the air filtered so far, `bonus` restored districts, `local` this
## class's value.
static func haze_target(planet_clean: float, scrubbed: float, bonus: float, local: float) -> float:
	return 1.0 - clampf(planet_clean * 8.0 + scrubbed * 0.0005 + bonus + clampf(local, 0.0, 1.0) * LOCAL_LIFT, 0.0, HAZE_FLOOR_LIFT)


## Cleaned share of the land cells within `meters` of `dir`, nearer cells weighing more. Water and
## hub yards are not land to clean and are left out; with no land in reach the air is the planet's.
static func clean_share(p_grid: SphereGrid, p_cells: SphereCells, dir: Vector3, meters: float, hint: int = -1) -> float:
	var d: Vector3 = dir.normalized()
	var sum: float = 0.0
	var wsum: float = 0.0
	for c: int in p_grid.cells_within(d, meters, hint):
		if p_cells.state[c] == 5 or p_cells.has_flag(c, SphereCells.F_HUB):
			continue
		var dist: float = acos(clampf(p_grid.centers[c].dot(d), -1.0, 1.0)) * p_grid.radius_m
		var w: float = 1.0 - 0.75 * clampf(dist / meters, 0.0, 1.0)
		wsum += w
		if not p_cells.is_dirty(c):
			sum += w
	return sum / wsum if wsum > 0.0 else 0.0


func _process(delta: float) -> void:
	if sky == null or grid == null:
		return
	var p: Vector3 = sky.player_fn.call() if sky.player_fn.is_valid() else Vector3.ZERO
	if p == Vector3.ZERO:
		return
	_t -= delta
	if _t <= 0.0 and not _held:
		_t = SAMPLE_S
		_hint = grid.cell_at_from(p, _hint)
		target = clean_share(grid, cells, p, REACH_M, _hint)
	# About 6 s to follow a change: slow enough to read as weather, quick enough to notice on a walk.
	value = lerpf(value, target, clampf(delta * 0.35, 0.0, 1.0))
