extends GutTest
## [g8film] The ending of this release (story/verdance_ending.gd): the Cradle comes home to
## Verdance. Rules its table must keep.


func test_lines_are_in_order_and_never_overlap() -> void:
	var prev_end: float = 0.0
	for l: Array in VerdanceEnding.LINES:
		assert_gte(float(l[0]), prev_end, "a line starts after the one before it has gone: %s" % str(l[1]))
		prev_end = float(l[0]) + float(l[2])
	assert_lt(prev_end, VerdanceEnding.TITLE_AT + 1.0, "the last line is said before the title is up")


func test_lines_are_short_and_end_on_verdance() -> void:
	for l: Array in VerdanceEnding.LINES + [[0.0, VerdanceEnding.AFTER_TOAST, 0.0]]:
		var text: String = str(l[1])
		assert_lte(text.length(), 60 if text != VerdanceEnding.AFTER_TOAST else 90, "WREN: one line of 60 characters or fewer (docs/ART_DIRECTION.md): %s" % text)
		for word: String in ["Ochre", "Tidewell", "Rime", "Anvil", "continued", "update", "next planet", "next world"]:
			assert_false(text.contains(word), "the ending points nowhere else (%s): %s" % [word, text])
	assert_true(str(VerdanceEnding.LINES[-1][1]).contains("home"), "the last line brings Lumi home")


func test_shots_run_in_order_and_cover_the_film() -> void:
	assert_eq(float(VerdanceEnding.SHOTS[0][1]), 0.0, "the first shot starts the film")
	for i: int in range(1, VerdanceEnding.SHOTS.size()):
		assert_gt(float(VerdanceEnding.SHOTS[i][1]), float(VerdanceEnding.SHOTS[i - 1][1]) + 3.0, "no shot shorter than three seconds")
	assert_eq(VerdanceEnding.shot_at(0.0), 0)
	assert_eq(VerdanceEnding.shot_at(VerdanceEnding.TOTAL), VerdanceEnding.SHOTS.size() - 1)
	assert_lt(VerdanceEnding.FADE_AT + 1.8, VerdanceEnding.TITLE_AT + 1.4, "the title stands on black")
	assert_lt(VerdanceEnding.TITLE_AT + 3.0, VerdanceEnding.TOTAL, "the title is up long enough to read")


func test_the_ark_comes_down_once_and_comes_to_rest() -> void:
	var prev: float = -1.0
	for i: int in 91:
		var k: float = VerdanceEnding.descent_k(i * 0.5)
		assert_gte(k, prev, "the ark never goes back up (%.1f s)" % (i * 0.5))
		prev = k
	assert_eq(VerdanceEnding.descent_k(0.0), 0.0, "far away while WREN asks Lumi to look up")
	assert_eq(VerdanceEnding.descent_k(VerdanceEnding.DESCENT.y), 1.0, "at rest before her last line")
	assert_lt(VerdanceEnding.DESCENT.y, float(VerdanceEnding.LINES[-1][0]) + 0.01, "\"Welcome home\" is said with the ark at rest")


func test_seen_reads_the_save_flag() -> void:
	var had: Variant = GameState.flags.get(VerdanceEnding.FLAG, null)
	GameState.flags.erase(VerdanceEnding.FLAG)
	assert_false(VerdanceEnding.seen())
	GameState.flags[VerdanceEnding.FLAG] = true
	assert_true(VerdanceEnding.seen())
	if had == null:
		GameState.flags.erase(VerdanceEnding.FLAG)
	else:
		GameState.flags[VerdanceEnding.FLAG] = had


func test_it_holds_other_story_beats_off_and_never_starts_over_one() -> void:
	var w := Node.new()
	add_child_autofree(w)
	BloomFinale.playing = true
	assert_true(VerdanceEnding.other_story_busy(w), "busy while the ark finale's flag is up")
	assert_null(VerdanceEnding.play(w), "it does not start over another story scene")
	BloomFinale.playing = false
	assert_false(VerdanceEnding.other_story_busy(w))
	var cc := Node.new()
	cc.name = "CoreCharge"
	cc.set_script(load("res://tests/support/busy_stub.gd"))
	w.add_child(cc)
	assert_true(VerdanceEnding.other_story_busy(w), "busy while a memory scene plays")
