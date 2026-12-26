extends GutTest
## Names on speech bubbles (Settings.bubble_names, ui/thought_bubble.gd).

var _was: bool


func before_each() -> void:
	_was = Settings.bubble_names


func after_each() -> void:
	Settings.bubble_names = _was


func _bubble(who: String, names: bool) -> ThoughtBubble:
	Settings.bubble_names = names
	var b := ThoughtBubble.new()
	add_child_autofree(b)
	var at: Node3D = add_child_autofree(Node3D.new())
	b.show_line("One more bale.", who, at)
	return b


func test_no_name_unless_asked_for() -> void:
	assert_false(Access.FIELDS["bubble_names"][2])
	assert_false(_bubble("lumi", false)._name.visible)


func test_each_bubble_says_whose_it_is() -> void:
	for who: String in ["lumi", "juno"]:
		var b := _bubble(who, true)
		assert_true(b._name.visible)
		assert_eq(b._name.text, ThoughtBubble.name_of(who))
		assert_eq(b._name.get_theme_font_size("font_size"), Subtitles.font_sizes()[0])
		assert_eq(b.text(), "One more bale.", "the line itself is as it was")
	assert_ne(ThoughtBubble.name_of("lumi"), ThoughtBubble.name_of("juno"))


func test_the_name_stands_over_the_line_inside_the_bubble() -> void:
	var plain := _bubble("juno", false).rect().size
	var b := _bubble("juno", true)
	assert_almost_eq(b.rect().size.y, plain.y + b._name.size.y, 1.0)
	assert_gte(b._label.position.y, b._name.position.y + b._name.size.y - 0.5)
	assert_gte(b.rect().size.x, b._name.size.x + ThoughtBubble.Glass.PAD.x * 2.0 - 0.5)
