extends GutTest
## A paper (DocumentView) stays on the screen with its Close button, however long it is: Engine Nine's book
## ran off the bottom on 1280 x 720, in English already.

const Nine := preload("res://planet/planets/anvil/nine_words.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(853, 480), Vector2i(1920, 1080)]  # 853 x 480: UI scale 1.5 on 720 lines

var _was: String


func before_all() -> void:
	_was = TranslationServer.get_locale()


func after_each() -> void:
	TranslationServer.set_locale(_was)
	get_tree().paused = false


func _open(size: Vector2i, body: String) -> DocumentView:
	var vp := SubViewport.new()
	vp.size = size
	add_child_autofree(vp)
	var d := DocumentView.new()
	vp.add_child(d)
	await get_tree().process_frame
	d.show_doc({"kind": "log", "header": "E N G I N E   N I N E", "title": "The driver's book", "body": body})
	get_tree().paused = false
	for k: int in 3:
		await get_tree().process_frame
	return d


func _shut(d: DocumentView) -> void:
	d.close_doc()
	d.get_parent().queue_free()
	await get_tree().process_frame


func test_the_longest_paper_stays_on_the_screen_in_every_language() -> void:
	for loc: String in ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(loc)
		for size: Vector2i in SIZES:
			var d: DocumentView = await _open(size, str(Nine.letters()["book"]["body"]))
			var what: String = "%s %s" % [loc, size]
			var paper: Rect2 = d._paper.get_global_rect()
			assert_true(Rect2(Vector2.ZERO, size).encloses(paper), "%s: %s" % [what, paper])
			assert_true(paper.encloses(d._close.get_global_rect()), what)
			# All of the text can be read: it fits, or the page scrolls down to its end.
			var bar: VScrollBar = d._page.get_v_scroll_bar()
			assert_true(d._body.size.y <= d._page.size.y + 1.0 or bar.max_value - bar.page > 0.0, what)
			if size.y == 1080:
				assert_lte(d._body.size.y, d._page.size.y + 1.0, "%s: nothing to scroll on a big screen" % what)
			await _shut(d)


func test_a_short_note_looks_as_before() -> void:
	var d: DocumentView = await _open(Vector2i(1280, 720), "Back in five minutes.")
	assert_eq(d._body.custom_minimum_size.x, 480.0)
	assert_eq(d._body.get_theme_font_size("font_size"), 17)
	assert_almost_eq(d._page.size.y, d._body.size.y, 8.0, "the paper is no taller than its text")
	assert_lte(d._body.size.y, d._page.size.y + 0.5, "nothing to scroll")
	await _shut(d)


func test_the_down_key_reads_on() -> void:
	var d: DocumentView = await _open(Vector2i(853, 480), "A line.\n".repeat(60))
	assert_eq(d._page.scroll_vertical, 0)
	Input.action_press("ui_down")
	for k: int in 20:
		d._process(0.05)
		await get_tree().process_frame
	Input.action_release("ui_down")
	assert_gt(d._page.scroll_vertical, 100)
	await _shut(d)
