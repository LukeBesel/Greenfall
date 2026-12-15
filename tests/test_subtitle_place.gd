extends GutTest
## In play, radio messages occupy their own lane. The action, prompts and
## centre dock remain readable with large interface scaling and long text.

var subs: Subtitles


func before_each() -> void:
	subs = Subtitles.new()
	subs.world = Node.new()
	add_child_autofree(subs.world)
	add_child_autofree(subs)
	await get_tree().process_frame


func _show(view: Vector2, line: String, speaker: String = "wren") -> Rect2:
	subs._root.size = view
	subs.show_now(line, speaker)
	for i: int in 6:
		await get_tree().process_frame
	assert_true(subs.pill().visible)
	return subs.pill().get_global_rect()


func test_radio_does_not_stack_above_level() -> void:
	var rect := await _show(Vector2(1280, 720), "Lumi? It's WREN. I saw your pod go down. I'm keeping the light on for you.")
	assert_lte(rect.end.x, 640.0 - Hotbar.LEVEL_W * 0.5 - 32.0)
	assert_gte(rect.position.x, 23.0)
	assert_lte(rect.end.y, 697.0)
	assert_gt(rect.size.y, 36.0)


func test_narrow_radio_clears_currency_dock_actor_and_objective() -> void:
	var view := Vector2(853, 480)
	var rect := await _show(view, "Repariere die alte Werkbank. Im Schrott sind Teile für einen Funkturm.")
	assert_false(rect.intersects(Rect2(0, 0, 230, 98)))
	assert_false(rect.intersects(Rect2(531, 24, 300, 260)))
	assert_false(rect.intersects(Rect2(375, 190, 104, 120)))
	assert_true(Rect2(Vector2.ZERO, view).encloses(rect))
	# [GF-152] The line stays at the bottom at every size; the tool dock under it steps aside while
	# the line is up (Hotbar.radio_active), so it no longer jumps to the top left.
	assert_gt(rect.end.y, view.y * 0.6, "the line stays at the bottom")
	if Subtitles.current == subs:
		assert_true(Hotbar.radio_active(), "the dock knows to step aside")


func test_widescreen_keeps_short_toast_left_of_the_action() -> void:
	var rect := await _show(Vector2(1706, 720), "Signal restored.", "toast:info")
	assert_lt(rect.end.x, 500.0)
	assert_false(rect.intersects(Rect2(600, 450, 506, 260)))


func test_resize_reflows_a_live_message() -> void:
	var line := "Your pod won't fly again. We'll build a rocket to get you home."
	var wide := await _show(Vector2(1280, 720), line)
	subs._root.size = Vector2(853, 480)
	for i: int in 5:
		await get_tree().process_frame
	var narrow := subs.pill().get_global_rect()
	assert_lt(narrow.size.x, wide.size.x)
	assert_lt(narrow.end.x, 380.0)
	assert_gt(narrow.end.y, 480.0 * 0.6, "[GF-152] still at the bottom after the resize")
	assert_lte(narrow.end.y, 480.0)


func test_cinematic_caption_remains_centred() -> void:
	Subtitles.force_low(true)
	var rect := await _show(Vector2(1280, 720), "I left a light on for you.")
	Subtitles.force_low(false)
	assert_almost_eq(rect.get_center().x, 640.0, 1.0)
	assert_almost_eq(rect.end.y, 704.0, 1.0)


func test_large_type_pages_before_the_radio_covers_the_dock() -> void:
	var old: int = Settings.subtitle_size
	Settings.subtitle_size = Settings.SubtitleSize.EXTRA_LARGE
	subs._apply_settings()
	var text := "Repariere die alte Werkbank. Im Schrott sind Teile für einen Funkturm."
	var rect := await _show(Vector2(853, 480), text)
	var complete := str(subs._cur.get("text", ""))
	for part: Dictionary in subs._queue:
		complete += " " + str(part["text"])
	assert_eq(complete, text)
	assert_lte(rect.end.y, 480.0, "[GF-152] at the bottom, inside the view")
	assert_lt(rect.end.x, 375.0)
	Settings.subtitle_size = old


