extends GutTest
## The cheaper lookups of a busy crew give the same answers as the plain ones.


func test_a_robot_sees_the_same_obstacles_from_its_own_list() -> void:
	var surface := SphereSurface.new(300.0)
	var swarm := SphereSwarm.new(surface)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var up := Vector3.UP
	var circles: Array = []
	for i: int in 300:
		var way := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		circles.append([SphereMath.advance(up, way, rng.randf_range(0.0, 90.0) / surface.radius)[0], rng.randf_range(0.2, 9.0)])
	swarm.obstacles = circles
	var bot := SphereBot.new()
	add_child_autofree(bot)
	bot.setup(surface, up)
	bot.set_process(false)
	swarm.add(bot)
	var found: int = 0
	for i: int in 200:
		bot.dir = SphereMath.advance(bot.dir, SphereMath.any_perpendicular(bot.dir).rotated(bot.dir, i * 0.02), 0.4 / surface.radius)[0]
		for r: float in [12.0, 0.02]:
			var plain: Array = swarm.obstacles_near(bot.dir, r)
			found += plain.size()
			assert_eq(swarm.obstacles_round(bot, r), plain)
		if i == 100:  # the crew hands over a new list
			swarm.obstacles = circles.slice(0, 150)
	assert_gt(found, 200, "there was something to find")
	swarm.remove(bot)
	assert_true(swarm._nearby.is_empty(), "a robot that leaves is forgotten")
