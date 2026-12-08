extends GutTest
## [menus] The interface's own sounds (audio/ui_sfx.gd): every kind exists, plays headless on the UI
## bus (the Interface slider) and while paused, stays quiet next to the old menu click, varies a
## little per play, and is rate-limited so a held d-pad or a dragged slider never machine-guns.

const T0: int = 100000


func before_each() -> void:
	UISfx.reset()
	UISfx.clock_ms = T0


func after_each() -> void:
	UISfx.clock_ms = -1
	UISfx.reset()
	get_tree().paused = false
	Audio.apply_volumes()


## Peak of a 16-bit stream, dBFS.
func _peak_db(w: AudioStreamWAV) -> float:
	var pk: int = 0
	for i: int in range(0, w.data.size(), 2):
		pk = maxi(pk, absi(w.data.decode_s16(i)))
	return linear_to_db(maxf(pk, 1) / 32768.0)


## Holds `kind` down: one call every `every_ms` for `ms`; the clock times of the plays that sounded.
func _hold(kind: StringName, every_ms: int, ms: int) -> Array[int]:
	var out: Array[int] = []
	var t: int = UISfx.clock_ms
	for i: int in ms / every_ms:
		UISfx.clock_ms = t + i * every_ms
		if UISfx.play(kind):
			out.append(UISfx.clock_ms)
	return out


func test_every_kind_exists_with_its_takes() -> void:
	assert_eq(UISfx.KINDS.size(), 10)
	for k: StringName in [&"focus", &"confirm", &"back", &"tab", &"tick", &"on", &"off", &"open", &"close", &"error"]:
		assert_true(UISfx.has_kind(k), "%s exists" % k)
		var list: Array = UISfx.streams(k)
		assert_eq(list.size(), UISfx.TAKES, "%s has its takes" % k)
		for w: AudioStreamWAV in list:
			assert_eq(w.format, AudioStreamWAV.FORMAT_16_BITS)
			assert_eq(w.loop_mode, AudioStreamWAV.LOOP_DISABLED, "%s is a one-shot" % k)
			assert_between(w.get_length(), 0.01, 0.35, "%s is short" % k)
		assert_eq(Audio.streams_of(UISfx.REG + String(k)), list, "%s is in Audio's registry (tools/dump_audio.tscn checks it)" % k)
	assert_false(UISfx.has_kind(&"chime"))
	assert_false(UISfx.play(&"chime"), "an unknown kind plays nothing")


func test_every_kind_plays_headless_on_the_ui_bus() -> void:
	for k: StringName in UISfx.KINDS:
		UISfx.clock_ms += 1000
		assert_true(UISfx.play(k), "%s plays" % k)
		var p: AudioStreamPlayer = UISfx.last_player()
		assert_not_null(p)
		assert_eq(str(p.bus), "UI", "%s follows the Interface slider" % k)
		assert_true(p.playing, "%s is sounding" % k)
		assert_true(p.stream in UISfx.streams(k), "%s plays one of its own takes" % k)
		assert_true(p.is_inside_tree())
	assert_eq(int(UISfx.counts[&"confirm"][0]), 1)


func test_the_interface_slider_sets_their_level() -> void:
	var was: float = Settings.ui_volume
	var idx: int = AudioServer.get_bus_index("UI")
	Settings.ui_volume = 0.0
	Audio.apply_volumes()
	assert_true(AudioServer.is_bus_mute(idx), "Interface at 0: silent")
	Settings.ui_volume = 0.5
	Audio.apply_volumes()
	assert_false(AudioServer.is_bus_mute(idx))
	assert_almost_eq(AudioServer.get_bus_volume_db(idx), linear_to_db(0.5) + SoundCfg.bus_trim_db("UI"), 0.01)
	Settings.ui_volume = was


## Owner: loud reward sounds and repeated chirps. Every take peaks 12 dB or more under the old
## click's loudest take (which menus play at -4..-8 dB), and the quiet kinds sit lowest.
func test_they_are_quiet_next_to_the_old_click() -> void:
	var click: float = -200.0
	for w: AudioStreamWAV in Audio.streams_of("click"):
		click = maxf(click, _peak_db(w))
	assert_gt(click, -20.0, "the old click is there to compare with")
	for k: StringName in UISfx.KINDS:
		for w: AudioStreamWAV in UISfx.streams(k):
			var pk: float = _peak_db(w)
			assert_lt(pk, click - 12.0, "%s peaks %.1f dBFS, the old click %.1f" % [k, pk, click])
			assert_almost_eq(pk, float(UISfx.PEAK_DB[k]), 0.7, "%s at its designed peak" % k)
	for k: StringName in [&"focus", &"tick"]:
		assert_lt(float(UISfx.PEAK_DB[k]), float(UISfx.PEAK_DB[&"confirm"]) - 6.0, "%s is the quietest" % k)


