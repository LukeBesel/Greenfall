extends GutTest
## [F227] A scratched disc is one listen. This follows real listens on the real deck and clock
## through a missing sound device, a device lost half way, frozen frames, a suspended process,
## a seek and a pause, and asks each time: was a disc spent, and did the player hear it?

const Bench := preload("res://tools/fable/f227/listen_bench.gd")
const Witness := preload("res://systems/fable/f227/listen_witness.gd")

var _b: Bench


func before_each() -> void:
	_b = Bench.new()
	_b.begin(self)


func after_each() -> void:
	_b.end()
	_b = null


func _reproduced(what: String, happened: bool) -> void:
	if happened:
		gut.p("[F227] reproduced on the shipped deck: " + what)
	else:
		gut.p("[F227] the shipped deck no longer does this: " + what)


func test_a_listen_with_a_device_is_heard_and_costs_one_disc() -> void:
	_b.reset(true)
	assert_true(Tunes.play_scratched(Bench.ID))
	await _b.listen()
	gut.p("[F227] " + _b.line("device present"))
	assert_eq(_b.spent(), 1)
	assert_eq(_b.copies(), 0)
	assert_eq(_b.witness.verdict(), "heard")
	assert_lt(_b.witness.dead_air(), 0.6)


func test_with_no_sound_device_the_engine_still_says_playing() -> void:
	# Native on a headless box: this IS the engine with no device.
	if AudioServer.get_driver_name() != "Dummy":
		pending("needs the Dummy audio driver (a headless run)")
		return
	_b.reset(false)
	assert_false(_b.witness.can_start(), "the proposed guard would refuse")
	var started: bool = Tunes.play_scratched(Bench.ID)
	await _b.listen()
	gut.p("[F227] " + _b.line("no device (Dummy driver)"))
	assert_eq(_b.witness.verdict() if _b.witness.id != "" else "unheard", "unheard")
	_reproduced("with no sound device the disc is spent and nothing is heard", started and _b.spent() == 1 and _b.copies() == 0)
	assert_false(Witness.audible_route(), "the engine-side check sees the Dummy driver")


func test_a_device_lost_half_way_is_a_partial_listen() -> void:
	_b.reset(true)
	Tunes.play_scratched(Bench.ID)
	await _b.listen({3.0: func() -> void: _b.device_present = false})
	gut.p("[F227] " + _b.line("device lost at 3 s"))
	assert_eq(_b.spent(), 1)
	assert_eq(_b.witness.verdict(), "partial")
	assert_between(_b.witness.audible_s, 2.0, 4.2)


func test_the_slider_pulled_to_zero_mid_listen_is_a_partial_listen() -> void:
	_b.reset(true)
	Tunes.play_scratched(Bench.ID)
	await _b.listen({2.5: func() -> void: Settings.music_volume = 0.0})
	gut.p("[F227] " + _b.line("music slider to 0 at 2.5 s"))
	assert_eq(_b.spent(), 1)
	assert_eq(_b.witness.verdict(), "partial")
	# And once it is at zero a second disc cannot start (the game's own rule).
	Tunes.held().append(Bench.ID)
	assert_false(Tunes.play_scratched(Bench.ID))
	assert_eq(_b.copies(), 1)


func test_frozen_frames_leave_dead_air_before_the_break() -> void:
	# The stream runs on the audio thread through a frozen frame; the deck's clock counts at
	# most 0.25 s for it. So the deck breaks the disc late by what the freezes added up to.
	_b.reset(true)
	Tunes.play_scratched(Bench.ID)
	var freeze := func() -> void: OS.delay_msec(1500)
	await _b.listen({2.0: freeze, 4.5: freeze})
	gut.p("[F227] " + _b.line("two 1.5 s frozen frames"))
	assert_eq(_b.spent(), 1)
	assert_eq(_b.witness.verdict(), "heard", "all of it was audible")
	_reproduced("3 s of frozen frames make the break %.1f s late; the sound had already ended %.1f s before it" % [_b.witness.late_by(), _b.witness.dead_air()], _b.witness.late_by() > 1.5)


func test_a_suspended_process_does_not_break_the_disc_early() -> void:
	# Simulated: the process slept 10 minutes (the deck's last-frame stamp is moved back).
	_b.reset(true)
	Tunes.play_scratched(Bench.ID)
	await _b.listen({2.0: func() -> void: _b.deck._last_us -= 600 * 1000000})
	gut.p("[F227] " + _b.line("10 min suspension at 2 s"))
	assert_eq(_b.spent(), 1)
	assert_gt(_b.witness.broke_at, Bench.SECONDS - 2.5, "the listen was not cut short")
	assert_eq(_b.witness.verdict(), "heard")


func test_seeking_the_player_never_buys_a_second_listen_or_a_second_disc() -> void:
	# The game has no seek. A future scrub control would move the stream, so move it.
	_b.reset(true)
	Tunes.held().append(Bench.ID)  # a second copy: it must still be there afterwards
	Tunes.play_scratched(Bench.ID)
	await _b.listen({5.0: func() -> void: (_b.deck._p[_b.deck._main] as AudioStreamPlayer).seek(0.5)})
	gut.p("[F227] " + _b.line("seek back to 0.5 s at 5 s"))
	assert_eq(_b.spent(), 1)
	assert_eq(_b.copies(), 1)
	assert_eq(_b.witness.rewinds, 1)
	assert_lt(_b.witness.broke_at, Bench.SECONDS + 1.0, "the deck's own clock ends the listen on time")
	assert_lt(_b.witness.audible_s, Bench.SECONDS + 0.5, "no more sound than one play's length")


func test_a_pause_and_resume_holds_both_clocks() -> void:
	_b.reset(true)
	Tunes.play_scratched(Bench.ID)
	await _b.listen({2.0: func() -> void: _b.deck.toggle_listening(), 5.0: func() -> void: _b.deck.toggle_listening()}, Bench.SECONDS + 16.0)
	gut.p("[F227] " + _b.line("listening paused 2 s to 5 s"))
	assert_eq(_b.spent(), 1)
	assert_eq(_b.witness.verdict(), "heard")
	assert_between(_b.witness.broke_at, Bench.SECONDS + 1.0, Bench.SECONDS + 4.5)
	assert_lt(_b.witness.dead_air(), 0.8)


func test_no_game_file_seeks_a_song() -> void:
	var hits: Array[String] = []
	for dir: String in ["res://audio", "res://ui", "res://systems", "res://automation", "res://autoload"]:
		_scan(dir, hits)
	assert_eq(hits, [] as Array[String], "a seek on the song players would need the one-play rule checked again")


func _scan(dir: String, hits: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			var text := FileAccess.get_file_as_string(dir + "/" + f)
			if text.contains("TunesDirector") or dir == "res://audio":
				for row: String in text.split("\n"):
					if row.contains(".seek(") and not row.strip_edges().begins_with("#"):
						hits.append("%s/%s: %s" % [dir, f, row.strip_edges()])
	for sub: String in d.get_directories():
		if sub != "fable":
			_scan(dir + "/" + sub, hits)
