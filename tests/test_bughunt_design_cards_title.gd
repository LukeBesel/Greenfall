extends GutTest
## Buying the Locker can unlock several designs at once, a card of 6 seconds each. After Quit the
## cards still waiting played on over the title and in the next profile's game.

const MM := preload("res://ui/main_menu.gd")

var _args: Dictionary
var _enabled: bool
var _mouse: int


func before_each() -> void:
	_args = DevHooks.args
	_enabled = SaveManager.enabled
	_mouse = Input.mouse_mode
	DevHooks.args = {}
	DesignToast.clear()


func after_each() -> void:
	DesignToast.clear()
	DevHooks.args = _args
	SaveManager.enabled = _enabled
	Input.mouse_mode = _mouse as Input.MouseMode


func _cards() -> int:
	return get_tree().root.get_children().filter(func(n: Node) -> bool: return n is DesignToast and not n.is_queued_for_deletion()).size()


func test_the_title_drops_the_design_cards_of_the_game_that_was_left() -> void:
	Designs.pending_toasts.assign(["bolt", "sprout", "pixel"])
	DesignToast.show_next()
	await wait_process_frames(3)
	assert_eq(_cards(), 1, "the first card is up")
	assert_eq(Designs.pending_toasts.size(), 2, "and two wait")
	var title: Node = MM.new()
	add_child(title)
	title.queue_free()
	await wait_process_frames(3)
	assert_eq(_cards(), 0, "no card over the title")
	assert_true(Designs.pending_toasts.is_empty(), "and none waits for the next game")
	Designs.pending_toasts.assign(["nova"])
	DesignToast.show_next()
	await wait_process_frames(3)
	assert_eq(_cards(), 1, "the next game shows its own")
