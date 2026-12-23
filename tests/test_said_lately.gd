extends GutTest
## "Said lately" (ui/said_lately.gd): the last spoken lines in full, on a page of the Codex.

var _kept: Array[Dictionary]


func before_each() -> void:
	_kept = SaidLately.lines.duplicate()
	SaidLately.lines.clear()


func after_each() -> void:
	SaidLately.lines.assign(_kept)


func _bar() -> Subtitles:
	var bar: Subtitles = add_child_autofree(Subtitles.new())
	bar.set_process(false)
	return bar


func test_a_long_line_is_kept_whole_and_clean() -> void:
	var bar := _bar()
	var long := "Every window from the pier to the hill is glowing again. ".repeat(3).strip_edges()
	bar.queue_line(long, "wren")
	bar.queue_line("I will [glitch]find you[/glitch].", "glim")
	assert_eq(SaidLately.lines, [{"who": "wren", "text": long}, {"who": "glim", "text": "I will find you."}] as Array[Dictionary])


func test_notices_are_not_speech_and_repeats_count_once() -> void:
	var bar := _bar()
	bar.queue_toast("Bale sold.", "info")
	bar.queue_line("Look up, Lumi.", "wren")
	bar.queue_line("Look up, Lumi.", "wren")
	assert_eq(SaidLately.lines.size(), 1)


func test_lines_dropped_unseen_are_not_listed() -> void:
	var bar := _bar()
	for i: int in 14:
		bar.queue_line("Line number %d." % i, "wren")
	var waiting: int = bar._queue.size() + (0 if bar._cur.is_empty() else 1)
	assert_lt(waiting, 14)
	assert_eq(SaidLately.lines.size(), waiting)
	bar.queue_line("Cross the bridge.", "glim", "bridge")
	bar.dismiss_guide("bridge")
	assert_false(SaidLately.lines.any(func(l: Dictionary) -> bool: return l["text"] == "Cross the bridge."))


func test_only_the_last_fifty() -> void:
	for i: int in 60:
		SaidLately.add("Line %d" % i, "")
	assert_eq(SaidLately.lines.size(), SaidLately.KEEP)
	assert_eq(SaidLately.lines[-1]["text"], "Line 59")


func test_the_page_lists_the_newest_first_and_every_row_takes_the_focus() -> void:
	SaidLately.add("Good morning.", "lumi")
	SaidLately.add("There is green down there now.", "wren")
	var book := CodexScreen.new()
	add_child_autofree(book)
	await wait_process_frames(1)
	book.open_screen("said")
	await wait_process_frames(2)
	var sc := (book.get("_body") as Control).get_child(0) as ScrollContainer
	assert_true(sc.follow_focus)
	var rows := sc.get_child(0).get_children()
	assert_eq(rows.size(), 2)
	for row: Control in rows:
		assert_eq(row.focus_mode, Control.FOCUS_ALL)
	assert_true((rows[0] as Control).accessibility_name.contains("green"), "newest first")
	assert_true((rows[1] as Control).accessibility_name.contains(SaidLately.name_of("lumi")))
	book.close_screen()


func test_an_empty_page_says_so() -> void:
	var body: Control = add_child_autofree(MarginContainer.new())
	assert_null(SaidLately.build(body))
