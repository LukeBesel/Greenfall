extends GutTest
## The yard machines modelled with tools/yard_build (systems/camp/yard_models.gd YardModels.machine):
## the files' meshes are what is drawn near, on Low and far away, and their lamps follow the power.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()


func _host() -> Node3D:
	var host := Node3D.new()
	add_child_autofree(host)
	return host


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


## Near, Low and Far of one part: the Low mesh about a quarter of the near one, Far a few hundred.
func _check_levels(path: String, part: String) -> void:
	var near: int = _tris(YardModels.mesh(path, part))
	var low: int = _tris(YardModels.mesh(path, part + "Low"))
	var far: int = _tris(YardModels.mesh(path, part + "Far"))
	assert_between(float(low) / near, 0.1, 0.36, "%s Low is about a quarter (%d of %d)" % [part, low, near])
	assert_lt(far, 700, "%s Far is a few hundred triangles" % part)
	for end: String in ["", "Low", "Far"]:
		var mat := YardModels.mesh(path, part + end).surface_get_material(0) as BaseMaterial3D
		assert_true(mat.vertex_color_use_as_albedo, "%s%s is painted by its vertex colours" % [part, end])


func test_the_locker_is_the_modelled_cabinet_lit_from_the_start() -> void:
	var host := _host()
	var body := YardModels.locker(host)
	assert_eq(str(body.name), "LockerBody")
	assert_eq(body.mesh, YardModels.mesh(YardModels.LOCKER, "Locker"))
	_check_levels(YardModels.LOCKER, "Locker")
	assert_true(_lit(body), "built by the player: its status window is lit")
	YardArt.set_powered(body, false)
	assert_false(_lit(body))
	YardArt.set_powered(body, true)
	var far := body.get_node("LockerFar") as MeshInstance3D
	assert_eq(far.mesh, YardModels.mesh(YardModels.LOCKER, "LockerFar"))
	assert_eq(far.visibility_range_begin, body.visibility_range_end, "one takes over where the other stops")
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(body.mesh, YardModels.mesh(YardModels.LOCKER, "LockerLow"), "Low graphics draws the light mesh")
	assert_true(_lit(body), "and it is still lit")
