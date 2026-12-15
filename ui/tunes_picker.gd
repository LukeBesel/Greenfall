class_name TunesPicker
extends CanvasLayer
## [tunes] The radio: your found CDs, anywhere (N, or Pause > Radio), from the first CD on
## (Tunes.radio_open()). [v10snd] Owner: "player can play sun baked whenever they want". One simple
## list: a found song (plays on repeat), Random songs (they come by themselves, with quiet in
## between) or Stop. Shown as Glim's radio once Glim is built. A small card at the bottom right;
## the game pauses while it is open, like the other small panels.

const ACTION: String = "open_radio"

var world: Node
var is_open: bool = false
var _root: Control
var _list: VBoxContainer
var _title: Label
var _hint: Label


func _ready() -> void:
	name = "TunesPicker"
	layer = 32
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	# [machines] Painted steel, the radio's walnut in the header (docs/MACHINE_SCREENS.md).
	var pc: PanelContainer = MachineKit.panel(14)
	pc.anchor_left = 1.0
	pc.anchor_right = 1.0
	pc.anchor_top = 1.0
	pc.anchor_bottom = 1.0
	pc.offset_left = -364
	pc.offset_right = -24
	pc.offset_top = -470
	pc.offset_bottom = -96
	_root.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	var head: HBoxContainer = MachineKit.header(tr("RADIO"), tr("Pick what plays while you work."), "radio")
	vb.add_child(head)
	_title = head.find_children("*", "Label", true, false)[0] as Label
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.add_theme_stylebox_override("panel", MachineKit.fill(MachineKit.STEEL_DOWN, 3, 4))
	ExtrasCdList.style_scroll(sc)
	vb.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	sc.add_child(_list)
	_hint = MachineKit.text("", 13, MachineKit.MUTED, MachineKit.head_font())
	vb.add_child(_hint)
	_root.visible = false


func _input(event: InputEvent) -> void:
	if is_open and MachineKit.tab_closes(event):  # [machines3] Tab closes it, as it closes the workbench
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo():
		if is_open:
			close()
		elif Tunes.radio_open() and not get_tree().paused and not (world and world.has_method("any_modal_open") and world.any_modal_open()) \
				and not (world and world.has_method("any_screen_open") and world.any_screen_open()):  # not over the map or a paused screen
			open()
		else:
			return
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	if is_open or not Tunes.radio_open():
		return
	is_open = true
	_title.text = (tr("GLIM'S RADIO") if Tunes.glim_built() else tr("RADIO")).to_upper()
	# [g4pad] On a controller the radio has no key of its own (it is in the pause menu) and there is no Esc: "B  close".
	_hint.text = tr("{ui_cancel}  close").replace("{ui_cancel}", Settings.glyph("ui_cancel")) if Settings.last_input_pad else tr("%s / Esc  close") % Settings.glyph(ACTION)
	_fill()
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.ui_modal_changed.emit(true)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	get_tree().paused = false
	EventBus.ui_modal_changed.emit(false)
	if world and world.has_method("_on_modal_closed"):
		world._on_modal_closed()


func _fill() -> void:
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var mode: String = Radio.playing()
	var first: Button = _add(tr("Random songs"), mode == "" or mode == Tunes.SHUFFLE, "")
	_add(tr("Stop the music"), mode == Tunes.OFF, Tunes.OFF)
	var focus: Button = first
	for id: String in Tunes.found():
		var b: Button = _add(tr(Tunes.title(id)), mode == id, id)  # [v10snd] the title alone: "title · artist" was cut off
		if mode == id:
			focus = b
	for id: String in Tunes.held():
		var sb: Button = _add(tr("Play once: %s (scratched)") % tr(Tunes.title(id)), false, "")
		sb.remove_meta("pick")
		for c: Dictionary in sb.pressed.get_connections():
			sb.pressed.disconnect(c["callable"])
		sb.pressed.connect(func() -> void:
			Audio.play("click", 1.0, -6.0)
			Tunes.play_scratched(id)
			close())
	focus.call_deferred("grab_focus")


## The row of a pick ("" Random songs, Tunes.OFF Stop, or a song id); null when it is not listed.
func row(id: String) -> Button:
	for c: Node in _list.get_children():
		if c is Button and c.has_meta("pick") and str(c.get_meta("pick")) == id:
			return c
	return null


func _add(text: String, on: bool, id: String) -> Button:
	var b := Button.new()
	b.set_meta("pick", id)
	b.text = ("▶  " if on else "") + text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.custom_minimum_size = Vector2(0, 36)
	# [machines] Plain rows; the one playing now is the cream label with dark ink.
	var st: Array[StyleBoxFlat] = MachineKit.row_styles()
	b.add_theme_stylebox_override("normal", st[2] if on else st[0])
	b.add_theme_stylebox_override("hover", st[2] if on else st[1])
	b.add_theme_stylebox_override("pressed", st[2])
	b.add_theme_stylebox_override("focus", MachineKit.fill(Color(0, 0, 0, 0), 3, 8, Color(MachineKit.CREAM, 0.7)))
	b.add_theme_font_override("font", MachineKit.head_font() if on else MachineKit.body_font())
	b.add_theme_font_size_override("font_size", 16)
	var fc: Color = MachineKit.INK if on else MachineKit.CREAM
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, fc)
	b.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -6.0)
		Radio.play(id)
		if id != "" and id != Tunes.SHUFFLE and id != Tunes.OFF:
			EventBus.toast.emit(tr("Now playing: %s by %s") % [tr(Tunes.title(id)), tr(Tunes.artist_name(id))], "low")
		close())
	_list.add_child(b)
	return b
