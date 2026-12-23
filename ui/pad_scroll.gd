class_name PadScroll
extends Node
## The right stick scrolls a page of text: the d-pad only moves between buttons, so a list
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
		scroll(Input.get_joy_axis(Settings.last_pad_device, JOY_AXIS_RIGHT_Y), delta)


func scroll(push: float, delta: float) -> void:
	if absf(push) < DEAD:
		return
	_owed += push * SPEED * delta
	var whole := int(_owed)  # the bar moves in whole pixels
	(get_parent() as ScrollContainer).scroll_vertical += whole
	_owed -= whole
