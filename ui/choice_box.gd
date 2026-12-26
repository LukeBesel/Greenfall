class_name ChoiceBox
extends CanvasLayer
## A short question over whatever is on screen (a film, the pause menu, the title), with a few
## buttons. It answers once with `chosen` and frees itself. Esc / B / Pause picks the first button, so that
## one is always the safe answer. No key or stick reaches the screen behind it, and with `hold` the
## game stands still too; what was paused before stays paused after.

signal chosen(index: int)

var buttons: Array[Button] = []
var _hold: bool = false
var _was_paused: bool = false
var _was_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _was_focus: Control
var _done: bool = false


## `options`: the button texts, the safe one first.
static func ask(title: String, text: String, options: Array[String], hold: bool) -> ChoiceBox:
	var box := ChoiceBox.new()
	box._hold = hold
	box._build(title, text, options)
	(Engine.get_main_loop() as SceneTree).root.add_child(box)
	return box


func _build(title: String, text: String, options: Array[String]) -> void:
	layer = 110  # over every film and screen, under the loading screen
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.04, 0.07, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", SettingsPanel.glass())
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(440, 0)
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	if title != "":
		col.add_child(heading(title))
	var words := Inst.text(text, 17)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(words)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	col.add_child(gap)
	for i: int in options.size():
		var b := Button.new()
		b.text = options[i]
		b.custom_minimum_size = Vector2(0, 46)
		b.add_theme_font_size_override("font_size", 17)
		Inst.secondary(b)
		b.pressed.connect(answer.bind(i))
		col.add_child(b)
		buttons.append(b)


## What a question box asks, in the words of the button that opened it (also ui/profile_picker.gd).
static func heading(words: String) -> Label:
	var l := Inst.text(words, 22, UITheme.CREAM, Inst.strong())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _ready() -> void:
	_was_focus = get_viewport().gui_get_focus_owner()
	_was_mouse = Input.mouse_mode
	_was_paused = get_tree().paused
	if _hold:
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i: int in buttons.size():
		var b: Button = buttons[i]
		var up: NodePath = b.get_path_to(buttons[wrapi(i - 1, 0, buttons.size())])
		var down: NodePath = b.get_path_to(buttons[wrapi(i + 1, 0, buttons.size())])
		b.focus_neighbor_top = up
		b.focus_neighbor_left = up
		b.focus_previous = up
		b.focus_neighbor_bottom = down
		b.focus_neighbor_right = down
		b.focus_next = down
	buttons[0].grab_focus()


func _process(_delta: float) -> void:
	if not _done and not get_viewport().gui_get_focus_owner() in buttons:
		buttons[0].grab_focus()  # a screen behind took the focus while it opened


func _input(event: InputEvent) -> void:
	# Pause as well: on Start, or on a key of the player's own, it did nothing while the question stood there.
	if Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause"):
		get_viewport().set_input_as_handled()
		answer(0)


## Whatever the buttons did not use stops here.
func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func answer(i: int) -> void:
	if _done:
		return
	_done = true
	Audio.play("click", 1.0, -6.0)
	if _hold:
		get_tree().paused = _was_paused
	InputGuard.give_back(_was_mouse)
	if is_instance_valid(_was_focus) and _was_focus.is_visible_in_tree():
		_was_focus.grab_focus()
	chosen.emit(i)
	queue_free()
