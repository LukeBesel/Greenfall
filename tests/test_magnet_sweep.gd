extends GutTest
## The Magnet Arm should feed loose pieces to the normal scoop from any
## direction, without collecting or paying on its own.

const CELL := 50
var field: SphereField
var view: SphereJunkView
var origin: Vector3
var front: Vector3
var reach: float
var width: float
var radius: float


func before_each() -> void:
	var grid := SphereGrid.new()
	grid.generate(4)
	grid.radius_m = SphereGrid.radius_for(4, 10.0)
	var terrain := SphereTerrain.new(grid, 4471)
	view = autofree(SphereJunkView.new())
	_new_field(grid, terrain)
	origin = terrain.ground(grid.centers[CELL]) + grid.centers[CELL] * 0.2
	front = SphereGrid.frame(origin.normalized()).z
	reach = Economy.base_stat("scoop_reach")
	width = Economy.base_stat("scoop_width") + 3.0 * float(Economy.upgrade_defs.scoop_width.amount)
	radius = reach + float(Economy.upgrade_defs.magnet_arm.amount)


func _new_field(grid: SphereGrid, terrain: SphereTerrain) -> void:
	field = SphereField.new(grid, terrain, SphereCells.new(grid.cell_count()), 4471)
	field.materialize(CELL)
	# Isolate the last few loose pieces on a curved block. Move the real
	# field and its pickup transforms without creating a scene or camera.
	field.piece_alive.fill(0)
	field.hex_pieces[CELL].clear()
	view.sfield = field


func _place(pid: int, offset: Vector3) -> void:
	field.hex_pieces[CELL].append(pid)
	field.piece_alive[pid] = 1
	field.piece_size[pid] = Pace.SIZE_SMALL
	field.piece_vol[pid] = 0.8
	field.piece_embed[pid] = 0.0
	view.move_piece(pid, (origin + offset).normalized() * (origin.length() - 0.2))


func test_a_loose_piece_reaches_the_scoop_at_every_heading() -> void:
	# The pull depends only on the mouth's position. Test all headings
	# against that trajectory, recording the first opportunity to scoop.
	for hz: int in [60, 120]:
		field.hex_pieces[CELL].clear()
		_place(0, front * 2.0)
		var arm := Pace.MagnetArm.new()
		var left := PackedVector3Array()
		for deg: int in 360:
			left.append(front.rotated(origin.normalized(), deg_to_rad(deg)))
		var last := 0.0
		for tick: int in 2 * hz:
			arm.step(field, view, origin, radius, 1.0 / hz, 3, Pace.SIZE_LARGE)
			for i: int in range(left.size() - 1, -1, -1):
				if Pace.find_scoop_target(field, origin, left[i], reach, width, Pace.SIZE_LARGE) == 0:
					last = (tick + 1.0) / hz
					left.remove_at(i)
			if left.is_empty():
				break
		print("[magnet] %d Hz, %d/360 headings within 2 s, last pickup available at %.3f s" % [hz, 360 - left.size(), last])
		assert_eq(left.size(), 0, "the scoop reaches the settled piece even directly behind its mouth")
		assert_almost_eq(field.piece_vol[0], 0.8, 0.0001, "the pull alone takes no bite")
		assert_eq(field.piece_alive[0], 1)
		assert_eq(field.piece_xf[0].origin, field.piece_pos[0])


func test_nearby_pieces_behind_the_mouth_cannot_monopolize_the_arm() -> void:
	for i: int in 4:
		_place(i, -front * (0.6 + 0.4 * i))
	var old := field.piece_pos[3]
	var arm := Pace.MagnetArm.new()
	arm.step(field, view, origin, radius, 0.01, 3, Pace.SIZE_LARGE)
	assert_eq(field.piece_pos[3], old, "the first arm has only three slots")
	var taken := 0
	for tick: int in 240:
		arm.step(field, view, origin, radius, 1.0 / 120.0, 3, Pace.SIZE_LARGE)
		var pid := Pace.find_scoop_target(field, origin, front, reach, width, Pace.SIZE_LARGE)
		if pid >= 0:
			field.remove_piece(pid)
			taken += 1
		if taken == 4:
			break
	assert_eq(taken, 4, "clearing the first three frees a slot for the fourth")


func test_a_moving_scoop_catches_the_last_three_pieces_in_their_own_block(
		treads: int = use_parameters([0, 4, 6, 11])) -> void:
	# The arm must also keep up when the front row runs out and Lumi
	# returns to the faster scoop-walk speed (last case).
	var move: Dictionary = Economy.read_json("res://data/patch.json").move
	var speed := Economy.stat("move_speed", {"tread_speed": treads})
	speed *= float(move.scoop_walk if treads == 11 else move.scoop_work)
	var motion := front * speed
	var dt := 1.0 / 120.0
	var arm := Pace.MagnetArm.new()
	var taken := 0
	var side := front.cross(origin.normalized())
	var previous := PackedVector3Array()
	for i: int in 3:
		_place(i, -front * 1.4 + side * (i - 1) * 0.25)
		previous.append(field.piece_pos[i])
	var fastest := 0.0
	for tick: int in 3 * 120:
		var mouth := (origin + motion * tick * dt).normalized() * origin.length()
		arm.step(field, view, mouth, radius, dt, 3, Pace.SIZE_LARGE, motion)
		for i: int in 3:
			fastest = maxf(fastest, previous[i].distance_to(field.piece_pos[i]) / dt)
			previous[i] = field.piece_pos[i]
		var pid := Pace.find_scoop_target(field, mouth, front, reach, width, Pace.SIZE_LARGE)
		if pid >= 0:
			assert_eq(field.hex_at_exact(field.piece_pos[pid]), CELL)
			field.remove_piece(pid)
			taken += 1
		if taken == 3:
			break
	if treads == 0:
		assert_lt(fastest, 2.22, "base working speed keeps the original pull limit")
	assert_eq(taken, 3)


