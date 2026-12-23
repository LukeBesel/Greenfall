extends GutTest
## A small Rime of its own for the pieces with robots (test_rime_fun_snow_bots.gd, test_rime_fun_iced_bot.gd):
## flat ground, one base with a real crew, Lumi as a plain node.


class World extends Node3D:
	var patch: Node3D
	var interactables: Interactables
	var fleet: SphereFleet


var _grid: SphereGrid
var _terrain: SphereTerrain
var _world: World
var _crew: SphereCrew
var _cells: SphereCells
var _hub: int = 100
var _flags: Dictionary


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(8)
	_grid.radius_m = SphereGrid.radius_for(8, 10.0)
	_terrain = SphereTerrain.new(_grid, 7)
	_terrain.set_noise(0.0, 0.01, 0.0, 0.01)


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}
	_cells = SphereCells.new(_grid.cell_count())
	_cells.junk.fill(0.0)
	_cells.state.fill(1)
	_cells.refresh_all()
	_world = World.new()
	add_child_autofree(_world)
	_world.patch = Node3D.new()
	_world.add_child(_world.patch)
	_world.interactables = Interactables.new()
	_world.add_child(_world.interactables)
	var surface := SphereSurface.new(_terrain.R)
	surface.height_fn = _terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _grid.centers[c]
	_crew = SphereCrew.new()
	_crew.visuals = false
	_world.add_child(_crew)
	_crew.setup(_grid, _cells, null, surface, SphereSwarm.new(surface))
	_crew.set_process(false)
	_crew.hub_cell = _hub
	_crew.depot_cell = _hub
	_crew.focus = _world.patch
	_world.fleet = SphereFleet.new()
	_world.fleet.crew = _crew
	_stand_at(_terrain.ground(_grid.centers[_hub]))


func after_each() -> void:
	_world.fleet.free()
	GameState.flags = _flags


func _stand_at(p: Vector3) -> void:
	_world.patch.global_transform = Transform3D(SphereGrid.frame(p.normalized()), p)


func _away() -> void:
	_stand_at(_terrain.ground(-_grid.centers[_hub]))
