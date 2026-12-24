extends GutTest
## The picture signs' hardware (assets/yard/signs.glb, tools/yard_build/machines/signs.py): the ring,
## the post and the stalk hang under every Kit mesh that carries a sign (MachineArt.dress), with the
## file's Low mesh on Low and its Far mesh at distance. The picture stays the Kit's, from the data.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()


func _tris(m: Mesh) -> int:
	var t: int = 0
	for s: int in m.get_surface_count():
		@warning_ignore("integer_division")
		t += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return t


func test_the_file_has_every_part_at_three_levels() -> void:
	for part: String in ["Rim", "RimBack", "Yoke", "Foot", "Shaft", "Stalk"]:
		for lod: String in ["", "Low", "Far"]:
			assert_not_null(YardModels.mesh(MachineArt.SIGN_GLB, part + lod), part + lod)
	var rim: Mesh = YardModels.mesh(MachineArt.SIGN_GLB, "Rim")
	assert_almost_eq(rim.get_aabb().size.x, MachineArt.SIGN_BASE * 1.07, 0.03, "the ring is modelled at the pictograms' base size")
	assert_lt(_tris(YardModels.mesh(MachineArt.SIGN_GLB, "RimLow")), _tris(rim) / 3)
	assert_lt(_tris(YardModels.mesh(MachineArt.SIGN_GLB, "RimFar")), 120)


func test_a_sign_on_a_machine_gets_its_ring_at_the_signs_size() -> void:
	var k := YardArt.Kit.new()
	MachineArt.put_sign(k, "recycler", Vector3(1, 2, 3), Vector3(0, 90, 0), true)
	var mi: MeshInstance3D = k.mi(0.15, "Sign")
	add_child_autofree(mi)
	var ring := mi.get_node_or_null("SignHardware") as MeshInstance3D
	assert_not_null(ring)
	assert_eq(ring.mesh, YardModels.mesh(MachineArt.SIGN_GLB, "Rim"))
	assert_almost_eq(ring.position, Vector3(1, 2, 3), Vector3.ONE * 0.001)
	var u: float = float(MachineArt.sign_def("recycler")["size"]) / MachineArt.SIGN_BASE
	assert_almost_eq(ring.scale.x, u, 0.001)
	assert_almost_eq(ring.global_basis.z.normalized(), Vector3(1, 0, 0), Vector3.ONE * 0.001, "it faces where the picture faces")
	assert_eq(ring.visibility_range_end, MachineArt.SIGN_NEAR_M)
	assert_eq(ring.get_child_count(), 0, "no far mesh: the machine's own stands in for its sign")
	# The picture is still the Kit's own mesh, and is wider than the ring's bore.
	assert_gt(mi.mesh.get_surface_count(), 0)
	assert_gt(mi.mesh.get_aabb().size.y, float(MachineArt.sign_def("recycler")["size"]) * 0.93)


func test_a_one_sided_sign_gets_the_backed_ring_and_two_signs_get_two() -> void:
	var k := YardArt.Kit.new()
	MachineArt.put_sign(k, "trash_bin", Vector3(0, 2, 0.14))
	MachineArt.put_sign(k, "trash_bin", Vector3(0, 2, -0.14), Vector3(0, 180, 0))
	var mi: MeshInstance3D = k.mi()
	add_child_autofree(mi)
	assert_eq((mi.get_node("SignHardware") as MeshInstance3D).mesh, YardModels.mesh(MachineArt.SIGN_GLB, "RimBack"))
	assert_not_null(mi.get_node_or_null("SignHardware2"))
	k.into(mi)  # making the mesh again does not pile hardware up
	await get_tree().process_frame
	assert_eq(mi.find_children("SignHardware*", "MeshInstance3D", false, false).size(), 2)


func test_a_hidden_sign_gets_no_hardware() -> void:
	var cfg: Dictionary = MachineArt.cfg()
	var before: Dictionary = (cfg["signs"] as Dictionary)["belt"].duplicate()
	(cfg["signs"] as Dictionary)["belt"]["show"] = false
	var k := YardArt.Kit.new()
	k.box(Vector3.ONE, Vector3.ZERO, YardArt.TEAL)
	MachineArt.put_sign(k, "belt", Vector3.ZERO)
	var mi: MeshInstance3D = k.mi()
	add_child_autofree(mi)
	(cfg["signs"] as Dictionary)["belt"] = before
	assert_null(mi.get_node_or_null("SignHardware"))


