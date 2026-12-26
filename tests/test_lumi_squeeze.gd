extends GutTest
## Lumi's act while he presses a bale (player/lumi_squeeze.gd): one face while he strains, another when
## the bale is out, the whole act only now and then, and never in the way of the player.

const DT := 1.0 / 60.0

var _was_reduced := false


func before_each() -> void:
	_was_reduced = Settings.reduced_motion
	Settings.reduced_motion = false


func after_each() -> void:
	Settings.reduced_motion = _was_reduced


func _model() -> PatchModel:
	var m := PatchModel.new()
	m.preview_variant = "aurora"
	add_child_autofree(m)
	m.set_process(false)
	return m


func _face(m: PatchModel, key: String) -> float:
	return float(m._face_mat.get_shader_parameter(key))


## Plays a press up to the bale leaving, then `after` seconds more.
func _press(m: PatchModel, after: float) -> void:
	m.bale_act.begin()
	for i: int in int(LumiSqueeze.EJECT_AT * Patch.CUBE_TIME / DT):
		m.bale_act.hold(i * DT / Patch.CUBE_TIME)
		m._process(DT)
	m.bale_act.release()
	for i: int in int(after / DT):
		m._process(DT)


func test_strains_then_looks_relieved_then_is_himself_again() -> void:
	var m := _model()
	_press(m, 0.0)
	assert_eq(_face(m, "strain"), 1.0)
	assert_eq(_face(m, "relief"), 0.0)
	_press(m, 0.3)
	assert_eq(_face(m, "strain"), 0.0)
	assert_gt(_face(m, "relief"), 0.95)
	assert_gt(_face(m, "sigh"), 0.95)
	_press(m, 0.75)
	assert_gt(_face(m, "relief"), 0.95)
	assert_eq(_face(m, "sigh"), 0.0, "the breath is out, he smiles")
	_press(m, LumiSqueeze.RELIEF_S + 0.2)
	for key: String in ["strain", "relief", "sigh"]:
		assert_eq(_face(m, key), 0.0, key)
	assert_false(m.bale_act.active())


func test_the_whole_act_is_rare_and_every_press_keeps_the_faces() -> void:
	var a := LumiSqueeze.new()
	var whole := 0
	for i: int in 60:  # ten minutes, a bale every ten seconds
		a.begin()
		if a.full:
			whole += 1
		for k: int in 100:
			a.hold(0.5)
			a.tick(0.1, 0.0)
		assert_eq(a.strain, 1.0)
	assert_between(whole, 10, 15)


func test_a_press_that_is_broken_off_lets_the_face_go() -> void:
	var m := _model()
	m.bale_act.begin()
	for i: int in 30:
		m.bale_act.hold(0.3)
		m._process(DT)
	assert_gt(_face(m, "strain"), 0.9)
	for i: int in 30:
		m._process(DT)
	assert_eq(_face(m, "strain"), 0.0)
	assert_eq(_face(m, "relief"), 0.0, "no bale, no relief")


func test_walking_off_and_reduced_motion_keep_the_body_still() -> void:
	var a := LumiSqueeze.new()
	a.begin()
	a.release()
	for i: int in 36:
		a.tick(DT, 0.0)
	var standing := absf(a.pose()["yaw"])
	a.begin()
	a.release()
	for i: int in 36:
		a.tick(DT, 1.0)
	assert_gt(standing, 0.5)
	assert_lt(absf(a.pose()["yaw"]), 0.12)
	Settings.reduced_motion = true
	var m := _model()
	_press(m, 0.6)
	assert_eq(m._float.rotation.y, 0.0)
	assert_gt(_face(m, "relief"), 0.95, "the face stays")


func test_the_lamp_under_him_stays_above_the_road_while_he_pushes() -> void:
	var m := _model()
	m.bale_act.begin()
	var lowest := INF
	for i: int in 69:
		m.bale_act.hold(i * DT / Patch.CUBE_TIME)
		if i == 31:
			m.squash(0.45)
		m._process(DT)
		lowest = minf(lowest, m._idl_hover.global_position.y)
	assert_gt(lowest, 0.08)
