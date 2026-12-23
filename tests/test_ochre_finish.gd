extends GutTest
## Ochre's finish film (story/finish/ochre_finish.gd): its shot table is whole, and the film played
## on a stand-in world hands the screen back, skipped or not, with nothing of it left behind.

class StubWorld:
	extends Node3D


func test_table_is_whole() -> void:
	var t: Dictionary = OchreFinish.table()
	var shots: Array = t.get("shots", [])
	assert_gt(shots.size(), 4, "the film has its shots")
	var total: float = OchreFinish.total_seconds()
	assert_between(total, 25.0, 40.0, "25 to 40 seconds")
	for sh: Dictionary in shots:
		assert_gt(float(sh.get("dur", 0.0)), 1.0, "shot %s has a length" % str(sh.get("id")))
		var cam: Dictionary = sh.get("cam", {})
		for k: String in ["from", "look_from", "fov"]:
			assert_true(cam.has(k), "shot %s: cam.%s" % [str(sh.get("id")), k])
	for id: String in (t.get("tracks", {}) as Dictionary).keys():
		var last: float = -1.0
		for key: Array in t["tracks"][id]:
			assert_gt(float(key[0]), last, "track %s runs forward in time" % id)
			assert_lte(float(key[0]), total, "track %s ends inside the film" % id)
			last = float(key[0])
	for cue: Array in t.get("sfx", []):
		var id: String = str(cue[1])
		assert_true(id.begins_with("sting:") or Audio.has_sound(id), "sound %s is one the game has" % id)


func test_track_values() -> void:
	var keys: Array = [[1.0, 0.0], [3.0, 10.0, "linear"]]
	assert_eq(OchreFinish.track(keys, 0.0), 0.0)
	assert_almost_eq(OchreFinish.track(keys, 2.0), 5.0, 0.001)
	assert_eq(OchreFinish.track(keys, 9.0), 10.0)


func test_skip_hands_the_screen_back() -> void:
	var w := StubWorld.new()
	add_child_autofree(w)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.current = true
	var done: Array = [false]
	var film := OchreFinish.play(w, {"world": w}, func() -> void: done[0] = true)
	var t0: int = Time.get_ticks_msec()
	while not is_instance_valid(film.get("_set")) or not (film.get("_set") as OchreFinishSet).built:
		await get_tree().process_frame
		assert_lt(Time.get_ticks_msec() - t0, 60000, "the set is built")
		if Time.get_ticks_msec() - t0 >= 60000:
			return
	for k: int in 20:
		await get_tree().process_frame
	assert_true(OchreFinish.playing, "the film is playing")
	assert_true(get_viewport().disable_3d, "the set owns the picture")
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	Input.parse_input_event(ev)
	t0 = Time.get_ticks_msec()
	while not done[0] and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	assert_true(done[0], "skipping ends the film")
	assert_false(OchreFinish.playing, "nothing is playing")
	assert_false(get_viewport().disable_3d, "the world is drawn again")
	assert_eq(Engine.time_scale, 1.0, "time runs")
	assert_true(cam.current, "the game camera is back")
	for k: int in 5:
		await get_tree().process_frame
	assert_false(is_instance_valid(film), "the film is gone")
