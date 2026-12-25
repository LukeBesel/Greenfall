class_name PadScroll
extends Node
## The look stick scrolls a page of text: the d-pad only moves between buttons, so a list
## without one (or with none near its end) could not be read to the end on a controller.

const SPEED: float = 900.0  ## px a second, stick held all the way
const DEAD: float = 0.2

var _owed: float = 0.0


static func on(sc: ScrollContainer) -> void:
	sc.set_meta("pad_scroll", true)
	sc.add_child(PadScroll.new(), false, Node.INTERNAL_MODE_BACK)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var sc := get_parent() as ScrollContainer
	if Settings.last_input_pad and sc.is_visible_in_tree():
		# The look controls, not the right stick itself: with "Swap sticks" that one walks the rows.
		scroll(Input.get_action_raw_strength("look_down") - Input.get_action_raw_strength("look_up"), delta)


func scroll(push: float, delta: float) -> void:
	if absf(push) < DEAD:
		return
	_owed += push * SPEED * delta
	var whole := int(_owed)  # the bar moves in whole pixels
	(get_parent() as ScrollContainer).scroll_vertical += whole
	_owed -= whole
