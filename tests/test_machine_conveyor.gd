extends GutTest
## The Belt Drive's models (systems/camp/machines/conveyor_model.gd, automation/conveyor.gd): the
## pad and turntable are the file's parts on the nodes the game moves, a belt run of any length is
## joined from whole slices with its drums and knuckle, the lamps follow the power, and Low and
## Far draw the lighter meshes.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()


func _belt() -> Conveyor:
	var c := Conveyor.new()
	add_child_autofree(c)
	c.process_mode = Node.PROCESS_MODE_DISABLED
	return c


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


## Every modelled part of the machine: [path, part name] of each node YardModels.machine made.
func _parts(c: Conveyor) -> Array:
	var out: Array = []
	for n: Node in c.find_children("*", "MeshInstance3D", true, false):
		if n.has_meta("yard_lod") and str(n.get_meta("yard_lod")[0]) != MachineArt.SIGN_GLB:  # the sign's ring is its own file (test_machine_signs)
			out.append([n.get_meta("yard_lod")[0], n.get_meta("yard_lod")[1]])
	return out


func _count(n: Array, part: String) -> int:
	var k: int = 0
	for r: Array in n:
		k += int(r[0] == part)
	return k


func test_the_pad_and_turntable_are_the_modelled_parts_on_the_games_nodes() -> void:
	var c := _belt()
	var pad := c.get_node("Pad") as MeshInstance3D
	assert_eq(pad.mesh, YardModels.mesh(ConveyorModel.PAD, "Pad"))
	assert_eq(pad.position, c.hopper_pos(), "where the old pad stood")
	var disc := c.get_node("Turntable/Disc") as MeshInstance3D
	assert_eq(disc.mesh, YardModels.mesh(ConveyorModel.PAD, "Disc"))
	assert_eq(disc.get_parent(), c._turntable, "the disc rides the node the game turns")
	assert_eq(c._turntable.position, c.hopper_pos() + Vector3(0, 0.1, 0))
	assert_not_null(pad.get_node_or_null("Sign"), "the picture sign still stands on the gantry")
	var box: AABB = pad.mesh.get_aabb()
	assert_almost_eq(box.end.y, 2.525, 0.03, "the gantry and the sign's stubs are as tall as before")
	assert_almost_eq(box.position.x, -1.11, 0.03, "the left column's foot")
	assert_almost_eq(disc.mesh.get_aabb().end.y, 0.1, 0.012, "a bale rides the rollers 0.2 m up")
	assert_almost_eq(disc.mesh.get_aabb().size.x, 1.52, 0.01)
	for part: String in ["Pad", "Disc"]:
		for end: String in ["", "Low", "Far"]:
			var mat := YardModels.mesh(ConveyorModel.PAD, part + end).surface_get_material(0) as BaseMaterial3D
			assert_true(mat.vertex_color_use_as_albedo, "%s%s is painted by its vertex colours" % [part, end])


func test_the_lamps_follow_the_power_and_far_takes_over() -> void:
	var c := _belt()
	var pad := c.get_node("Pad") as MeshInstance3D
	assert_true(_lit(pad), "it only stands once built: lit from the start")
	YardArt.set_powered(pad, false)
	assert_false(_lit(pad))
	assert_false(_lit(pad.get_node("PadFar") as MeshInstance3D))
	YardArt.set_powered(pad, true)
	assert_true(_lit(pad))
	var far := pad.get_node("PadFar") as MeshInstance3D
	assert_eq(far.mesh, YardModels.mesh(ConveyorModel.PAD, "PadFar"))
	assert_eq(far.visibility_range_begin, pad.visibility_range_end, "one takes over where the other stops")
	assert_true(c._lamp != null, "the beacon the game pulses is still its own lamp")


func test_a_run_of_any_length_is_whole_slices_with_its_ends() -> void:
	for length: float in [0.3, 0.73, 1.11, 2.13, 3.75, 6.2, 11.0]:
		var n: int = ConveyorModel.slices(length)
		var k: float = length / (n * ConveyorModel.MODULE)
		assert_between(k, 0.66, 1.51, "%.2f m: the slices are stretched %.2f times" % [length, k]) if length >= 0.34 else assert_eq(n, 1)
		for ends: Array in [[true, true], [true, false], [false, true], [false, false]]:
			var rows: Array = ConveyorModel.run_rows(length, ends[0], ends[1])
			assert_eq(_count(rows, "BeltRail"), n)
			assert_eq(_count(rows, "BeltBay"), n)
			assert_eq(_count(rows, "BeltEnd"), int(ends[0]) + int(ends[1]), "a drum at the pad and at the goal")
			assert_eq(_count(rows, "BeltKnuckle"), int(not ends[0]), "a knuckle where it follows another run")
			var reach: float = -length * 0.5
			for r: Array in rows:
				if r[0] == "BeltRail":
					var xf: Transform3D = r[1]
					assert_almost_eq(xf.origin.x - 0.5 * ConveyorModel.MODULE * xf.basis.x.x, reach, 0.0005, "no gap between slices")
					reach = xf.origin.x + 0.5 * ConveyorModel.MODULE * xf.basis.x.x
			assert_almost_eq(reach, length * 0.5, 0.0005, "the slices fill the run")
	var host := Node3D.new()
	add_child_autofree(host)
	for length: float in [0.73, 3.75, 6.2]:
		var frame := ConveyorModel.run(host, length, true, true)
		var box: AABB = frame.mesh.get_aabb()
		assert_between(box.position.x, -length * 0.5 - 0.11, -length * 0.5 - 0.05, "%.2f m: the tail drum" % length)
		assert_between(box.end.x, length * 0.5 + 0.05, length * 0.5 + 0.11, "%.2f m: the head drum" % length)
		assert_lt(box.end.y, 0.14, "the sides stand no higher than the old skirts")
		assert_gt(box.position.y, -0.32, "nothing hangs under the run's collider")
		assert_lt(absf(box.position.z), 0.56)
		frame.free()


