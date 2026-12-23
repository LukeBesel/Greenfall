extends GutTest
## The Robot Nursery's plot (tools/yard_build/machines/nursery.py, systems/camp/machines/nursery_model.gd):
## the mounted mesh is the file's, the lamps follow power, Low draws the light mesh, the model stays
## inside the plot the game gives it, the name board stands behind the game's label, and no grass
## grows through the hutch.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()


func _mesh(part: String) -> Mesh:
	return YardModels.mesh(NurseryModel.GLB, part)


func _tris(m: Mesh) -> int:
	var t: int = 0
	for s: int in m.get_surface_count():
		t += m.surface_get_array_index_len(s) / 3
	return t


func _lit(node: MeshInstance3D) -> bool:
	var found: bool = false
	for s: int in node.mesh.get_surface_count():
		if node.mesh.surface_get_material(s).resource_name in ["Lamp", "Pilot"]:
			found = true
			if node.get_surface_override_material(s) != null:
				return false
	return found


func _garden() -> MeshInstance3D:
	var holder := Node3D.new()
	add_child_autofree(holder)
	return NurseryModel.garden(holder)


func test_the_garden_is_the_files_mesh() -> void:
	var g := _garden()
	assert_eq(str(g.name), "Garden", "the node keeps the name the old plot had")
	assert_eq(g.mesh, _mesh("Nursery"))
	assert_eq((g.get_node("NurseryFar") as MeshInstance3D).mesh, _mesh("NurseryFar"))
	assert_false(g.has_meta("kit_state"), "not the code-built kit")


func test_the_nursery_itself_mounts_it_with_grass_beds_and_its_name() -> void:
	var world := Node.new()
	add_child_autofree(world)
	var n := Nursery.new()
	world.add_child(n)
	n.setup(world)
	var g := n.get_node("Garden") as MeshInstance3D
	assert_eq(g.mesh, _mesh("Nursery"))
	assert_true(_lit(g), "a nursery that stands is lit")
	assert_not_null(n.get_node_or_null("Grass"), "the grass is still the game's MultiMesh")
	assert_eq(n.bed_points().size(), 3, "three flower beds to tend")
	var label: Label3D = null
	for c: Node in n.get_children():
		if c is Label3D:
			label = c
	assert_not_null(label, "the NURSERY label")
	# The cream board's face stands 5 mm behind the label, and nothing stands in front of the words.
	var face: bool = false
	var clear: bool = true
	for v: Vector3 in _mesh("Nursery").get_faces():
		var dx: float = absf(v.x - label.position.x)
		var dy: float = absf(v.y - label.position.y)
		if dx < 0.475 and dy < 0.19 and absf(v.z - (label.position.z - 0.005)) < 0.0006:
			face = true
		if dx < 0.4 and dy < 0.14 and v.z > label.position.z - 0.001:
			clear = false
	assert_true(face, "the board's face is 5 mm behind the label")
	assert_true(clear, "nothing covers the words")
	for bed: Vector3 in n.bed_points():
		for dx: float in [-0.98, 0.0, 0.98]:
			for dz: float in [-0.46, 0.0, 0.46]:
				assert_false(NurseryModel.covered(bed + Vector3(dx, 0, dz)), "nothing of the model stands in the bed at %s" % bed)


func test_another_size_keeps_the_code_built_plot() -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	var g := NurseryModel.garden(holder, Vector2(6.0, 4.0))
	assert_eq(str(g.name), "Garden")
	assert_true(g.has_meta("kit_state"), "the file is modelled for 5.0 x 3.4 m only")


