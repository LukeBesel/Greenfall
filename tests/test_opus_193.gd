extends GutTest
## O193: ducking recovery after nested radio, WREN, ending and pause interruptions. Real time, real
## production calls (Audio autoload, a TunesDirector on the Songs bus, a Subtitles bar under a
## pausable node, the pause menu's own two calls). The bench: systems/opus/o193/duck_bench.gd;
## the full matrix: tools/opus/o193/run_matrix.gd. Report: docs/opus/O193.md.
##
## Invariants asserted on the base: every order ends with Music / Songs / Ambience back at the
## un-ducked baseline, nothing louder than baseline, the radio where the last radio call left it and
## not left stream-paused, no world sound left held. Measured and asserted only once the proposed
## fix is in (Audio.end_duck exists): a cut WREN line releases the music at once, and a line that
## waits under Subtitles.hush() is covered again when it resumes.

const BENCH := "res://systems/opus/o193/duck_bench.gd"
const RELEASE_S: float = 0.9  # data/sound.json duck.release_s
const SLACK_S: float = 0.35  # frame and event-loop slack in a headless real-time run

var _b: Node


func before_all() -> void:
	_b = load(BENCH).new()
	add_child(_b)
	_b.setup()
	await wait_frames(20)


func after_all() -> void:
	_b.teardown()
	_b.queue_free()
	await wait_frames(2)


func _fixed() -> bool:
	return Audio.has_method("end_duck")


func _ok(r: Dictionary) -> void:
	assert_eq(str(r["ok"]), "ok", "%s: %s" % [r["events"], r["ok"]])
	assert_almost_eq(float(r["final_dev_db"]), 0.0, 0.1, "%s: buses back at baseline" % r["events"])
	assert_lt(float(r["max_over_db"]), 0.1, "%s: never louder than baseline" % r["events"])


func test_baseline_is_the_undecked_mix() -> void:
	assert_eq(Audio.get_duck(), 0.0)
	for k: String in _b.BUSES:
		assert_true(_b.base.has(k), "bus %s present" % k)
		assert_gt(float(_b.base[k]), -40.0, "bus %s audible at baseline" % k)


func test_plain_wren_line_ducks_then_recovers_within_release() -> void:
	# A line that runs to its end: duck while it is up, back to baseline release_s after.
	var r: Dictionary = await _b.run(["W+"], 0.4, 6.0)
	_ok(r)
	assert_lt(float(r["under_duck_s"]), 0.05, "never un-ducked while the line is on screen (one frame of slack)")
	assert_lt(float(r["recovery_s"]), 3.1 + RELEASE_S + SLACK_S, "line (2.5 s + 2 fades) then the release")


func test_pause_during_wren_line_keeps_the_rest_covered() -> void:
	var r: Dictionary = await _b.run(["W+", "P+", "P-"], 0.6, 6.0)
	_ok(r)
	assert_lt(float(r["under_duck_s"]), 0.1, "after the pause menu the rest of the line is ducked again")


func test_ending_during_radio_gives_the_radio_back() -> void:
	var r: Dictionary = await _b.run(["R+", "E+", "E-"], 0.8, 6.0)
	_ok(r)
	assert_true(bool(r["radio_on"]), "the chosen CD comes back after the ending mood ends")
	assert_lt(float(r["song_over_db"]), 0.1, "the song never above its own level")


func test_nested_all_four_and_reverse() -> void:
	for ev: Array in [["R+", "E+", "W+", "P+", "P-", "W-", "E-", "R-"], ["P+", "W+", "E+", "R+", "P-", "R-", "E-", "W-"]]:
		var r: Dictionary = await _b.run(ev, 0.4, 7.0)
		_ok(r)


func test_stop_before_start_and_double_stop() -> void:
	for ev: Array in [["W-", "W+", "W-"], ["R-", "R+", "R-", "R-"], ["E-", "E+", "E-", "E-"], ["P-", "P+", "P-", "P-"]]:
		var r: Dictionary = await _b.run(ev, 0.3, 6.0)
		_ok(r)


func test_cut_wren_line_releases_the_music() -> void:
	# Subtitles.clear() / show_now() drop the line; on the base its duck keeps the music 7 dB down
	# for the rest of the old reading time (measured 2.7 s orphaned, 3.6 s recovery).
	var r: Dictionary = await _b.run(["W+", "W-"], 0.4, 6.0)
	_ok(r)
	gut.p("O193 cut line: orphan duck %.2f s, recovery %.2f s (fix present: %s)" % [r["orphan_duck_s"], r["recovery_s"], _fixed()])
	if not _fixed():
		assert_gt(float(r["orphan_duck_s"]), 1.5, "base: the cut line's duck outlives it (O193 finding)")
		return
	assert_lt(float(r["orphan_duck_s"]), 0.1, "no duck without a line")
	assert_lt(float(r["recovery_s"]), RELEASE_S + SLACK_S, "only the release after the cut")


func test_hushed_line_is_covered_when_it_resumes() -> void:
	# Subtitles.hush(): the line waits 1.5 s and plays on; the duck's own clock did not wait.
	var r: Dictionary = await _b.run(["W+", "H"], 0.4, 7.0)
	_ok(r)
	gut.p("O193 hushed line: un-ducked speech %.2f s (fix present: %s)" % [r["under_duck_s"], _fixed()])
	if not _fixed():
		assert_gt(float(r["under_duck_s"]), 0.8, "base: the resumed line plays over full music (O193 finding)")
		return
	assert_lt(float(r["under_duck_s"]), 0.1, "the resumed line is ducked again")
