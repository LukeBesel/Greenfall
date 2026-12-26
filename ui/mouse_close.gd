class_name MouseClose
extends CanvasLayer
## A large Close or Skip button for "Play with the mouse only" (Settings.mouse_only), in the top right
## corner of whatever has no button of its own: a document, a vision, the old TV, the telescope, a
## film, a flight, Juno's tabs. Not there in any other mode. During play the mouse is captured, so the
## button also frees the pointer while it is up and gives it back to play afterwards.

const SIZE := Vector2(150, 60)
const TOP: float = 80.0  # under the letterbox and the key hints

var _text: String = ""
var _on_press: Callable
var _over_pause: bool = false
var _freed: bool = false  # the pointer was captured before this freed it


## `over_pause`: `to` stops the game itself. Everything else hides its button under the pause menu.
static func add(to: Node, text: String, on_press: Callable, over_pause: bool = false) -> MouseClose:
	var c := MouseClose.new()
	c._text = text
	c._on_press = on_press
	c._over_pause = over_pause
	to.add_child(c)
	return c


## A plain Close button among a screen's own controls, only there while the mouse plays alone: for a
## screen whose key line is all it has (the map, the solar system, the rocket's list).
static func inline(to: Node, text: String, on_press: Callable) -> void:
	var made: Array[Button] = []
	var row: WeakRef = weakref(to)  # a screen can go without ever having been in the tree
	var follow := func() -> void:
		var here := row.get_ref() as Node
		if here == null:
			return
		if Settings.mouse_only and made.is_empty():
			made.append(_plain(text, on_press))
			here.add_child(made[0])
		elif not Settings.mouse_only and not made.is_empty():
			(made.pop_back() as Button).queue_free()
	var enter := func() -> void:
		follow.call()
		if not Settings.changed.is_connected(follow):
			Settings.changed.connect(follow)
	enter.call()
	to.tree_entered.connect(enter)
	to.tree_exiting.connect(func() -> void:
		if Settings.changed.is_connected(follow):
			Settings.changed.disconnect(follow))


static func _plain(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(120, 38)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Inst.secondary(b)
	b.pressed.connect(on_press)
	return b


## With the mouse alone a right click leaves a view that looks round with it (no pointer to click with).
static func leaves(event: InputEvent) -> bool:
	var mb := event as InputEventMouseButton
	return Settings.mouse_only and mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT


## The press of a key a screen listens for, without the key. After this frame's events: the button is
## pressed in the middle of one. The Input singleton never sees it, so nothing stays down.
static func send(from: Node, action: String) -> void:
	var vp: Viewport = from.get_tree().root
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		vp.push_input.call_deferred(e)


func _ready() -> void:
	layer = 60  # over every film and screen, under a question (110) and the loading screen
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var b := Button.new()
	b.theme = UITheme.get_theme()
	b.text = _text
	b.focus_mode = Control.FOCUS_NONE  # a controller has its own button for it
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = SIZE
	b.add_theme_font_size_override("font_size", 20)
	Inst.primary(b)
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.offset_right = -24.0
	b.offset_top = TOP
	b.pressed.connect(_pressed)
	add_child(b)


## A right click does the same: the hints name it for "use", which closes these on a keyboard. Not over
## Juno's tabs (a bar over a page: there the right button is the page's own).
func _input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if visible and mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and not get_parent() is Container:
		get_viewport().set_input_as_handled()
		_pressed()


func _pressed() -> void:
	if _on_press.is_valid():
		_on_press.call()


## A hidden layer or panel does not hide a CanvasLayer inside it: asked here.
func _wanted() -> bool:
	if not Settings.mouse_only or (get_tree().paused and not _over_pause):
		return false
	var p: Node = get_parent()
	if p is CanvasLayer:
		return (p as CanvasLayer).visible
	if p is CanvasItem:
		return (p as CanvasItem).is_visible_in_tree()
	return true


func _process(_delta: float) -> void:
	var on: bool = _wanted()
	if visible != on:
		visible = on
	if on and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_freed = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not on and _freed and not get_tree().paused:
		_freed = false
		_give_back(get_tree())


func _exit_tree() -> void:
	if _freed:
		_freed = false
		_give_back(get_tree())


## Play has the keys again a moment later: the mouse looks again. Another screen is up: it keeps the
## pointer (a click in play captures the mouse anyway, scenes/slice_orbit.gd).
static func _give_back(tree: SceneTree) -> void:
	# The screen itself can already be leaving. Keep the two frame delay without a static coroutine.
	var pilots: Array[WeakRef] = []
	for n: Node in tree.get_nodes_in_group("patch"):
		pilots.append(weakref(n))
	if not pilots.is_empty():
		tree.process_frame.connect(func() -> void:
			tree.process_frame.connect(_recapture.bind(pilots), CONNECT_ONE_SHOT), CONNECT_ONE_SHOT)


static func _recapture(pilots: Array[WeakRef]) -> void:
	for pilot: WeakRef in pilots:
		var n := pilot.get_ref() as Node
		if not is_instance_valid(n) or not n.is_inside_tree() or n.is_queued_for_deletion() or not n.is_in_group("patch"):
			continue
		var keys := n.get("input") as PlayerInput
		if keys and keys.enabled:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
