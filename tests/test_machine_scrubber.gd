extends GutTest
## The Air Scrubber's model (tools/yard_build/machines/scrubber.py, systems/camp/machines/scrubber_model.gd):
## the meshes are the file's, the rotor keeps Hub's pivot and turns round the upright, the lamps
## follow power, Low draws the light meshes, and the model keeps the old unit's size.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH
	GameState.world["hub_scrubbers"] = 0


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()
	GameState.world["hub_scrubbers"] = 0


func _hub() -> Hub:
	var hub := Hub.new()
	add_child_autofree(hub)
	hub.set_process(false)
	return hub


func _mesh(part: String) -> Mesh:
	return YardModels.mesh(ScrubberModel.GLB, part)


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


## The unit and the fan pivot Hub made for scrubber `i`.
func _unit(hub: Hub, i: int) -> MeshInstance3D:
	var found: Array[Node] = hub.find_children("Scrubber", "MeshInstance3D", true, false)
	return found[i] as MeshInstance3D


func test_a_built_unit_and_its_rotor_are_the_files_meshes() -> void:
	var hub := _hub()
	hub.call("_build_scrubber", 0, false)
	hub.call("_build_scrubber", 1, false)
	assert_eq(hub.find_children("Scrubber", "MeshInstance3D", true, false).size(), 2, "one model per unit")
	for i: int in 2:
		var body := _unit(hub, i)
		var host := body.get_parent() as MeshInstance3D
		assert_eq(body.mesh, _mesh("Scrubber"))
		assert_eq((body.get_node("ScrubberFar") as MeshInstance3D).mesh, _mesh("ScrubberFar"))
		assert_null(host.mesh, "Hub's own node draws nothing itself")
		assert_almost_eq(host.position, Vector3(6.5 - i * 1.6, 0, -6.5), Vector3.ONE * 0.001, "where the old unit stood")
		assert_almost_eq(host.rotation.y, i * 0.4, 0.001, "turned as before")
		var pivot: Node3D = hub._fans[i]
		assert_almost_eq(pivot.position, host.position + Vector3(0, 1.95, 0), Vector3.ONE * 0.001, "the fan's pivot")
		var fan := pivot.get_node("Fan") as MeshInstance3D
		assert_eq(fan.mesh, _mesh("Fan"))
		assert_eq((fan.get_node("FanFar") as MeshInstance3D).mesh, _mesh("FanFar"))


func test_the_rotor_lies_flat_in_its_shroud_and_turns_round_the_upright() -> void:
	var hub := _hub()
	hub.call("_build_scrubber", 0, false)
	var pivot: Node3D = hub._fans[0]
	var fan := pivot.get_node("Fan") as MeshInstance3D
	var up: Vector3 = fan.global_transform.basis.y
	assert_almost_eq(up, Vector3.UP, Vector3.ONE * 0.001, "the rotor's shaft stands upright")
	var before: Vector3 = fan.global_transform.basis.x
	pivot.rotate_object_local(Vector3.FORWARD, 0.5)  # what Hub._process does each frame
	assert_almost_eq(fan.global_transform.basis.y, Vector3.UP, Vector3.ONE * 0.001, "and stays upright as it turns")
	assert_gt(fan.global_transform.basis.x.angle_to(before), 0.4, "it turned")
	# The rotor fits inside the shroud and under the guard.
	var box: AABB = _mesh("Fan").get_aabb()
	assert_lt(maxf(absf(box.position.x), absf(box.end.x)), 0.49, "inside the 0.5 m shroud")
	assert_lt(maxf(absf(box.position.z), absf(box.end.z)), 0.49)
	assert_lt(ScrubberModel.FAN_AT.y + box.end.y, 2.02, "under the guard")


