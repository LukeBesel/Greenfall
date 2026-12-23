extends GutTest
## The Telescope's model (tools/yard_build/machines/telescope.py, systems/camp/machines/telescope_model.gd):
## the meshes are the file's, the dome's halves, the tube and its fork keep their pivots and still
## move as before, the lamps follow power, Low draws the light meshes, and the game's solid, label
## and anchor still stand where the model expects them.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()


## A Telescope with its model up, as planet/sites/yard_site.gd and tools/yard_lineup.gd make it.
func _scope() -> Telescope:
	var t := Telescope.new()
	t.data = RemoteProgress.cfg()
	t.call("_spawn", false)
	autofree(t)
	# Only the model goes in the tree (the node itself would start the view and the remote crews).
	var model: Node3D = t._model
	t.remove_child(model)
	add_child_autofree(model)
	return t


func _mesh(part: String) -> Mesh:
	return YardModels.mesh(TelescopeModel.GLB, part)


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


func test_every_part_is_the_files_mesh_on_its_pivot() -> void:
	var t := _scope()
	var model: Node3D = t._model
	assert_eq(str(model.name), "Observatory")
	var body := model.get_node("Body") as MeshInstance3D
	assert_eq(body.mesh, _mesh("Body"))
	assert_eq((body.get_node("BodyFar") as MeshInstance3D).mesh, _mesh("BodyFar"))
	var dome: Node3D = model.get_node("Dome")
	assert_almost_eq(dome.position, Vector3(0, 1.53, 0), Vector3.ONE * 0.001, "the dome turns where it did")
	assert_eq((dome.get_node("DomeRing") as MeshInstance3D).mesh, _mesh("DomeRing"))
	assert_eq(t._shell_l.get_parent(), dome, "the halves turn with the dome")
	assert_eq(t._shell_r.get_parent(), dome)
	assert_almost_eq(t._shell_l.position, Vector3(-1.6, 0, 0), Vector3.ONE * 0.001, "hinged on the rim")
	assert_almost_eq(t._shell_r.position, Vector3(1.6, 0, 0), Vector3.ONE * 0.001)
	var sl := t._shell_l.get_node("Shell") as MeshInstance3D
	var sr := t._shell_r.get_node("Shell") as MeshInstance3D
	assert_eq(sl.mesh, _mesh("Shell"))
	assert_eq(sr.mesh, _mesh("Shell"), "both halves share one mesh")
	assert_almost_eq(sl.rotation.y, 0.0, 0.001)
	assert_almost_eq(absf(sr.rotation.y), PI, 0.001, "the second is turned half round")
	assert_almost_eq(t._tube.position, Vector3(0, 1.7, 0), Vector3.ONE * 0.001, "the tube's pivot")
	assert_eq((t._tube.get_node("Tube") as MeshInstance3D).mesh, _mesh("Tube"))
	assert_eq((t._lift.get_node("Lift") as MeshInstance3D).mesh, _mesh("Lift"))
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		assert_true(n.has_meta("yard_lod") or n.has_meta("yard_far_m"), "%s is still built in code" % n.name)


func test_the_halves_close_into_one_dome_inside_the_solid() -> void:
	var t := _scope()
	var half: AABB = _mesh("Shell").get_aabb()
	# Round its hinge: the half reaches from the hinge to the slit (1.6 m), the dome's full depth and height.
	assert_almost_eq(half.position.x, 0.0, 0.08, "it starts at its hinge")
	assert_almost_eq(half.end.x, 1.6, 0.03, "and ends at the slit, where the other half begins")
	assert_almost_eq(half.size.z, 3.2, 0.12)
	assert_almost_eq(half.end.y, 1.6, 0.06, "as high as the old dome")
	var cs: CollisionShape3D = t._model.find_children("*", "CollisionShape3D", true, false)[0]
	var cyl := cs.shape as CylinderShape3D
	assert_almost_eq(cyl.radius, 1.75, 0.001, "the solid is the game's, unchanged")
	assert_almost_eq(cyl.height, 3.2, 0.001)
	assert_between(TelescopeModel.DOME_AT.y + half.end.y, 3.0, cs.position.y + cyl.height * 0.5, "the crown is inside the solid")
	var body: AABB = _mesh("Body").get_aabb()
	assert_almost_eq(body.position.y, 0.0, 0.02, "it stands on the ground")
	assert_true(body.has_point(Vector3(0, 0.05, 2.45)), "the entrance step")
	assert_true(body.has_point(Vector3(0, 1.3, 1.72)), "the sign board behind the label")
	assert_lt(Vector2(body.size.x, body.size.z).length() * 0.5, 3.6, "nothing strays far from the pad")


