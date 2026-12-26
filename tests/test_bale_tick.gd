extends GutTest
## [grow] A bale at rest on the round planet costs no script time each physics tick (JunkCube._rest,
## RestWatch), and wakes for everything that used to reach it: a push, a carrier, a claim, Lumi near.

const R: float = 600.0

var root: Node3D
var _near: bool = true
var _was: Array


func before_each() -> void:
	_was = [JunkCube.planet_radius, JunkCube.ground_fn, JunkCube.near_fn]
	_near = true
	JunkCube.planet_radius = R
	JunkCube.ground_fn = func(up: Vector3) -> Vector3: return up * R
	JunkCube.near_fn = func(_p: Vector3) -> bool: return _near
	root = Node3D.new()
	add_child_autofree(root)
	var g := StaticBody3D.new()
	g.collision_layer = PhysLayers.WORLD
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(60, 1, 60)
	gs.shape = gb
	gs.position = Vector3(0, R - 0.5, 0)
	g.add_child(gs)
	root.add_child(g)


func after_each() -> void:
	JunkCube.planet_radius = _was[0]
	JunkCube.ground_fn = _was[1]
	JunkCube.near_fn = _was[2]


func _bale(x: float) -> JunkCube:
	var c := JunkCube.create(BigNum.from_float(10.0), {"fill": 1.0, "colors": [Color(0.5, 0.45, 0.4)]})
	root.add_child(c)
	c.global_position = Vector3(x, R + 0.4, 0)
	return c


func _settle(c: JunkCube) -> void:
	for k: int in 900:
		if not c.is_physics_processing():
			return
		await wait_physics_frames(1)


func test_a_bale_that_has_settled_stops_ticking_and_a_push_wakes_it() -> void:
	var c := _bale(0.0)
	assert_true(c.is_physics_processing())
	await _settle(c)
	assert_false(c.is_physics_processing(), "asleep on the ground")
	assert_false(c.parked)
	c.apply_central_impulse(Vector3(0, 6.0 * c.mass, 0))
	await wait_physics_frames(4)
	assert_true(c.is_physics_processing(), "up in the air again")
	await _settle(c)
	assert_false(c.is_physics_processing(), "and at rest again")
	assert_almost_eq(c.global_position.y, R + (c._shape.shape as BoxShape3D).size.y * 0.5, 0.05)


func test_carrying_and_claiming_wake_it_at_once() -> void:
	var c := _bale(0.0)
	await _settle(c)
	c.set_carried(true)
	assert_true(c.is_physics_processing(), "picked up")
	await wait_physics_frames(60)
	assert_true(c.is_physics_processing(), "never at rest in the arms")
	c.set_carried(false)
	await _settle(c)
	assert_false(c.is_physics_processing())
	c.claimed = true
	assert_true(c.is_physics_processing(), "a machine takes it")


func test_a_bale_left_behind_sleeps_and_wakes_when_lumi_comes() -> void:
	var c := _bale(0.0)
	_near = false
	await wait_physics_frames(JunkCube.PARK_EVERY + 4)
	assert_true(c.parked)
	assert_true(c.freeze)
	assert_false(c.is_physics_processing())
	await wait_physics_frames(JunkCube.REST_EVERY * 2)
	assert_true(c.parked, "still asleep: nobody near")
	_near = true
	await wait_physics_frames(JunkCube.REST_EVERY + 2)
	assert_false(c.parked, "awake within one round")
	assert_false(c.freeze)


func test_the_watch_keeps_its_list_right_as_bales_come_and_go() -> void:
	_near = false
	var all: Array[JunkCube] = []
	for i: int in 12:
		all.append(_bale(i * 1.5 - 8.0))
	await wait_physics_frames(JunkCube.PARK_EVERY + 4)
	var w: JunkCube.RestWatch = JunkCube._watch
	assert_eq(w.bales.size(), 12)
	all[3].free()
	all[11].free()
	all[0].claimed = true
	assert_eq(w.bales.size(), 9)
	for i: int in w.bales.size():
		assert_eq(w.bales[i]._rest_i, i)
	_near = true
	await wait_physics_frames(JunkCube.REST_EVERY + 2)
	for i: int in [1, 2, 4, 5, 6, 7, 8, 9, 10]:
		assert_false(all[i].parked, "bale %d woke" % i)


func test_the_scale_still_reaches_every_bale_on_its_pad() -> void:
	var d := Depot.new()
	d.set_physics_process(false)
	root.add_child(d)
	d.global_transform = Transform3D(Basis(Vector3(1, 0, 0), 0.7), Vector3(4, R, -3))
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var on: int = 0
	for k: int in 4000:
		var p: Vector3 = d.global_position + Vector3(r.randf_range(-4, 4), r.randf_range(-4, 4), r.randf_range(-4, 4))
		if d.pad_contains(p):
			on += 1
			assert_true(p.distance_squared_to(d.global_position) <= d._reach_sq())
	assert_gt(on, 50)
	JunkCube.planet_radius = 0.0
	assert_eq(d._reach_sq(), INF, "the flat game's pad has no ceiling here")


func test_a_bale_knocked_up_as_the_ship_leaves_does_not_hang_in_the_air() -> void:
	var c := _bale(0.0)
	await _settle(c)
	c.apply_central_impulse(Vector3(0, 12.0 * c.mass, 0))
	await wait_physics_frames(20)
	assert_gt(c.global_position.y, R + 1.5, "on its way up")
	_near = false
	await wait_physics_frames(JunkCube.PARK_EVERY + 2)
	assert_true(c.parked)
	assert_almost_eq(c.global_position.y, R + c.size * 0.55, 0.05, "asleep on the ground")
