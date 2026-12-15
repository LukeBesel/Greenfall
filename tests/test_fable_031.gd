extends GutTest
## [f031] Routes round machine footprints by robot size (systems/fable/f031/footprint_route.gd)
## and the swept tests and rising-model rule in SphereObstacles. The same checks in the real
## start yard, with real drives: tools/fable/f031/run_probe.gd (docs/fable/F031.md).

const FootprintRoute := preload("res://systems/fable/f031/footprint_route.gd")
const R: float = 1840.49  # Verdance
const BODIES: Dictionary = {"scoopie": 0.35, "haulbug": 0.45, "frost_plow": 0.6, "scrap_cutter": 0.65}

var _o := Vector3(0.7059, 0.1689, -0.6879).normalized()


func _route() -> FootprintRoute:
	return FootprintRoute.new(_o, R)


## A footprint as SphereObstacles.footprints() gives it, from plane metres.
func _rect(fr: FootprintRoute, c: Vector2, hx: float, hy: float) -> Array:
	var d: Vector3 = fr.to_dir(c)
	var ax: Vector3 = SphereMath.tangent(fr.to_dir(c + Vector2(1, 0)) - d, d).normalized() * hx
	var ay: Vector3 = d.cross(ax).normalized() * hy
	return [d, ax, ay, SphereObstacles.FP_RECT]


## A square pen of thin walls round the origin, `half` m to the wall centres, with one gap of
## `gap` m in the middle of its west wall.
func _pen(fr: FootprintRoute, half: float, gap: float) -> Array:
	var t: float = 0.15
	var side: float = (half + t - gap * 0.5) * 0.5
	return [
		_rect(fr, Vector2(half, 0), t, half + t), _rect(fr, Vector2(0, half), half + t, t), _rect(fr, Vector2(0, -half), half + t, t),
		_rect(fr, Vector2(-half, gap * 0.5 + side), t, side), _rect(fr, Vector2(-half, -gap * 0.5 - side), t, side)]


func _box_node(size: Vector3, scale_v: Vector3) -> Node3D:
	var surface := SphereSurface.new(R)
	var root := Node3D.new()
	add_child_autofree(root)
	root.global_transform = Transform3D(SphereMath.basis_from_up_fwd(_o, SphereMath.any_perpendicular(_o)), _o * R)
	var model := Node3D.new()
	model.scale = scale_v
	root.add_child(model)
	var body := StaticBody3D.new()
	model.add_child(body)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = Vector3(0, size.y * 0.5, 0)
	body.add_child(cs)
	root.set_meta("surface", surface)
	return root


# --- SphereObstacles ---------------------------------------------------------------------------

func test_a_machine_still_rising_is_an_obstacle_at_every_frame() -> void:
	var grown: Node3D = _box_node(Vector3(3.5, 3.2, 3.5), Vector3.ONE)
	var full: Array = SphereObstacles.circles(grown, grown.get_meta("surface"))
	assert_gt(full.size(), 0)
	# The Telescope's rise: 0.02 at the build, 0.24 on a slow first frame (3.2 m x 0.24 is under MIN_H).
	for sy: float in [0.02, 0.1, 0.24, 0.28, 0.45]:
		var rising: Node3D = _box_node(Vector3(3.5, 3.2, 3.5), Vector3(1, sy, 1))
		var got: Array = SphereObstacles.circles(rising, rising.get_meta("surface"))
		assert_eq(got.size(), full.size(), "squashed to %.2f along its up axis: the same circles as when grown" % sy)
		assert_eq(SphereObstacles.footprints(rising, rising.get_meta("surface")).size(), 1, "and one footprint (%.2f)" % sy)


func test_low_and_small_shapes_are_still_walked_over() -> void:
	var kerb: Node3D = _box_node(Vector3(4, 0.3, 1), Vector3.ONE)
	assert_eq(SphereObstacles.circles(kerb, kerb.get_meta("surface")).size(), 0, "a kerb")
	var toy: Node3D = _box_node(Vector3(3, 3, 3), Vector3.ONE * 0.2)
	assert_eq(SphereObstacles.circles(toy, toy.get_meta("surface")).size(), 0, "a prop scaled down whole (0.6 m tall) is not a rising machine")
	var slab: Node3D = _box_node(Vector3(4, 1.2, 4), Vector3(1, 0.6, 1))
	assert_eq(SphereObstacles.circles(slab, slab.get_meta("surface")).size(), 0, "a slab flattened a little (0.72 m) stays low")


