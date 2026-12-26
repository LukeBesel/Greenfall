extends GutTest
## A colour-blind mode carries the same marks as Shapes beside colours.

var _shapes: bool
var _mode: int
var _keys: Dictionary = {}


func before_each() -> void:
	_shapes = Settings.shape_cues
	_mode = Settings.colorblind_mode
	_look(false)


func after_each() -> void:
	if not _keys.is_empty():
		Settings.reset_bindings()
		for action: String in _keys.bound:
			var events: Array[InputEvent] = []
			events.assign(_keys.bound[action])
			Settings._set_events(action, events)
		Settings._cleared = _keys.cleared
		_keys.clear()
	_look(_shapes, _mode)


func _look(shapes: bool, mode: int = 0) -> void:
	Settings.shape_cues = shapes
	Settings.colorblind_mode = mode
	Settings.changed.emit()


func _check_key(globe: GlobeView, points: bool) -> void:
	var row := globe._legend.get_child(1)
	var kinds := ["dirty", "progress", "sprout"]
	for i: int in kinds.size():
		var pic := row.get_child(i).get_child(0) as TextureRect
		var kind: String = kinds[i]
		assert_same(pic.texture, MapGlyphs.texture(("point_" if points else "") + kind), kind)
		assert_eq(pic.custom_minimum_size, Vector2(16, 16))
		if points:
			assert_same(pic.texture, GlobeView._point_mark(kind), kind)


## Sample the actual shapes without their colours or a renderer. At this size
## a thick cross can shrink to a filled square.
func test_six_pixel_map_marks_keep_their_silhouettes() -> void:
	var expected := {
		"point_dirty": ["#....#", ".#..#.", "..##..", "..##..", ".#..#.", "#....#"],
		"point_progress": ["......", "......", "......", "######", ".####.", "..##.."],
		"point_sprout": ["......", "....##", "#..##.", "####..", ".##...", "......"],
	}
	for kind: String in expected:
		var layers := MapGlyphs._layers(kind)
		var rows: Array = []
		for y: int in 6:
			var row := ""
			for x: int in 6:
				var p := Vector2(x + 0.5, y + 0.5) * (MapGlyphs.SIZE / 6.0)
				var inside := false
				for layer: Array in layers:
					if float((layer[0] as Callable).call(p)) <= 0.0:
						inside = true
				row += ("#" if inside else ".")
			rows.append(row)
		assert_eq(rows, expected[kind], kind)


func test_the_survey_key_matches_the_places_at_both_zooms() -> void:
	var globe := GlobeView.new()
	add_child_autofree(globe)
	globe._place_glyphs()
	_check_key(globe, false)
	for state: String in ["dirty", "progress", "sprout"]:
		assert_null(GlobeView._point_mark(state), "ordinary dots by default")
	for mode: int in [0, 1, 2, 3]:
		_look(mode == 0, mode)
		_check_key(globe, true)
		assert_null(GlobeView._point_mark("locked"), "already a ring")
		assert_null(GlobeView._point_mark("plume"), "the only solid dot")
		globe._zoom = GlobeView.ZOOM_MIN
		globe._declutter(Vector3.UP)
		_check_key(globe, false)
		globe._zoom = GlobeView.ZOOM_HOME
		globe._declutter(Vector3.UP)
		_check_key(globe, true)
		_look(false)
		_check_key(globe, false)


func test_the_clock_warns_at_twenty_seconds_even_while_both_times_read_twenty() -> void:
	var events: WorldEvents = autofree(WorldEvents.new())
	events.streak = Streak.new()
	events.active = {"id": "robot_hiccup", "name": "Robot Hiccup", "left": 20.01}
	var hud := EventHUD.new()
	hud.events = events
	add_child_autofree(hud)
	hud.set_process(false)
	hud._shown_id = "robot_hiccup"  # Already on screen, no arrival animation.
	hud._banner.visible = true
	_look(true)
	hud._update_banner(0.0)
	assert_eq(hud._b_time.text, "0:20")
	events.active.left = 20.0
	hud._update_banner(0.0)
	assert_eq(hud._b_time.text, "! 0:20")
	_look(false)
	hud._update_banner(0.0)
	assert_eq(hud._b_time.text, "0:20")
	_look(false, ColorblindPalette.Mode.PROTANOPIA)
	events.active.left = 3.9
	hud._update_banner(0.0)
	assert_eq(hud._b_time.text, "! 0:03")
	events.active.left = 65.0
	hud._update_banner(0.0)
	assert_eq(hud._b_time.text, "1:05")


func _check_edges(button: Button, bottom: int, top: int = 1) -> void:
	for frame: String in ["normal", "hover", "pressed"]:
		var box := button.get_theme_stylebox(frame) as StyleBoxFlat
		assert_eq(box.border_width_bottom, bottom, frame)
		assert_eq(box.border_width_top, top, frame)


func test_only_a_changed_binding_is_underlined_and_a_clash_has_two_lines() -> void:
	_keys = {"bound": Settings._overrides.duplicate(), "cleared": Settings._cleared.duplicate()}
	Settings.reset_bindings()
	Settings.set_binding("interact", Settings._key(KEY_K))
	var panel := SettingsPanel.new()
	add_child_autofree(panel)
	var key := panel._bind_buttons["interact"][0] as Button
	var pad := panel._bind_buttons["interact"][1] as Button
	var forward := panel._bind_buttons["move_forward"][0] as Button
	var label := key.text
	var room := key.get_combined_minimum_size()
	_check_edges(key, 1)
	_look(true)
	_check_edges(key, 3)
	_check_edges(pad, 1)
	assert_eq(key.text, label)
	assert_eq(key.get_combined_minimum_size(), room)
	panel._begin_capture("interact", false)
	_check_edges(key, 1)
	panel._end_capture()
	_check_edges(key, 3)
	# A saved clash marks both keys, even the one still on its default.
	Settings.set_binding("interact", Settings.binding("move_forward", false))
	panel._refresh_bindings()
	_check_edges(key, 3, 3)
	_check_edges(forward, 3, 3)
	_check_edges(pad, 1)
	Settings.set_binding("interact", Settings._key(KEY_E))
	Settings.set_binding("interact", Settings._joy(JOY_BUTTON_MISC1))
	panel._refresh_bindings()
	_check_edges(key, 1)
	_check_edges(forward, 1)
	_check_edges(pad, 3)
	_look(false)
	_check_edges(pad, 1)
	_look(false, ColorblindPalette.Mode.TRITANOPIA)
	_check_edges(pad, 3)
	Settings.reset_bindings()
	panel._refresh_bindings()
	_check_edges(key, 1)
	_check_edges(pad, 1)
