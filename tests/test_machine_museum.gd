extends GutTest
## The Museum's modelled hall (tools/yard_build/machines/museum.py, systems/camp/machines/museum_model.gd):
## the building is joined from the file's modules for whatever depth and plinths the data asks for,
## the roof still lifts away, the lamps are lit, Low draws the light meshes, and what the game
## hangs in the hall (plinth tops, name plates, shelves, colliders) is where the model expects it.

var _quality: int
var _kept: Array


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH
	_kept = [GameState.flags, GameState.stats, GameState.orbit]
	GameState.flags = {"museum_built": true}
	GameState.stats = {}
	GameState.orbit = {"schema": 1}


func after_each() -> void:
	GameState.flags = _kept[0]
	GameState.stats = _kept[1]
	GameState.orbit = _kept[2]
	Settings.quality = _quality
	Settings.changed.emit()


func _hall(d: float, rows: int) -> Node3D:
	var points: Array = []
	var glass: Array[Vector3] = []
	for i: int in rows:
		points.append(MuseumHall.row_points(i, 8))
	glass.append(points[0][0])
	var hall: Node3D = MuseumHall.build(MuseumHall.WIDTH, d, 0.0, points, glass, [-1.0, 1.0] as Array[float], false)
	add_child_autofree(hall)
	return hall


func _mesh(part: String) -> Mesh:
	return YardModels.mesh(MuseumModel.GLB, part)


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


func test_the_file_has_every_module_at_three_levels() -> void:
	for part: String in ["Front", "FrontTop", "Side", "SidePost", "Back", "BackTop", "Floor", "Roof", "Truss", "Pendant", "Plinth", "Case", "CaseEnd", "CasePlate"]:
		for end: String in ["", "Low", "Far"]:
			assert_not_null(_mesh(part + end), part + end)
	for part: String in ["PlinthGlass", "CasePost"]:  # too small to draw far off
		assert_not_null(_mesh(part))
		assert_not_null(_mesh(part + "Low"))


func test_the_hall_is_two_modelled_meshes_and_the_glass() -> void:
	var d: float = MuseumHall.depth(Museum.rows().size())
	var hall := _hall(d, Museum.rows().size())
	var shell := hall.get_node("Shell") as MeshInstance3D
	var top := hall.get_node("Roof/Shell") as MeshInstance3D
	assert_not_null(shell)
	assert_not_null(top)
	for node: MeshInstance3D in [shell, top]:
		assert_true(str(node.mesh.surface_get_material(0).resource_path).begins_with(MuseumModel.GLB) or node.mesh.surface_get_material(0).resource_name in ["Yard", "Lamp", "Pilot"], "the file's own materials")
		assert_lte(node.mesh.get_surface_count(), 3, "a few draws")
		assert_true(_lit(node), "its lamps are lit")
		assert_eq(node.get_child_count(), 1, "one far mesh")
	var drawn: int = 0
	for n: Node in hall.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).mesh:
			drawn += 1
	assert_lte(drawn, 6, "hall, top, their far meshes, the glass below and the glass above")


func test_triangles_stay_in_budget_for_the_hall_the_data_asks_for() -> void:
	var rows: int = Museum.rows().size()
	var d: float = MuseumHall.depth(rows)
	var hall := _hall(d, rows)
	var shell := hall.get_node("Shell") as MeshInstance3D
	var top := hall.get_node("Roof/Shell") as MeshInstance3D
	var of: Array = shell.get_meta("yard_lod")
	var of_top: Array = top.get_meta("yard_lod")
	var near: int = _tris(_mesh(of[1])) + _tris(_mesh(of_top[1]))
	var low: int = _tris(_mesh(str(of[1]) + "Low")) + _tris(_mesh(str(of_top[1]) + "Low"))
	var far: int = _tris(_mesh(str(of[1]) + "Far")) + _tris(_mesh(str(of_top[1]) + "Far"))
	gut.p("museum triangles (%d rows, depth %.2f): near %d, Low %d, Far %d" % [rows, d, near, low, far])
	assert_lt(near, 15000)
	assert_lt(low, 4000)
	assert_lt(far, 900)
	assert_gt(near, low)
	assert_gt(low, far)


