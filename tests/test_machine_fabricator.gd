extends GutTest
## The Bot Fabricator's model (tools/yard_build/machines/fabricator.py, systems/camp/fabricator_model.gd):
## the meshes are the file's, each level adds an arm of the same three parts, the workpiece is
## built in three stages, the bay's lamps follow the build and the shell's stay lit, Low draws the
## light meshes, and the parts stand where the game's pivots and link lengths expect them.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()


func _fab(level: int = 1) -> FabricatorModel:
	var m := FabricatorModel.new()
	add_child_autofree(m)
	m.set_level(level)
	return m


func _mesh(part: String) -> Mesh:
	return YardModels.mesh(FabricatorModel.GLB, part)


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


func test_every_node_draws_its_part_of_the_file() -> void:
	var m := _fab()
	var rows: Dictionary = {"Shell": "Shell", "BuilderHead": "Head", "Bay": "Bay", "Bay/Chassis": "Chassis",
		"Bay/Chassis/Housing": "Housing", "Bay/Chassis/Visor": "Visor", "Bay/Arm1": "ArmBase",
		"Bay/Arm1/Upper": "Upper", "Bay/Arm1/Upper/Fore": "Fore"}
	for path: String in rows:
		var node := m.get_node(path) as MeshInstance3D
		var part: String = rows[path]
		assert_eq(node.mesh, _mesh(part), path)
		assert_eq((node.get_node(part + "Far") as MeshInstance3D).mesh, _mesh(part + "Far"), path + " far")
	assert_not_null(m.get_node_or_null("Shell/Sign"), "the picture sign stands on the front rail")
	assert_not_null(m.get_node_or_null("FabricatorSolid"), "the solid is still the game's")
	assert_almost_eq((m.get_node("BuilderHead") as Node3D).position, FabricatorModel.HEAD, Vector3.ONE * 0.001)
	assert_almost_eq((m.get_node("Bay/Chassis") as Node3D).position, FabricatorModel.PAD, Vector3.ONE * 0.001)


func test_each_level_adds_an_arm_of_the_same_parts() -> void:
	var m := _fab()
	var bay := m.get_node("Bay")
	for level: int in [1, 2, 3]:
		m.set_level(level)
		assert_eq(bay.find_children("Arm*", "MeshInstance3D", false, false).size(), level)
		var arm := bay.get_node("Arm%d" % level) as MeshInstance3D
		assert_almost_eq(arm.position, FabricatorModel.MOUNTS[level - 1], Vector3.ONE * 0.001)
		assert_eq(arm.mesh, _mesh("ArmBase"))
		assert_almost_eq((arm.get_node("Upper") as Node3D).position, FabricatorModel.SHOULDER, Vector3.ONE * 0.001)
		assert_eq((arm.get_node("Upper") as MeshInstance3D).mesh, _mesh("Upper"))
		assert_almost_eq((arm.get_node("Upper/Fore") as Node3D).position, Vector3(0, FabricatorModel.UPPER, 0), Vector3.ONE * 0.001)
		assert_eq((arm.get_node("Upper/Fore") as MeshInstance3D).mesh, _mesh("Fore"))
	m.set_level(1)
	assert_eq(bay.find_children("Arm*", "MeshInstance3D", false, false).size(), 1)


func test_the_arm_parts_fit_the_pivots_and_link_lengths() -> void:
	# The turret reaches up to the shoulder, the upper arm from the shoulder to the elbow, and the
	# gripper's jaws end at the tip the game steers (FORE along the fore arm).
	var base: AABB = _mesh("ArmBase").get_aabb()
	assert_almost_eq(base.position.y, 0.0, 0.01, "the turret stands on the floor")
	assert_between(base.end.y, FabricatorModel.SHOULDER.y, FabricatorModel.SHOULDER.y + 0.2, "and carries the shoulder")
	var upper: AABB = _mesh("Upper").get_aabb()
	assert_between(upper.end.y, FabricatorModel.UPPER, FabricatorModel.UPPER + 0.12, "the upper arm ends in the elbow")
	assert_between(upper.position.y, -0.13, 0.0, "and starts at the shoulder")
	var fore: AABB = _mesh("Fore").get_aabb()
	assert_almost_eq(fore.end.y, FabricatorModel.FORE, 0.012, "the jaws end at the tip")
	var tips: int = 0
	for v: Vector3 in _mesh("Fore").get_faces():
		if v.y > FabricatorModel.FORE - 0.03:
			tips += 1
			assert_lt(Vector2(v.x, v.z).length(), 0.1, "the jaws close on the arm's centre line")
	assert_gt(tips, 0)