func test_levels_of_detail() -> void:
	for part: String in ["Scrubber", "Fan"]:
		for end: String in ["", "Low", "Far"]:
			var mat := _mesh(part + end).surface_get_material(0) as BaseMaterial3D
			assert_true(mat.vertex_color_use_as_albedo, "%s%s is painted by its vertex colours" % [part, end])
	var near: int = _tris(_mesh("Scrubber")) + _tris(_mesh("Fan"))
	var low: int = _tris(_mesh("ScrubberLow")) + _tris(_mesh("FanLow"))
	assert_between(near, 3000, 9000, "the whole machine near (%d)" % near)
	assert_between(float(low) / near, 0.1, 0.36, "Low is about a quarter to a third (%d of %d)" % [low, near])
	assert_lt(_tris(_mesh("ScrubberFar")) + _tris(_mesh("FanFar")), 700, "the whole machine far")


func test_lamps_follow_power() -> void:
	var hub := _hub()
	hub.call("_build_scrubber", 0, false)
	var body := _unit(hub, 0)
	var light: OmniLight3D = null
	for c: Node in body.get_children():
		if c is OmniLight3D:
			light = c
	assert_not_null(light, "the small light in front of the pilot lamp")
	assert_true(_lit(body), "a scrubber that stands is running: its pilot lamps are lit")
	assert_true(light.visible)
	YardArt.set_powered(body.get_parent(), false)
	assert_false(_lit(body))
	assert_false(_lit(body.get_node("ScrubberFar") as MeshInstance3D))
	assert_false(light.visible)
	YardArt.set_powered(body.get_parent(), true)
	assert_true(_lit(body))


func test_low_graphics_draws_the_light_meshes() -> void:
	var hub := _hub()
	hub.call("_build_scrubber", 0, false)
	var body := _unit(hub, 0)
	var fan := (hub._fans[0] as Node3D).get_node("Fan") as MeshInstance3D
	var far := body.get_node("ScrubberFar") as MeshInstance3D
	assert_eq(far.visibility_range_begin, body.visibility_range_end, "one takes over where the other stops")
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(body.mesh, _mesh("ScrubberLow"))
	assert_eq(fan.mesh, _mesh("FanLow"))
	assert_true(_lit(body), "and it is still lit")
	assert_almost_eq(body.visibility_range_end, YardModels.MACHINE_NEAR_M * YardModels.LOW_K, 0.01)


func test_the_model_keeps_the_old_units_size() -> void:
	var box: AABB = _mesh("Scrubber").get_aabb()
	assert_almost_eq(box.position.y, 0.0, 0.02, "on the ground")
	assert_almost_eq(box.size.x, 1.45, 0.06, "the 1.45 m skid: six stand 1.6 m apart")
	assert_between(box.end.z, 0.70, 0.86, "the front: skid, control box and its lead")
	assert_gt(box.position.z, -0.95, "the back duct reaches no further than the old pipe (-0.95)")
	assert_between(box.end.y, 2.2, 2.7, "the stack's cowl, about where the old fan's blades reached")
	assert_true(box.has_point(ScrubberModel.FAN_AT), "the fan's pivot is inside the shroud")
	assert_true(box.has_point(Vector3(0.58, 1.6, 0.58)), "the 1.16 m body")


func test_a_logic_only_hub_builds_no_model() -> void:
	var hub := Hub.new()
	hub.visuals = false
	add_child_autofree(hub)
	hub.set_process(false)
	hub.call("_build_scrubber", 0, false)
	assert_eq(hub.find_children("Scrubber", "MeshInstance3D", true, false).size(), 0)
	assert_eq(hub._fans.size(), 0)


func test_the_standalone_unit_for_pictures_is_whole_and_lit() -> void:
	var unit: Node3D = ScrubberModel.standalone()
	add_child_autofree(unit)
	var body := unit.get_node("Scrubber") as MeshInstance3D
	var fan := unit.get_node("FanPivot/Fan") as MeshInstance3D
	assert_eq(body.mesh, _mesh("Scrubber"))
	assert_eq(fan.mesh, _mesh("Fan"))
	assert_almost_eq(fan.global_position, unit.global_position + ScrubberModel.FAN_AT, Vector3.ONE * 0.001)
	assert_almost_eq(fan.global_transform.basis.y, Vector3.UP, Vector3.ONE * 0.001)
	assert_true(_lit(body))
