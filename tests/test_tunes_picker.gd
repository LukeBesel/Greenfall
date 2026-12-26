extends GutTest
## A locked disc can be inspected but never takes over the radio or
## dismisses the panel. Check keyboard and controller focus on a real card.

var _flags: Dictionary
var _stats: Dictionary
var _upgrades: Dictionary
var _picker: TunesPicker


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_upgrades = GameState.upgrades
	GameState.flags = {"songs": {"found": ["sunbaked", "harbor_lights", "pocket_orbit"], "first_cd": true}}
	GameState.stats = {}
	GameState.upgrades = {}
	_picker = TunesPicker.new()
	add_child_autofree(_picker)
	_picker.open()
	await get_tree().process_frame
	await get_tree().process_frame


func after_each() -> void:
	_picker.close()
	if Tunes.director():
		Tunes.director().set_radio("")
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.upgrades = _upgrades
	# Audio releases the world's paused streams in its next process tick.
	await get_tree().process_frame
	await get_tree().process_frame


func test_preview_reports_the_live_location_gate_and_never_claims_success() -> void:
	var original := Radio.playing()
	assert_true(_picker.is_open)
	assert_not_null(_picker.row(""))
	assert_not_null(_picker.row(Tunes.OFF))
	for id in ["harbor_lights", "pocket_orbit", Tunes.SHUFFLE]:
		var item := _picker.row(id)
		assert_not_null(item)
		item.grab_focus()
		if id != Tunes.SHUFFLE:
			assert_eq(_picker._track.text, tr(Tunes.title(id)))
			assert_eq(_picker._credit.text, Tunes.credit(id))
		assert_eq(_picker._where.text, ExtrasCdList.access_hint())
		item.pressed.emit()
		assert_true(_picker.is_open)
		assert_eq(Radio.playing(), original)
	_picker.row("sunbaked").pressed.emit()
	assert_false(_picker.is_open)
	assert_eq(Radio.playing(), "sunbaked")


func test_sleeve_and_list_have_separate_room_and_footer_stays_inside() -> void:
	var card := _picker._card.get_global_rect()
	assert_true(card.encloses(_picker._hint.get_global_rect()))
	assert_true(card.encloses(_picker._where.get_global_rect()))
	assert_false(_picker._sleeve.get_global_rect().intersects(_picker._scroll.get_global_rect()))
	assert_false(_picker._where.get_global_rect().intersects(_picker._hint.get_global_rect()))
	assert_false(_picker._credit.get_global_rect().intersects(_picker._genre.get_global_rect()))
	_picker.row(Tunes.OFF).pressed.emit()
	assert_eq(Radio.playing(), Tunes.OFF)
	assert_false(_picker.is_open)


func test_the_real_clue_is_on_the_missing_disc() -> void:
	GameState.flags["songs"]["found"] = ["sunbaked"]
	assert_eq(ExtrasCdList._where("harbor_lights"), Tunes.secret_hint("harbor_lights"))
	assert_eq(ExtrasCdList._where("pocket_orbit"), Tunes.secret_hint("pocket_orbit"))


func test_damaged_disc_requires_a_deliberate_second_press_and_cancel_is_free() -> void:
	assert_true(Tunes.hold("dune_caravan"))
	assert_null(_picker.row("dune_caravan"))
	_picker._case.pressed.emit()
	await get_tree().process_frame
	var item := _picker.row("dune_caravan")
	assert_not_null(item)
	item.pressed.emit()
	assert_true(_picker._confirm.visible)
	assert_string_contains(_picker._confirm.text, tr(Tunes.title("dune_caravan")))
	assert_eq(_picker._where.text, tr("A scratched CD breaks after one play."))
	assert_true("dune_caravan" in Tunes.held())
	_picker._disarm()
	assert_false(_picker._confirm.visible)
	assert_true(_picker.is_open)
	assert_true("dune_caravan" in Tunes.held())
	_picker._collection.pressed.emit()
	_picker._case.pressed.emit()
	_picker._collection.pressed.emit()
	await get_tree().process_frame
	assert_null(_picker.row("dune_caravan"))


func test_glims_music_unlocks_the_physical_list_but_not_uncollected_discs() -> void:
	_picker.close()
	GameState.flags["glim"] = {"found": true, "tiers": {"music": 1}}
	_picker.open()
	await get_tree().process_frame
	assert_true(Tunes.glim_music())
	assert_null(_picker.row("dune_caravan"))
	var b := _picker.row("harbor_lights")
	b.grab_focus()
	await get_tree().process_frame
	assert_true(_picker._credit.size.y > 20)
	assert_true(_picker._where.size.y > 18)
	assert_false(_picker._bio.text.is_empty())
	assert_true(_picker._bio.get_global_rect().end.y < _picker._where.get_global_rect().position.y)
	b.pressed.emit()
	assert_false(_picker.is_open)
	assert_eq(Radio.playing(), "harbor_lights")


