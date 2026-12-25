extends GutTest
## [perf] A robot looks up who is near it once a step and in fewer buckets (SphereSwarm.neighbor_bots,
## SphereBot.step). It finds the same robots, in the same order, as the search through all 27
## buckets did, so a crowd drives the same way to the last bit.

const R: float = 1840.0


## The search as it was: all 27 buckets round the robot, once for places and once for robots.
class OldSwarm extends SphereSwarm:
	func neighbors(me: SphereBot, radius_m: float) -> Array:
		var out: Array = []
		for b: SphereBot in neighbor_bots(me, radius_m):
			out.append(b.dir)
		return out

	func neighbor_bots(me: SphereBot, radius_m: float) -> Array[SphereBot]:
		_rebuild()
		var out: Array[SphereBot] = []
		var k: Vector3i = _key(me.dir)
		var lim: float = radius_m / surface.radius
		for dx: int in [-1, 0, 1]:
			for dy: int in [-1, 0, 1]:
				for dz: int in [-1, 0, 1]:
					var arr: Variant = _buckets.get(k + Vector3i(dx, dy, dz))
					if arr == null:
						continue
					for b: SphereBot in arr:
						if b != me and me.dir.angle_to(b.dir) < lim:
							out.append(b)
		return out


class CountingSwarm extends SphereSwarm:
	var asks: int = 0

	func neighbors(_me: SphereBot, _radius_m: float) -> Array:
		asks += 1
		return []

	func neighbor_bots(me: SphereBot, radius_m: float) -> Array[SphereBot]:
		asks += 1
		return super.neighbor_bots(me, radius_m)


func _bot(surface: SphereSurface, dir: Vector3, heading: Vector3 = Vector3.ZERO) -> SphereBot:
	var b := SphereBot.new()
	add_child_autofree(b)
	b.set_process(false)
	b.setup(surface, dir, heading)
	return b


func _near(rng: RandomNumberGenerator, centre: Vector3, spread_m: float) -> Vector3:
	return (centre + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * (spread_m / R)).normalized()


func test_the_same_robots_in_the_same_order_all_over_the_planet() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var surface := SphereSurface.new(R)
	var now := SphereSwarm.new(surface)
	var was := OldSwarm.new(surface)
	# Poles, edges of the bucket grid (an axis at 0) and places in between.
	for at: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3(1, 1, 0).normalized(), Vector3(-1, 2, -3).normalized(), Vector3(0.2, -0.7, 0.4).normalized()]:
		for i: int in 40:
			var b := _bot(surface, _near(rng, at, 12.0))
			now.bots.append(b)
			was.bots.append(b)
	var asked: int = 0
	var found: int = 0
	var wrong: int = 0
	for round_i: int in 4:
		now._frame = -1
		was._frame = -1
		now._rebuild()
		was._rebuild()
		if round_i > 0:  # they drive on after the buckets were filled, as in a frame of play
			for b: SphereBot in now.bots:
				b.dir = SphereMath.advance(b.dir, b.heading.rotated(b.dir, rng.randf() * TAU), rng.randf() * 1.9 / R)[0]
		for b: SphereBot in now.bots:
			for m: float in [0.5, 7.0, 8.0, 13.0, 20.0]:
				var a: Array[SphereBot] = now.neighbor_bots(b, m)
				asked += 1
				found += a.size()
				if a != was.neighbor_bots(b, m):
					wrong += 1
	assert_eq(wrong, 0, "%d searches, %d robots found" % [asked, found])
	assert_gt(found, asked, "the crowds are dense enough to mean something")


func test_a_step_looks_round_once() -> void:
	var surface := SphereSurface.new(R)
	var swarm := CountingSwarm.new(surface)
	var b := _bot(surface, Vector3.UP, Vector3.FORWARD)
	swarm.add(b)
	swarm.add(_bot(surface, SphereMath.advance(Vector3.UP, Vector3.FORWARD, 3.0 / R)[0]))
	b.go_to_point(Vector3.UP.rotated(Vector3.RIGHT, -0.02) * R)
	b.step(0.04)
	assert_eq(swarm.asks, 1)


func _drive(swarm: SphereSwarm) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bots: Array[SphereBot] = []
	for i: int in 30:
		var b := _bot(swarm.surface, _near(rng, Vector3.UP, 9.0))
		b.go_to_point(_near(rng, Vector3.UP, 14.0) * R)
		swarm.add(b)
		bots.append(b)
	var out: Array = []
	for i: int in 250:
		swarm._frame = -1  # a new frame
		for b: SphereBot in bots:
			if not b.has_goal() and i % 40 == 0:
				b.go_to_point(_near(rng, Vector3.UP, 14.0) * R)
			b.step(0.04)
			out.append(b.global_transform)
	return out


func test_a_crowd_drives_the_same_way() -> void:
	var now: Array = _drive(SphereSwarm.new(SphereSurface.new(R)))
	var was: Array = _drive(OldSwarm.new(SphereSurface.new(R)))
	assert_eq(now.size(), 7500)
	assert_true(now == was, "every place of every robot in 250 steps")


func test_what_it_costs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var surface := SphereSurface.new(R)
	var now := SphereSwarm.new(surface)
	var was := OldSwarm.new(surface)
	for i: int in 48:  # the most robot bodies there are (SphereCrew), spread over a yard
		var b := _bot(surface, _near(rng, Vector3(1, 2, 3).normalized(), 30.0))
		now.bots.append(b)
		was.bots.append(b)
	now.neighbor_bots(now.bots[0], 8.0)
	was.neighbor_bots(was.bots[0], 8.0)
	var t0: int = Time.get_ticks_usec()
	for i: int in 100:
		for b: SphereBot in was.bots:
			was.neighbors(b, 8.0)
			was.neighbor_bots(b, 8.0)
	var t1: int = Time.get_ticks_usec()
	for i: int in 100:
		for b: SphereBot in now.bots:
			var near: Array[Vector3] = []
			for nb: SphereBot in now.neighbor_bots(b, 8.0):
				near.append(nb.dir)
	var t2: int = Time.get_ticks_usec()
	gut.p("[cost] who is near, 48 robots: %.0f us a frame before, %.0f us now" % [(t1 - t0) / 100.0, (t2 - t1) / 100.0])
	pass_test("a printed timing, no verdict: other programs may be busy")
