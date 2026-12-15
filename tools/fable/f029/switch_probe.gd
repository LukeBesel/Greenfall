extends RefCounted
## F029 probe. One real SphereCrew with real junk pieces (SphereField) and a
## focus node standing in for Lumi. Moving the focus away demotes a robot to
## the far simulation in the middle of a job; moving it back promotes it. The
## probe steps bodies and crew as the game does and keeps the books: where the
## robot is, what it carries, how much junk the hex lost and how much the
## robot was credited for.

const GRID_LEVEL := 5
const HUB := 100
const DT := 1.0 / 30.0

var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var field: SphereField
var surface: SphereSurface
var crew: SphereCrew
var lumi: Node3D
var t := 0.0
## {t, to, name, moved_m, hopper, carry, job, mode}: one row a switch.
var switches: Array[Dictionary] = []
var _near := {}


class World extends Node3D:
	var _cubes_root: Node3D
	var depot: Node3D = null

	func add_cube(c: JunkCube) -> void:
		_cubes_root.add_child(c)


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


## Returns the world node: the caller adds it to the tree and frees it.
func build(p_grid: SphereGrid, p_terrain: SphereTerrain, rng_seed: int = 29, dirty: bool = true) -> Node3D:
	seed(rng_seed)
	grid = p_grid
	terrain = p_terrain
	cells = SphereCells.new(grid.cell_count())
	if not dirty:
		cells.junk.fill(0.0)
		cells.state.fill(1)
		cells.refresh_all()
	surface = SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var w := World.new()
	w._cubes_root = Node3D.new()
	w.add_child(w._cubes_root)
	crew = SphereCrew.new()
	w.add_child(crew)
	lumi = Node3D.new()
	w.add_child(lumi)
	return w


## After the world is in the tree.
func start() -> void:
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.visuals = false
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	crew.world = crew.get_parent()
	crew.add_cube_fn = Callable(crew.get_parent(), "add_cube")
	crew.set_process(false)
	if crew.bale_view:
		crew.bale_view.set_process(false)
	field = SphereField.new(grid, terrain, cells, 7)
	crew.field = field
	crew.focus = lumi
	come_back()


## Lumi stands at the hub: robots within 260 m get a body.
func come_back(cell: int = HUB) -> void:
	lumi.global_position = surface.ground(grid.centers[cell])


## Lumi on the far side of the planet: every robot becomes a record.
func go_away() -> void:
	lumi.global_position = surface.ground(-grid.centers[HUB])


func step(seconds: float, until: Callable = Callable()) -> bool:
	var left := seconds
	while left > 0.0:
		var before := {}
		for u: Dictionary in crew.units:
			before[u["name"]] = [crew.unit_dir(u), float(u["hopper"]), (u["carry"] as Array).size(), int(u["job"]), str(u["mode"])]
			if u["bot"] != null:
				(u["bot"] as SphereBot).set_process(false)
				(u["bot"] as SphereBot).step(DT)
		crew.tick(DT)
		t += DT
		left -= DT
		for u: Dictionary in crew.units:
			var near: bool = u["bot"] != null
			var name := str(u["name"])
			if _near.has(name) and bool(_near[name]) != near:
				var was: Array = before[name]
				switches.append({"t": t, "to": "near" if near else "far", "name": name,
					"moved_m": (was[0] as Vector3).angle_to(crew.unit_dir(u)) * grid.radius_m,
					"hopper": [was[1], float(u["hopper"])], "carry": [was[2], (u["carry"] as Array).size()],
					"job": [was[3], int(u["job"])], "mode": [was[4], str(u["mode"])]})
			_near[name] = near
		if until.is_valid() and until.call():
			return true
	return false


## Junk units a robot has been credited with (hopper, bales pressed, dumps).
func credited(u: Dictionary) -> float:
	return float(u["log"]["junk"])


## Junk units gone from `cell` since it was full.
func removed(cell: int) -> float:
	return (1.0 - crew._real_left(cell)) * crew.units_per(cell)


func bale_units() -> float:
	var n := 0.0
	for b: Dictionary in crew.bales:
		n += float(b["units"])
	return n