func test_same_frame_thumbnail_replacements_keep_one_reflection_sky() -> void:
	const Portrait := preload("res://ui/receiver_avatar.gd")
	# Build just the cameras so this also exercises the shelf on headless
	# runs, where show_bot skips the 3D previews.
	var hero := Portrait.new()
	add_child_autofree(hero)
	hero._setup(false)
	var studio := hero._camera.environment
	assert_not_null(studio.sky)
	assert_eq(studio.reflected_light_source, Environment.REFLECTION_SOURCE_SKY)
	for i: int in 4:
		var thumbnail := Portrait.new()
		add_child(thumbnail)
		thumbnail._setup(true)
		assert_not_same(thumbnail._camera, hero._camera)
		assert_not_same(thumbnail.port.find_world_3d(), hero.port.find_world_3d())
		assert_same(thumbnail._camera.environment, studio)
		assert_same(thumbnail._camera.environment.sky, studio.sky)
		# Match rapid colour and cap changes, with no rendered frame in
		# between the list removal and creation of the replacement.
		remove_child(thumbnail)
		thumbnail.queue_free()
	await get_tree().process_frame


func test_each_recording_has_its_own_sleeve_and_audio_envelope() -> void:
	var art := preload("res://ui/album_art.gd")
	var tiles := {}
	for id: String in art.PRESSINGS + art.SECOND:
		var sleeve := art.sleeve(id)
		assert_not_null(sleeve, id)
		var tile := [sleeve.atlas.resource_path, sleeve.region.position]
		assert_false(tiles.has(tile), id)
		tiles[tile] = true
		assert_true(Rect2(Vector2.ZERO, sleeve.atlas.get_size()).encloses(sleeve.region), id)
		var samples := art.envelope(id)
		assert_eq(samples.size(), 128, id)
		assert_gt(float(samples.max()), float(samples.min()), id)
	assert_null(art.sleeve("future_track"))


func test_a_controller_steps_through_every_tab_of_the_row() -> void:
	var want: Array[Control] = [_picker._collection, _picker._case]
	want.append_array(_picker._tabs.values())
	want.append_array(_picker._modes.values())
	want = want.filter(func(c: Control) -> bool: return c.is_visible_in_tree())
	var at: Control = want[0]
	for i in range(1, want.size()):
		at = at.find_valid_focus_neighbor(SIDE_RIGHT)
		assert_eq(at, want[i], "step %d to the right" % i)
	assert_eq(at.find_valid_focus_neighbor(SIDE_LEFT), want[-2], "and back")


func test_every_songs_name_and_credit_shows_in_full_in_every_language() -> void:
	var was := TranslationServer.get_locale()
	for code: String in ["en", "de", "fr", "es", "pt_BR", "ja", "zh_CN"]:
		TranslationServer.set_locale(code)
		for s: Dictionary in Tunes.songs():
			_picker._preview(str(s["id"]))
			var name_: Label = _picker._track
			assert_lte(name_.get_theme_font("font").get_string_size(name_.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_.get_theme_font_size("font_size")).x, name_.size.x, "%s: %s" % [code, name_.text])
			var by: Label = _picker._credit
			assert_eq(by.get_visible_line_count(), by.get_line_count(), "%s: every line shows: %s" % [code, by.text])
			assert_gte(by.get_theme_font_size("font_size"), 15)
			assert_lte(by.position.y + by.size.y, _picker._wave_top, "%s: over the wave: %s" % [code, by.text])
			assert_gte(name_.position.y, _picker._heading.position.y + _picker._heading.size.y, "clear of the heading")
			if by.autowrap_mode == TextServer.AUTOWRAP_OFF:
				assert_lte(by.get_theme_font("font").get_string_size(by.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, by.size.x, "%s: %s" % [code, by.text])
	TranslationServer.set_locale(was)


func test_closing_the_window_with_music_open_keeps_the_last_slider_value() -> void:
	var path := "user://test_tunes_volume_%d.cfg" % OS.get_process_id()
	var old_path := Settings.settings_path
	var old_volume := Settings.songs_volume
	var old_unsaved := Settings.unsaved
	SafeCfg.remove(path)
	Settings.settings_path = path
	_picker._volume.value = 61
	_picker._volume.value = 37
	assert_false(FileAccess.file_exists(path), "dragging alone writes nothing")
	_picker.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_true(_picker.is_open)
	assert_true(FileAccess.file_exists(path))
	Settings.songs_volume = 0.0
	Settings.load_settings()
	assert_almost_eq(Settings.songs_volume, 0.37, 0.000001)
	SafeCfg.remove(path)
	_picker.close()
	assert_false(FileAccess.file_exists(path), "leaving Music does not write twice")
	Settings.settings_path = old_path
	Settings.songs_volume = old_volume
	Settings.unsaved = old_unsaved
	Audio.apply_volumes()
	SafeCfg.remove(path)
