extends Node3D
## O139 copy of O017's lab (tools/opus/o017/bay_lab.gd on opus/O017-6762a034, unchanged but for
## the Yard's `launching` flag, which SphereFleet._process reads during a rocket launch).
## O017 lab: the real SphereFleet Bay order, BotBay and a small real crew on a
## bare globe (setup adapted from Fable's tools/fable/f104/bay_rig.gd on
## fable/verdance-F104-44b7733). No panel: orders are placed and released with
## the production calls. GameState is saved and restored by the caller.

class Yard extends Node3D:
	var fleet: SphereFleet
	var launching := false
	var _ruin_bits := {}


var grid: SphereGrid
var terrain: SphereTerrain
var crew: SphereCrew
var fleet: SphereFleet
var bay: BotBay
var yard: Yard
var _lumi: Node3D


func prepare() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	terrain = SphereTerrain.new(grid, 7)


## A fresh yard, crew and Bay with a wallet for `wallet` Scoopies.
func reset(wallet: float = 20.0) -> void:
	for c: Node in get_children():
		remove_child(c)
		c.free()
	GameState.flags = {"bench_tier": 2, "research": {"done": [Research.robot_requirement("scoopie")]}}
	GameState.stats = {}
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = SphereCrew.new()
	crew.visuals = false
	add_child(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	_lumi = Node3D.new()
	add_child(_lumi)
	_lumi.global_position = surface.ground(grid.centers[100])
	crew.focus = _lumi
	yard = Yard.new()
	add_child(yard)
	fleet = SphereFleet.new()
	yard.fleet = fleet
	fleet.world = yard
	fleet.crew = crew
	fleet.set_process(false)
	yard.add_child(fleet)
	GameState.currencies = {"cubes": fleet.build_cost("scoopie").mul_f(wallet), "parts": fleet.build_parts("scoopie").mul_f(wallet)}
	var frame := SphereGrid.frame(grid.centers[100])
	bay = BotBay.new()
	yard.add_child(bay)
	bay.setup(yard)
	bay.global_transform = Transform3D(frame * Basis(Vector3.UP, -PI * 0.5),
		_lumi.global_position + frame * Vector3(8.0, 0.0, 7.6))


func order() -> Dictionary:
	return fleet.bay_orders().get(bay.key, {})


func cleaners() -> int:
	return fleet.crew_size("clean")


func hire(n: int) -> void:
	for i: int in n:
		crew.spawn("scoopie", 0, crew.hub_cell, crew.hub_cell, "Hired-%d-%d" % [cleaners(), i], "clean", Vector3.ZERO)