func test_the_workpiece_is_built_in_three_stages_where_the_grippers_work() -> void:
	var m := _fab(3)
	var chassis := m.get_node("Bay/Chassis") as MeshInstance3D
	var housing := chassis.get_node("Housing") as MeshInstance3D
	var visor := chassis.get_node("Visor") as MeshInstance3D
	assert_false(chassis.visible, "an empty order: a clear pad")
	var shown: Array = [[0.1, true, false, false], [0.5, true, true, false], [0.9, true, true, true]]
	for row: Array in shown:
		m.set_assembly(row[0], true)
		assert_eq([chassis.visible, housing.visible, visor.visible], [row[1], row[2], row[3]], "at %.1f" % row[0])
	m.set_assembly(-1.0, false)
	assert_false(chassis.visible)
	# The grippers come down on the bare deck (0.345) and later on the housing's top (0.66).
	assert_almost_eq(_mesh("Chassis").get_aabb().end.y, 0.345, 0.015, "the chassis' deck")
	assert_almost_eq(_mesh("Housing").get_aabb().end.y, FabricatorModel.SEAMS[0].y, 0.01, "the housing's top")
	assert_lt(_mesh("Visor").get_aabb().end.y, FabricatorModel.SEAMS[0].y, "nothing of the last stage stands in the grippers' way")
	assert_almost_eq(_mesh("Chassis").get_aabb().position.y, 0.0, 0.01, "the tracks stand on the pad")


func test_the_bay_lights_only_while_building_and_the_shell_stays_lit() -> void:
	var m := _fab(2)
	var bay := m.get_node("Bay") as MeshInstance3D
	var fore := bay.get_node("Arm2/Upper/Fore") as MeshInstance3D
	var shell := m.get_node("Shell") as MeshInstance3D
	var head := m.get_node("BuilderHead") as MeshInstance3D
	assert_true(_lit(shell), "the console and strip lights")
	assert_true(_lit(head), "the overseer's work lamp")
	assert_false(_lit(bay), "the pad's ring is dark until a bot is being built")
	assert_false(_lit(fore))
	var lights: Array[Node] = bay.find_children("*", "OmniLight3D", false, false)
	assert_eq(lights.size(), 1, "the build light")
	assert_false((lights[0] as Light3D).visible)
	m.set_building(true)
	assert_true(_lit(bay))
	assert_true(_lit(bay.get_node("BayFar") as MeshInstance3D))
	assert_true(_lit(fore))
	assert_true(_lit(bay.get_node("Chassis/Visor") as MeshInstance3D))
	assert_true((lights[0] as Light3D).visible)
	m.set_level(3)
	assert_true(_lit(bay.get_node("Arm3/Upper/Fore") as MeshInstance3D), "an arm bought while building is lit")
	m.set_building(false)
	assert_false(_lit(bay))
	assert_false(_lit(bay.get_node("Arm3/Upper/Fore") as MeshInstance3D))
	assert_true(_lit(shell), "the shell keeps its power")
	assert_true(_lit(head))


func test_the_overseer_looks_around_and_the_arms_reach_the_seams() -> void:
	var m := _fab(3)
	m.set_building(true)
	var head := m.get_node("BuilderHead") as Node3D
	m._pose(0.0)
	var before: Basis = head.basis
	m._pose(FabricatorModel.CYCLE * 0.3)
	assert_false(before.is_equal_approx(head.basis), "the head turns on its node")
	assert_almost_eq(head.position, FabricatorModel.HEAD, Vector3.ONE * 0.001, "round the top of its mast")
	for i: int in 3:
		var fore := m.get_node("Bay/Arm%d/Upper/Fore" % (i + 1)) as Node3D
		m._pose(fposmod(0.5 - i / 3.0, 1.0) * FabricatorModel.CYCLE)
		var seam: Vector3 = (m.get_node("Bay/Chassis") as Node3D).to_global(FabricatorModel.SEAMS[i])
		assert_lt(fore.to_global(Vector3.UP * FabricatorModel.FORE).distance_to(seam), 0.001, "arm %d at its seam" % (i + 1))