func test_lamps_follow_power() -> void:
	var g := _garden()
	var far := g.get_node("NurseryFar") as MeshInstance3D
	assert_false(_lit(g), "dark until it is built")
	YardArt.set_powered(g, true)
	assert_true(_lit(g), "the charging ring, the bulkhead lamp and the pilot")
	assert_true(_lit(far))
	var lights: int = 0
	for c: Node in g.get_children():
		if c is OmniLight3D:
			lights += 1
			assert_true((c as OmniLight3D).visible)
			assert_almost_eq((c as OmniLight3D).position, NurseryModel.LIGHT_AT, Vector3.ONE * 0.001)
	assert_eq(lights, 1, "the hutch's warm light")
	YardArt.set_powered(g, false)
	assert_false(_lit(g))
	assert_false(_lit(far))


func test_low_draws_the_light_mesh() -> void:
	var g := _garden()
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(g.mesh, _mesh("NurseryLow"))
	assert_almost_eq(g.visibility_range_end, NurseryModel.NEAR_M * YardModels.LOW_K, 0.01)
	Settings.quality = Settings.Quality.HIGH
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(g.mesh, _mesh("Nursery"))


func test_levels_of_detail() -> void:
	var near: int = _tris(_mesh("Nursery"))
	var low: int = _tris(_mesh("NurseryLow"))
	var far: int = _tris(_mesh("NurseryFar"))
	assert_between(near, 3000, 9000, "near")
	assert_between(float(low) / near, 0.1, 0.36, "Low is about a quarter (%d of %d)" % [low, near])
	assert_lt(far, 700, "Far")
	for end: String in ["", "Low", "Far"]:
		var names: Array = []
		var m: Mesh = _mesh("Nursery" + end)
		for s: int in m.get_surface_count():
			names.append(m.surface_get_material(s).resource_name)
		assert_has(names, "Yard", end)
		assert_has(names, "Lamp", "the charging ring shows at every distance" + end)


func test_it_stays_in_the_plot() -> void:
	var hx: float = NurseryModel.SIZE.x * 0.5
	var hz: float = NurseryModel.SIZE.y * 0.5
	for end: String in ["", "Low", "Far"]:
		var box: AABB = _mesh("Nursery" + end).get_aabb()
		assert_almost_eq(box.position.y, 0.0, 0.02, "on the ground" + end)
		assert_gt(box.position.x, -hx - 0.12, "left edge" + end)
		assert_lt(box.end.x, hx + 0.12, "right edge" + end)
		assert_gt(box.position.z, -hz - 0.12, "back edge" + end)
		assert_lt(box.end.z, hz + 0.5, "only the open gate leaf stands out in front" + end)
		assert_lt(box.end.y, 1.6, "a low yard: the caretakers and their name tags show over it" + end)
	# The gateway is open: nothing stands between the gate posts above the threshold.
	for v: Vector3 in _mesh("Nursery").get_faces():
		if absf(v.x) < 0.6 and v.z > hz - 0.3 and v.z < hz + 0.2:
			assert_lt(v.y, 0.08, "something stands in the gateway at %s" % v)
			if v.y >= 0.08:
				break


func test_no_grass_grows_through_the_hutch() -> void:
	var old: MultiMeshInstance3D = YardArt.nursery_grass(NurseryModel.SIZE)
	var mi: MultiMeshInstance3D = NurseryModel.grass()
	autofree(old)
	autofree(mi)
	assert_eq(str(mi.name), "Grass")
	var n: int = mi.multimesh.instance_count
	assert_lt(n, old.multimesh.instance_count, "some tufts stood in the hutch")
	assert_gt(n, 180, "the bed is still thick with grass")
	var at: Array = mi.get_meta("tuft_at")
	assert_eq(at.size(), n)
	for p: Vector3 in at:
		assert_false(NurseryModel.covered(p))
		assert_true(absf(p.x) < 2.36 and absf(p.z) < 1.61, "inside the edging")
	assert_true(NurseryModel.covered(Vector3(NurseryModel.LIGHT_AT.x, 0, NurseryModel.LIGHT_AT.z)), "the charging plate")
	var other: MultiMeshInstance3D = NurseryModel.grass(Vector2(6.0, 4.0))
	autofree(other)
	assert_eq(other.multimesh.instance_count, old.multimesh.instance_count, "another size keeps every tuft")
