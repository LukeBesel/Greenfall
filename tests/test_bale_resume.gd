extends GutTest
## Quit across every handoff from Lumi's chest to a loose bale on the globe.

var _saved: Array


func before_each() -> void:
	_saved = [GameState.stats, GameState.upgrades, GameState.orbit, GameState.flags, get_tree().paused]
	GameState.stats = {}
	GameState.upgrades = {"baler": 1}
	GameState.orbit = {}
	GameState.flags = {}


func after_each() -> void:
	GameState.stats = _saved[0]
	GameState.upgrades = _saved[1]
	GameState.orbit = _saved[2]
	GameState.flags = _saved[3]
	get_tree().paused = _saved[4]


class DropYard extends Node3D:
	var _cubes_root := Node3D.new()
	var patch := Patch.new()
	var field: SphereField
	var garden: Garden
	var hex_levels := HexLevels.new()
	var events: Node

	func add_cube(cube: JunkCube) -> void:
		_cubes_root.add_child(cube)


func _orbit() -> SliceOrbit:
	var so: SliceOrbit = autofree(SliceOrbit.new())
	var yard := DropYard.new()
	add_child_autofree(yard)
	yard._cubes_root.name = "Cubes"
	yard.add_child(yard._cubes_root)
	so.w = yard
	so.day = autofree(OrbitDay.new())
	so.crews = autofree(OrbitCrews.new())
	var g: OrbitPlanet = autofree(OrbitPlanet.new())
	so.globe = g
	g.grid = SphereGrid.for_hex_size(3)
	g.terrain = SphereTerrain.new(g.grid)
	g.planet = PlanetData.new(4471, 3)
	g.cells = SphereCells.new(g.grid.cell_count())
	g.planet.junk = g.cells.junk.duplicate()
	g.planet.state = g.cells.state.duplicate()
	g.field = SphereField.new(g.grid, g.terrain, g.cells)
	yard.field = g.field
	yard.hex_levels.world = yard
	yard.add_child(yard.hex_levels)
	var player := yard.patch
	player.world = yard
	yard.add_child(player)
	player.set_physics_process(false)
	player.sphere = SphereSurface.new(g.grid.radius_m)
	player.sphere.height_fn = g.terrain.height
	player.global_position = g.terrain.ground(Vector3.UP)
	return so


func test_a_checkpoint_owns_the_press_ejection_lift_and_manual_drop_once_each() -> void:
	var so := _orbit()
	var player: Patch = so.w.patch
	var load_size := player.capacity()
	player.compartment.add("metal", load_size)
	player.start_cube()
	player._crunched = true
	player._handle_cubing(Patch.CUBE_TIME * 0.64)
	so.persist_save()
	assert_eq(GameState.orbit.lumi.cargo.compartment.fill, load_size, "before ejection")
	assert_true(GameState.orbit.cubes.is_empty())

	player._handle_cubing(Patch.CUBE_TIME * 0.10)
	so.persist_save()
	assert_eq(GameState.orbit.lumi.cargo.compartment.fill, 0.0)
	assert_eq(GameState.orbit.cubes.size(), 1, "the bale is in the hatch")
	var cube := player._ejected_bale
	var value := cube.value.serialize()
	player.pick_up(cube)
	so.persist_save()
	assert_eq(GameState.orbit.lumi.cargo.carried.size(), 1)
	assert_true(GameState.orbit.cubes.is_empty(), "the lift never leaves a spare loose copy")

	player._handle_cubing(Patch.CUBE_TIME * 0.5)  # the hatch closes before E can place the bale
	# Neither a machine-held bale nor an already paid intake is loose.
	for held: bool in [true, false]:
		var other := JunkCube.create(BigNum.from_float(10.0), {})
		so.w.add_cube(other)
		other.set_carried(held)
		other.claimed = not held
	cube.gravity_scale = 0.0
	player.place_top_cube()
	get_tree().paused = true
	var from := cube.global_position
	so.persist_save()
	assert_true(GameState.orbit.lumi.cargo.carried.is_empty())
	assert_eq(GameState.orbit.cubes.size(), 1, "paused during the manual placement")
	if GameState.orbit.cubes.size() != 1:
		return
	var saved: Dictionary = GameState.orbit.cubes[0]
	assert_eq(saved.value, value)
	assert_almost_eq(float(saved.volume), load_size, 0.0001)
	var at := so.globe.from_dirh(saved.at)
	so.persist_save()
	assert_eq(GameState.orbit.cubes, [saved])
	assert_true(cube.carried, "saving never forces the live animation to finish")
	assert_eq(cube.global_position, from)
	get_tree().paused = false
	await get_tree().create_timer(0.28).timeout
	assert_false(cube.carried)
	assert_lt(cube.global_position.distance_to(at), 0.02, "save uses the actual landing spot")
	so.persist_save()
	assert_eq(GameState.orbit.cubes.size(), 1)
	assert_eq(GameState.orbit.cubes[0].value, value)
	assert_eq(GameState.stats.cubes_made, 1.0)


func test_a_bale_stays_rigid_on_lumis_spring_before_a_drop() -> void:
	var so := _orbit()
	var player: Patch = so.w.patch
	var cube := JunkCube.create(BigNum.from_float(8.0), {"lumpy": true})
	so.w.add_cube(cube)
	cube.gravity_scale = 0.0
	cube.global_position = player.global_position + Vector3(0.0, 0.5, -0.5)
	player.pick_up(cube)
	var fl := player.model._float
	fl.scale = Vector3(1.04, 0.92, 1.04)
	fl.rotation = Vector3(0.10, 0.64, -0.07)
	player._stack_sway = Vector2(0.14, -0.19)
	player._update_stack(0.06)
	var seat := fl.to_global(CarryPoint.of(player.model, player))
	assert_lt(player._stack_root.global_position.distance_to(seat), 0.002, "the tray rides the spring")
	assert_almost_eq(cube.global_basis.get_scale(), Vector3.ONE, Vector3.ONE * 0.0001, "a rigid box on the lift")
	player._update_stack(Patch.LIFT_TIME)
	assert_almost_eq(cube.global_basis.get_scale(), Vector3.ONE, Vector3.ONE * 0.0001, "the stack can tilt without stretching")
	player.place_top_cube()
	assert_almost_eq(cube.global_basis.get_scale(), Vector3.ONE, Vector3.ONE * 0.0001, "the whole arc keeps unit scale")
	await get_tree().create_timer(0.28).timeout
	assert_false(cube.carried)
	assert_false(cube._shape.disabled)
	assert_almost_eq(cube.global_basis.get_scale(), Vector3.ONE, Vector3.ONE * 0.0001, "the collision shape wakes at its natural size")