func test_each_play_varies_a_little() -> void:
	var last: AudioStream = null
	var pitches: Dictionary = {}
	for i: int in 30:
		UISfx.clock_ms += 1000
		assert_true(UISfx.play(&"confirm"))
		var p: AudioStreamPlayer = UISfx.last_player()
		assert_ne(p.stream, last, "never the same take twice running")
		last = p.stream
		assert_between(p.pitch_scale, 1.0 - UISfx.PITCH_SPREAD - 0.001, 1.0 + UISfx.PITCH_SPREAD + 0.001)
		assert_between(p.volume_db, -UISfx.GAIN_SPREAD_DB - 0.001, UISfx.GAIN_SPREAD_DB + 0.001, "spaced plays: no softening")
		pitches[snappedf(p.pitch_scale, 0.001)] = true
	assert_gt(pitches.size(), 10, "the pitch moves a little from play to play")


## A held d-pad (key auto-repeat, ~30 a second): never two focus sounds within 60 ms, and once the
## run goes on, under 9 a second: a slow patter, not a 15-45 Hz click train (a rotor).
func test_a_held_dpad_never_machine_guns() -> void:
	var plays: Array[int] = _hold(&"focus", 33, 3000)
	assert_gt(plays.size(), 10, "it still answers")
	for i: int in range(1, plays.size()):
		assert_gte(plays[i] - plays[i - 1], 60, "focus at most one per 60 ms")
	var steady: int = 0
	for t: int in plays:
		if t >= T0 + 1000:
			steady += 1
	assert_lt(steady / 2.0, 9.0, "held: under 9 a second (%d in 2 s)" % steady)
	assert_lt(UISfx.last_player().volume_db, -UISfx.SOFTEN_MAX_DB + UISfx.GAIN_SPREAD_DB + 0.01, "a long run comes softer")
	# A few quick separate presses still each get their sound.
	UISfx.clock_ms += 2000
	var taps: Array[int] = _hold(&"focus", 70, 210)
	assert_eq(taps.size(), 3, "three quick presses, three sounds")


func test_a_dragged_slider_ticks_at_most_every_45_ms() -> void:
	var plays: Array[int] = _hold(&"tick", 10, 3000)
	assert_gt(plays.size(), 10)
	for i: int in range(1, plays.size()):
		assert_gte(plays[i] - plays[i - 1], 45, "a slider tick at most one per 45 ms")
	assert_lt(plays[3] - plays[0], 3 * 60, "the first steps of a drag tick at once")
	var steady: int = 0
	for t: int in plays:
		if t >= T0 + 1000:
			steady += 1
	assert_lt(steady / 2.0, 9.0, "a long drag: under 9 ticks a second (%d in 2 s)" % steady)


## One gesture, one sound (UISfx.YIELD_TO).
func test_a_panel_opening_is_one_sound_not_two() -> void:
	assert_true(UISfx.play(&"open"))
	assert_false(UISfx.play(&"open"), "a second open in the same moment is dropped")
	UISfx.clock_ms += 16  # the panel grabs focus a frame later
	assert_false(UISfx.play(&"focus"), "the focus it grabs is not heard over the open")
	assert_false(UISfx.play(&"tick"), "nor a slider set as it opens")
	UISfx.clock_ms += UISfx.YIELD_MS
	assert_true(UISfx.play(&"focus"), "the next real move is")
	UISfx.clock_ms += 100
	assert_true(UISfx.play(&"close"))
	UISfx.clock_ms += 1
	assert_true(UISfx.play(&"error"), "other kinds have their own clocks")
	UISfx.clock_ms += 1000
	assert_true(UISfx.play(&"back"), "Esc / B")
	assert_false(UISfx.play(&"close"), "the panel it closes adds no second sound")
	UISfx.clock_ms += 1000
	assert_true(UISfx.play(&"confirm"), "the Settings button")
	UISfx.clock_ms += 5
	assert_false(UISfx.play(&"open"), "the panel it opens adds no second sound")
	UISfx.clock_ms += 1000
	assert_true(UISfx.play(&"open"), "a panel opened by a key (pause) has its own sound")


func test_they_play_while_the_game_is_paused() -> void:
	get_tree().paused = true
	await get_tree().process_frame
	assert_true(UISfx.play(&"back"))
	var p: AudioStreamPlayer = UISfx.last_player()
	await get_tree().process_frame
	assert_true(p.playing, "the pause menu has its sounds")
	assert_false(p.stream_paused)
	assert_false(Audio.holds(p), "the world pause does not hold the interface")
	assert_eq(p.process_mode, Node.PROCESS_MODE_ALWAYS)
