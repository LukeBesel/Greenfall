extends GutTest
## Robots have a body (BotHull): they stay out of Lumi, of one another and of solid things, and none of
## that leaves a robot standing for good.

const DT := 1.0 / 30.0
var surf: SphereSurface
var swarm: SphereSwarm


func before_each() -> void:
	surf = SphereSurface.new(500.0)
	swarm = SphereSwarm.new(surf)


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, surf.radius, z).normalized()


func _bot(kind: String, from: Vector3, to: Vector3) -> SphereBot:
	var b := SphereBot.new()
	add_child_autofree(b)
	b.set_process(false)
	b.setup(surf, from, SphereSteer.seek(from, to, Vector3.RIGHT))
	SphereRobotKinds.apply(b, kind, 0)
	b.kind = kind
	b.hull = BotHull.size_of(kind)
	b.swarm = swarm
	swarm.add(b)
	b.go_to_point(surf.ground(to))
	return b


func _lumi(x: float, z: float) -> void:
	swarm.lumi_at = _at(x, z)
	swarm.lumi_pos = surf.ground(swarm.lumi_at)
	swarm.lumi = [swarm.lumi_at, BotHull.LUMI_M]


func _deep_in_lumi(b: SphereBot) -> float:
	return BotHull.depth(b.dir, b.heading, b.hull, swarm.lumi[0], swarm.lumi[1], surf.radius)[1]


func _wall(x: float, z: float, size: Vector3, layer: int) -> void:
	var w := StaticBody3D.new()
	w.collision_layer = layer
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	c.shape = box
	w.add_child(c)
	add_child_autofree(w)
	w.global_position = surf.ground(_at(x, z))


func test_every_robot_has_a_size() -> void:
	for t: Dictionary in Economy.robot_cfg["types"]:
		assert_true(BotHull.SIZE.has(str(t["id"])), "%s has its size in BotHull.SIZE" % t["id"])


func test_a_nose_is_deep_before_the_middle_is() -> void:
	var hull := BotHull.size_of("scoopie")
	var ahead := _at(0.0, -1.2)
	assert_gt(float(BotHull.depth(Vector3.UP, Vector3.FORWARD, hull, ahead, 0.5, 500.0)[1]), 0.1)
	assert_lt(float(BotHull.depth(Vector3.UP, Vector3.RIGHT, hull, ahead, 0.5, 500.0)[1]), 0.0)


func test_robots_drive_round_lumi(kind: String = use_parameters(["scoopie", "haulbug", "scrap_cutter"])) -> void:
	for x: float in [0.0, 0.3, -0.5]:
		swarm.bots.clear()
		_lumi(x, 0.0)
		var b := _bot(kind, _at(0, 12), _at(0, -12))
		var deepest := -INF
		var t := 0.0
		while b.has_goal() and t < 25.0:
			b.step(DT)
			t += DT
			deepest = maxf(deepest, _deep_in_lumi(b))
		assert_lt(deepest, 0.03, "%s stays out of him" % kind)
		assert_false(b.has_goal(), "%s gets past him" % kind)


func test_lumi_is_no_wall_when_he_hops_over_or_is_away() -> void:
	_lumi(0, 0)
	var b := _bot("scoopie", _at(0, 2), _at(0, -12))
	assert_true(BotHull.meets_lumi(b))
	swarm.lumi_pos = surf.ground(swarm.lumi_at) + swarm.lumi_at * 2.0
	assert_false(BotHull.meets_lumi(b), "hopping over it")
	swarm.lumi = []
	assert_false(BotHull.meets_lumi(b), "in his rocket")


func test_a_nose_stays_out_of_a_wall() -> void:
	_lumi(8, 3)
	_wall(0, 0, Vector3(6, 4, 1), PhysLayers.WORLD)
	await wait_physics_frames(2)
	var b := _bot("scoopie", _at(0, 6), _at(0, 0.9))
	var nearest := INF
	for k: int in 90:
		b.step(DT)
		nearest = minf(nearest, b.dir.angle_to(_at(0, 0)) * surf.radius)
	# The wall's face is half a metre from its middle, the robot's nose 0.87 m from its own.
	assert_gt(nearest, 0.5 + 0.87 - 0.12)


func test_held_for_good_it_passes_a_small_thing() -> void:
	_lumi(8, 3)
	_wall(0, 0, Vector3(5, 2, 1), PhysLayers.PROP)
	await wait_physics_frames(2)
	var b := _bot("scoopie", _at(0, 6), _at(0, -8))
	var t := 0.0
	while b.has_goal() and t < 25.0:
		b.step(DT)
		t += DT
	assert_false(b.has_goal(), "no crate stops it for ever")