func test_swept_clearance_sees_the_post_the_endpoints_miss() -> void:
	var fr := _route()
	var a: Vector3 = fr.to_dir(Vector2(-10, 0))
	var b: Vector3 = fr.to_dir(Vector2(10, 0))
	var post: Array = [[fr.to_dir(Vector2(0, 0.2)), 0.4]]
	assert_gt(minf(a.angle_to(post[0][0]), b.angle_to(post[0][0])) * R - 0.4, 9.0, "both ends are far from it")
	assert_almost_eq(SphereObstacles.swept_clearance(a, b, post, R), -0.2, 0.01, "the run cuts 0.2 m into it")
	assert_almost_eq(SphereObstacles.path_clearance(a, [fr.to_dir(Vector2(0, 3)), b], post, R), 2.26, 0.03, "a bend round it clears")


func test_swept_clearance_holds_for_one_tick_of_a_slow_robot() -> void:
	# 2.7 cm: a Scoopie's step at 60 Hz. Vector3 maths lost the arc's plane here and read 0.15 m
	# for a post a metre to the side.
	var fr := _route()
	var worst: float = 0.0
	for i: int in 400:
		var at := Vector2(-6.0 + 0.027 * i, 0.0).rotated(0.37)
		var a: Vector3 = fr.to_dir(at)
		var b: Vector3 = fr.to_dir(at + Vector2(0.027, 0).rotated(0.37))
		var post: Vector3 = fr.to_dir(Vector2(0, 1.0).rotated(0.37))
		var want: float = minf(a.angle_to(post), b.angle_to(post)) * R - 0.3
		worst = maxf(worst, absf(SphereObstacles.swept_clearance(a, b, [[post, 0.3]], R) - want))
	assert_lt(worst, 0.02, "within 2 cm of the end distance on every step past the post")


func test_footprints_keep_a_thin_wall_thin() -> void:
	var wall: Node3D = _box_node(Vector3(3.0, 2.0, 0.3), Vector3.ONE)
	var surface: SphereSurface = wall.get_meta("surface")
	var fps: Array = SphereObstacles.footprints(wall, surface)
	assert_eq(fps.size(), 1)
	assert_almost_eq((fps[0][1] as Vector3).length(), 1.5, 0.01)
	assert_almost_eq((fps[0][2] as Vector3).length(), 0.15, 0.01)
	var circ: Array = SphereObstacles.circles(wall, surface)
	assert_gt(float(circ[0][1]), 0.7, "the steering circles for the same wall bulge over half a metre past each face")
	var beside: Vector3 = surface.up_at(wall.to_global(Vector3(0, 0, 1.0)))
	assert_almost_eq(SphereObstacles.footprint_clearance(beside, fps, R), 0.85, 0.02, "a metre off its centre line is 0.85 m clear")
	assert_lt(SphereObstacles.footprint_clearance(surface.up_at(wall.global_position), fps, R), 0.0, "inside is negative")


# --- FootprintRoute ----------------------------------------------------------------------------

func test_a_gap_is_open_or_shut_by_robot_size() -> void:
	# Soundness is exact (swept tests); the finest grid step (0.25 m) bounds what is found.
	for kind: String in BODIES:
		var body: float = BODIES[kind]
		var smallest: float = INF
		for step: int in 31:
			var gap: float = 0.6 + 0.05 * step
			var fr := _route()
			fr.set_footprints("pen", _pen(fr, 4.0, gap))
			var r: Dictionary = fr.plan(fr.to_dir(Vector2(-9, 1.5)), fr.to_dir(Vector2(0.5, -1.0)), body)
			if gap < 2.0 * body:
				assert_false(r["ok"], "%s (%.2f m wide) must not pass a %.2f m gap" % [kind, 2.0 * body, gap])
				assert_eq(r["why"], "unreachable")
			elif gap >= 2.0 * body + 0.45:
				assert_true(r["ok"], "%s passes a %.2f m gap" % [kind, gap])
			if bool(r["ok"]):
				smallest = minf(smallest, gap)
				assert_gte(float(r["min_clear_m"]), body, "and every leg keeps its body clear")
		gut.p("%s: body %.2f m, narrowest gap passed %.2f m (its width %.2f m)" % [kind, body, smallest, 2.0 * body])
		assert_lte(smallest, 2.0 * body + 0.45)


