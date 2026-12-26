extends GutTest
## Lumi dances when he is left alone with a song (player/lumi_dance.gd): every song has a dance, the
## beat follows the recording, and the first touch of anything ends it.

const DT := 1.0 / 60.0

var _was_reduced := false


func before_each() -> void:
	_was_reduced = Settings.reduced_motion
	Settings.reduced_motion = false


func after_each() -> void:
	Settings.reduced_motion = _was_reduced


func _dancer() -> LumiDance:
	var d := LumiDance.new()
	var m := PatchModel.new()
	m.preview_variant = "aurora"
	add_child_autofree(m)
	m.set_process(false)
	add_child_autofree(d)
	d.set_process(false)
	d._model = m
	return d


## A dance by the clock alone, without the sound.
func _begin(d: LumiDance, id: String) -> void:
	d._dev_song = id
	d.start(id, 0.0)


func _run(d: LumiDance, s: float) -> void:
	for i: int in int(s / DT):
		d._process(DT)
		d._model._process(DT)


func test_every_song_has_a_line_and_every_style_has_steps() -> void:
	var songs: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/songs.json"))
	var rows: Array = songs["songs"] if songs["songs"] is Array else (songs["songs"] as Dictionary).keys()
	assert_gt(rows.size(), 50)
	for row: Variant in rows:
		var id := str(row["id"]) if row is Dictionary else str(row)
		assert_true((LumiDance.cfg()["songs"] as Dictionary).has(id), "%s has a line in lumi_dances.json" % id)
		assert_true((LumiDance.cfg()["styles"] as Dictionary).has(LumiDance.entry(id).get("style", "")), "%s: a known style" % id)
		assert_between(LumiDance.bpm_of(id), 40.0, 180.0, id)
	for s: String in LumiDance.cfg()["styles"]:
		if s.begins_with("_"):
			continue
		for step: String in LumiDance.cfg()["styles"][s]["steps"]:
			assert_true(LumiMoves.STEPS.has(step), "%s: %s" % [s, step])
	assert_true((LumiDance.cfg()["styles"] as Dictionary).has(LumiDance.style_of("a_song_nobody_wrote_down")))


func test_the_beat_follows_a_band_that_speeds_up() -> void:
	var marks: Array = LumiDance.entry("morning_shift")["every16"]
	for i: int in marks.size():
		assert_almost_eq(LumiDance.beat_at("morning_shift", float(marks[i])), 16.0 * i, 0.001)
	assert_almost_eq(LumiDance.beat_at("clean_sweep", 0.865 + 60.0 / 120.02 * 8.0), 8.0, 0.001)


## Between two pictures no part of him may jump, not at a new step either.
func test_every_step_is_smooth_and_finite() -> void:
	for style: String in LumiDance.cfg()["styles"]:
		if style.begins_with("_"):
			continue
		var beats := float(LumiDance.cfg()["styles"][style]["phrase"])
		for step: String in LumiDance.cfg()["styles"][style]["steps"]:
			var was := LumiMoves.pose(step, 0.0, beats)
			var worst := 0.0
			var which := -1
			var b := 0.0
			while b < beats - 0.02:
				b += 0.02
				var now := LumiMoves.pose(step, b, beats)
				for i: int in LumiMoves.N:
					assert_true(is_finite(now[i])) if not is_finite(now[i]) else null
					if i < LumiMoves.CLAW_R:
						var jump := absf(angle_difference(was[i], now[i]))
						if jump > worst:
							worst = jump
							which = i
				was = now
			assert_lt(worst, 0.45, "%s: channel %d" % [step, which])


func test_a_dance_goes_through_its_steps_and_leaves_nothing_behind() -> void:
	var d := _dancer()
	var m := d._model
	_begin(d, "clean_sweep")
	var seen := {}
	var props := false
	for i: int in 45 * 6:
		_run(d, 0.1667)
		seen[d.step] = true
		props = props or (m._dance_props != null and not m._dance_props.empty())
		assert_lt(Vector2(m._float.position.x, m._float.position.z).length(), 1.2) if i % 30 == 0 else null
	for s: String in LumiDance.cfg()["styles"]["jam"]["steps"]:
		assert_true(seen.has(s), s)
	assert_true(props, "he had something to play on")
	d.touch()
	_run(d, 1.0)
	assert_eq(d.weight, 0.0)
	assert_true(m._dance_props.empty(), "the guitar is gone")
	assert_almost_eq(Vector2(m._float.position.x, m._float.position.z).length(), 0.0, 0.001, "he is back on his spot")


func test_any_input_ends_it_at_once_and_is_not_swallowed() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.pressed = true
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var stick := InputEventJoypadMotion.new()
	stick.axis_value = 0.8
	var look := InputEventMouseMotion.new()
	look.screen_relative = Vector2(40, 0)
	for e: InputEvent in [key, click, stick, look]:
		var d := _dancer()
		_begin(d, "sunbaked")
		_run(d, 3.0)
		assert_eq(d.weight, 1.0)
		d._input(e)
		assert_eq(d.song, "", e.as_text())
		assert_false(get_viewport().is_input_handled(), "the game still gets it")
		_run(d, LumiDance.OUT_S + 0.05)
		assert_eq(d.weight, 0.0)


func test_a_bumped_desk_or_a_drifting_stick_is_not_the_player() -> void:
	var d := _dancer()
	_begin(d, "sunbaked")
	var look := InputEventMouseMotion.new()
	look.screen_relative = Vector2(3, 0)
	d._input(look)
	var stick := InputEventJoypadMotion.new()
	stick.axis_value = 0.1
	d._input(stick)
	assert_eq(d.song, "sunbaked")


func test_reduced_motion_keeps_him_still() -> void:
	var d := _dancer()
	_begin(d, "clean_sweep")
	Settings.reduced_motion = true
	_run(d, 4.0)
	assert_almost_eq(Vector2(d._model._float.position.x, d._model._float.position.z).length(), 0.0, 0.001)
