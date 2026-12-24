extends GutTest
## "Subtitles stay" (Settings.subtitle_hold): every line stays longer, and the films wait for it.

const HOLDS: Array[float] = [1.5, 2.0]

var _hold: float
var _on: bool


func before_each() -> void:
	_hold = Settings.subtitle_hold
	_on = Settings.subtitles_enabled
	Settings.subtitles_enabled = true


func after_each() -> void:
	Settings.subtitle_hold = _hold
	Settings.subtitles_enabled = _on


func test_a_line_stays_as_long_as_asked() -> void:
	for k: float in HOLDS:
		Settings.subtitle_hold = k
		var bar: Subtitles = add_child_autofree(Subtitles.new())
		bar.set_process(false)
		bar.queue_line("The bridge is open.", "wren")
		assert_almost_eq(bar._hold, Subtitles.duration_for("The bridge is open.") * k, 0.001)
		assert_almost_eq(Subtitles.duration_for("The bridge is open.", k), Subtitles.duration_for("The bridge is open.") * k, 0.001)


func test_unseen_lines_do_not_slow_the_game() -> void:
	Settings.subtitle_hold = 2.0
	Settings.subtitles_enabled = false
	assert_eq(Subtitles.hold_now(), 1.0)


func test_films_are_as_they_were_by_default() -> void:
	Settings.subtitle_hold = 1.0
	assert_eq(Subtitles.film_slot("A line that would need longer than this to be read in peace.", 1.0), 1.0)
	assert_eq(VerdanceEnding.pace_for(VerdanceEnding.LINES, VerdanceEnding.FADE_AT, 1.0), 1.0)


func test_no_line_of_the_ending_runs_into_the_next() -> void:
	for at_yard: bool in [true, false]:
		var cut: Dictionary = VerdanceEnding.onward_cut(at_yard)
		_check(cut["lines"], float(cut["total"]) - 1.9)
	_check(VerdanceEnding.LINES, VerdanceEnding.FADE_AT)


func _check(lines: Array[Array], end: float) -> void:
	for k: float in HOLDS:
		var pace: float = VerdanceEnding.pace_for(lines, end, k)
		assert_between(pace, 1.0, k + 0.001)
		for i: int in lines.size():
			var until: float = float(lines[i + 1][0]) if i + 1 < lines.size() else end
			var room: float = (until - float(lines[i][0])) * pace
			assert_gte(room + 0.001, Subtitles.total_time(tr(str(lines[i][1])), k), str(lines[i][1]))


func test_the_homecoming_gives_each_line_its_time() -> void:
	for k: float in HOLDS:
		Settings.subtitle_hold = k
		for lines: Array in Homecoming.film_lines(true) + Homecoming.film_lines(false):
			var at: Array[float] = Homecoming.line_times(lines)
			for i: int in lines.size():
				assert_gte(at[i + 1] - at[i] + 0.001, Subtitles.total_time(Homecoming._spoken(lines[i]), k), str(lines[i][0]))


func test_the_opening_stretches_itself() -> void:
	Settings.subtitle_hold = 1.0
	var plain: float = Intro.film_length()
	Settings.subtitle_hold = 2.0
	assert_gt(Intro.film_length(), plain)
