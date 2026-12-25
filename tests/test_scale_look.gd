extends GutTest
## [perf] A scale watches the bales near it in every physics tick and all the others five times a
## second (Depot._bales_at_hand). A bale on its plate is still taken in the same tick as before.

const R: float = 600.0
const DT: float = 1.0 / 60.0

var root: Node3D
var _was: Array


## Writes down what it would take, and takes nothing.
class Notes extends Depot:
	var takes: Array = []
	var tick: int = 0

	func _swallow(cube: JunkCube) -> void:
		takes.append([tick, cube.get_instance_id()])


## The scale as it was: every bale in the world in every tick.
class OldNotes extends Notes:
	func _bales_at_hand(_delta: float) -> Array:
		return get_tree().get_nodes_in_group("junk_cube")


func before_each() -> void:
	_was = [JunkCube.planet_radius, JunkCube.ground_fn, JunkCube.near_fn]
	JunkCube.planet_radius = R
	root = Node3D.new()
	add_child_autofree(root)


func after_each() -> void:
	JunkCube.planet_radius = _was[0]
	JunkCube.ground_fn = _was[1]
	JunkCube.near_fn = _was[2]


func _scale(d: Depot) -> Depot:
	d.bare = true
	root.add_child(d)
	d.set_physics_process(false)
	d.global_position = Vector3(0, R, 0)
	return d


## A bale that goes where the test says.
func _bale(at: Vector3) -> JunkCube:
	var c := JunkCube.create(BigNum.from_float(10.0), {"fill": 1.0, "colors": [Color(0.5, 0.45, 0.4)]})
	root.add_child(c)
	c.freeze = true
	c.set_physics_process(false)
	c.global_position = at
	return c


func _somewhere(rng: RandomNumberGenerator, wide: float) -> Vector3:
	return Vector3(rng.randf_range(-wide, wide), R + rng.randf_range(0.0, 2.0), rng.randf_range(-wide, wide))


func test_every_bale_is_taken_in_the_same_tick() -> void:
	var now: Notes = _scale(Notes.new())
	var was: Notes = _scale(OldNotes.new())
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var bales: Array[JunkCube] = []
	var speed: Array[Vector3] = []
	for i: int in 60:
		bales.append(_bale(_somewhere(rng, 25.0)))
		speed.append(Vector3.ZERO)
	for t: int in 1500:
		for i: int in bales.size():
			if rng.randf() < 0.02:  # lies still, rolls, is thrown at up to 35 m/s
				var way := Vector3(rng.randfn(), 0, rng.randfn()).normalized()
				speed[i] = [Vector3.ZERO, way * 2.0, way * 12.0, way * 35.0][rng.randi() % 4]
			var p: Vector3 = bales[i].global_position + speed[i] * DT
			if Vector2(p.x, p.z).length() > 30.0:
				speed[i] = -speed[i]
			else:
				bales[i].global_position = p
			if rng.randf() < 0.01:
				bales[i].carried = not bales[i].carried
			if rng.randf() < 0.002:
				bales[i].claimed = not bales[i].claimed
		if t % 50 == 20:  # one is pressed right on the plate, or somewhere else
			bales.append(_bale(_somewhere(rng, 1.5 if t % 100 == 20 else 25.0)))
			speed.append(Vector3.ZERO)
		if t % 70 == 30 and t % 50 != 20:  # one is sold elsewhere; not as another appears (the third test)
			var gone: int = rng.randi() % bales.size()
			bales[gone].free()
			bales.remove_at(gone)
			speed.remove_at(gone)
		for d: Notes in [now, was]:
			d.tick = t
			d._physics_process(DT)
	assert_gt(was.takes.size(), 200, "bales did cross the plate")
	assert_true(now.takes == was.takes, "%d takes now, %d before" % [now.takes.size(), was.takes.size()])


func test_most_bales_are_left_alone() -> void:
	var d: Depot = _scale(Notes.new())
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for i: int in 60:
		_bale(Vector3(40.0 + i, R, 0))
	var near := _bale(Vector3(3, R, 0))
	assert_eq(d.call("_bales_at_hand", DT), [near])


func test_a_bale_that_appears_as_another_goes_waits_a_fifth_of_a_second_at_most() -> void:
	var d: Notes = _scale(Notes.new())
	var far := _bale(Vector3(90, R, 0))
	d._physics_process(DT)
	far.free()
	_bale(Vector3(0, R + 0.4, 0))  # as many bales as before: nothing tells the scale
	var ticks: int = 0
	while d.takes.is_empty() and ticks < 60:
		d._physics_process(DT)
		ticks += 1
	assert_lte(ticks * DT, 0.2 + DT * 1.5)


func test_what_it_costs() -> void:
	var now: Notes = _scale(Notes.new())
	var was: Notes = _scale(OldNotes.new())
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i: int in 150:
		_bale(_somewhere(rng, 60.0) + Vector3(70, 0, 0))
	var us: Array[float] = []
	for d: Depot in [was, now]:
		var t0: int = Time.get_ticks_usec()
		for i: int in 600:
			d._physics_process(DT)
		us.append((Time.get_ticks_usec() - t0) / 600.0)
	gut.p("[cost] one scale, 150 bales lying about: %.1f us a tick before, %.1f us now" % us)
	pass_test("a printed timing, no verdict: other programs may be busy")
