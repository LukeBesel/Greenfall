extends GutTest
## [F099] The opening film under synthetic, Mac-like frame rhythms: the same shots, cues, lines
## and sounds in the same order, one crash sound, one hand-off, one end.
## A model of frame timing run in the cloud. NOT a measurement on a Mac.
## F099_REPORT=1 prints the table for docs/fable/F099.md.

const Trace := preload("res://tools/fable/f099/film_trace.gd")


## Frame times (s) for one named rhythm. `stall_at` / `stall_s`: one long frame at that film time.
func _run(rhythm: String, seed_: int = 1, stall_at: float = -1.0, stall_s: float = 0.0, patched: bool = false) -> Variant:
	var f: Variant = Trace.new()
	f.patched = patched
	f.begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([rhythm, seed_])
	var clock := 0.0
	var stalled := false
	var guard := 0
	while f.running and guard < 200000:
		guard += 1
		var d := 1.0 / 60.0
		match rhythm:
			"120":
				d = 1.0 / 120.0
			"30":
				d = 1.0 / 30.0
			"promotion":  # 120 Hz that drops to 60, 40 or 30 for a few frames at a time
				d = [1.0 / 120.0, 1.0 / 120.0, 1.0 / 120.0, 1.0 / 60.0, 1.0 / 40.0, 1.0 / 30.0][rng.randi() % 6]
			"jitter":  # 60 Hz with the frame time wandering by a third
				d = (1.0 / 60.0) * rng.randf_range(0.67, 1.33)
			"hitches":  # 60 Hz with a 100 to 400 ms frame about every two seconds (shaders, loading)
				d = rng.randf_range(0.1, 0.4) if rng.randf() < 1.0 / 120.0 else 1.0 / 60.0
			"slideshow":  # 5 to 12 frames a second
				d = rng.randf_range(1.0 / 12.0, 1.0 / 5.0)
		if not stalled and stall_at >= 0.0 and clock >= stall_at:
			stalled = true
			d = stall_s
		clock += d
		f.frame(d)
	return f


func _same_order(a: Variant, b: Variant, tag: String) -> void:
	for kind: String in ["shot", "cue", "line", "sound"]:
		assert_eq(b.of_kind(kind), a.of_kind(kind), "%s: the same %ss in the same order" % [tag, kind])


func test_the_reference_film_is_whole() -> void:
	var ref: Variant = _run("60")
	assert_eq(ref.of_kind("shot").size(), (Intro.load_table()["shots"] as Array).size(), "every shot is entered")
	assert_eq(ref.crash_sounds, 1)
	assert_eq(ref.crashes_silent, 0)
	assert_eq(ref.handoffs, 1)
	assert_eq(ref.finishes, 1)
	var t: Array = ref.trace
	assert_lt(t.find("shot impact"), t.find("crash"), "the crash is in the crash shot")
	assert_lt(t.find("crash"), t.find("shot dust"))
	assert_lt(t.find("handoff"), t.find("finish"), "the hand-off comes before the end")
	ref.free()


func test_every_everyday_rhythm_plays_the_same_film() -> void:
	var ref: Variant = _run("60")
	for rhythm: String in ["120", "30", "promotion", "jitter", "hitches", "slideshow"]:
		for seed_: int in 6:
			var f: Variant = _run(rhythm, seed_)
			var tag := "%s #%d" % [rhythm, seed_]
			_same_order(ref, f, tag)
			assert_eq(f.crash_sounds, 1, tag + ": one crash sound")
			assert_eq(f.crashes_silent, 0, tag)
			assert_eq(f.handoffs, 1, tag + ": one hand-off")
			assert_eq(f.finishes, 1, tag + ": one end")
			f.free()
	ref.free()


func test_one_long_frame_anywhere_keeps_the_order_and_ends_once() -> void:
	# One long frame at every half second of the film. 0.072 s is the longest frame the engine
	# hands the game with this project's settings (measured in the next test); the longer ones
	# show what would happen if that cap were ever lifted.
	var ref: Variant = _run("60")
	var length := Intro.film_length()
	var lost := {}
	var runs := 0
	for stall: float in [0.072, 0.5, 2.0, 3.0, 8.0]:
		var n := 0
		var at := 0.0
		while at < length:
			var f: Variant = _run("60", 1, at, stall)
			runs += 1
			for kind: String in ["shot", "cue", "line"]:
				assert_eq(f.of_kind(kind), ref.of_kind(kind), "stall %.1f s at %.1f s: the same %ss in order" % [stall, at, kind])
			assert_eq(f.handoffs, 1)
			assert_eq(f.finishes, 1)
			assert_lte(f.crash_sounds, 1, "never two crash sounds")
			assert_eq(f.crashes_with_fx + f.crashes_silent, 1, "the pod is placed exactly once")
			n += 1 if f.crash_sounds == 0 else 0
			f.free()
			at += 0.5
		lost[stall] = n
	ref.free()
	assert_eq(int(lost[0.072]), 0, "at the engine's longest frame the crash always plays")
	assert_eq(int(lost[0.5]), 0)
	assert_eq(int(lost[2.0]), 0)
	if OS.get_environment("F099_REPORT") != "":
		print("F099 | one long frame, %d runs | film %.1f s | runs with NO crash sound by frame length: %s" % [runs, length, lost])


func test_the_engine_never_hands_the_film_a_frame_long_enough_to_jump_the_crash() -> void:
	# The shortest frame that can jump the crash: from just before it to the end of its shot.
	var need := 0.0
	for s: Dictionary in Intro.timeline(Intro.load_table()):
		if str(s["id"]) == "impact":
			need = float(s["d"]) - float((s.get("p", {}) as Dictionary).get("hit_at", 1.0))
	assert_gt(need, 1.0)
	# Stall the real main loop for 1.5 s and read the frame time the engine reports next.
	await get_tree().process_frame
	OS.delay_msec(1500)
	await get_tree().process_frame
	var after_stall := get_process_delta_time()
	var cap := (Engine.max_physics_steps_per_frame + 1.0) / Engine.physics_ticks_per_second
	assert_lt(after_stall, cap, "the engine caps a frame at about max_physics_steps_per_frame physics ticks")
	assert_lt(cap * 10.0, need, "ten times the cap is still shorter than the jump the crash needs")
	if OS.get_environment("F099_REPORT") != "":
		print("F099 | after a 1.5 s stall the engine reported a %.3f s frame (cap %.3f s: %d steps at %d ticks) | a frame of %.1f s would be needed to jump the crash" % [
			after_stall, cap, Engine.max_physics_steps_per_frame, Engine.physics_ticks_per_second, need])


func test_the_proposed_fix_always_plays_the_crash_once() -> void:
	var ref: Variant = _run("60")
	var length := Intro.film_length()
	var runs := 0
	for stall: float in [3.0, 8.0, 40.0]:
		var at := 0.0
		while at < length:
			var f: Variant = _run("60", 1, at, stall, true)
			runs += 1
			if f.crash_sounds != 1 or f.crashes_silent != 0 or f.handoffs != 1 or f.finishes != 1:
				fail_test("stall %.1f s at %.2f s: %d crash sounds, %d silent, %d hand-offs" % [stall, at, f.crash_sounds, f.crashes_silent, f.handoffs])
			if f.of_kind("shot") != ref.of_kind("shot") or f.of_kind("cue") != ref.of_kind("cue"):
				fail_test("stall %.1f s at %.2f s: order changed" % [stall, at])
			f.free()
			at += 0.25
	ref.free()
	assert_gt(runs, 1000)
