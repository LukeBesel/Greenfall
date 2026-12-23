extends GutTest
## Settings > Accessibility > Text size is for the HUD too. The dock at the bottom draws its words
## itself, and ReadableUI reaches Labels only: level, tool, chest count and rewards stayed small.

var _scale: float


func before_each() -> void:
	_scale = ReadableUI.scale


func after_each() -> void:
	ReadableUI.set_scale(_scale, get_tree())


func _dock() -> Hotbar:
	var dock := Hotbar.new()
	add_child_autofree(dock)
	dock.set_process(false)
	return dock


func test_a_reward_grows_with_the_text_size() -> void:
	var dock := _dock()
	dock._reward.assign([{"id": "", "text": "Lumi's First Lens Cap"}])
	ReadableUI.set_scale(1.0, get_tree())
	var normal: float = dock._reward_width(dock._font)
	ReadableUI.set_scale(1.3, get_tree())
	assert_gt(dock._reward_width(dock._font), normal * 1.15)


func test_an_instrument_grows_as_far_as_it_has_room() -> void:
	var dock := _dock()
	if not dock.has_method("text_px"):
		fail_test("the instruments do not ask for the Text size")
		return
	for scale: float in Settings.TEXT_SCALES:
		ReadableUI.set_scale(scale, get_tree())
		assert_eq(int(dock.call("text_px", "LV 3", 14, Hotbar.READOUT_W)), roundi(14 * scale), "a short text takes all of it")
		for text: String in ["NÚCLEO 100%", "CŒUR 100%", "コア 100%", "核心 100%", "NIVEAU 99", "SCHAUFEL"]:
			var px := int(dock.call("text_px", text, 14, Hotbar.READOUT_W))
			assert_between(px, 14, roundi(14 * scale), text)
			assert_lte(Hotbar.readout_face(text, px).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x,
				Hotbar.READOUT_W, "%s at %.1f" % [text, scale])


func test_a_long_reward_is_not_cut_off_at_the_largest_size() -> void:
	var dock := _dock()
	if not dock.has_method("_reward_px"):
		fail_test("the reward does not ask for the Text size")
		return
	var narrow := UITheme.face("cond_semibold")
	dock._reward.assign([{"id": "cubes", "text": "+15,480"}, {"id": "parts", "text": "+25"},
		{"id": "", "text": "Le premier cache d'objectif de Lumi"}])
	for scale: float in Settings.TEXT_SCALES:
		ReadableUI.set_scale(scale, get_tree())
		for room: float in [420.0, 380.0]:
			var px := int(dock.call("_reward_px", room))
			assert_gte(px, 14)
			assert_true(px == 14 or float(dock.call("_reward_width", narrow, px)) <= room, "%d px in %d at %.1f" % [px, room, scale])
