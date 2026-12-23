extends GutTest
## What is built a little at a time in play shares one allowance a frame on a slow computer
## (systems/frame_share.gd), and the cheaper looks give the same answers as the full ones.


func before_each() -> void:
	FrameShare.forced = 1
	FrameShare._spent = 0
	FrameShare._served.clear()
	FrameShare._frame = Engine.get_process_frames()


func after_each() -> void:
	FrameShare.forced = -1
	FrameShare._spent = 0
	FrameShare._served.clear()


func _next() -> void:
	FrameShare.next_frame(FrameShare._frame + 1, 0)


func test_all_workers_together_stay_in_one_allowance() -> void:
	var got: int = 0
	for who: StringName in [&"a", &"b", &"c", &"d"]:
		var us: int = FrameShare.take(who, 2000)
		got += us
		FrameShare.used(who, us)
	assert_eq(got, FrameShare.SLOW_US)


func test_nobody_waits_for_long() -> void:
	# take() looks at the engine's frame number: keep it from starting a new frame by itself.
	var last: int = 0
	for i: int in 30:
		FrameShare._frame = Engine.get_process_frames()
		FrameShare._spent = FrameShare.SLOW_US  # somebody always takes all of it
		FrameShare._served[&"late"] = FrameShare._frame - (i - last)
		if FrameShare.take(&"late", 2000) > 0:
			assert_eq(i - last, FrameShare.WAIT_FRAMES)
			last = i
	assert_gt(last, 20)


func test_a_long_piece_of_work_is_paid_back() -> void:
	FrameShare.used(&"a", 3 * FrameShare.SLOW_US)
	_next()
	assert_eq(FrameShare._spent, 2 * FrameShare.SLOW_US)
	_next()
	_next()
	assert_eq(FrameShare._spent, 0)


func test_a_fast_computer_and_checks_without_a_screen_do_not_share() -> void:
	FrameShare.forced = -1
	FrameShare.used(&"b", 100000)
	assert_eq(FrameShare.take(&"a", 2000), 2000)


func test_closer_than_agrees_with_the_measured_gap() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var near: int = 0
	for i: int in 1500:
		var xfs: Array[Transform3D] = []
		var sizes: Array[Vector2] = []
		for k: int in 2:
			var tilt := Basis(Vector3(1, 0, 0), rng.randf_range(-0.03, 0.03)) * Basis(Vector3.UP, rng.randf() * TAU)
			xfs.append(Transform3D(tilt.scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(rng.randf_range(-14, 14), rng.randf_range(-1, 1), rng.randf_range(-14, 14))))
			sizes.append(Vector2(rng.randf_range(1, 18), rng.randf_range(1, 15)))
		var full: bool = Hinterland.rect_gap(xfs[0], sizes[0], xfs[1], sizes[1]) < Hinterland.MIN_GAP_M
		near += 1 if full else 0
		if Hinterland.closer_than(xfs[0], sizes[0], xfs[1], sizes[1], Hinterland.MIN_GAP_M) != full:
			fail_test("pair %d differs" % i)
			return
	assert_between(near, 100, 1400, "both answers came up")


func _box(world: Node3D, at: Vector3, size: float, ground: bool) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.WORLD if ground else PhysLayers.PROP
	if ground:
		body.add_to_group("ground")
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3.ONE * size
	body.add_child(shape)
	world.add_child(body)
	body.global_position = at
	return body


func test_a_cell_is_empty_only_when_no_spot_in_it_is_covered() -> void:
	var grid := SphereGrid.for_hex_size(7, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	var f := SphereField.new(grid, SphereTerrain.new(grid, 4471), cells, 4471)
	var c: int = grid.cell_at(Vector3(0.4, 0.6, -0.7).normalized())
	var world := Node3D.new()
	add_child_autofree(world)
	var at: Vector3 = f.terrain.ground(grid.centers[c])
	var up: Vector3 = at.normalized()
	_box(world, at - up * 20.0, 40.0, true)
	_box(world, at + SphereGrid.frame(up).x * 60.0, 2.0, false)
	await wait_physics_frames(2)
	var look := HexLeftovers.new()
	look.field = f
	look.space = world.get_world_3d().direct_space_state
	look._ray.collision_mask = PhysLayers.SOLID
	look._pq.shape = BoxShape3D.new()
	look._pq.collision_mask = PhysLayers.SOLID
	(look._pq.shape as BoxShape3D).size = Vector3.ONE * HexLeftovers.BOX_M
	assert_false(look.anything_in(c), "ground, and a box 60 m away")
	var rim: Vector3 = at + SphereGrid.frame(up).z * f.hex_size * 0.95
	_box(world, rim, 1.0, false)
	await wait_physics_frames(2)
	assert_true(look.covered(rim), "the box covers its spot")
	assert_true(look.anything_in(c), "and the cell is not empty")
