extends GutTest
## The old set uses both a subtitle bar and a fallback caption. Advance
## their clocks explicitly, including when the bar has lost a few frames.

var _locale: String
var _hold: float
var _enabled: bool
var _motion: bool
var _loading: bool
var _said: Array[Dictionary]


func before_each() -> void:
	_said = SaidLately.lines.duplicate(true)
	_locale = TranslationServer.get_locale()
	_hold = Settings.subtitle_hold
	_enabled = Settings.subtitles_enabled
	_motion = Settings.reduced_motion
	_loading = Loader.active
	Loader.active = false
	Settings.subtitles_enabled = true
	Settings.subtitle_hold = 1.0
	Settings.reduced_motion = false
	TranslationServer.set_locale("es")


func after_each() -> void:
	SaidLately.lines = _said
	TranslationServer.set_locale(_locale)
	Settings.subtitle_hold = _hold
	Settings.subtitles_enabled = _enabled
	Settings.reduced_motion = _motion
	Loader.active = _loading


func _start() -> TvBroadcast:
	var tv: TvBroadcast = add_child_autofree(TvBroadcast.new())
	tv.set_process(false)
	tv.start()
	return tv


func test_each_translated_card_gets_its_own_reading_time() -> void:
	var tv := _start()
	for lang: String in ["en", "de", "es", "fr", "pt_BR", "ja", "zh_CN"]:
		TranslationServer.set_locale(lang)
		if lang != "en":
			assert_ne(tr(TvBroadcast.caption(0)), TvBroadcast.caption(0), lang)
		for speed: float in [1.0, 1.5, 2.0]:
			Settings.subtitle_hold = speed
			for reduced: bool in [false, true]:
				Settings.reduced_motion = reduced
				for i: int in TvBroadcast.FRAMES.size():
					tv.frame = i
					tv._update_caption()
					var line := tr(TvBroadcast.caption(i))
					var slot := maxf(3.6, Subtitles.total_time(line, speed))
					assert_eq(tv._caption.text, line)
					assert_almost_eq(tv._frame_s, slot, 0.0001, "%s card %d at %s" % [lang, i, speed])
	tv.close()


func test_set_alone_gives_the_seed_swap_time_and_holds_the_last_pose() -> void:
	Settings.subtitles_enabled = false
	Settings.subtitle_hold = 2.0
	var tv := _start()
	assert_true(tv._caption.visible)
	var slot := Subtitles.total_time(tr(TvBroadcast.caption(0)), 2.0)
	assert_gt(slot, TvBroadcast.FRAME_S)
	tv._process(TvBroadcast.FRAME_S)
	assert_eq(tv.frame, 0)
	tv._process(slot - TvBroadcast.FRAME_S - 0.01)
	assert_eq(tv.frame, 0)
	assert_almost_eq(tv._picture_time(), TvBroadcast.FRAME_S, 0.0001)
	tv._process(0.02)
	assert_eq(tv.frame, 1)
	assert_almost_eq(tv._picture_time(), TvBroadcast.FRAME_S, 0.0001)
	tv._process(40.0)
	assert_eq(tv.frame, 2)
	tv._process(0.01)
	assert_eq(tv.frame, 2, "the stall must not spend the following card")
	tv.close()


func test_tv_waits_for_the_bar_then_releases_it_once_on_skip() -> void:
	var bar: Subtitles = add_child_autofree(Subtitles.new())
	bar.set_process(false)
	var tv := _start()
	var done: Array[int] = [0]
	tv.finished.connect(func() -> void: done[0] += 1)
	assert_false(tv._caption.visible)
	assert_true(bar.is_busy("tv"))
	tv._process(tv._frame_s + 1.0)
	assert_eq(tv.frame, 0, "a late caption is still up")
	bar._process(Subtitles.FADE_S)
	bar._process(bar._hold)
	bar._process(Subtitles.FADE_S)
	assert_false(bar.is_busy("tv"))
	tv._process(0.01)
	assert_eq(tv.frame, 1)
	assert_true(bar.is_busy("tv"))
	var back := InputEventAction.new()
	back.action = &"ui_cancel"
	back.pressed = true
	tv._unhandled_input(back)
	assert_eq(done[0], 1, "no fresh half-second lock on the next card")
	assert_false(bar.is_busy("tv"))
	assert_false(tv._lent)
	tv.close()
	assert_eq(done[0], 1)


func test_reduced_motion_keeps_the_pose_and_finishes_on_static() -> void:
	Settings.reduced_motion = true
	Settings.subtitles_enabled = false
	var tv := _start()
	var last := TvBroadcast.FRAMES.size() - 1
	for i: int in TvBroadcast.FRAMES.size():
		assert_eq(tv.frame, i)
		var pose := tv._picture_time()
		tv._process(tv._frame_s - 0.01)
		assert_eq(tv.frame, i)
		assert_eq(tv._picture_time(), pose)
		assert_false(tv._done)
		if i == last:
			assert_almost_eq(tv._frame_s, maxf(3.6, Subtitles.total_time(tr(TvBroadcast.caption(last)), Settings.subtitle_hold)), 0.0001)
		tv._process(0.02)
	assert_true(tv._done)
	assert_eq(tv.frame, last)
