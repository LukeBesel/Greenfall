extends GutTest
## Juno's upgrades with a controller or the keyboard.

var _saved: Dictionary
var _dev: bool


func before_each() -> void:
	_saved = GameState.to_dict()
	_dev = Glim.dev_all
	GameState.new_game()
	Glim.dev_all = false
	Glim.set_found()
	GameState.currencies = {"cubes": BigNum.from_float(150.0), "parts": BigNum.zero()}


func after_each() -> void:
	get_tree().paused = false
	GameState.from_dict(_saved)
	Glim.dev_all = _dev


func test_a_purchase_keeps_the_focus_on_its_own_row() -> void:
	var panel := GlimPanel.new()
	add_child_autofree(panel)
	panel.open_panel()
	await wait_process_frames(3)
	var focus := get_viewport().gui_get_focus_owner()
	assert_eq(focus.name if focus else &"", &"Buy_light", "opens on the first row that can be paid")
	# The scanner costs 90 of the 150, and the 60 left would pay for the lantern above it.
	var scanner := panel._tracks.find_child("Buy_scan", true, false) as Button
	scanner.grab_focus()
	scanner.pressed.emit()
	await wait_process_frames(3)
	assert_eq(Glim.tier("scan"), 1)
	focus = get_viewport().gui_get_focus_owner()
	assert_eq(focus.name if focus else &"", &"Buy_scan", "a second press must not buy the lantern")
	assert_false((panel._tracks.find_child("Buy_light", true, false) as Button).disabled)
	panel.close_panel()
