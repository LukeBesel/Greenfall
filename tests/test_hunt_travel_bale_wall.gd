extends GutTest
## Bug hunt, travel: a bale put down in front of a house wall went through the wall and lay in the house.
## On the flat ground the wall was looked for (JunkCube.free_spot), on the round planets it was not.

const R: float = 1840.0


class Yard extends Node3D:
	var field: Variant = null


var _yard: Yard
var _lumi: Patch
var _fr := Transform3D(Basis.IDENTITY, Vector3(0, R, 0))


func before_each() -> void:
	_yard = Yard.new()
	add_child_autofree(_yard)
	var cubes := Node3D.new()
	cubes.name = "Cubes"
	_yard.add_child(cubes)
	_lumi = Patch.new()
	_lumi.input = InputSource.new()
	_lumi.enable_sphere(SphereSurface.new(R), null)
	_yard.add_child(_lumi)
	_lumi.world = _yard
	_lumi.set_physics_process(false)
	_lumi.sphere_motor.place(_lumi, _fr.origin, Vector3.FORWARD)


## A wall of a house, its near side `near` m from Lumi's middle towards `way`.
func _wall(way: Vector3, near: float, high: float = 4.0) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.WORLD
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(4, high, 0.3)
	b.add_child(cs)
	_yard.add_child(b)
	b.global_transform = _fr * Transform3D(Basis.looking_at(way), way * (near + 0.15) + Vector3.UP * high * 0.5)


## He puts a bale down: where it goes, in his own frame (he faces -Z).
func _put_down() -> Vector3:
	var c := JunkCube.create(BigNum.from_float(10.0), {"fill": 1.0})
	_yard.get_node("Cubes").add_child(c)
	c.global_position = _lumi.global_position + Vector3(0, 0.5, 1.0)
	_lumi.pick_up(c)
	_lumi.place_top_cube()
	return _fr.affine_inverse() * (c.get_meta(Patch.DROP_POSE) as Transform3D).origin


func test_in_front_of_a_wall_the_bale_stays_on_his_side() -> void:
	_wall(Vector3.FORWARD, 1.2)
	await wait_physics_frames(3)
	var at: Vector3 = _put_down()
	assert_gt(at.z, -1.2, "not in the wall")
	assert_lt(at.z, -0.5, "and still in front of him")


func test_right_at_the_wall_it_goes_beside_him() -> void:
	_wall(Vector3.FORWARD, 0.55)
	await wait_physics_frames(3)
	var at: Vector3 = _put_down()
	assert_gt(at.z, -0.5, "not in the house")
	assert_gt(absf(at.x), 0.65, "and not where he stands")


func test_in_a_corner_it_goes_to_the_open_side() -> void:
	_wall(Vector3.FORWARD, 0.55)
	_wall(Vector3.RIGHT, 0.55)
	await wait_physics_frames(3)
	var at: Vector3 = _put_down()
	assert_lt(at.x, -0.65)


func test_in_the_open_and_over_a_low_wall_it_goes_ahead_as_before() -> void:
	await wait_physics_frames(3)
	assert_almost_eq(_put_down().z, -1.25, 0.01)
	_wall(Vector3.FORWARD, 1.1, 0.6)
	await wait_physics_frames(3)
	var at: Vector3 = _put_down()
	assert_almost_eq(at.z, -1.25, 0.01, "set down on the low wall")
	assert_gt(at.y, 0.6)
