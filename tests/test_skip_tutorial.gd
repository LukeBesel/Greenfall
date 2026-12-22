extends GutTest
## The pause menu can skip the opening checklist, and offers it only while the checklist runs.

class World extends Node:
	var tutorial: Tutorial


func test_skip_ends_the_checklist_and_the_button_goes() -> void:
	var w := World.new()
	add_child_autofree(w)
	w.tutorial = Tutorial.new()
	w.add_child(w.tutorial)
	w.tutorial.set_process(false)
	w.tutorial.step = 0
	var menu := PauseMenu.new()
	w.add_child(menu)
	menu.open_menu()
	var b := menu.find_child("SkipTutorialBtn", true, false) as Button
	assert_true(b.visible)
	b.pressed.emit()
	assert_true(w.tutorial.done())
	assert_false(get_tree().paused, "back in play")
	menu.open_menu()
	assert_false(b.visible)
	menu.close_menu()
