class_name LetterGrid
extends CanvasLayer
## Letters to pick with a controller (or the mouse) for a text box: a name, a robot's name, the
## letter on Juno's hat. A on the box opens it when a controller is in use; with a keyboard the box
## is typed into as always. Typing works here too.
##   LetterGrid.attach(line_edit)

const COLUMNS: int = 10
const LAYER: int = 111  # over ChoiceBox, under the loading screen
const LETTERS: String = "abcdefghijklmnopqrstuvwxyz"
const SIGNS: String = "0123456789-'.!"
## The letters a language has besides those of English.
const MORE: Dictionary = {"de": "äöüß", "fr": "àâçéèêëîïôùûü", "es": "áéíñóúü", "pt": "áâãàçéêíóôõú"}
const PASS: Array[String] = ["ui_accept", "ui_left", "ui_right", "ui_up", "ui_down"]

var _edit: LineEdit
var _submit: Callable
var _value: String = ""
var _upper: bool = true
var _shown: Label
var _count: Label
var _letters: Array[Button] = []
var _done: Button


## `submit` (optional) is called with the text once Done is pressed, as if Enter had been.
static func attach(edit: LineEdit, submit: Callable = Callable()) -> void:
	edit.gui_input.connect(func(event: InputEvent) -> void:
		if Settings.is_pad_event(event) and Settings.just_pressed(event, "ui_accept"):
			edit.accept_event()
			open_for(edit, submit))
	edit.focus_entered.connect(func() -> void:
		edit.tooltip_text = edit.tr("Press %s to pick letters.") % Settings.glyph("ui_accept") if Settings.last_input_pad else "")


static func open_for(edit: LineEdit, submit: Callable = Callable()) -> LetterGrid:
	var grid := LetterGrid.new()
	grid._edit = edit
	grid._submit = submit
	grid._value = edit.text
	edit.tree_exiting.connect(grid.queue_free)
	edit.get_tree().root.add_child(grid)
	return grid


func _ready() -> void:
	name = "LetterGrid"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", SettingsPanel.glass())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_shown = UITheme.label("", 24, Color.WHITE)
	_shown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_shown)
	_count = UITheme.label("", 14, UITheme.MUTED)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_count)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	var extra: String = MORE.get(TranslationServer.get_locale().left(2), "")
	for letter: String in LETTERS + extra + SIGNS:
		var b := Button.new()
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size = Vector2(46, 42)
		b.set_meta("letter", letter)
		b.pressed.connect(func() -> void: type(b.text))
		grid.add_child(b)
		_letters.append(b)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	column.add_child(foot)
	_button(foot, tr("Aa"), _flip)
	_button(foot, tr("Space"), func() -> void: type(" "))
	_button(foot, tr("Erase"), erase)
	_button(foot, tr("Cancel"), close)
	_done = _button(foot, tr("Done"), confirm)
	UITheme.orange_button(_done)
	_done.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), Color.WHITE, 2, 5, 8))
	_upper = _value == "" or _room() == 1
	_refresh()
	_letters[0].grab_focus.call_deferred()


func _button(row: HBoxContainer, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(96, 42)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	row.add_child(b)
	return b


func _room() -> int:
	return _edit.max_length if _edit.max_length > 0 else ProfileSlots.NAME_MAX


## One letter more. In a box for a single letter it replaces the one that is there.
func type(letter: String) -> void:
	if _room() == 1:
		_value = letter
	elif _value.length() < _room():
		_value += letter
	else:
		Audio.play("buzz", 1.2, -10.0)
		return
	Audio.play("click", 1.2, -10.0)
	_upper = letter == " " or _room() == 1  # a name starts with a capital
	_refresh()


func erase() -> void:
	_value = _value.left(-1)
	_upper = _value == ""
	Audio.play("click", 0.9, -10.0)
	_refresh()


func _flip() -> void:
	_upper = not _upper
	_refresh()


func _refresh() -> void:
	_shown.text = _value + "_"
	_count.text = "%d / %d" % [_value.length(), _room()]
	for b: Button in _letters:
		var letter: String = b.get_meta("letter")
		b.text = letter.to_upper() if _upper and letter != "ß" else letter


func confirm() -> void:
	if is_instance_valid(_edit):
		_edit.text = _value
		_edit.text_changed.emit(_value)
	var submit := _submit
	var text: String = _edit.text if is_instance_valid(_edit) else _value
	close()
	if submit.is_valid():
		submit.call(text)


func close() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(_edit) and _edit.is_visible_in_tree():
		_edit.grab_focus()
	queue_free()


## Nothing but the steps between the letters reaches the screen behind.
func _input(event: InputEvent) -> void:
	if is_queued_for_deletion() or event is InputEventMouse:
		return
	var key := event as InputEventKey
	if key and key.pressed and key.physical_keycode == KEY_BACKSPACE:
		erase()
	elif key and key.pressed and key.unicode >= 32:  # the space bar too: it pressed the letter in focus
		type(String.chr(key.unicode))
	elif Settings.just_pressed(event, "ui_cancel"):
		close()
	elif PASS.any(func(action: String) -> bool: return event.is_action(action)) or _is_stick(event):
		return
	get_viewport().set_input_as_handled()


## The menus have to see a stick come back. Not the triggers: they turned Juno's pages underneath.
static func _is_stick(event: InputEvent) -> bool:
	var m := event as InputEventJoypadMotion
	return m != null and m.axis not in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
