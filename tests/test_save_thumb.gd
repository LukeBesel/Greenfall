extends GutTest
## Save pictures and the "Saved" mark (systems/save_thumb.gd, ui/save_indicator.gd) and the Profiles
## page's last-played line (ProfileSlots.played_on_at): a profile's picture is found for its
## current world's save, never without the save, and goes with the save or the profile; a headless
## run draws nothing; the mark stays away while the HUD is hidden or set to Hidden.

var _keep: Array


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile.duplicate(true), CradleMode.persist,
		Settings.hud_mode]
	SaveManager.dev_dir = "thumb_test"
	_wipe(SaveManager.root_dir())
	CradleMode.persist = true
	SaveManager.set_profile(1)
	CradleMode.profile = CradleMode.default_profile()


func after_each() -> void:
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	CradleMode.profile = _keep[3]
	CradleMode.persist = _keep[4]
	Settings.hud_mode = _keep[5]


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _jpeg() -> PackedByteArray:
	var img := Image.create(SaveThumb.SIZE.x, SaveThumb.SIZE.y, false, Image.FORMAT_RGB8)
	img.fill(Color(0.3, 0.5, 0.4))
	return img.save_jpg_to_buffer(0.8)


func test_picture_follows_the_save() -> void:
	assert_null(SaveThumb.texture_for_profile(1), "no save, no picture")
	SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict())
	assert_null(SaveThumb.texture_for_profile(1), "a save without a picture: the card's placeholder")
	assert_true(SaveThumb.write_file(SaveManager.slot_path(0) + SaveThumb.EXT, _jpeg()))
	var tex: Texture2D = SaveThumb.texture_for_profile(1)
	assert_not_null(tex, "the picture of profile 1's save")
	if tex:
		assert_eq(Vector2i(tex.get_size()), SaveThumb.SIZE)
	assert_null(SaveThumb.texture_for_profile(2), "another profile has none")
	SaveManager.delete_save(0)
	assert_false(FileAccess.file_exists(SaveManager.slot_path(0) + SaveThumb.EXT), "Start over / a deleted save takes its picture")
	assert_null(SaveThumb.texture_for_profile(1))


func test_picture_of_the_current_world_and_delete_profile() -> void:
	CradleMode.profile["worlds"] = [{"name": "Verdance", "slot": 0}, {"name": "Tidewell", "slot": 1}]
	CradleMode.profile["current"] = 1
	CradleMode.save_profile()
	SaveManager.write_dict(SaveManager.slot_path(1), GameState.to_dict())
	SaveThumb.write_file(SaveManager.slot_path(1) + SaveThumb.EXT, _jpeg())
	assert_eq(SaveThumb.path_for_profile(1), SaveManager.slot_path(1) + SaveThumb.EXT, "the current world's slot")
	assert_not_null(SaveThumb.texture_for_profile(1))
	SaveManager.delete_profile(1)
	assert_false(FileAccess.file_exists(SaveManager.slot_path(1) + SaveThumb.EXT), "Delete takes the profile's pictures")


func test_broken_picture_is_no_picture() -> void:
	SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict())
	var f := FileAccess.open(SaveManager.slot_path(0) + SaveThumb.EXT, FileAccess.WRITE)
	f.store_string("not a jpeg")
	f.close()
	assert_null(SaveThumb.texture_for_profile(1))


func test_headless_run_draws_nothing() -> void:
	assert_false(SaveThumb.can_draw(), "tests run headless: no picture is drawn or written")
	var w := Node.new()
	add_child_autofree(w)
	var t: SaveThumb = SaveThumb.attach(w)
	SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict())
	EventBus.game_saved.emit()
	await wait_process_frames(4)
	assert_false(FileAccess.file_exists(SaveManager.slot_path(0) + SaveThumb.EXT), "nothing written")
	assert_null(t.get("_sv"), "no off-screen view made")


func test_mark_stays_away_when_the_hud_is_hidden() -> void:
	var hud := CanvasLayer.new()
	add_child_autofree(hud)
	var mark: SaveIndicator = SaveIndicator.attach(hud, null)
	Settings.hud_mode = Settings.HudMode.MINIMAL
	assert_true(mark.may_show(), "plain play")
	hud.visible = false
	assert_false(mark.may_show(), "a film, the map, photo mode: the HUD is hidden")
	hud.visible = true
	Settings.hud_mode = Settings.HudMode.HIDDEN
	assert_false(mark.may_show(), "Hidden HUD: no mark")
	Settings.hud_mode = Settings.HudMode.MINIMAL
	mark.show_saved()
	await wait_process_frames(3)
	assert_gt(mark.modulate.a, 0.0, "it fades in")
	await wait_seconds(SaveIndicator.IN_S + SaveIndicator.HOLD_S + SaveIndicator.OUT_S + 0.4)
	assert_eq(mark.modulate.a, 0.0, "and out again")


func test_last_played_text() -> void:
	var day: float = 86400.0
	var now: float = float(Time.get_unix_time_from_datetime_dict({"year": 2026, "month": 12, "day": 8, "hour": 12, "minute": 0, "second": 0}))
	var tr_ := func(s: String) -> String: return TranslationServer.translate(s)
	assert_eq(ProfileSlots.played_on_at(0.0, now, 0), "", "no stamp: nothing")
	assert_eq(ProfileSlots.played_on_at(now - 60.0, now, 0), tr_.call("Today, %s") % "11:59")
	assert_eq(ProfileSlots.played_on_at(now - day, now, 0), tr_.call("Yesterday, %s") % "12:00")
	assert_eq(ProfileSlots.played_on_at(now - 20.0 * day, now, 0), "18 %s, 12:00" % tr_.call("Nov"))
	assert_eq(ProfileSlots.played_on_at(now - 400.0 * day, now, 0), "3 %s 2025" % tr_.call("Nov"))
	assert_eq(ProfileSlots.played_on_at(now + 3.0 * day, now, 0), "11 %s 2026" % tr_.call("Dec"), "a clock set back: the date")
	assert_eq(ProfileSlots.played_on_at(now - 14.0 * 3600.0, now, 0), tr_.call("Yesterday, %s") % "22:00")
	assert_eq(ProfileSlots.played_on_at(now - 14.0 * 3600.0, now, 3600), tr_.call("Yesterday, %s") % "23:00", "local time (UTC+1)")
	assert_eq(ProfileSlots.played_on_at(now - 13.0 * 3600.0, now, 3600), tr_.call("Today, %s") % "00:00", "local midnight")
