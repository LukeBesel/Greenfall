extends GutTest
## E takes the lowest bale of a stack first. The bales on it were asleep and stayed hanging in the air:
## the physics engine wakes nobody when the body under them goes (JunkCube._wake_touching).

const R: float = 600.0

var root: Node3D
var _was: Array


func before_each() -> void:
	_was = [JunkCube.planet_radius, JunkCube.ground_fn, JunkCube.near_fn]
	JunkCube.planet_radius = R
	JunkCube.ground_fn = func(up: Vector3) -> Vector3: return up * R
	JunkCube.near_fn = func(_p: Vector3) -> bool: return true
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


## Bales one on the other, at rest, the lowest first.
func _stack(n: int) -> Array[JunkCube]:
	var all: Array[JunkCube] = []
	for i: int in n:
		var c := JunkCube.create(BigNum.from_float(10.0), {"fill": 1.0, "colors": [Color(0.5, 0.45, 0.4)]})
		root.add_child(c)
		c.global_position = Vector3(0, R + c.size * (0.55 + 1.06 * i), 0)
		all.append(c)
	for k: int in 1200:
		if all.all(func(c: JunkCube) -> bool: return not c.is_physics_processing()):
			break
		await wait_physics_frames(1)
	for c: JunkCube in all:
		assert_false(c.is_physics_processing(), "at rest")
	return all


func _height(c: JunkCube) -> float:
	return c.global_position.y - R


func test_the_stack_comes_down_when_its_lowest_bale_is_picked_up() -> void:
	var s := await _stack(3)
	var was: Array[float] = [_height(s[1]), _height(s[2])]
	assert_gt(was[0], s[0].size, "the second lies on the first")
	s[0].set_carried(true)
	await wait_physics_frames(90)
	assert_lt(_height(s[1]), was[0] - 0.4, "the second fell")
	assert_lt(_height(s[2]), was[1] - 0.4, "and the third with it")


func test_the_same_when_a_machine_takes_it() -> void:
	var s := await _stack(2)
	var was: float = _height(s[1])
	s[0].claimed = true
	s[0].queue_free()
	await wait_physics_frames(90)
	assert_lt(_height(s[1]), was - 0.4)


## In a big heap of bales one that is taken must not wake them all.
func test_the_bales_beside_it_and_farther_off_sleep_on() -> void:
	var s := await _stack(1)
	var others: Array[JunkCube] = []
	for x: float in [s[0].size * 1.06, -s[0].size * 1.06, 3.0]:
		var c := JunkCube.create(BigNum.from_float(10.0), {"fill": 1.0, "colors": [Color(0.5, 0.45, 0.4)]})
		root.add_child(c)
		c.global_position = Vector3(x, R + c.size * 0.55, 0)
		others.append(c)
	for k: int in 1200:
		if others.all(func(c: JunkCube) -> bool: return not c.is_physics_processing()):
			break
		await wait_physics_frames(1)
	for c: JunkCube in others:
		assert_true(c.sleeping, "at rest")
	s[0].set_carried(true)
	for c: JunkCube in others:
		assert_false(c.is_physics_processing(), "not woken")
	await wait_physics_frames(10)
	for c: JunkCube in others:
		assert_true(c.sleeping, "and still asleep")
