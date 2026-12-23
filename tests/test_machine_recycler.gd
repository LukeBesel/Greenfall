extends GutTest
## The Recycler's model (tools/yard_build/machines/recycler.py, systems/camp/machines/recycler_model.gd):
## the meshes are the file's, the drums keep their pivots, the lamps follow power, Low draws the
## light meshes, and what the game hangs on the model still stands where the model expects it.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()


func _recycler() -> Recycler:
	var r := Recycler.new()
	add_child_autofree(r)
	r.process_mode = Node.PROCESS_MODE_DISABLED
	return r


func _mesh(part: String) -> Mesh:
	return YardModels.mesh(RecyclerModel.GLB, part)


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


func test_the_body_and_both_drums_are_the_files_meshes() -> void:
	var r := _recycler()
	var body := r.get_node("Body") as MeshInstance3D
	assert_eq(body.mesh, _mesh("Body"))
	assert_eq((body.get_node("BodyFar") as MeshInstance3D).mesh, _mesh("BodyFar"))
	assert_not_null(body.get_node_or_null("Sign"), "the picture sign stands on the stalk")
	assert_eq(r._drums.size(), 2, "two shredder drums")
	for i: int in 2:
		var piv: Node3D = r._drums[i]
		assert_almost_eq(piv.position, Vector3(0, 1.03, Recycler.THROAT.z - 0.2 + 0.4 * i), Vector3.ONE * 0.001, "the pivot stays where the throat is")
		var drum := piv.get_node("Drum") as MeshInstance3D
		assert_eq(drum.mesh, _mesh("Drum"), "both drums share one mesh")
		assert_eq((drum.get_node("DrumFar") as MeshInstance3D).mesh, _mesh("DrumFar"))
		assert_almost_eq(drum.position, Vector3.ZERO, Vector3.ONE * 0.001, "the drum turns round its own axis")
		assert_almost_eq(absf(drum.rotation.y), PI * i, 0.001, "the second is turned half round, so the cutters mesh")


func test_the_drums_fit_the_throat_and_their_cutters_pass_each_other() -> void:
	var box: AABB = _mesh("Drum").get_aabb()
	assert_almost_eq(box.get_center().y, 0.0, 0.02, "round the pivot")
	assert_almost_eq(box.get_center().z, 0.0, 0.02)
	assert_lt(box.size.x, 1.34, "inside the 1.32 m pit")
	assert_lt(box.size.y * 0.5, 0.28, "the teeth stay inside the hopper")
	# A cutter is 0.07 m thick on a 0.18 m pitch, a quarter pitch off centre: turned half round, the
	# second drum's cutters fall in the first one's gaps.
	var faces: PackedVector3Array = _mesh("Drum").get_faces()
	var mine: Dictionary = {}
	for v: Vector3 in faces:
		if Vector2(v.y, v.z).length() > 0.2:  # only teeth reach this far out
			mine[snappedf(v.x, 0.01)] = true
	assert_gt(mine.size(), 6)
	for x: float in mine:
		for other: float in mine:
			assert_gt(absf(x + other), 0.015, "a tooth at %.2f would hit the turned drum's tooth at %.2f" % [x, -other])


func test_levels_of_detail() -> void:
	for part: String in ["Body", "Drum"]:
		var near: int = _tris(_mesh(part))
		var low: int = _tris(_mesh(part + "Low"))
		assert_between(float(low) / near, 0.1, 0.36, "%s Low is about a quarter to a third (%d of %d)" % [part, low, near])
		for end: String in ["", "Low", "Far"]:
			var mat := _mesh(part + end).surface_get_material(0) as BaseMaterial3D
			assert_true(mat.vertex_color_use_as_albedo, "%s%s is painted by its vertex colours" % [part, end])
	var whole: int = _tris(_mesh("Body")) + 2 * _tris(_mesh("Drum"))
	assert_between(whole, 3000, 9000, "the whole machine near (%d)" % whole)
	assert_lt(_tris(_mesh("BodyFar")) + 2 * _tris(_mesh("DrumFar")), 700, "the whole machine far")


func test_lamps_follow_power() -> void:
	var r := _recycler()
	var body := r.get_node("Body") as MeshInstance3D
	assert_true(_lit(body), "a Recycler that stands is running: its pilot lamps are lit")
	YardArt.set_powered(body, false)
	assert_false(_lit(body))
	assert_false(_lit(body.get_node("BodyFar") as MeshInstance3D))
	YardArt.set_powered(body, true)
	assert_true(_lit(body))


func test_low_graphics_draws_the_light_meshes() -> void:
	var r := _recycler()
	var body := r.get_node("Body") as MeshInstance3D
	var drum := (r._drums[1] as Node3D).get_node("Drum") as MeshInstance3D
	var far := body.get_node("BodyFar") as MeshInstance3D
	assert_eq(far.visibility_range_begin, body.visibility_range_end, "one takes over where the other stops")
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(body.mesh, _mesh("BodyLow"))
	assert_eq(drum.mesh, _mesh("DrumLow"))
	assert_true(_lit(body), "and it is still lit")
	assert_almost_eq(body.visibility_range_end, YardModels.MACHINE_NEAR_M * YardModels.LOW_K, 0.01)


func test_the_model_stands_where_the_game_expects_it() -> void:
	var r := _recycler()
	var box: AABB = _mesh("Body").get_aabb()
	# The skid and the hand-feed plate on the ground, the chimney's mouth where the steam starts.
	assert_almost_eq(box.position.y, 0.0, 0.02)
	assert_between(box.end.y, 3.6, 4.1, "the chimney tops out just over the steam's start (3.55 m)")
	assert_true(box.has_point(Recycler.PAD_LOCAL + Vector3(Recycler.PAD_HALF - 0.02, 0.04, Recycler.PAD_HALF - 0.02)), "the hand-feed plate covers the pad")
	assert_true(box.has_point(Vector3(-2.4, 0.15, 0.3)), "the ingot tray")
	# Every solid of the machine has model inside it.
	for cs: Node in r.find_children("*", "CollisionShape3D", true, false):
		assert_true(box.grow(0.05).has_point((cs as CollisionShape3D).position), "a solid at %s has no model" % (cs as CollisionShape3D).position)
	# What the game still builds itself.
	assert_not_null(r._glow_mat)
	assert_not_null(r._glow_light)
	assert_not_null(r._ingots)
	assert_not_null(r._beacon)
