extends GutTest
## [calm] Machines shake the camera only when it is near them (systems/calm.gd), and a cut
## achievement line plays no chime.


func test_falloff_is_full_near_and_gone_far() -> void:
	assert_eq(Calm.falloff(0.0), 1.0)
	assert_eq(Calm.falloff(Calm.NEAR_M), 1.0)
	assert_almost_eq(Calm.falloff((Calm.NEAR_M + Calm.FAR_M) * 0.5), 0.5, 0.001)
	assert_eq(Calm.falloff(Calm.FAR_M), 0.0)
	assert_eq(Calm.falloff(500.0), 0.0)


func test_a_far_machine_does_not_shake_the_camera() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	var near := Node3D.new()
	add_child_autofree(near)
	near.global_position = Vector3(0, 0, -5)
	var far := Node3D.new()
	add_child_autofree(far)
	far.global_position = Vector3(0, 0, -200)
	var got: Array[float] = []
	var cb: Callable = func(s: float) -> void: got.append(s)
	EventBus.shake_requested.connect(cb)
	Calm.shake_at(far, 0.3)
	assert_eq(got.size(), 0, "a press 200 m away leaves the picture still")
	Calm.shake_at(near, 0.3)
	Calm.shake_at(near, 0.3, Vector3(0, 0, -21))
	EventBus.shake_requested.disconnect(cb)
	assert_eq(got.size(), 2)
	assert_almost_eq(got[0], 0.3, 0.001)
	assert_almost_eq(got[1], 0.15, 0.001)


func test_no_machine_asks_for_a_shake_without_a_place() -> void:
	for p: String in ["res://automation/depot.gd", "res://automation/auto_baler.gd", "res://automation/recycler.gd", "res://automation/hub.gd", "res://automation/outpost.gd", "res://systems/events.gd"]:
		assert_false("shake_requested.emit" in FileAccess.get_file_as_string(p), p + " shakes through Calm.shake_at")


func test_cut_achievement_has_no_chime() -> void:
	assert_true(Subtitles.cut("Achievement: First Scoop. Scoop your first piece of junk.", "story"))
	var src: String = FileAccess.get_file_as_string("res://systems/achievements.gd")
	assert_true("if not Subtitles.cut(line, \"story\")" in src, "the chime follows the line: none when the line is cut")
