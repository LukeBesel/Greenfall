extends GutTest
## Bug hunt, travel: Garden Mode keeps only the rocket's own outline clear, so the player's statue can stand
## where Lumi climbs out after a flight. He stepped down inside it.

const STATUE := Vector3(1.1, 2.4, 1.1)  # as DecorProps.statue()

var _hop: HubHop
var _lumi: Patch
var _cam: SphereCam
var _sm: SiteManager
var _terrain: SphereTerrain
var _pad: Transform3D
var _motion: bool


func before_each() -> void:
	_motion = Settings.reduced_motion
	Settings.reduced_motion = true  # his body is on the ground at once either way: no show
	_hop = HubHop.new()
	_lumi = Patch.new()
	_cam = SphereCam.new()
	_sm = autofree(SiteManager.new())
	add_child_autofree(_hop)
	add_child_autofree(_lumi)
	add_child_autofree(_cam)
	_lumi.set_physics_process(false)
	_lumi.enable_sphere(_cam.surface, _cam)
	var grid := SphereGrid.new()
	grid.radius_m = _cam.surface.radius
	_terrain = SphereTerrain.new(grid)
	_terrain.macro_amp = 0.0
	_terrain.detail_amp = 0.0
	var up := Vector3(0.38, 0.44, -0.81).normalized()  # no showpiece here: he faces north, the pad's -Z
	_sm.sites.append({"transform": Transform3D(SphereGrid.frame(up), _terrain.ground(up))})
	_pad = _sm.pad_xf(0)


func after_each() -> void:
	Settings.reduced_motion = _motion


## Something solid standing on the ground at `off` from the pad's middle.
func _stand(off: Vector3, size: Vector3) -> void:
	var n := Node3D.new()
	add_child_autofree(n)
	n.global_transform = Transform3D(_pad.basis.orthonormalized(), _terrain.ground((_pad * off).normalized()))
	EggProps.collider(n, size, Vector3(0, size.y * 0.5, 0))


## He climbs out of the rocket: where he stands, in the pad's frame. `early`: the side was chosen on the
## approach, before anything stood at the base.
func _climb_out(early: bool = false) -> Vector3:
	await wait_physics_frames(3)
	_hop.flying = true
	_hop._board(_pad, _lumi, _cam)
	if early:
		_hop._off = HubHop.STEP_OFF
		_hop._step_off(_sm, _lumi, _cam, _terrain, 0)
		_hop.flying = false
	else:
		_hop.cancel_departure(_sm, _lumi, _cam, _terrain, 0)
	return _pad.affine_inverse() * _lumi.global_position


func _in_something() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _lumi._shape.shape
	q.transform = _lumi._shape.global_transform
	q.collision_mask = PhysLayers.SOLID
	q.exclude = [_lumi.get_rid()]
	return not _lumi.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _out(at: Vector3) -> float:
	return Vector2(at.x, at.z).length()


func test_with_nothing_there_he_climbs_out_where_he_always_did() -> void:
	var at: Vector3 = await _climb_out()
	assert_almost_eq(at.x, HubHop.STEP_OFF.x, 0.05)
	assert_almost_eq(at.z, HubHop.STEP_OFF.z, 0.05)


func test_a_statue_there_sends_him_to_another_side() -> void:
	_stand(HubHop.STEP_OFF, STATUE)
	var at: Vector3 = await _climb_out()
	assert_false(_in_something(), "not in the statue")
	assert_between(_out(at), HubHop.SOLID_REACH_M + 0.5, 6.0, "beside the rocket, not in it")


func test_a_statue_the_approach_did_not_know_of() -> void:
	_stand(HubHop.STEP_OFF, STATUE)
	var at: Vector3 = await _climb_out(true)
	assert_false(_in_something(), "not in the statue")
	assert_between(_out(at), HubHop.SOLID_REACH_M + 0.5, 6.0, "beside the rocket, not in it")


func test_statues_on_both_sides_leave_him_the_back() -> void:
	_stand(HubHop.STEP_OFF, STATUE)
	_stand(HubHop.STEP_OFF * Vector3(-1, 1, 1), STATUE)
	var at: Vector3 = await _climb_out()
	assert_false(_in_something(), "in neither of them")
	assert_lt(at.z, 0.0)


func test_on_a_raised_deck_he_stays_on_it() -> void:
	_stand(Vector3.ZERO, Vector3(20, 0.75, 20))
	_stand(HubHop.STEP_OFF, STATUE)
	var at: Vector3 = await _climb_out()
	assert_false(_in_something(), "not in the statue")
	var ground: Vector3 = _terrain.ground(_lumi.global_position.normalized())
	assert_almost_eq((_lumi.global_position - ground).length() - _lumi.sphere_motor.ride_height, 0.75, 0.05, "on the deck")
	assert_lt(_out(at), 6.0)