func test_a_sign_post_is_one_mesh_as_tall_as_asked() -> void:
	for h: float in [1.7, 2.1, 2.6]:
		var mi: MeshInstance3D = MachineArt.sign_post("workbench", h).mi(0.12, "Sign")
		add_child_autofree(mi)
		var hw := mi.get_node("SignHardware") as MeshInstance3D
		var size: float = float(MachineArt.sign_def("workbench")["size"])
		var box: AABB = hw.mesh.get_aabb()
		assert_almost_eq(box.position.y, 0.0, 0.02, "the foot stands on the ground")
		assert_almost_eq(box.end.y, h + size * 0.5, 0.06, "the ring is round the picture at %.1f m" % h)
		assert_lt(box.size.x, 0.62, "a post, not wider than its sign and foot")
		assert_eq(hw.mesh.get_surface_count(), 1, "one draw")
		assert_true(hw.is_in_group(&"yard_sight_post") and mi.is_in_group(&"yard_sight_post"), "the camera's sight rule takes post and picture together")
		assert_true((mi.get_node("SignHardwareFar") as MeshInstance3D).is_in_group(&"yard_sight_post"))
		assert_lt(_tris((mi.get_node("SignHardwareFar") as MeshInstance3D).mesh), 200)
	assert_eq((MachineArt.sign_post("workbench", 2.1).mi().get_node("SignHardware") as MeshInstance3D).mesh,
		(MachineArt.sign_post("locker", 2.1).mi().get_node("SignHardware") as MeshInstance3D).mesh, "posts of one height and size share a mesh")


func test_a_sign_on_a_stalk_stands_on_its_foot() -> void:
	var mi: MeshInstance3D = MachineArt.sign_stalk("workbench").mi(0.15, "Sign")
	add_child_autofree(mi)
	var hw := mi.get_node("SignHardware") as MeshInstance3D
	var size: float = float(MachineArt.sign_def("workbench")["size"])
	assert_almost_eq(hw.mesh.get_aabb().position.y, 0.0, 0.01)
	assert_almost_eq(hw.mesh.get_aabb().end.y, 0.3 + size, 0.06)
	assert_false(hw.is_in_group(&"yard_sight_post"))


func test_rings_on_a_lamp_post_go_out_of_view_with_it() -> void:
	var k: YardArt.Kit = YardLampModel.kit()
	MachineArt.put_sign(k, "trash_bin", Vector3(0, 2.4, 0.2))
	var post: MeshInstance3D = k.mi()
	add_child_autofree(post)
	var ring := post.get_node("SignHardware") as MeshInstance3D
	var was: int = ring.layers
	SphereCam._post_layers(post, 1 << (SphereCam.POST_LAYER - 1))
	assert_eq(ring.layers, post.layers, "no ring is left hanging in the air")
	SphereCam._post_layers(post, was)
	assert_eq(ring.layers, was)


func test_low_shows_the_low_meshes() -> void:
	var post: MeshInstance3D = MachineArt.sign_post("baler", 2.1).mi(0.12)
	add_child_autofree(post)
	var k := YardArt.Kit.new()
	MachineArt.put_sign(k, "baler", Vector3.ZERO, Vector3.ZERO, true)
	var on: MeshInstance3D = k.mi()
	add_child_autofree(on)
	var near := post.get_node("SignHardware") as MeshInstance3D
	var low := post.get_node("SignHardwareLow") as MeshInstance3D
	var ring := on.get_node("SignHardware") as MeshInstance3D
	assert_true(near.visible and not low.visible)
	assert_eq(near.visibility_range_end, MachineArt.SIGN_NEAR_M)
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(low.visible and not near.visible, "the post's Low mesh on Low")
	assert_lt(_tris(low.mesh), _tris(near.mesh) / 2)
	assert_eq(ring.mesh, YardModels.mesh(MachineArt.SIGN_GLB, "RimLow"), "the ring's Low mesh on Low")
	Settings.quality = Settings.Quality.HIGH
	Settings.changed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(near.visible and not low.visible)
	assert_eq(ring.mesh, YardModels.mesh(MachineArt.SIGN_GLB, "Rim"))


func test_every_sign_in_the_data_still_draws_its_picture() -> void:
	for id: String in (MachineArt.cfg()["signs"] as Dictionary):
		if id == "defaults":
			continue
		var k := YardArt.Kit.new()
		MachineArt.put_sign(k, id, Vector3.ZERO, Vector3.ZERO, true)
		var mi: MeshInstance3D = k.mi(0.15)
		add_child_autofree(mi)
		assert_gt(_tris(mi.mesh), 150, id + ": the face and the pictogram are in the Kit's mesh")
		assert_not_null(mi.get_node_or_null("SignHardware"), id)
