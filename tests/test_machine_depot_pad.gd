extends GutTest
## The depot's weigh plate, scale post and dial hand (tools/yard_build/machines/depot_pad.py,
## systems/camp/machines/depot_pad_model.gd): the meshes are the file's, the plate stays low and
## under the green deposit border, the hand turns on the dial's centre, the lamp follows power and
## Low draws the light meshes.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()


func _depot() -> Depot:
	var d := Depot.new()
	add_child_autofree(d)
	d.process_mode = Node.PROCESS_MODE_DISABLED
	return d


func _mesh(part: String) -> Mesh:
	return YardModels.mesh(DepotPadModel.GLB, part)


func _tris(m: Mesh) -> int:
	var t: int = 0
	for s: int in m.get_surface_count():
		t += m.surface_get_array_index_len(s) / 3
	return t


func _lit(node: MeshInstance3D) -> bool:
	for s: int in node.mesh.get_surface_count():
		if node.mesh.surface_get_material(s).resource_name in ["Lamp", "Pilot"]:
			return node.get_surface_override_material(s) == null
	return false


func _light(post: Node) -> OmniLight3D:
	for c: Node in post.get_children():
		if c is OmniLight3D:
			return c
	return null


func test_the_plate_post_and_hand_are_the_files_meshes() -> void:
	var d := _depot()
	var plate := d.get_node("Plate") as MeshInstance3D
	assert_eq(plate.mesh, _mesh("Plate"))
	assert_eq((plate.get_node("PlateFar") as MeshInstance3D).mesh, _mesh("PlateFar"))
	assert_almost_eq(plate.position, Vector3.ZERO, Vector3.ONE * 0.001)
	assert_almost_eq(plate.scale, Vector3.ONE, Vector3.ONE * 0.001, "the file is built for Depot.PAD_RADIUS")
	var post := d._scale_post as MeshInstance3D
	assert_eq(post.mesh, _mesh("ScalePost"))
	assert_eq(post.get_parent(), d)
	assert_eq((post.get_node("ScalePostFar") as MeshInstance3D).mesh, _mesh("ScalePostFar"))
	assert_almost_eq(post.position, Vector3(Depot.PAD_RADIUS * 1.05, 0.0, -Depot.PAD_RADIUS * 0.6), Vector3.ONE * 0.001)
	assert_eq(d._needle.mesh, _mesh("Needle"))
	assert_null(d._needle.get_surface_override_material(0), "the hand is painted, not lit")


func test_the_green_deposit_border_is_the_games_own() -> void:
	var d := _depot()
	var rim := d.get_node("Plate/DepositBorder") as MeshInstance3D
	assert_not_null(rim)
	var old: MeshInstance3D = autofree(YardArt._deposit_border(Depot.PAD_RADIUS * 1.9))
	assert_eq(rim.mesh, old.mesh, "the same mesh and shader")
	assert_almost_eq(rim.scale, old.scale, Vector3.ONE * 0.0001)
	assert_almost_eq(rim.position, old.position, Vector3.ONE * 0.0001)
	assert_true(rim.has_meta("no_collide"))


func test_the_plate_is_as_wide_and_as_low_as_the_old_one() -> void:
	var s: float = Depot.PAD_RADIUS * 1.9
	for part: String in ["Plate", "PlateLow", "PlateFar"]:
		var box: AABB = _mesh(part).get_aabb()
		assert_almost_eq(box.position.y, 0.0, 0.012, "%s stands on the ground" % part)
		assert_lt(box.end.y, 0.112, "%s stays under the green border (0.112 m): bales and robots roll over it" % part)
		assert_almost_eq(box.size.x, s, 0.02, part)
		assert_almost_eq(box.size.z, s, 0.02, part)
		assert_almost_eq(box.get_center().x, 0.0, 0.01)
		assert_almost_eq(box.get_center().z, 0.0, 0.01)