func test_the_game_builds_its_belts_and_legs_from_the_model() -> void:
	var c := _belt()
	var hp: Vector3 = c.hopper_pos()
	var up: Array[Vector3] = [hp + Vector3(0, 0.16, -0.95), hp + Vector3(0, 1.45, -2.65), hp + Vector3(0, 1.45, -3.38)]
	c._add_line(up, "recycler")  # as Stations lays the recycler's steep run
	var frames: Array[Node] = c.find_children("Frame*", "MeshInstance3D", true, false)
	assert_eq(frames.size(), 4, "two runs to the scale, two to the recycler")
	for f: Node in frames:
		var seg := f.get_parent() as Node3D
		assert_eq(seg.get_parent(), c)
		assert_not_null((f as MeshInstance3D).mesh)
		assert_eq(seg.find_children("*", "CollisionShape3D", true, false).size(), 1, "the run's collider is the game's")
	assert_eq(c._belt_mats.size(), 4, "each run keeps its scrolling belt")
	var legs: Array[Node] = c.find_children("Legs*", "MeshInstance3D", false, false)
	assert_gte(legs.size(), 3)
	for l: Node in legs:
		var box: AABB = (l as MeshInstance3D).mesh.get_aabb()
		assert_almost_eq(box.position.y, 0.0, 0.002, "the feet stand on the ground")
		assert_lt(box.end.y, 1.45, "and the legs stop under the belt")
	var flat: Array = ConveyorModel.leg_rows(Vector3(5, 0.52, 0), Vector3(1.25, 0.52, 0))
	assert_eq(_count(flat, "BeltPost"), 3, "a pair every 1.3 m or so")
	assert_eq(_count(flat, "BeltTie"), 3, "low legs: the saddle only")
	assert_almost_eq((flat[1][1] as Transform3D).basis.y.y, 0.3, 0.001, "a post is stretched to its height")
	assert_true(ConveyorModel.leg_rows(Vector3(0, 0.16, 0), Vector3(1, 0.2, 0)).is_empty(), "a run on the ground has none")
	assert_null(ConveyorModel.legs(c, Vector3(0, 0.16, 0), Vector3(1, 0.2, 0)))


func test_triangles_near_low_and_far() -> void:
	var c := _belt()
	var near: int = 0
	var low: int = 0
	var far: int = 0
	for p: Array in _parts(c):
		near += _tris(YardModels.mesh(p[0], p[1]))
		low += _tris(YardModels.mesh(p[0], str(p[1]) + "Low"))
		far += _tris(YardModels.mesh(p[0], str(p[1]) + "Far"))
	gut.p("belt drive: near %d, Low %d, Far %d triangles" % [near, low, far])
	assert_between(near, 3000, 9500, "the whole machine near")
	assert_between(float(low) / near, 0.1, 0.36, "Low is about a quarter (%d of %d)" % [low, near])
	assert_lt(far, 700, "Far is a few hundred triangles")


func test_low_graphics_draws_the_light_meshes() -> void:
	var c := _belt()
	var pad := c.get_node("Pad") as MeshInstance3D
	var frame := c.find_children("Frame*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var key: String = frame.get_meta("yard_lod")[1]
	assert_eq(frame.mesh, YardModels.mesh(ConveyorModel.BELT, key))
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(pad.mesh, YardModels.mesh(ConveyorModel.PAD, "PadLow"))
	assert_eq((c.get_node("Turntable/Disc") as MeshInstance3D).mesh, YardModels.mesh(ConveyorModel.PAD, "DiscLow"))
	assert_eq(frame.mesh, YardModels.mesh(ConveyorModel.BELT, key + "Low"), "a joined run has its Low mesh too")
	assert_true(_lit(pad), "and the pad is still lit")
