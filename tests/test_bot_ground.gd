extends GutTest
## [perf] A robot asks for the height of the ground under it three times a step while it drives
## (it was four) and not at all while it stands (SphereBot._apply_transform). It stands and leans
## exactly as it did.

var _grid: SphereGrid
var _land: SphereTerrain
var _asked: int = 0


## The robot as it was: the ground asked for again in every step.
class OldBot extends SphereBot:
	func _apply_transform(delta: float) -> void:
		var n: Vector3 = surface.ground_normal(dir)
		_normal = n if delta <= 0.0 else SphereMath.slerp_safe(_normal, n, SphereMath.damp(8.0, delta))
		var up_v: Vector3 = SphereMath.slerp_safe(dir, _normal, tilt)
		global_transform = Transform3D(SphereMath.basis_from_up_fwd(up_v, heading), surface.ground(dir) + dir * hover)


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)
	_land = SphereTerrain.new(_grid, 7)
	var high := PackedFloat32Array()
	for c: int in _grid.cell_count():
		high.append(fposmod(c * 0.618, 1.0))
	_land.set_cell_elevation(high, 4.0, 0.5)
	assert_false(_land.reserve_site(100, 30.0, 20.0).is_empty())


func _surface() -> SphereSurface:
	var s := SphereSurface.new(_grid.radius_m)
	s.height_fn = func(d: Vector3) -> float:
		_asked += 1
		return _land.height(d)
	return s


func _bot(b: SphereBot, at: Vector3) -> SphereBot:
	add_child_autofree(b)
	b.set_process(false)
	b.setup(_surface(), at)
	return b


func test_the_same_places_and_leans_driving_and_standing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var wrong: int = 0
	var steps: int = 0
	for k: int in 12:  # on the level yard, on its slope and out on the hills
		var at: Vector3 = (_grid.centers[100] + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * (rng.randf() * 80.0 / _grid.radius_m)).normalized()
		var now: SphereBot = _bot(SphereBot.new(), at)
		var was: SphereBot = _bot(OldBot.new(), at)
		for i: int in 240:
			if i in [20, 130]:  # drive, stand, drive again, stand
				var to: Vector3 = (at + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * (6.0 / _grid.radius_m)).normalized()
				now.go_to_point(to * _grid.radius_m)
				was.go_to_point(to * _grid.radius_m)
			var dt: float = rng.randf_range(0.01, 0.1)
			now.step(dt)
			was.step(dt)
			steps += 1
			if now.global_transform != was.global_transform:
				wrong += 1
	assert_eq(wrong, 0, "of %d steps" % steps)


func test_a_standing_robot_does_not_ask_again() -> void:
	var b: SphereBot = _bot(SphereBot.new(), _grid.centers[140])
	b.step(0.04)
	_asked = 0
	for i: int in 50:
		b.step(0.04)
	assert_eq(_asked, 0, "standing")
	b.dir = (b.dir + b.heading * 0.001).normalized()
	b.step(0.04)
	assert_eq(_asked, 3, "a new place: its height and two beside it for the lean")


func test_another_ground_is_asked_for() -> void:
	var b: SphereBot = _bot(SphereBot.new(), Vector3.UP)
	var r: float = _grid.radius_m
	b.surface.height_fn = func(_d: Vector3) -> float: return 5.0
	b.step(0.04)
	assert_almost_eq(b.global_position.length(), r + 5.0, 0.01)
	b.surface.height_fn = Callable()
	b.step(0.04)
	assert_almost_eq(b.global_position.length(), r, 0.01)
	b.setup(SphereSurface.new(r * 0.5), Vector3.UP)
	assert_almost_eq(b.global_position.length(), r * 0.5, 0.01, "a smaller planet under the same direction")


func test_what_it_costs() -> void:
	var now: SphereBot = _bot(SphereBot.new(), _grid.centers[300])
	var was: SphereBot = _bot(OldBot.new(), _grid.centers[300])
	var us: Array[float] = []
	for drives: bool in [true, false]:
		for b: SphereBot in [was, now]:
			var side: Vector3 = b.heading * (0.05 / _grid.radius_m)
			var t0: int = Time.get_ticks_usec()
			for i: int in 2000:
				if drives:
					b.dir = (b.dir + side).normalized()
				b._apply_transform(0.04)
			us.append((Time.get_ticks_usec() - t0) / 2000.0)
	gut.p("[cost] a robot put on its ground: driving %.1f us before, %.1f us now; standing %.1f us before, %.1f us now" % us)
	pass_test("a printed timing, no verdict: other programs may be busy")
