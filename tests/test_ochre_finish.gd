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
	assert_between(total, 35.0, 50.0, "35 to 50 seconds")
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


## The before and the after are one view: the first picture ends where the last one does.
func test_before_and_after_share_a_view() -> void:
	var shots: Array = OchreFinish.table()["shots"]
	var first: Dictionary = shots[0]
	var last: Dictionary = shots[shots.size() - 1]
	assert_true(bool(first.get("found", false)), "it opens on the pit as it was found")
	assert_false(bool(last.get("found", false)), "it closes on the pit as it is now")
	for k: String in ["anchor", "to", "look_to"]:
		assert_eq(first["cam"][k], last["cam"][k], "cam.%s" % k)
	assert_eq(first["cam"]["fov"][1], last["cam"]["fov"][1], "the same lens")
	assert_true(shots.any(func(sh: Dictionary) -> bool: return not sh.get("found", false) and sh["cam"] == shots[1]["cam"]), "the bench too is seen before and after")
	assert_eq(int(OchreFinish.table()["lamps"]["count"]), 332, "every lamp of Sam's line")
	assert_eq((OchreFinish.table()["lamps"]["bases"] as Array).size(), 7, "Spring Terraces and seven more")


func test_track_values() -> void:
	var keys: Array = [[1.0, 0.0], [3.0, 10.0, "linear"]]
	assert_eq(OchreFinish.track(keys, 0.0), 0.0)
	assert_almost_eq(OchreFinish.track(keys, 2.0), 5.0, 0.001)
	assert_eq(OchreFinish.track(keys, 9.0), 10.0)


func _start() -> Array:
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
		if Time.get_ticks_msec() - t0 >= 120000:
			fail_test("the set is built")
			break
	for k: int in 20:
		await get_tree().process_frame
	assert_true(OchreFinish.playing, "the film is playing")
	assert_true(get_viewport().disable_3d, "the set owns the picture")
	return [w, cam, film, done]


func _assert_handed_back(film: Variant, cam: Camera3D) -> void:
	assert_false(OchreFinish.playing, "nothing is playing")
	assert_false(get_viewport().disable_3d, "the world is drawn again")
	assert_eq(Engine.time_scale, 1.0, "time runs")
	assert_false(get_tree().paused, "nothing is paused")
	if is_instance_valid(cam):
		assert_true(cam.current, "the game camera is back")
	for k: int in 5:
		await get_tree().process_frame
	assert_false(is_instance_valid(film), "the film is gone")


func test_skip_hands_the_screen_back() -> void:
	var run: Array = await _start()
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	Input.parse_input_event(ev)
	var t0: int = Time.get_ticks_msec()
	while not run[3][0] and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	assert_true(run[3][0], "skipping ends the film")
	await _assert_handed_back(run[2], run[1])


func test_plays_through_every_shot() -> void:
	var run: Array = await _start()
	var film: OchreFinish = run[2]
	var life: OchreFinishLife = (film.get("_set") as OchreFinishSet).life
	assert_eq((life.get("_lamps") as Array).size(), 332, "332 lamps stand")
	# The clock is pushed on, a second or so at a time, so all nine shots run in a few seconds.
	var seen: Dictionary = {}
	var t0: int = Time.get_ticks_msec()
	while is_instance_valid(film) and not run[3][0] and Time.get_ticks_msec() - t0 < 60000:
		seen[int(film.get("_shot_i"))] = true
		film.set("_t", minf(float(film.get("_t")) + 0.9, OchreFinish.total_seconds()))
		await get_tree().process_frame
	assert_true(run[3][0], "the film ends by itself")
	for i: int in (OchreFinish.table()["shots"] as Array).size():
		assert_true(seen.has(i), "shot %d was shown" % i)
	await _assert_handed_back(film, run[1])


func test_freed_midway_leaves_nothing() -> void:
	var run: Array = await _start()
	var film: Node = run[2]
	film.set("_t", 40.0)
	for k: int in 3:
		await get_tree().process_frame
	film.free()
	await _assert_handed_back(film, run[1])


func test_freed_while_the_set_is_built() -> void:
	var w := StubWorld.new()
	add_child_autofree(w)
	var film := OchreFinish.play(w, {"world": w})
	for k: int in 6:
		await get_tree().process_frame
	film.free()
	for k: int in 3:
		await get_tree().process_frame
	assert_false(OchreFinish.playing, "nothing is playing")
	assert_false(get_viewport().disable_3d, "the world is drawn")
