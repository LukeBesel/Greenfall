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
	_press(m, LumiSqueeze.RELIEF_S + LumiSqueeze.SETTLE_S + 0.1)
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


## Where his parts are, seen from the player's own spot.
func _parts(m: PatchModel) -> Dictionary:
	var out := {}
	for part: Array in [["body", m._float], ["head", m._head], ["root", m._root], ["arm_r", m._arm_r], ["arm_l", m._arm_l]]:
		out[part[0]] = m.global_transform.affine_inverse() * (part[1] as Node3D).global_transform
	return out


## A press as Patch drives it, with every frame checked against the one before. `cut` ends it early.
func _watch(m: PatchModel, seconds: float, moving: bool, cut: float = INF) -> void:
	var was := _parts(m)
	m.bale_act.begin()
	var bale_out := false
	for i: int in int(seconds / DT):
		var t := i * DT / Patch.CUBE_TIME
		var on := t < minf(1.0, cut)
		m.press((clampf(t / 0.5, 0.0, 1.0) if t < 0.55 else clampf(1.0 - (t - 0.55) / 0.2, 0.0, 1.0)) if on else 0.0)
		m.open_hatch((clampf((t - 0.5) / 0.15, 0.0, 1.0) if t < 0.8 else clampf(1.0 - (t - 0.8) / 0.2, 0.0, 1.0)) if on else 0.0)
		if on and t < LumiSqueeze.EJECT_AT:
			m.bale_act.hold(t)
		elif on and not bale_out:
			bale_out = true
			m.bale_act.release()
		if i == 31 and on:
			m.squash(0.45)
		if moving:
			m.set_motion(4.6, 1.0, Vector2.ZERO, DT)
		m._process(DT)
		var now := _parts(m)
		for part: String in now:
			var a: Transform3D = was[part]
			var b: Transform3D = now[part]
			assert_lt(a.origin.distance_to(b.origin), 0.035, "%s jumps at %.2f s" % [part, i * DT])
			assert_lt(a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()), 0.2, "%s turns at once at %.2f s" % [part, i * DT])
		was = now


func test_no_part_of_him_jumps_and_he_ends_where_he_began() -> void:
	for tilt: float in [0.0, 0.5]:  # flat ground and a slope
		for moving: bool in [false, true]:
			var m := _model()
			m.rotation.x = tilt
			m._glance_t = 1000.0
			for i: int in 60:
				if moving:
					m.set_motion(4.6, 1.0, Vector2.ZERO, DT)
				m._process(DT)
			var rest := _parts(m)
			_watch(m, 1.5, moving)          # the whole act, and the next press cuts into its relief
			assert_false(m.bale_act._out > 8.0)
			_watch(m, 0.7, moving, 0.3)     # the small act, broken off
			_watch(m, 4.0, moving)
			assert_almost_eq(m._float.position.z, 0.0, 0.0001)
			assert_almost_eq(m._float.position.x, 0.0, 0.0001)
			assert_lt((_parts(m)["body"] as Transform3D).origin.distance_to((rest["body"] as Transform3D).origin), 0.06, "only the hover's bob is left")


func test_the_whole_act_has_a_voice_once_and_the_small_one_is_silent() -> void:
	var a := LumiSqueeze.new()
	for whole: bool in [true, false]:
		a.begin()
		assert_eq(a.full, whole)
		var said: Array[String] = []
		for i: int in int(Patch.CUBE_TIME / DT):
			var t := i * DT / Patch.CUBE_TIME
			if t < LumiSqueeze.EJECT_AT:
				a.hold(t)
			elif a._out > 8.0:
				a.release()
			a.tick(DT, 0.0)
			var cue := a.cue()
			if cue != "":
				said.append(cue)
				assert_true(Audio.has_sound(cue), cue)
		assert_eq(said, ["lumi_push", "lumi_heave", "lumi_pop", "lumi_phew"] as Array[String] if whole else [] as Array[String])