func test_the_hall_fits_any_depth() -> void:
	for rows: int in [2, 3, 6]:
		var d: float = MuseumHall.depth(rows)
		var hall := _hall(d, rows)
		var box: AABB = (hall.get_node("Shell") as MeshInstance3D).mesh.get_aabb()
		assert_almost_eq(box.position.z, -d - 0.25, 0.12, "%d rows: the back wall and its apron end the hall" % rows)
		assert_almost_eq(box.end.z, 1.73, 0.1, "the benches stand in front")
		assert_between(box.size.x, MuseumHall.WIDTH, MuseumHall.WIDTH + 1.1, "walls, apron and downpipes")
		assert_between(box.position.y, -0.4, 0.0, "on the ground: only the ramp's slab runs into it")
		assert_lt(box.end.y, MuseumHall.WALL_H + 0.05, "nothing of the hall is over the walls")
		var top: AABB = (hall.get_node("Roof/Shell") as MeshInstance3D).mesh.get_aabb()
		assert_gt(top.position.y, 2.1, "everything overhead is over Lumi's head")
		assert_almost_eq(top.end.y, MuseumHall.WALL_H + MuseumHall.RIDGE + 0.15, 0.1)
		assert_almost_eq(top.position.z, -d - MuseumModel.EAVE_BACK, 0.05)
		for f: Array in [MuseumModel.fit(d - MuseumHall.WALL_T, MuseumModel.FLOOR_M), MuseumModel.fit(d + 1.1, MuseumModel.ROOF_M),
				MuseumModel.fit(d - 3.2, MuseumModel.CASE_M), [0, (d - MuseumModel.SIDE_FROM) / MuseumModel.side_bays(d) / MuseumModel.SIDE_M]]:
			assert_between(float(f[1]), 0.67, 1.5, "a slice is only stretched a little")


func test_a_plinth_is_the_size_the_game_stands_things_on() -> void:
	var box: AABB = _mesh("Plinth").get_aabb()
	assert_almost_eq(box.end.y, MuseumHall.PLINTH.y, 0.001, "its top is where the find stands")
	assert_almost_eq(box.position.y, 0.0, 0.001)
	assert_almost_eq(box.size.x, MuseumHall.PLINTH.x, 0.005)
	assert_almost_eq(box.position.z, -MuseumHall.PLINTH.z * 0.5, 0.005)
	assert_between(box.end.z, MuseumHall.PLINTH.z * 0.5 + 0.012, MuseumHall.PLINTH.z * 0.5 + 0.07, "only the plate and its light stand proud")
	# The name is written 16 mm in front of the body: the plate's face is just behind it.
	var plate: float = -INF
	for v: Vector3 in _mesh("Plinth").get_faces():
		if absf(v.y - 0.66) < 0.11 and absf(v.x) < 0.38:
			plate = maxf(plate, v.z)
	assert_between(plate, MuseumHall.PLINTH.z * 0.5 + 0.005, MuseumHall.PLINTH.z * 0.5 + 0.0155)
	var glass: AABB = _mesh("PlinthGlass").get_aabb()
	assert_almost_eq(glass.get_center().y, MuseumHall.PLINTH.y + 0.31, 0.02, "round the show glass")
	assert_almost_eq(glass.size.x, 0.84, 0.03)
	assert_almost_eq(glass.size.z, 0.74, 0.03)


func test_the_case_keeps_the_shelves_the_finds_stand_on() -> void:
	var tops: Dictionary = {}
	var faces: PackedVector3Array = _mesh("Case").get_faces()
	for i: int in range(0, faces.size(), 3):
		var n: Vector3 = (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).normalized()
		if absf(absf(n.y) - 1.0) < 0.01 and faces[i].y > 0.6 and faces[i].y < 2.0:
			tops[snappedf(faces[i].y, 0.001)] = true
	for y: float in MuseumHall.CASE_SHELVES:
		assert_has(tops, snappedf(y, 0.001), "a shelf top at %.2f" % y)
	var box: AABB = _mesh("Case").get_aabb()
	var front: float = MuseumHall.WIDTH * 0.5 - MuseumHall.WALL_T - MuseumHall.CASE_D
	assert_almost_eq(box.position.x, front, 0.025, "its front is where the glass is")
	assert_lte(box.end.x, MuseumHall.WIDTH * 0.5 - MuseumHall.WALL_T + 0.001, "it stands against the wall, not in it")
	assert_almost_eq(box.size.z, MuseumModel.CASE_M, 0.001)