func test_using_it_parts_the_dome_and_raises_the_tube() -> void:
	var t := _scope()
	assert_almost_eq(t._shell_l.rotation.z, 0.0, 0.001, "closed until it is used")
	assert_almost_eq(rad_to_deg(t._tube.rotation.x), 25.0, 0.01, "the tube rests at 25 degrees")
	assert_almost_eq(t._lift.position, t._tube.position, Vector3.ONE * 0.001, "the fork holds the tube")
	t._open = 1.0
	t._pose()
	assert_almost_eq(rad_to_deg(t._shell_l.rotation.z), 16.0, 0.01)
	assert_almost_eq(rad_to_deg(t._shell_r.rotation.z), -16.0, 0.01)
	assert_almost_eq(t._shell_l.position.x, -1.92, 0.001, "the halves slide out on their rails")
	assert_almost_eq(t._shell_r.position.x, 1.92, 0.001)
	assert_almost_eq(rad_to_deg(t._tube.rotation.x), 57.0, 0.01)
	assert_almost_eq(t._tube.position.y, 2.05, 0.001)
	assert_almost_eq(t._lift.position.y, 2.05, 0.001, "the fork rises with the tube")
	assert_almost_eq(t._lift.rotation, Vector3.ZERO, Vector3.ONE * 0.001, "and does not tilt")
	# Open, the objective looks out between the halves: above the rim, between the slit's edges.
	var lens: Vector3 = t._tube.transform * Vector3(0, 0, -1.1)
	assert_gt(lens.y, 2.8, "the objective is up in the slit")
	var slit_half: float = 0.32 + 1.6 * (1.0 - cos(deg_to_rad(16.0))) + (lens.y - 1.53) * sin(deg_to_rad(16.0))
	assert_gt(slit_half, 0.29 + 0.1, "the open slit is wider than the dew shield")


func test_the_tube_fits_the_fork_and_the_closed_dome() -> void:
	var tube: AABB = _mesh("Tube").get_aabb()
	assert_almost_eq(tube.position.z, -1.14, 0.02, "the objective end, where the old tube's was")
	assert_lt(tube.size.x * 0.5, 0.34, "between the fork's arms")
	var lift: AABB = _mesh("Lift").get_aabb()
	assert_gt(lift.size.x, 0.8, "the arms pass either side of the tube")
	assert_lt(TelescopeModel.PIVOT_AT.y + lift.position.y, 0.2, "the column reaches down into the pier")
	# At rest (25 degrees) every corner of the tube is inside the closed dome's inner skin.
	var rest := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(25.0)), TelescopeModel.PIVOT_AT)
	for i: int in 8:
		var p: Vector3 = rest * tube.get_endpoint(i)
		if p.y > TelescopeModel.DOME_AT.y:
			assert_lt((p - TelescopeModel.DOME_AT).length(), 1.55, "the tube would poke through the closed dome")


func test_levels_of_detail() -> void:
	var near: int = 0
	var low: int = 0
	var far: int = 0
	for part: String in ["Body", "DomeRing", "Shell", "Lift", "Tube"]:
		var n: int = 2 if part == "Shell" else 1
		near += n * _tris(_mesh(part))
		low += n * _tris(_mesh(part + "Low"))
		far += n * _tris(_mesh(part + "Far"))
		assert_lt(_tris(_mesh(part + "Low")), _tris(_mesh(part)) * 0.45, "%s Low is well under half" % part)
		for end: String in ["", "Low", "Far"]:
			var mat := _mesh(part + end).surface_get_material(0) as BaseMaterial3D
			assert_true(mat.vertex_color_use_as_albedo, "%s%s is painted by its vertex colours" % [part, end])
	assert_between(near, 6000, 12500, "the whole building near (%d)" % near)
	assert_between(float(low) / near, 0.15, 0.33, "Low is about a quarter (%d of %d)" % [low, near])
	assert_lt(far, 700, "the whole building far (%d)" % far)


func test_lamps_follow_power() -> void:
	var t := _scope()
	var body := t._model.get_node("Body") as MeshInstance3D
	assert_true(_lit(body), "an observatory that stands is built: its lamps are lit")
	YardArt.set_powered(body, false)
	assert_false(_lit(body))
	assert_false(_lit(body.get_node("BodyFar") as MeshInstance3D))
	YardArt.set_powered(body, true)
	assert_true(_lit(body))
	assert_true(_lit(body.get_node("BodyFar") as MeshInstance3D))


func test_low_graphics_draws_the_light_meshes() -> void:
	var t := _scope()
	var body := t._model.get_node("Body") as MeshInstance3D
	var shell := t._shell_r.get_node("Shell") as MeshInstance3D
	var far := body.get_node("BodyFar") as MeshInstance3D
	assert_eq(far.visibility_range_begin, body.visibility_range_end, "one takes over where the other stops")
	assert_almost_eq(body.visibility_range_end, TelescopeModel.NEAR_M, 0.01)
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(body.mesh, _mesh("BodyLow"))
	assert_eq(shell.mesh, _mesh("ShellLow"))
	assert_eq((t._tube.get_node("Tube") as MeshInstance3D).mesh, _mesh("TubeLow"))
	assert_true(_lit(body), "and it is still lit")
	assert_almost_eq(body.visibility_range_end, TelescopeModel.NEAR_M * YardModels.LOW_K, 0.01)


func test_the_game_still_hangs_its_own_things_on_it() -> void:
	var t := _scope()
	var labels: Array = t._model.find_children("*", "Label3D", true, false)
	assert_eq(labels.size(), 1, "the OBSERVATORY label")
	var at: Vector3 = (labels[0] as Label3D).get_parent().position + (labels[0] as Label3D).position
	assert_almost_eq(at, Vector3(0, 1.3, 1.74), Vector3.ONE * 0.001)
	assert_true(_mesh("Body").get_aabb().has_point(at - Vector3(0, 0, 0.02)), "it hangs on the sign board")
	assert_not_null(t._anchor, "the spot to use it from")
	assert_almost_eq(t._anchor.position.distance_to(t._model.position), 2.2, 0.001)
	assert_null(t._model.get_node_or_null("Annex"), "the code-built annex is gone: it is part of the Body")
