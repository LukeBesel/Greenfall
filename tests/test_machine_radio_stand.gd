extends GutTest
## The CD player stand (tools/yard_build/machines/radio_stand.py, systems/camp/machines/
## radio_stand_model.gd): the mesh is the file's under a node named "Stand", the radio still builds
## its own player on it, the display follows power, Low draws the light mesh, and the model stands
## where the old one did (console top at 0.7 for the player, a speaker each side, front +X).

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()


func _mesh(part: String) -> Mesh:
	return YardModels.mesh(RadioStandModel.GLB, part)


func _tris(m: Mesh) -> int:
	var t: int = 0
	for s: int in m.get_surface_count():
		@warning_ignore("integer_division")
		t += m.surface_get_array_index_len(s) / 3
	return t


func _lit(node: MeshInstance3D) -> bool:
	for s: int in node.mesh.get_surface_count():
		if node.mesh.surface_get_material(s).resource_name in ["Lamp", "Pilot"]:
			return node.get_surface_override_material(s) == null
	return false


func _stand() -> MeshInstance3D:
	var holder := Node3D.new()
	add_child_autofree(holder)
	return RadioStandModel.mount(holder)


func test_the_file_has_the_three_meshes_in_budget() -> void:
	assert_between(_tris(_mesh("Stand")), 3000, 9000, "near")
	assert_between(_tris(_mesh("StandLow")), 700, 2600, "Low: about a quarter")
	assert_between(_tris(_mesh("StandFar")), 60, 700, "Far")


func test_the_mount_is_the_files_mesh_and_starts_dark() -> void:
	var stand := _stand()
	assert_eq(stand.name, &"Stand", "the name the radio and the yard give it")
	assert_eq(stand.mesh, _mesh("Stand"))
	var far := stand.get_node("StandFar") as MeshInstance3D
	assert_eq(far.mesh, _mesh("StandFar"))
	assert_eq(far.visibility_range_begin, stand.visibility_range_end, "one takes over where the other stops")
	assert_false(_lit(stand), "no power yet: the display is dark")
	var lights: Array[Node] = stand.find_children("*", "OmniLight3D", false, false)
	assert_eq(lights.size(), 1, "the display's small glow")
	var glow := lights[0] as OmniLight3D
	assert_false(glow.visible)
	assert_gt(glow.light_color.r, glow.light_color.b * 2.0, "warm, not cyan")
	YardArt.set_powered(stand, true)
	assert_true(_lit(stand))
	assert_true(_lit(far))
	assert_true(glow.visible)
	YardArt.set_powered(stand.get_parent(), false)
	assert_false(_lit(stand), "the yard switches it through its slot")
	assert_false(glow.visible)


func test_the_radio_builds_on_it() -> void:
	var r := Radio.new()
	r.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(r)
	r._build()
	var stand := r.get_node("Stand") as MeshInstance3D
	assert_eq(stand.mesh, _mesh("Stand"))
	assert_true(_lit(stand), "it only shows once built: lit")
	assert_almost_eq(r._set.position, Vector3(0, 0.7, 0), Vector3.ONE * 0.001, "the player stands on the console's top")
	assert_not_null(r._cone, "the player's own speaker cones")
	assert_not_null(r._dial)
	assert_eq(r.find_children("Stand", "MeshInstance3D", false, false).size(), 1)


func test_low_draws_the_light_mesh() -> void:
	var stand := _stand()
	YardArt.set_powered(stand, true)
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(stand.mesh, _mesh("StandLow"))
	assert_true(_lit(stand), "and it is still lit")
	assert_almost_eq(stand.visibility_range_end, YardModels.MACHINE_NEAR_M * YardModels.LOW_K, 0.01)


func test_the_model_stands_where_the_old_one_did() -> void:
	var box: AABB = _mesh("Stand").get_aabb()
	assert_almost_eq(box.position.y, 0.0, 0.02, "on the ground")
	assert_between(box.end.y, 1.0, 1.3, "the speakers and the crate stay under the yard solid's top (1.3 m)")
	assert_between(box.end.x, 0.3, 0.5, "front +X: the deck's tray, about where the old plinth ended (0.37)")
	assert_gt(box.position.x, -0.75, "only cables and the power strip trail out behind")
	assert_between(box.end.z, 0.9, 1.05, "a speaker each side (the old stacks ended at 0.96)")
	assert_between(box.position.z, -1.05, -0.9)
	# The console's top is flat at 0.7 under the player (x +-0.13, z +-0.39): nothing of the near
	# mesh stands above it there.
	var mesh := _mesh("Stand")
	var top: float = 0.0
	for s: int in mesh.get_surface_count():
		for v: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			if absf(v.x) < 0.16 and absf(v.z) < 0.5:  # the boards have vertices only at their ends
				top = maxf(top, v.y)
	assert_almost_eq(top, 0.7, 0.012, "the plank top, clear where the player stands")
	var far: AABB = _mesh("StandFar").get_aabb()
	assert_between(far.size.z, 1.7, 2.1, "far: console and both speakers")
