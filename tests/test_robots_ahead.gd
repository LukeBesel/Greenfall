extends GutTest
## What the first robot out of the Bot Bay needs is made ahead (RobotsAhead, RobotVisual.fetch_parts).


func test_every_kind_of_this_planet_stands() -> void:
	assert_has(RobotsAhead.kinds(), "scoopie")
	for id: String in RobotsAhead.kinds():
		var shown := RobotsAhead.stand(id)
		assert_gt(shown.find_children("*", "MeshInstance3D", true, false).size(), 3, id)
		shown.free()


func test_parts_read_ahead_are_the_parts_read_at_once() -> void:
	RobotVisual._load_wparts()
	var at_once: Dictionary = RobotVisual._wparts.duplicate()
	RobotVisual._part_files.clear()
	RobotVisual._wparts.clear()
	RobotVisual._lamp_mat = null
	await RobotVisual.fetch_parts()
	for part: String in RobotVisual._wparts:
		assert_true(at_once.has(part), part)
		assert_eq((RobotVisual._wparts[part] as Mesh).get_aabb(), (at_once[part] as Mesh).get_aabb(), part)
	RobotVisual._load_wparts()
	assert_not_null(RobotVisual._lamp_mat)
