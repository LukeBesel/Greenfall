extends GutTest
## The page beside the Codex list holds a picture whose height follows its width. A scroll bar that comes makes
## the page narrower, so the picture lower, so everything fits, so the bar goes again: without room kept for the
## bar this went on for ever inside one frame, and the game stood still (16:9, a picture and four lines of text).

const MANY: int = 60

var _sorts: int = 0


func test_no_length_of_text_makes_the_scroll_bar_come_and_go() -> void:
	var worst: int = 0
	for more: int in range(0, 60, 3):
		var body := VBoxContainer.new()
		body.size = Vector2(1000, 520)
		add_child(body)
		var panes: Array = CodexScreen.split(body)
		(body.get_child(0) as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
		var page: VBoxContainer = panes[1]
		var scroll: ScrollContainer = page.get_parent()
		_sorts = 0
		page.sort_children.connect(func() -> void:
			_sorts += 1
			if _sorts == MANY:  # let go of it, or the test itself would stand still
				scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS)
		page.add_child(CodexScreen.art_view("animals:fox", true, GradientTexture2D.new()))
		var text := ColorRect.new()  # as high as the words under the picture
		page.add_child(text)
		await wait_process_frames(2)
		text.custom_minimum_size.y = maxf(scroll.size.y - (page.get_child(0) as Control).size.y - 8.0 - 30.0 + more, 1.0)
		_sorts = 0
		await wait_process_frames(3)
		worst = maxi(worst, _sorts)
		body.queue_free()
	assert_lt(worst, MANY, "the page settles, whatever is written on it")