func test_the_hand_turns_on_the_dials_centre_in_front_of_the_face() -> void:
	var d := _depot()
	var post := d._scale_post as MeshInstance3D
	assert_almost_eq(d._needle.position, post.position + Vector3(0, YardArt.SCALE_DIAL_Y, 0.13), Vector3.ONE * 0.001, "the pivot the game turns")
	assert_eq(DepotPadModel.DIAL_Y, YardArt.SCALE_DIAL_Y)
	var hand: AABB = _mesh("Needle").get_aabb()
	assert_almost_eq(hand.get_center().x, 0.0, 0.002, "the hand is centred on its pivot")
	assert_gt(hand.end.y, 0.14, "it points up at rest (zero is at the top)")
	assert_gt(hand.position.y, -0.08)
	assert_lt(hand.size.z, 0.02)
	# Round the pivot it stays inside the bezel, in front of the face and the "kg" label, behind the rim.
	var reach: float = maxf(hand.end.y, -hand.position.y)
	var front: float = 0.0
	var face_r: float = 0.0
	var face_z: float = 0.0
	for v: Vector3 in _mesh("ScalePost").get_faces():
		var off := Vector2(v.x, v.y - YardArt.SCALE_DIAL_Y)
		if off.length() < 0.3:
			front = maxf(front, v.z)
		if absf(v.z - 0.117) < 0.0015 and off.length() < 0.25:
			face_r = maxf(face_r, off.length())
			face_z = maxf(face_z, v.z)
	assert_gt(face_r, reach + 0.02, "the face is wider than the hand is long")
	assert_gt(front, 0.13 + hand.end.z, "the bezel stands in front of the hand")
	var label: Label3D
	for child: Node in d.get_children():
		if child is Label3D and (child as Label3D).text == "kg":
			label = child as Label3D
	assert_not_null(label, "the scale shows its units")
	if label:
		assert_gt(label.position.z - post.position.z, face_z, "the label hangs in front of the face")
		assert_lt(label.position.z, d._needle.position.z, "the hand crosses in front of the label")
	# The post stays inside its solid's height, and the foot on the ground.
	var box: AABB = _mesh("ScalePost").get_aabb()
	assert_almost_eq(box.position.y, 0.0, 0.01)
	assert_between(box.end.y, 1.8, 1.95, "the lamp tops the post where the old one did")
	for cs: Node in d.find_children("*", "CollisionShape3D", true, false):
		var at: Vector3 = (cs as CollisionShape3D).position
		if at.distance_to(post.position + Vector3(0, 0.7, 0)) < 0.01:
			assert_true(box.grow(0.02).has_point(at - post.position), "the post's solid has the model in it")
			return
	fail_test("the post's solid is gone")


func test_the_lamp_follows_power() -> void:
	var d := _depot()
	var post := d._scale_post as MeshInstance3D
	var light := _light(post)
	assert_not_null(light, "the lamp's small light")
	assert_almost_eq(light.position, DepotPadModel.LIGHT_AT, Vector3.ONE * 0.001)
	YardArt.set_powered(post, false)
	assert_false(_lit(post), "dark without the generator")
	assert_false(_lit(post.get_node("ScalePostFar") as MeshInstance3D))
	assert_false(light.visible)
	YardArt.set_powered(post, true)
	assert_true(_lit(post))
	assert_true(_lit(post.get_node("ScalePostFar") as MeshInstance3D))
	assert_true(light.visible)


func test_levels_of_detail() -> void:
	for part: String in ["Plate", "ScalePost", "Needle"]:
		var near: int = _tris(_mesh(part))
		var low: int = _tris(_mesh(part + "Low"))
		assert_between(float(low) / near, 0.1, 0.36, "%s Low is about a quarter (%d of %d)" % [part, low, near])
		for end: String in ["", "Low"]:
			var mat := _mesh(part + end).surface_get_material(0) as BaseMaterial3D
			assert_true(mat.vertex_color_use_as_albedo, "%s%s is painted by its vertex colours" % [part, end])
	var whole: int = _tris(_mesh("Plate")) + _tris(_mesh("ScalePost")) + _tris(_mesh("Needle"))
	assert_between(whole, 3000, 9000, "the plate and the scale near (%d)" % whole)
	assert_lt(_tris(_mesh("PlateFar")) + _tris(_mesh("ScalePostFar")), 700, "far")
	assert_null(_mesh("NeedleFar"), "the hand is too small to draw far away")


func test_low_graphics_draws_the_light_meshes() -> void:
	var d := _depot()
	var plate := d.get_node("Plate") as MeshInstance3D
	var post := d._scale_post as MeshInstance3D
	var far := plate.get_node("PlateFar") as MeshInstance3D
	assert_eq(far.visibility_range_begin, plate.visibility_range_end, "one takes over where the other stops")
	YardArt.set_powered(post, true)
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(plate.mesh, _mesh("PlateLow"))
	assert_eq(post.mesh, _mesh("ScalePostLow"))
	assert_eq(d._needle.mesh, _mesh("NeedleLow"))
	assert_true(_lit(post), "and the lamp is still lit")
	assert_almost_eq(plate.visibility_range_end, YardModels.MACHINE_NEAR_M * YardModels.LOW_K, 0.01)


func test_the_hand_still_swings_when_a_bale_is_weighed() -> void:
	var d := _depot()
	d.process_mode = Node.PROCESS_MODE_INHERIT
	d._needle_t = 1.0
	await wait_physics_frames(2)
	assert_lt(d._needle.rotation.z, -1.5, "clockwise from zero")
	d._needle_t = 0.0
	await wait_physics_frames(2)
	assert_almost_eq(d._needle.rotation.z, 0.0, 0.001, "and back to rest")