func test_circles_shut_a_passage_the_walls_leave_open() -> void:
	# Two real thin walls side by side, 1.2 m between their faces: a Scoopie (0.7 m) fits.
	var surface := SphereSurface.new(R)
	var fps: Array = []
	var discs: Array = []
	for z: float in [-0.75, 0.75]:
		var wall: Node3D = _box_node(Vector3(7.0, 2.0, 0.3), Vector3.ONE)
		wall.global_position += wall.global_basis.z * z
		fps.append_array(SphereObstacles.footprints(wall, surface))
		discs.append_array(SphereObstacles.circles(wall, surface))
	var from: Vector3 = fps[0][0]
	from = (from + (fps[0][1] as Vector3).normalized() * 9.0 / R).normalized()
	var mid: Vector3 = ((fps[0][0] as Vector3) + (fps[1][0] as Vector3)).normalized()
	var by_walls := _route()
	by_walls.set_footprints("w", fps)
	var r: Dictionary = by_walls.plan(from, mid, 0.35)
	assert_true(r["ok"], "Scoopie: down the passage between the walls themselves")
	assert_eq(float(r["goal_moved_m"]), 0.0, "to the very middle")
	assert_false(bool(by_walls.plan(from, mid, 0.65)["ok"]) and float(by_walls.plan(from, mid, 0.65)["goal_moved_m"]) == 0.0, "Scrap Cutter (1.3 m): not into a 1.2 m passage")
	var by_circles := _route()
	by_circles.set_circles("w", discs)
	var c: Dictionary = by_circles.plan(from, mid, 0.35)
	assert_true(not bool(c["ok"]) or float(c["goal_moved_m"]) > 0.0, "read as steering circles the same passage is shut even for a Scoopie")


func test_a_new_machine_reroutes_and_its_removal_restores() -> void:
	var fr := _route()
	fr.set_circles("town", [[fr.to_dir(Vector2(0, 30)), 2.0]])
	var a: Vector3 = fr.to_dir(Vector2(-12, 0))
	var b: Vector3 = fr.to_dir(Vector2(12, 0))
	var before: Dictionary = fr.plan(a, b, 0.45)
	assert_eq((before["path"] as Array).size(), 1, "open ground: one straight run")
	assert_true(fr.holds(a, before["path"], 0.45))
	var v: int = fr.version
	# The telescope's drum (r 1.75 m) lands on the line: stand-in gone, real model in.
	fr.set_circles("home", [[fr.to_dir(Vector2(0, 0.3)), 1.75]])
	assert_gt(fr.version, v, "the change is visible to a held route")
	assert_false(fr.holds(a, before["path"], 0.45), "the old run now cuts the drum")
	var after: Dictionary = fr.plan(a, b, 0.45)
	assert_true(after["ok"])
	assert_gte(SphereObstacles.path_clearance(a, after["path"], [[fr.to_dir(Vector2(0, 0.3)), 1.75]], R), 0.45, "the new route clears it, checked on the globe")
	# Shortest way round a disc of 1.75 + 0.45 + slack: two tangents and an arc.
	var grown: float = 1.75 + 0.45 + FootprintRoute.SLACK_M
	var tangent: float = sqrt(144.0 + 0.09 - grown * grown)
	var best: float = 2.0 * tangent + grown * (PI - 2.0 * acos(grown / sqrt(144.09)))  # passing on the far side of the offset costs a little more
	assert_lt(float(after["length_m"]), best * 1.04, "within 4%% of the shortest way round (%.2f m)" % best)
	fr.clear("home")
	assert_eq((fr.plan(a, b, 0.45)["path"] as Array).size(), 1, "removed: straight again")
	assert_true(fr.has_group("town"))


