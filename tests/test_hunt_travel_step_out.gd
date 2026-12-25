extends GutTest
## Bug hunt, travel: Garden Mode keeps only the rocket's own outline clear, so the player's statue can stand
## where Lumi climbs out after a flight. He stepped down inside it.

const STATUE := Vector3(1.1, 2.4, 1.1)  # as DecorProps.statue()


## The base's own frame: it sets out what the player put there while the veil covers the base.
class Garden extends HubFrame:
	var stand: Callable

	func _ready() -> void:
		set_process(false)
		add_to_group("hub_frame")

	func switch_to(_i: int) -> void:
		stand.call()


class Town extends Node3D:
	var character: BaseCharacter


class World extends Node3D:
	var patch: Patch


var _hop: HubHop
var _lumi: Patch
var _cam: SphereCam
var _sm: SiteManager
var _terrain: SphereTerrain
var _pad: Transform3D
var _motion: bool
var _defaults: Dictionary


func before_each() -> void:
	_motion = Settings.reduced_motion
	_defaults = HubPlan._data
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
	HubPlan._data = _defaults


## Something solid standing on the ground at `off` from the pad's middle. Its place comes last, as in Decor.
func _stand(off: Vector3, size: Vector3) -> void:
	var n := Node3D.new()
	EggProps.collider(n, size, Vector3(0, size.y * 0.5, 0))
	add_child_autofree(n)
	n.global_transform = Transform3D(_pad.basis.orthonormalized(), _terrain.ground((_pad * off).normalized()))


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


## The deck ends 3 m from the pad's middle, short of the place he would take first.
func test_on_a_raised_deck_he_stays_on_it() -> void:
	_stand(Vector3(3.5, 0, 0), Vector3(13, 0.75, 20))
	_stand(HubHop.STEP_OFF, STATUE)
	var at: Vector3 = await _climb_out()
	assert_false(_in_something(), "not in the statue")
	var ground: Vector3 = _terrain.ground(_lumi.global_position.normalized())
	assert_almost_eq((_lumi.global_position - ground).length() - _lumi.sphere_motor.ride_height, 0.75, 0.05, "on the deck")
	assert_lt(_out(at), 6.0)


## The rocket has just been built round him (or an old save has him where it stands).
func test_a_rocket_built_round_him_puts_him_beside_the_statue() -> void:
	_stand(HubHop.STEP_OFF, STATUE)
	var world: World = autofree(World.new())
	world.patch = _lumi
	var so: SliceOrbit = autofree(SliceOrbit.new())
	so.w = world
	so.cam = _cam
	so.globe = autofree(OrbitPlanet.new())
	so.globe.terrain = _terrain
	var sites := OrbitSites.new()
	sites.so = so
	sites.hop = _hop
	add_child_autofree(sites)
	sites.set_process(false)
	_lumi.place_on_sphere(_pad.origin, -_pad.basis.z)
	var ship: ShipModel = _hop.park(_pad)
	HubHop.set_solid(ship, true)
	await sites._step_out_of_ship(ship, _pad)
	var at: Vector3 = _pad.affine_inverse() * _lumi.global_position
	assert_false(_in_something(), "neither in the statue nor in the rocket")
	assert_between(_out(at), HubHop.SOLID_REACH_M + 0.5, 6.0, "beside the rocket")


## A whole flight to a base whose statue is set out under the veil: the side is chosen before the approach
## is seen, so the last picture of the flight and the first on foot are the same.
func _fly_in(local: bool) -> void:
	HubPlan._data = {"_default": {"hub_defaults": {"hop": {"spool_s": 0.0, "leg_s": 1.0, "land_s": 0.4, "fade_s": 0.2}}}}
	add_child(_sm)
	_sm.set_process(false)
	_sm.planet_id = "verdance"
	_lumi.input = SphereInput.new()
	var yard: SitePrefab = add_child_autofree(SitePrefab.new())
	yard.global_transform = _sm.sites[0]["transform"]
	yard.is_built = true
	yard.content = Node3D.new()
	yard.add_child(yard.content)
	var town := Town.new()  # a landmark to look at: each side has its own heading
	yard.content.add_child(town)
	town.character = BaseCharacter.new()
	town.add_child(town.character)
	town.character.showpiece = Vector3(-59, 8, 0)
	_sm.prefabs.append(yard)
	_pad = _sm.pad_xf(0)
	var garden := Garden.new()
	garden.stand = _stand.bind(HubHop.STEP_OFF, STATUE)
	add_child_autofree(garden)
	var last: Dictionary = {}
	var watch := func() -> void:
		if _hop.flying and _hop.progress == 1.0:
			last["heading"] = -_cam.frame.z
			last["focus"] = _cam.target.global_position
	get_tree().process_frame.connect(watch)
	if local:
		var far: Vector3 = _pad.origin.normalized().rotated(_pad.basis.z.normalized(), 1.35)
		_sm.sites.append({"transform": Transform3D(SphereGrid.frame(far), _terrain.ground(far))})
		assert_true(await _hop.hop_with(_sm, _lumi, _cam, _terrain, 1, 0))
	else:
		assert_true(await _hop.arrive_with(_sm, _lumi, _cam, _terrain, 0))
	get_tree().process_frame.disconnect(watch)
	assert_false(_in_something(), "not in the statue")
	assert_true(last.has("focus"), "the landing was seen")
	if last.has("focus"):
		assert_gt(_lumi.forward().dot(last["heading"]), 0.9999, "the view does not turn at the touchdown")
		assert_lt((_lumi.global_position + _cam.follow_focus_offset).distance_to(last["focus"]), 0.05, "nor jump to another side")


func test_a_flight_from_another_planet_turns_to_the_free_side_on_the_way_down() -> void:
	await _fly_in(false)


func test_a_flight_from_another_base_does_too() -> void:
	await _fly_in(true)
