extends GutTest
## The digits read 0:20 on both sides of the warning. Only the sign should change.

var _shapes: bool
var _mode: int
var _locale: String
var _scale: float


func before_each() -> void:
	_shapes = Settings.shape_cues
	_mode = Settings.colorblind_mode
	_locale = TranslationServer.get_locale()
	_scale = ReadableUI.scale
	Settings.shape_cues = true
	Settings.colorblind_mode = 0
	ReadableUI.set_scale(1.0, get_tree())


func after_each() -> void:
	Settings.shape_cues = _shapes
	Settings.colorblind_mode = _mode
	TranslationServer.set_locale(_locale)
	ReadableUI.set_scale(_scale, get_tree())


func _card() -> EventHUD:
	var events: WorldEvents = autofree(WorldEvents.new())
	events.streak = Streak.new()
	events.active = {"id": "wildlife_visit", "left": 20.01}
	var hud := EventHUD.new()
	hud.events = events
	add_child_autofree(hud)
	hud.set_process(false)
	hud._root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	hud._root.size = Vector2(1280, 720)
	hud._shown_id = "wildlife_visit"  # Already on screen, past the arrival fade.
	hud._banner.show()
	return hud


func test_the_warning_keeps_both_boxes_still_in_each_language() -> void:
	var hud := _card()
	for code: String in ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(code)
		hud.events.active.name = tr("Wildlife Visit: %s") % tr("Glowtail Fox")
		hud.events.active.left = 20.01
		hud._update_banner(0.0)
		hud._place_banner()
		await wait_process_frames(1)  # Let the nested containers sort the translated row.
		if hud._banner_box.size != hud._banner_box.get_combined_minimum_size():
			hud._place_banner()  # Wrapping can change the heading's height on the first sort.
			await wait_process_frames(1)
		var clock := hud._b_time.get_global_rect()
		var title := hud._b_title.get_global_rect()
		assert_gt(title.size.x, 0.0, code)
		assert_eq(hud._b_time.text, "0:20", code)
		assert_eq(hud._banner.size.x, EventHUD.BANNER_W, code)
		hud.events.active.left = 20.0
		hud._update_banner(0.0)
		hud._place_banner()
		await wait_process_frames(1)
		assert_eq(hud._b_time.text, "! 0:20", code)
		assert_eq(hud._b_time.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT, code)
		var face := hud._b_time.get_theme_font("font")
		var px := hud._b_time.get_theme_font_size("font_size")
		assert_lte(face.get_string_size(hud._b_time.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, clock.size.x, code)
		assert_eq(hud._b_time.get_global_rect(), clock, code)
		assert_eq(hud._b_title.get_global_rect(), title, code)
		assert_lt(title.end.x, clock.position.x, code)
		assert_lte(clock.end.x, hud._banner.get_global_rect().end.x, code)


func test_larger_text_reserves_the_wider_sign_and_gives_the_title_another_line() -> void:
	TranslationServer.set_locale("fr")
	var hud := _card()
	hud.events.active.name = tr("Wildlife Visit: %s") % tr("Glowtail Fox")
	hud._update_banner(0.0)
	var small := hud._b_time.get_combined_minimum_size().x
	ReadableUI.set_scale(1.3, get_tree())
	hud._place_banner()
	await wait_process_frames(1)
	var wide := hud._b_time.get_combined_minimum_size().x
	assert_gt(wide, small)
	assert_gt(hud._b_title.get_line_count(), 1)
	assert_gt(hud._b_title.get_combined_minimum_size().y, hud._b_time.get_combined_minimum_size().y)
	hud.events.active.left = 20.0
	hud._update_banner(0.0)
	assert_eq(hud._b_time.get_combined_minimum_size().x, wide)

	# An end reason uses the whole heading. Another event needs its clock back.
	hud.explain_end(hud.events.active, "Finished")
	assert_false(hud._b_time.visible)
	hud.events.active.left = 65.0
	hud._update_banner(0.0)
	assert_true(hud._b_time.visible)
	assert_eq(hud._b_time.text, "1:05")
