extends GutTest
## The Auto-baler's model (assets/yard/baler.glb, systems/camp/machines/baler_model.gd): the game
## mounts the file's three parts under the nodes it animates, lit, with the Low mesh on Low.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()


func _baler() -> AutoBaler:
	var b := AutoBaler.new()
	add_child_autofree(b)
	b.process_mode = Node.PROCESS_MODE_DISABLED
	return b


func _tris(m: Mesh) -> int:
	var n: int = 0
	for s: int in m.get_surface_count():
		@warning_ignore("integer_division")
		n += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


func _lit(node: MeshInstance3D) -> bool:
	for s: int in node.mesh.get_surface_count():
		if node.mesh.surface_get_material(s).resource_name in ["Lamp", "Pilot"]:
			return node.get_surface_override_material(s) == null
	return false


func _mesh(part: String) -> Mesh:
	return YardModels.mesh(BalerModel.GLB, part)


func test_the_file_has_three_parts_at_three_detail_levels() -> void:
	var near: int = 0
	var low: int = 0
	var far: int = 0
	for part: String in ["Body", "Head", "Bars"]:
		for end: String in ["", "Low", "Far"]:
			assert_not_null(_mesh(part + end), part + end)
			var mat := _mesh(part + end).surface_get_material(0) as BaseMaterial3D
			assert_true(mat.vertex_color_use_as_albedo, "%s%s is painted by its vertex colours" % [part, end])
		var n: int = _tris(_mesh(part))
		var l: int = _tris(_mesh(part + "Low"))
		assert_between(float(l) / n, 0.1, 0.36, "%s Low is about a quarter (%d of %d)" % [part, l, n])
		near += n
		low += l
		far += _tris(_mesh(part + "Far"))
	assert_between(near, 3000, 9000, "the whole machine near")
	assert_lt(far, 700, "the whole machine far away")
	gut.p("baler triangles: near %d, Low %d, Far %d" % [near, low, far])


func test_the_game_mounts_the_model_under_its_moving_nodes() -> void:
	var b := _baler()
	var body := b.get_node("Body") as MeshInstance3D
	var head := b.get_node("Platen/Head") as MeshInstance3D
	var bars := b.get_node("Gate/Bars") as MeshInstance3D
	assert_eq(body.mesh, _mesh("Body"))
	assert_eq(head.mesh, _mesh("Head"))
	assert_eq(bars.mesh, _mesh("Bars"))
	assert_eq(head.get_parent(), b._platen, "the press head rides the node the game moves")
	assert_eq(bars.get_parent(), b._gate)
	assert_eq(head.position, Vector3.ZERO)
	assert_eq(bars.position, Vector3.ZERO)
	for part: MeshInstance3D in [body, head, bars]:
		var far := part.get_node(str(part.name) + "Far") as MeshInstance3D
		assert_eq(far.mesh, _mesh(str(part.name) + "Far"))
		assert_eq(far.visibility_range_begin, part.visibility_range_end, "one takes over where the other stops")
	assert_not_null(body.get_node_or_null("Sign"), "the picture sign is still on top")


func test_the_head_and_the_gate_still_move_with_the_press() -> void:
	var b := _baler()
	b._update_visuals(0.0)
	assert_almost_eq(b._platen.position.y, AutoBaler.PLATEN_TOP, 0.001)
	assert_almost_eq(b._gate.position.y, 1.95, 0.001, "idle: the gate is up")
	b.phase = "press"
	b._dur = 4.0
	b._t = 2.0
	b._bale_info = {"fill": 1.0}
	b._update_visuals(0.0)
	assert_lt(b._platen.position.y, AutoBaler.PLATEN_TOP - 0.5, "the press head comes down")
	assert_lt(b._gate.position.y, 0.1, "the gate is down while pressing")
	# The head's rods must still reach into the crosshead (its underside at 2.37) at the lowest point.
	var top: float = b._platen.position.y + _mesh("Head").get_aabb().end.y
	assert_gt(top, 2.4, "the rods do not come out of the crosshead")


func test_the_lamps_follow_the_power() -> void:
	var b := _baler()
	var body := b.get_node("Body") as MeshInstance3D
	assert_true(_lit(body), "built by the player: lit from the start")
	YardArt.set_powered(b, false)
	assert_false(_lit(body))
	YardArt.set_powered(b, true)
	assert_true(_lit(body))


func test_low_graphics_draws_the_low_meshes() -> void:
	var b := _baler()
	var body := b.get_node("Body") as MeshInstance3D
	var head := b.get_node("Platen/Head") as MeshInstance3D
	var bars := b.get_node("Gate/Bars") as MeshInstance3D
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(body.mesh, _mesh("BodyLow"))
	assert_eq(head.mesh, _mesh("HeadLow"))
	assert_eq(bars.mesh, _mesh("BarsLow"))
	assert_true(_lit(body), "and it is still lit")
	assert_almost_eq(body.visibility_range_end, BalerModel.NEAR_M * YardModels.LOW_K, 0.001)
	Settings.quality = Settings.Quality.HIGH
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(body.mesh, _mesh("Body"), "back on High the full mesh returns")


func test_the_colliders_did_not_move() -> void:
	var b := _baler()
	var boxes: Array = []
	for c: Node in b.find_children("*", "CollisionShape3D", true, false):
		boxes.append([(c as CollisionShape3D).position, ((c as CollisionShape3D).shape as BoxShape3D).size])
	assert_eq(boxes.size(), 4)
	assert_true((boxes[0][0] as Vector3).is_equal_approx(Vector3(-0.7, 1.34, 0)) and (boxes[0][1] as Vector3).is_equal_approx(Vector3(0.24, 2.4, 1.24)), "left column")
	assert_true((boxes[3][0] as Vector3).is_equal_approx(Vector3(1.2, 0.44, -0.15)) and (boxes[3][1] as Vector3).is_equal_approx(Vector3(0.5, 0.88, 0.8)), "power pack")
	# The model fills them: columns and power pack inside the file's bounds.
	var box: AABB = _mesh("Body").get_aabb()
	assert_between(box.size.x, 2.4, 3.2)
	assert_between(box.end.y, 4.2, 4.4)
