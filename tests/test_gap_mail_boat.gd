extends GutTest
## Lumi at the wheel of Tidewell's mail boat (planet/planets/tidewell/mail_boat.gd): his own way of moving is
## changed for it and must come back, and the boat must never carry him onto land, where it would sit for good.

const Boat := preload("res://planet/planets/tidewell/mail_boat.gd")
const Lane := preload("res://planet/planets/tidewell/mail_lane.gd")
const TUNED: Array[String] = ["speed_mult", "boost_mult", "accel", "decel", "turn_rate", "ride_height"]
const DT: float = 1.0 / 60.0
const COAST: float = 0.09  # the wall of land is where |x| is under this


class Globe extends Node:
	var terrain: SphereTerrain


class Orbit extends Node:
	var globe := Globe.new()
	var crews: Variant = null
	var cam: Variant = null


class World extends Node3D:
	var patch: Patch
	var field: Variant = null
	var orbit := Orbit.new()


var _grid: SphereGrid
var _lane: Lane
var _world: World
var _lumi: Patch
var _boat: Boat


## A small globe that is all sea but for a wall of land from pole to pole.
func before_each() -> void:
	_grid = SphereGrid.for_freq(24, GlobeSpec.HEX_M)
	var cells := SphereCells.new(_grid.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(5)
	for c: int in _grid.cell_count():
		if absf(_grid.centers[c].x) < COAST:
			cells.state[c] = 1
	_lane = Lane.new()
	_lane.setup(_grid, cells, _grid.radius_m)
	_world = World.new()
	add_child_autofree(_world)
	_world.add_child(_world.orbit)
	_world.orbit.add_child(_world.orbit.globe)
	var terrain := SphereTerrain.new(_grid, 4471)
	_world.orbit.globe.terrain = terrain
	var surface := SphereSurface.new(terrain.R)
	surface.height_fn = terrain.height
	_lumi = Patch.new()
	_lumi.input = InputSource.new()
	_lumi.enable_sphere(surface, null)
	_world.add_child(_lumi)
	_lumi.set_physics_process(false)
	_lumi.world = _world
	_world.patch = _lumi
	_boat = Boat.new()
	_boat.world = _world
	_boat.lumi = _lumi
	_boat.cfg = JSON.parse_string(FileAccess.get_file_as_string("res://planet/planets/tidewell/mail_run.json"))["boat"]
	_boat.lane = _lane
	_boat.running = true
	_world.add_child(_boat)
	_boat.set_physics_process(false)


func _tuned() -> Dictionary:
	var out := {}
	for k: String in TUNED:
		out[k] = _lumi.sphere_motor.get(k)
	return out


func _afloat(p: Vector3) -> bool:
	return bool(_lane.open(_grid.cell_at_exact(p)))


## Sails toward `to` for some seconds. Returns how often he was on land meanwhile.
func _sail(to: Vector3, seconds: float) -> int:
	var ashore: int = 0
	for k: int in int(seconds / DT):
		_lumi.sphere_motor.step(_lumi, (to - _lumi.global_position.normalized()).normalized(), DT)
		_boat._physics_process(DT)
		ashore += 0 if _afloat(_lumi.global_position) else 1
	return ashore


func test_stepping_off_gives_him_back_as_he_was() -> void:
	var dir := Vector3(1, 0, 0)
	_boat.moor(dir, Vector3.UP)
	_lumi.place_on_sphere(_grid.radius_m * Vector3(1, 0.02, 0), Vector3.UP)
	var before := _tuned()
	_boat.board()
	assert_true(_boat.aboard)
	assert_false(_lumi.can_hop(), "no hops off the deck")
	assert_ne(_tuned(), before, "it steers like a boat")
	_boat.board()  # E twice
	_sail(Vector3(1, 1, 0).normalized(), 3.0)
	assert_gt(_lumi.global_position.normalized().angle_to(dir) * _grid.radius_m, 15.0, "it sails")
	_boat.leave(_world)
	_boat.leave(_world)
	assert_eq(_tuned(), before, "his own speed, turns and height again")
	assert_false(_lumi.has_meta("aboard"), "E and hops are his own again")
	assert_eq(_boat.get_parent(), _world, "the boat stays behind")
	assert_between(_lumi.global_position.distance_to(_boat.global_position), 1.0, 6.0, "beside him")
	# And the next ride starts from the same.
	_boat.board()
	_boat.leave(_world)
	assert_eq(_tuned(), before)


func test_full_speed_at_the_shore_never_ends_on_land() -> void:
	_boat.moor(Vector3(0.35, 0.1, 0.94).normalized(), Vector3(-1, 0, 0))
	_boat.board()
	assert_eq(_sail(Vector3(-0.35, 0.1, 0.94).normalized(), 12.0), 0, "straight at the wall")
	assert_lt(absf(_lumi.global_position.normalized().x), 0.2, "he got there")
	assert_eq(_sail(Vector3(0.02, 0.9, 0.3).normalized(), 8.0), 0, "along it and into it")
	var stuck: Vector3 = _lumi.global_position
	assert_eq(_sail(Vector3(1, 0, 0), 5.0), 0)
	assert_gt(_lumi.global_position.distance_to(stuck), 25.0, "and out to sea again")


func test_he_steps_off_on_the_side_that_is_water() -> void:
	var tried: int = 0
	for k: int in 60:
		var at := Vector3(COAST + 0.002 * k, 0.1, 0.98).normalized()
		for look: Vector3 in [Vector3.UP, Vector3.DOWN]:
			var side: Vector3 = look.cross(at).normalized()  # his right hand
			var p: Vector3 = at * _grid.radius_m
			if not _afloat(p) or _afloat(p + side * 2.8) or not _afloat(p - side * 2.8):
				continue
			tried += 1
			_boat.moor((p + look.slide(at).normalized() * Boat.STERN_M).normalized(), look)
			_boat.board()
			_lumi.sphere_motor.step(_lumi, Vector3.ZERO, DT)  # he turns to where the bow looks
			assert_gt(_lumi.global_basis.x.dot(side), 0.99, "the land is on his right")
			var wheel: Vector3 = _lumi.global_position
			_boat.leave(_world)
			assert_lt((_lumi.global_position - wheel).dot(side), -2.0, "he gets off to the left")
			assert_true(_afloat(_lumi.global_position), "onto the water")
	assert_gt(tried, 0, "a berth with land on one side was found")
