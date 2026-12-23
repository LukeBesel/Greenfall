extends GutTest
## The reading log (tools/read_log.gd): every text a player can see, once each time it comes up.

const Log := preload("res://tools/read_log.gd")


func test_it_reads_what_shows_and_nothing_else() -> void:
	var box: VBoxContainer = add_child_autofree(VBoxContainer.new())
	for t: String in ["seen", "hidden", "faded", "typed"]:
		var l := Label.new()
		l.text = t
		l.visible = t != "hidden"
		l.modulate.a = 0.1 if t == "faded" else 1.0
		l.visible_characters = 2 if t == "typed" else -1
		box.add_child(l)
	var rich := RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.text = "[b]Press[/b] E"
	box.add_child(rich)
	var out: PackedStringArray = []
	Log.read(box, 1.0, out)
	assert_eq(Array(out), ["seen", "ty", "Press E"])
	out.clear()
	box.modulate.a = 0.1
	Log.read(box, 1.0, out)
	assert_eq(out.size(), 0, "a parent that has faded out takes its texts with it")


func test_counting_numbers_are_one_text() -> void:
	assert_eq(Log.numberless("cubes 7 / 35"), Log.numberless("cubes 1.25 / 80"))
	assert_ne(Log.numberless("cubes 7"), Log.numberless("parts 7"))