func _face_edge(neighbor: int) -> Vector3:
	front = field.grid.centers[neighbor].slide(origin.normalized()).normalized()
	return (field.grid.centers[CELL] + field.grid.centers[neighbor]).normalized() * origin.length()


func test_boost_cannot_tow_a_loose_piece_over_its_block_border() -> void:
	var edge := _face_edge(field.grid.neighbors(CELL)[0])
	_place(0, edge - origin - front * 0.25)
	var start := field.piece_pos[0]
	assert_eq(field.hex_at_exact(start), CELL)
	var arm := Pace.MagnetArm.new()
	var motion := front * 8.0
	var dt := 1.0 / 120.0
	var fastest := 0.0
	for tick: int in 36:
		var mouth := (edge + front * 0.5 + motion * tick * dt).normalized() * origin.length()
		var at := field.piece_pos[0]
		arm.step(field, view, mouth, radius, dt, 3, Pace.SIZE_LARGE, motion, true)
		fastest = maxf(fastest, field.piece_pos[0].distance_to(at) / dt)
	assert_gt(start.distance_to(field.piece_pos[0]), 0.15, "the arm still works during a boost")
	assert_lt(fastest, 2.22, "travel speed cannot accelerate the pull")
	assert_eq(field.hex_at_exact(field.piece_pos[0]), CELL)
	assert_eq(field.piece_hex[0], CELL)
	assert_eq(field.piece_alive[0], 1)


func test_a_piece_already_over_the_border_can_be_pulled_back_home() -> void:
	var neighbor: int = field.grid.neighbors(CELL)[0]
	var edge := _face_edge(neighbor)
	_place(0, edge - origin + front * 0.4)
	assert_eq(field.hex_at_exact(field.piece_pos[0]), neighbor)
	var arm := Pace.MagnetArm.new()
	for tick: int in 60:
		arm.step(field, view, edge - front, radius, 1.0 / 120.0, 3, Pace.SIZE_LARGE)
	assert_eq(field.hex_at_exact(field.piece_pos[0]), CELL)
	assert_eq(field.piece_hex[0], CELL)


func test_recheck_lift_and_block_access_before_the_next_pull() -> void:
	for i: int in 3:
		_place(i, -front * (0.8 + 0.2 * i))
	var arm := Pace.MagnetArm.new()
	arm.step(field, view, origin, radius, 0.01, 3, Pace.SIZE_SMALL)
	var old := field.piece_pos.duplicate()
	field.piece_size[0] = Pace.SIZE_LARGE
	field.piece_embed[1] = 0.8
	field.locked[CELL] = true
	arm.step(field, view, origin, radius, 0.01, 3, Pace.SIZE_SMALL)
	assert_eq(field.piece_pos, old, "an acquired piece on a locked block stays put")
	field.locked.erase(CELL)
	arm.step(field, view, origin, radius, 0.01, 3, Pace.SIZE_SMALL)
	assert_eq(field.piece_pos[0], old[0])
	assert_eq(field.piece_pos[1], old[1])
	assert_ne(field.piece_pos[2], old[2])


func test_change_of_field_replaces_the_pull_list_immediately() -> void:
	_place(0, front * -1.2)
	var arm := Pace.MagnetArm.new()
	arm.step(field, view, origin, radius, 0.01, 3, Pace.SIZE_LARGE)
	# The next place reuses the old ID for a piece outside the radius.
	_new_field(field.grid, field.terrain)
	_place(0, front * (radius + 0.5))
	_place(1, -front)
	var old := field.piece_pos.duplicate()
	arm.step(field, view, origin, radius, 0.01, 3, Pace.SIZE_LARGE)
	assert_eq(field.piece_pos[0], old[0])
	assert_ne(field.piece_pos[1], old[1])


func test_auto_collect_finds_the_closest_free_piece_behind_lumi() -> void:
	_place(0, front * 1.9)
	_place(1, -front * 0.8)
	assert_eq(Pace.MagnetArm.nearest_loose(field, origin, reach, Pace.SIZE_SMALL), 1)
	field.piece_embed[1] = 1
	assert_eq(Pace.MagnetArm.nearest_loose(field, origin, reach, Pace.SIZE_SMALL), 0)
	field.locked[CELL] = true
	assert_eq(Pace.MagnetArm.nearest_loose(field, origin, reach, Pace.SIZE_SMALL), -1)


func test_finishing_a_yard_prefers_marked_loose_junk_only_within_reach() -> void:
	_place(0, -front * 0.6)
	_place(1, front * 1.7)
	_place(2, front * 2.2)
	field.piece_hex[0] = CELL + 1
	assert_eq(Pace.MagnetArm.nearest_loose(field, origin, 3.0, Pace.SIZE_SMALL), 0)
	assert_eq(Pace.MagnetArm.nearest_loose(field, origin, 3.0, Pace.SIZE_SMALL, CELL), 1)
	var arm := Pace.MagnetArm.new()
	arm.step(field, view, origin, 3.0, 0.01, 1, Pace.SIZE_SMALL, Vector3.ZERO, false, CELL)
	assert_eq(arm._ids, PackedInt32Array([1]))
	assert_eq(Pace.MagnetArm.nearest_loose(field, origin, 1.0, Pace.SIZE_SMALL, CELL), 0)
	field.piece_embed[1] = 1
	field.piece_size[2] = Pace.SIZE_LARGE
	assert_eq(Pace.MagnetArm.nearest_loose(field, origin, 3.0, Pace.SIZE_SMALL, CELL), 0)