func test_start_inside_a_new_footprint_leaves_by_the_near_side() -> void:
	var fr := _route()
	fr.set_footprints("m", [_rect(fr, Vector2(0, 0), 2.0, 1.0)])
	var r: Dictionary = fr.plan(fr.to_dir(Vector2(1.6, 0.7)), fr.to_dir(Vector2(10, 6)), 0.45)
	assert_true(r["ok"])
	assert_gt(float(r["start_moved_m"]), 0.0)
	assert_lt(float(r["start_moved_m"]), 1.6, "out by the nearest edge")
	assert_gte(float(r["min_clear_m"]), 0.45, "clear from there on")
	var deep: Dictionary = fr.plan(fr.to_dir(Vector2(0, 0)), fr.to_dir(Vector2(10, 6)), 0.45)
	assert_true(deep["ok"], "1 m from the long edge is inside SNAP_M")
	fr.set_footprints("m", [_rect(fr, Vector2(0, 0), 9.0, 9.0)])
	assert_eq(fr.plan(fr.to_dir(Vector2(0, 0)), fr.to_dir(Vector2(20, 6)), 0.45)["why"], "start_inside", "deep in a building is said, not guessed")


func test_real_bots_drive_the_route_without_clipping() -> void:
	var surface := SphereSurface.new(R)
	var fr := _route()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var circles: Array = []
	for i: int in 60:
		var p := Vector2(rng.randf_range(-22, 22), rng.randf_range(-22, 22))
		if p.length() > 3.0:
			circles.append([fr.to_dir(p), rng.randf_range(0.3, 2.2)])
	fr.set_circles("yard", circles)
	var spots: Array[Vector3] = []
	for i: int in 16:
		var p := Vector2.from_angle(TAU * i / 16.0) * (28.0 if i % 2 == 0 else 2.0)
		spots.append(fr.to_dir(p))
	for kind: String in ["scoopie", "haulbug", "scrap_cutter"]:
		var body: float = float(SphereRobotKinds.profile(kind)["body"])
		var driven: int = 0
		for i: int in spots.size():
			var a: Vector3 = spots[i]
			var b: Vector3 = spots[(i + 5) % spots.size()]
			if fr.clearance(fr.to_plane(a), 3.0) < 1.3 or fr.clearance(fr.to_plane(b), 3.0) < 1.3:
				continue
			var plan: Dictionary = fr.drive(a, b, body, maxf(1.5, SphereRobotKinds.speed(kind, 0) * 0.5))
			if not bool(plan["ok"]) or bool(plan["tight"]):
				continue
			var path: Array[Vector3] = plan["path"]
			var sw := SphereSwarm.new(surface)
			sw.obstacles = circles
			var bot: SphereBot = autofree(SphereBot.new())
			bot.setup(surface, a, SphereMath.heading_to(a, path[0], Vector3.ZERO))
			SphereRobotKinds.apply(bot, kind, 0)
			sw.add(bot)
			bot.go_via(path)
			var clear: float = INF
			var prev: Vector3 = bot.dir
			var ticks: int = 0
			while bot.has_goal() and ticks < 6000:
				bot.step(1.0 / 60.0)
				ticks += 1
				clear = minf(clear, SphereObstacles.swept_clearance(prev, bot.dir, circles, R))
				prev = bot.dir
			assert_false(bot.has_goal(), "%s arrives (trip %d)" % [kind, i])
			assert_gte(clear, body, "%s keeps its body off every circle while it drives (trip %d: %.2f m)" % [kind, i, clear])
			driven += 1
		assert_gt(driven, 5, "%s: enough trips driven" % kind)


func test_routes_on_a_crowded_yard_stay_inside_the_time_budget() -> void:
	var fr := _route()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var circles: Array = []
	for i: int in 900:
		circles.append([fr.to_dir(Vector2(rng.randf_range(-90, 90), rng.randf_range(-90, 90))), rng.randf_range(0.3, 1.6)])
	fr.set_circles("town", circles)
	var ok: int = 0
	var worst_expand: int = 0
	for i: int in 40:
		var r: Dictionary = fr.plan(fr.to_dir(Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40))), fr.to_dir(Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40))), 0.45)
		worst_expand = maxi(worst_expand, int(r["expanded"]))
		if bool(r["ok"]):
			ok += 1
			assert_gte(float(r["min_clear_m"]), 0.45)
		else:
			assert_has(["unreachable", "budget", "start_inside", "goal_inside"], r["why"])
	assert_gt(ok, 20)
	assert_lte(worst_expand, 4 * FootprintRoute.MAX_EXPAND + 4, "the search is bounded")