func test_the_back_wall_is_flat_where_records_and_photos_hang() -> void:
	var face: float = -INF
	for v: Vector3 in _mesh("Back").get_faces():
		if v.y > 1.4 and absf(v.x) < 8.0:
			face = maxf(face, v.z)
	assert_almost_eq(face, MuseumHall.WALL_T, 0.001, "nothing stands proud of the wall above the rail")


func test_the_roof_lifts_away_while_lumi_is_inside() -> void:
	var m := Museum.new()
	var w := _Yard.new()
	add_child_autofree(w)
	w.interactables = Interactables.new()
	autofree(w.interactables)
	w.patch = Node3D.new()
	w.add_child(w.patch)
	m.world = w
	w.add_child(m)
	m._build_hall(false)
	assert_eq(m._roof.name, &"Roof")
	assert_not_null(m._roof.get_node_or_null("Shell"), "the roof, trusses and name board hang under it")
	assert_eq(m._roof.find_children("*", "Label3D", false, false).size(), 2, "with the name")
	w.patch.position = Vector3(0, 0.1, -4.0)
	m._process(0.2)
	assert_false(m._roof.visible, "inside: the camera sees in")
	w.patch.position = Vector3(0, 0.1, 9.0)
	m._process(0.2)
	assert_true(m._roof.visible)
	assert_gt(m.plinths.size(), 0, "this world's finds each have a plinth")
	for id: String in m.plinths:
		var p := m.plinths[id] as Node3D
		assert_not_null(p.get_node_or_null("Name"), "%s keeps its name plate" % id)
	var solid: int = 0
	for n: Node in m.find_children("*", "CollisionShape3D", true, false):
		solid += 1
	assert_gt(solid, m.plinths.size() + 6, "walls, posts, cases and plinths are as solid as before")
	assert_eq(m.find_children("*", "OmniLight3D", true, false).size(), 2, "the room's two lamps")


func test_low_draws_the_light_meshes() -> void:
	var d: float = MuseumHall.depth(4)
	var hall := _hall(d, 4)
	var shell := hall.get_node("Shell") as MeshInstance3D
	var of: Array = shell.get_meta("yard_lod")
	assert_eq(shell.mesh, _mesh(of[1]))
	assert_almost_eq(shell.visibility_range_end, MuseumModel.NEAR_M, 0.01)
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(shell.mesh, _mesh(str(of[1]) + "Low"))
	assert_true(_lit(shell), "still lit")
	assert_almost_eq(shell.visibility_range_end, MuseumModel.NEAR_M * YardModels.LOW_K, 0.01)
	assert_almost_eq((shell.get_child(0) as MeshInstance3D).visibility_range_begin, MuseumModel.NEAR_M * YardModels.LOW_K, 0.01)


func test_the_small_hall_on_a_terrace_is_narrower_and_keeps_only_the_cases_asked_for() -> void:
	var d: float = MuseumHall.depth(2)
	var points: Array = [MuseumHall.row_points(0, 4), MuseumHall.row_points(1, 4)]
	var none: Array[Vector3] = []
	var hall: Node3D = MuseumHall.build(MuseumHall.SMALL_WIDTH, d, 0.4, points, none, [1.0] as Array[float], false)
	add_child_autofree(hall)
	var shell := hall.get_node("Shell") as MeshInstance3D
	var box: AABB = shell.mesh.get_aabb()
	assert_between(box.size.x, MuseumHall.SMALL_WIDTH, MuseumHall.SMALL_WIDTH + 1.1, "walls moved in to the small hall's width")
	assert_almost_eq(box.get_center().x, 0.0, 0.2, "and it stays centred")
	var top := hall.get_node("Roof/Shell") as MeshInstance3D
	assert_between(top.mesh.get_aabb().size.x, MuseumHall.SMALL_WIDTH, MuseumHall.SMALL_WIDTH + 1.6, "the small hall's own roof")
	var both: Node3D = MuseumHall.build(MuseumHall.SMALL_WIDTH, d, 0.4, points, none, [-1.0, 1.0] as Array[float], false)
	add_child_autofree(both)
	assert_gt(_tris((both.get_node("Shell") as MeshInstance3D).mesh), _tris(shell.mesh), "a second case is more mesh")
	var stone: int = 0
	for n: Node in hall.get_children():
		if n is MeshInstance3D and n != shell and (n as MeshInstance3D).mesh.get_aabb().position.y < -0.3:
			stone += 1
	assert_gt(stone, 0, "the terrace under a raised hall is still built")


class _Yard extends Node3D:
	var interactables: Interactables
	var patch: Node3D
