extends GutTest
## [bughunt] A base goes up a level round Lumi: on Ochre the site office (25 by 22 m) appears where he
## stands. It is roomier than the pocket the rescue looks for, so he stayed shut in for good.
## SiteManager lets him out after every rebuild, and the rescue knows an indoors.

const BIG := Vector3(25, 8, 22)


class World extends Node3D:
	var field: SphereField
	var orbit: Variant = null


var _world: World
var _sm: SiteManager
var _p: SitePrefab
var _lumi: Patch
var _was: String


func before_each() -> void:
	_was = PlanetCfg.current
	PlanetCfg.current = "ochre"
	var grid := SphereGrid.for_hex_size(7, 10.0)
	_world = World.new()
	_world.field = SphereField.new(grid, SphereTerrain.new(grid, 4471), SphereCells.new(grid.cell_count()), 4471)
	add_child_autofree(_world)
	var t: TargetReach = TargetReach.for_field(_world.field)
	var dir := Vector3.UP
	for k: int in 400:
		dir = Vector3(sin(k * 1.7), 2.0 + cos(k * 2.3), sin(k * 0.9)).normalized()
		if t.escapes(dir):
			break
	_p = SitePrefab.new()
	_p.planet_id = "ochre"
	_p.builder = func(root: Node3D, stage: int, _r: float) -> void:
		if stage < 2:
			return
		for wall: Array in [[Vector3(0, BIG.y, 0), Vector3(BIG.x, 1.0, BIG.z)],
				[Vector3(BIG.x * 0.5, BIG.y * 0.5 - 1.0, 0), Vector3(0.4, BIG.y + 2.0, BIG.z)], [Vector3(-BIG.x * 0.5, BIG.y * 0.5 - 1.0, 0), Vector3(0.4, BIG.y + 2.0, BIG.z)],
				[Vector3(0, BIG.y * 0.5 - 1.0, BIG.z * 0.5), Vector3(BIG.x, BIG.y + 2.0, 0.4)], [Vector3(0, BIG.y * 0.5 - 1.0, -BIG.z * 0.5), Vector3(BIG.x, BIG.y + 2.0, 0.4)]]:
			_slab(root, wall[0], wall[1])
		if stage > 2:  # and a store room in the middle of it
			for x: float in [-2.0, 2.0]:
				_slab(root, Vector3(x, 1.0, 0), Vector3(0.4, 4.0, 4.4))
				_slab(root, Vector3(0, 1.0, x), Vector3(4.4, 4.0, 0.4))
	_world.add_child(_p)
	_p.global_transform = Transform3D(SphereGrid.frame(dir), _world.field.terrain.ground(dir))
	_p.build()
	_lumi = Patch.new()
	_lumi.input = InputSource.new()
	var surface := SphereSurface.new(_world.field.terrain.R)
	surface.height_fn = _world.field.terrain.height
	_lumi.enable_sphere(surface, null)
	_world.add_child(_lumi)
	_lumi.world = _world
	_lumi.set_physics_process(false)
	_lumi.place_on_sphere(_p.global_position, _p.global_basis.x)
	_sm = SiteManager.new()
	_sm.set_process(false)
	_world.add_child(_sm)
	_sm.prefabs = [_p]
	_sm.focus_node = _lumi


func _slab(root: Node3D, at: Vector3, size: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	(m.mesh as BoxMesh).size = size
	m.position = at
	root.add_child(m)


func after_each() -> void:
	PlanetCfg.current = _was


func _inside() -> bool:
	var at: Vector3 = _p.global_transform.affine_inverse() * _lumi.global_position
	return at.y < BIG.y and absf(at.x) < BIG.x * 0.5 and absf(at.z) < BIG.z * 0.5


func test_he_is_let_out_of_the_building_that_went_up_round_him() -> void:
	_sm._on_built(0, _p)
	await wait_physics_frames(6)
	assert_true(_inside(), "an open yard: he stays where he is")
	_p.set_stage(2)
	assert_true(_inside(), "the office stands round him")
	await wait_physics_frames(8)
	assert_false(_inside(), "he is outside it")


func test_a_room_inside_a_room_is_left_for_the_open_not_for_the_next_room() -> void:
	_sm._on_built(0, _p)
	await wait_physics_frames(6)
	_p.set_stage(3)
	await wait_physics_frames(8)
	assert_false(_inside(), "out of the store room and out of the office")


func test_the_rescue_knows_an_indoors() -> void:
	_p.set_stage(2)  # nobody tells him: a save from inside
	await wait_physics_frames(3)
	assert_true(_lumi.is_indoors())
	for k: int in 800:
		_lumi._pocket_watch(1.0 / 120.0, true, _lumi.forward())
	assert_false(_inside(), "seconds of pushing at the walls lift him out")
	assert_false(_lumi.is_indoors())


func test_under_a_roof_or_by_a_wall_is_not_indoors() -> void:
	var yard := Node3D.new()
	_p.add_child(yard)
	for b: Array in [[Vector3(0, 4, 0), Vector3(12, 1.0, 12)], [Vector3(-3, 2, 0), Vector3(0.4, 4, 12)], [Vector3(3, 2, 0), Vector3(0.4, 4, 12)]]:
		_slab(yard, b[0], b[1])
	SitePrefab.collision_for(yard, _p)
	await wait_physics_frames(3)
	assert_false(_lumi.is_indoors(), "a roof between two walls")
	_lumi.step_out_of_buildings()
	assert_true(_inside(), "and nothing moves him")
