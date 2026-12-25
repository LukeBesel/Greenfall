extends GutTest
## Lumi on dry land with water all round and his sled out of reach (planet/sites/orbit_sites.gd unstrand,
## fetch_wet_sled): nothing on such an islet would ever let him off again. Here on a small planet of its own;
## tools/walk_islet.gd plays the same in the real game.


class World extends Node3D:
	var patch: Patch
	var field: SphereField
	var orbit: SliceOrbit


var _grid: SphereGrid
var _world: World
var _sites: OrbitSites
var _sled: HoverSled
var _lumi: Patch
var _home: int
var _islet: int
var _levels: Dictionary


func before_each() -> void:
	_levels = GameState.upgrades
	GameState.upgrades = {}
	HoverSled.register_upgrade()
	_grid = SphereGrid.for_freq(24, GlobeSpec.HEX_M)
	_home = _grid.cell_at(Vector3.UP)
	_islet = _grid.cell_at(Vector3(1.0, -0.2, 0.1).normalized())
	var cells := SphereCells.new(_grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	for c: int in _grid.cells_around(_islet, 4):
		cells.state[c] = 5
	for c: int in _grid.cells_around(_islet, 1):
		cells.state[c] = 1
	_world = World.new()
	add_child_autofree(_world)
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.grid = _grid
	globe.cells = cells
	globe.terrain = SphereTerrain.new(_grid, 4471)
	globe.field = SphereField.new(_grid, globe.terrain, cells, 4471)
	_world.field = globe.field
	_world.orbit = autofree(SliceOrbit.new())
	_world.orbit.w = _world
	_world.orbit.globe = globe
	var yard := SitePrefab.new()
	yard.builder = func(_root: Node3D, _stage: int, _r: float) -> void: pass
	_world.add_child(yard)
	yard.global_transform = Transform3D(SphereGrid.frame(_grid.center(_home)), _at(_home))
	yard.set_anchor("rocket_pad", Vector3(6, 0, 0))
	var sm: SiteManager = autofree(SiteManager.new())
	sm.sites = [{"transform": yard.global_transform}] as Array[Dictionary]
	sm.prefabs = [yard]
	var surface := SphereSurface.new(globe.terrain.R)
	surface.height_fn = globe.terrain.height
	_lumi = Patch.new()
	_lumi.input = InputSource.new()
	var cam := SphereCam.new()
	cam.surface = surface
	cam.target = _lumi
	_lumi.enable_sphere(surface, cam)
	_world.add_child(_lumi)
	_world.add_child(cam)
	cam.set_process(false)
	cam.set_physics_process(false)
	_world.orbit.cam = cam
	_lumi.world = _world
	_lumi.set_physics_process(false)
	_world.patch = _lumi
	_sled = HoverSled.new()
	_sled.lumi = _lumi
	_world.add_child(_sled)
	_sites = autofree(OrbitSites.new())
	_sites.so = _world.orbit
	_sites.sm = sm
	_sites.sled = _sled
	_world.orbit.sites = _sites


func after_each() -> void:
	GameState.upgrades = _levels


func _at(cell: int) -> Vector3:
	return _world.orbit.globe.terrain.ground(_grid.center(cell))


## A land cell with water beside it, on the other side of the lake.
func _far_shore() -> int:
	for c: int in _grid.cells_around(_islet, 5):
		if not _world.field.is_water(c) and _grid.distance_m(c, _islet) > 30.0:
			return c
	return -1


func test_only_land_with_water_all_round_is_an_islet() -> void:
	assert_eq(_sites.stranded_land(_at(_islet)), 7, "seven hexes and no way off")
	assert_eq(_sites.stranded_land(_at(_home)), 0, "the base is no islet")
	assert_eq(_sites.stranded_land(_at(_far_shore())), 0, "nor is the shore of the lake")
	for c: int in _grid.cells_around(_islet, 4):
		if _world.field.is_water(c):
			assert_eq(_sites.stranded_land(_at(c)), 0, "nor is the water")
			break


func test_his_sled_comes_to_him_and_stays() -> void:
	GameState.upgrades[HoverSled.UPGRADE_ID] = 1
	_sled.global_position = _at(_home)
	_lumi.place_on_sphere(_at(_islet), Vector3.UP)
	var stood: Vector3 = _lumi.global_position
	assert_true(_sites.unstrand())
	assert_lt(_sled.global_position.distance_to(_lumi.global_position), HoverSled.REACH, "E takes him on")
	assert_eq(_lumi.global_position, stood, "he was not moved")
	assert_false(_sites.unstrand(), "with the sled beside him there is nothing to do")


func test_without_a_sled_he_is_back_at_the_pad() -> void:
	_sled.global_position = _at(_home)
	_lumi.place_on_sphere(_at(_islet), Vector3.UP)
	assert_true(_sites.unstrand())
	assert_lt(_lumi.global_position.distance_to(_at(_home)), 30.0)
	assert_eq(_sites.stranded_land(_lumi.global_position), 0)


func test_nobody_is_moved_who_can_get_away() -> void:
	_sled.global_position = _at(_home)
	_lumi.place_on_sphere(_at(_far_shore()), Vector3.UP)
	assert_false(_sites.unstrand(), "he walks round the lake")
	_lumi.place_on_sphere(_at(_islet), Vector3.UP)
	_world.set_meta("hover_water", true)
	assert_false(_sites.unstrand(), "he hovers over the water")


func test_a_sled_left_on_the_lake_comes_to_the_shore_he_pushes_at() -> void:
	GameState.upgrades[HoverSled.UPGRADE_ID] = 1
	var out: int = -1
	for c: int in _grid.cells_around(_islet, 3):
		if _world.field.is_water(c):
			out = c
	_sled.global_position = _at(out)
	_lumi.place_on_sphere(_at(_far_shore()), _at(out) - _at(_far_shore()))
	var far: float = _sled.global_position.distance_to(_lumi.global_position)
	assert_gt(far, HoverSled.REACH)
	for k: int in 120:  # a second at the water's edge is not enough
		_lumi._pocket_watch(1.0 / 120.0, true, _lumi.forward())
	assert_eq(_sled.global_position.distance_to(_lumi.global_position), far)
	for k: int in 720:
		_lumi._pocket_watch(1.0 / 120.0, true, _lumi.forward())
	assert_lt(_sled.global_position.distance_to(_lumi.global_position), HoverSled.REACH, "it is beside him")
	_sled.global_position = _at(_home)
	assert_false(_sites.fetch_wet_sled(), "a sled parked on land stays where he left it")