func test_boarding_keeps_radio_pacing_and_film_cues_keep_their_timing() -> void:
	subs._clock = 22.0
	subs._starts.assign([0.0, 7.0, 14.0])
	subs.queue_line("Ochre is next.", "wren")
	assert_false(subs.pill().visible)
	Subtitles.force_low(true)
	subs._process(0.1)
	assert_false(subs.pill().visible, "hiding the dock cannot start the fourth radio line")
	assert_eq(subs.starts_total, 0)
	subs._process(Subtitles.PACE_WINDOW_S - subs._clock + 0.1)
	assert_eq(subs.starts_total, 1)
	assert_eq(subs.current_text(), "Ochre is next.")
	subs.clear()
	subs.queue_line("Look up, Lumi.", "wren")
	assert_eq(subs.current_text(), "Look up, Lumi.", "a new cue belongs to the film")
	Subtitles.force_low(false)


func test_crew_receipt_fits_a_single_radio_turn() -> void:
	subs._root.size = Vector2(1280, 720)
	var header := "Since your last visit to Landing Yard"
	subs.queue_toast(header + "  ·  94 cleared  ·  +1M cubes  ·  +274 parts", "crew_sale")
	for i: int in 6:
		await get_tree().process_frame
	assert_eq(subs.current_text().replace("\n", " · "), header + " · 94 cleared · +1M cubes · +274 parts")
	assert_true(subs._queue.is_empty())
	assert_eq(subs.starts_total, 1)
	assert_eq(subs._mark.icon, Currencies.local_icon())
	assert_lte(subs.pill().get_global_rect().end.x, 640.0 - Hotbar.LEVEL_W * 0.5 - 32.0)


func test_replacing_a_waiting_shift_keeps_only_its_latest_totals() -> void:
	var old: int = Settings.subtitle_size
	Settings.subtitle_size = Settings.SubtitleSize.EXTRA_LARGE
	subs._apply_settings()
	subs._root.size = Vector2(853, 480)
	subs.queue_line("Lumi, welcome back.", "wren")
	var header := "Since your last visit to Landing Yard"
	subs.queue_toast(header + "  ·  94 cleared  ·  +1M cubes  ·  +274 parts", "crew_sale")
	subs.queue_toast(header + "  ·  97 cleared  ·  +2M cubes  ·  +301 parts", "crew_sale")
	assert_eq(subs._queue.size(), 1)
	subs._clock = 19.9
	subs._next()
	var pages := PackedStringArray()
	while subs.current_text() != "" and pages.size() < 10:
		pages.append(subs.current_text().replace("\n", " · "))
		subs._clock += 4.0
		subs._next()
	assert_gt(pages.size(), 1)
	assert_eq(" · ".join(pages), header + " · 97 cleared · +2M cubes · +301 parts")
	assert_eq(subs.starts_total, 2, "the receipt counts once even with big text")
	Settings.subtitle_size = old


func test_boarding_mid_receipt_resumes_unread_pages_in_the_same_turn(fading: bool = use_parameters([true, false])) -> void:
	var old := Settings.subtitle_size
	var prior := Subtitles.current
	Subtitles.current = subs
	Settings.subtitle_size = Settings.SubtitleSize.EXTRA_LARGE
	subs._apply_settings()
	subs._root.size = Vector2(853, 480)
	subs._starts.assign([0.0, 0.0])
	subs.queue_toast("Since your last visit to Landing Yard  ·  94 cleared  ·  +1M cubes  ·  +274 parts", "crew_sale")
	assert_false(subs._queue.is_empty())
	var pages := PackedStringArray()
	if fading:
		subs._process(Subtitles.FADE_S)
		subs._process(subs._hold)
		assert_eq(subs._phase, 3)
		pages.append(subs.current_text())
	Subtitles.film_hold(true)
	assert_eq(subs.current_text(), "")
	subs._clock += 21.0
	Subtitles.film_hold(false)
	subs._flush_held_toasts()
	while subs.current_text() != "" and pages.size() < 10:
		pages.append(subs.current_text())
		subs._next()
	assert_eq(" · ".join(pages).replace("\n", " · "), "Since your last visit to Landing Yard · 94 cleared · +1M cubes · +274 parts")
	assert_eq(subs.starts_total, 1, "only the original message spends a turn")
	Settings.subtitle_size = old
	Subtitles.current = prior
