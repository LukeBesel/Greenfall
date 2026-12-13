extends GutTest


func test_dock_approach_flies_nose_first_and_stops_at_the_collar() -> void:
	var start := Vector3(10, -46, 16)
	var contact := Vector3(13.0, 8.0 - CradleShip.radius_at(CradleShip.DOCK_Z) - 0.62, 0.0)
	var last := Homecoming.dock_pose(start, contact, 0.0)
	assert_eq(last.origin, start)
	var worst_alignment := 1.0
	var worst_roll := 1.0
	var closest := INF
	for i: int in range(1, 121):
		var pose := Homecoming.dock_pose(start, contact, i / 120.0)
		var travel := pose.origin - last.origin
		worst_alignment = minf(worst_alignment, pose.basis.z.normalized().dot(travel.normalized()))
		worst_roll = minf(worst_roll, pose.basis.x.normalized().dot(last.basis.x.normalized()))
		closest = minf(closest, contact.y - (pose * Homecoming.dock_nose()).y)
		last = pose
	assert_gt(worst_alignment, 0.999, "the nose tracks actual movement through the bend")
	assert_gt(worst_roll, 0.999, "the ship keeps its roll as the approach becomes vertical")
	assert_gt(closest, -0.001, "the nose never penetrates the docking collar")
	assert_lt((last * Homecoming.dock_nose()).distance_to(contact), 0.001)
	assert_lt(last.basis.z.normalized().distance_to(Vector3.UP), 0.001)
	assert_eq(Homecoming.dock_pose(start, contact, 1.2), last, "hold the dock until the cut")


func test_the_pilot_carries_the_seedlings_forward_and_sets_them_down_once() -> void:
	var lumi := PatchModel.new()
	lumi.preview_variant = "aurora"
	add_child_autofree(lumi)
	lumi.set_process(false)
	lumi.holding = true
	var table := Vector3(0, Homecoming.TABLE_TOP, 0)
	var last := Vector3.ZERO
	var greatest_step := 0.0
	var lowest_over_table := INF
	var travel := Homecoming.vault_pose(5.8).origin - Homecoming.vault_pose(0.0).origin
	# The hover lift is vertical. Check heading on the deck and clearance separately.
	assert_gt((-Homecoming.vault_pose(0.0).basis.z).dot(travel.slide(Vector3.UP).normalized()), 0.99)
	for i: int in 201:
		var t := i / 24.0
		lumi.transform = Homecoming.vault_pose(t)
		lumi.holding = t < Homecoming.TRAY_DOWN_S
		lumi._process(1.0 / 24.0)
		var hand := lumi.claw_point() + Vector3.UP * 0.02
		var tray := Homecoming.tray_position(hand, table, t)
		if tray.z + 0.21 >= -0.535:  # 42 cm tray crossing the planter rim
			lowest_over_table = minf(lowest_over_table, tray.y)
		if i == 96:
			assert_eq(tray, hand, "the tray travels with the same claw as in the opening")
			assert_lt(lumi.to_local(tray).z, 0.0, "the seedlings are in front of the pilot")
		if t > 5.0:
			greatest_step = maxf(greatest_step, tray.distance_to(last))
		last = tray
	assert_lt(greatest_step, 0.065, "no single-frame jump from the claw to the table")
	assert_gte(lowest_over_table, table.y - 0.001, "the tray clears the planter rim")
	assert_lt(last.distance_to(table), 0.001, "the tray stays put after the claw moves away")