func test_the_head_is_a_sensor_unit_not_a_face() -> void:
	# The head's lit parts: one work lamp and one status light, nothing in a mirrored pair.
	var mesh: Mesh = _mesh("Head")
	for s: int in mesh.get_surface_count():
		var nm: String = mesh.surface_get_material(s).resource_name
		if nm != "Lamp" and nm != "Pilot":
			continue
		var box := AABB()
		var first: bool = true
		for v: Vector3 in (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			box = AABB(v, Vector3.ZERO) if first else box.expand(v)
			first = false
		assert_gt(box.position.x, 0.0, "the %s is on one side only (no pair of eyes)" % nm)
	var box: AABB = mesh.get_aabb()
	assert_between(box.size.x, 0.5, 1.0, "about the old head's width, so it still clears the walls")
	assert_gt(box.position.y, -0.32, "its neck ends inside the mast's bearing")


func test_levels_of_detail() -> void:
	var near: int = 0
	var low: int = 0
	var far: int = 0
	var times: Dictionary = {"ArmBase": 3, "Upper": 3, "Fore": 3}
	for part: String in ["Shell", "Bay", "Head", "ArmBase", "Upper", "Fore", "Chassis", "Housing", "Visor"]:
		var n: int = int(times.get(part, 1))
		near += n * _tris(_mesh(part))
		low += n * _tris(_mesh(part + "Low"))
		far += n * _tris(_mesh(part + "Far"))
		assert_lt(_tris(_mesh(part + "Low")), _tris(_mesh(part)), part)
		for end: String in ["", "Low", "Far"]:
			var mat := _mesh(part + end).surface_get_material(0) as BaseMaterial3D
			assert_true(mat.vertex_color_use_as_albedo, "%s%s is painted by its vertex colours" % [part, end])
	assert_between(near, 3000, 9000, "the whole machine near, with three arms (%d)" % near)
	assert_between(float(low) / near, 0.1, 0.36, "Low is about a quarter to a third (%d of %d)" % [low, near])
	assert_lt(far, 700, "the whole machine far (%d)" % far)


func test_low_graphics_draws_the_light_meshes() -> void:
	var m := _fab(2)
	m.set_building(true)
	var shell := m.get_node("Shell") as MeshInstance3D
	var far := shell.get_node("ShellFar") as MeshInstance3D
	assert_eq(far.visibility_range_begin, shell.visibility_range_end, "one takes over where the other stops")
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(shell.mesh, _mesh("ShellLow"))
	assert_eq((m.get_node("BuilderHead") as MeshInstance3D).mesh, _mesh("HeadLow"))
	assert_eq((m.get_node("Bay") as MeshInstance3D).mesh, _mesh("BayLow"))
	assert_eq((m.get_node("Bay/Arm2/Upper/Fore") as MeshInstance3D).mesh, _mesh("ForeLow"), "the second arm too")
	assert_eq((m.get_node("Bay/Chassis/Housing") as MeshInstance3D).mesh, _mesh("HousingLow"))
	assert_true(_lit(shell), "and it is still lit")
	assert_true(_lit(m.get_node("Bay") as MeshInstance3D))
	assert_almost_eq(shell.visibility_range_end, FabricatorModel.NEAR_M * YardModels.LOW_K, 0.01)
	m.set_level(3)
	assert_eq((m.get_node("Bay/Arm3/Upper") as MeshInstance3D).mesh, _mesh("UpperLow"), "an arm bought on Low")


func test_the_model_stands_where_the_game_expects_it() -> void:
	var m := _fab()
	var box: AABB = _mesh("Shell").get_aabb()
	assert_almost_eq(box.position.y, 0.0, 0.02, "on the ground")
	assert_almost_eq(box.position.x, -2.3, 0.06, "the slab is 4.6 m wide")
	assert_almost_eq(box.end.x, 2.3, 0.06)
	assert_almost_eq(box.position.z, -2.0, 0.06, "and 3.4 m deep behind the conveyor")
	assert_between(box.end.z, 2.9, 3.2, "the out-conveyor runs to z 3.0")
	assert_between(box.end.y, 2.9, 3.15, "the gantry, under the sign")
	var solid := m.get_node("FabricatorSolid").find_children("*", "CollisionShape3D", true, false)
	assert_gt(solid.size(), 0)
	# The pad lies under the workpiece, on the bay floor.
	var pad: AABB = _mesh("Bay").get_aabb()
	assert_true(pad.grow(0.01).has_point(FabricatorModel.PAD), "the pad's top is where the chassis stands")
	# The arms' feet and the grippers' work stay inside the walls (inner faces at x +-1.3).
	for at: Vector3 in FabricatorModel.MOUNTS:
		assert_lt(absf(at.x) + 0.28, 1.3, "a turret clears the wall")
