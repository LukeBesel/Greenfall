class_name PhotoPanel
extends Control
## [photo] Photo mode side panel: a slim, collapsible column of sections (Camera, Lens, Look,
## World, Lumi, Frame) in the UITheme style. Every row is one focus stop, so the D-pad / stick
## walks the column; left/right changes the focused value. Values live on the owner (PhotoMode):
## the panel reads them with get_value(key) and writes them with set_value(key, value).

signal capture_pressed
signal close_pressed
signal collapsed_changed(collapsed: bool)

const W: float = 360.0
const ROW_H: float = 34.0
const CTL_W: float = 184.0

var owner_mode: Node  # PhotoMode: get_value(key) / set_value(key, v)
var collapsed: bool = false
var _panel: PanelContainer
var _tab: PanelContainer
var _body: VBoxContainer
var _scroll: ScrollContainer
var _rows: Dictionary = {}   # key -> {"kind", "ctl", "val", "opts"}
var _sections: Dictionary = {}  # name -> [header Button, VBox]
var _first: Control
var _capture: Button
var _hint_boxes: Array[Container] = []  # under the buttons, and beside the folded panel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.get_theme()
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Inst.panel(0))
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -W - 24.0
	_panel.offset_right = -24.0
	_panel.offset_top = 24.0
	_panel.offset_bottom = -24.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN  # [v6screens] longer languages widen it leftwards, never off the right edge
	add_child(_panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)
	_panel.add_child(outer)
	var head := MarginContainer.new()
	for s: String in ["margin_left", "margin_right"]:
		head.add_theme_constant_override(s, 16)
	head.add_theme_constant_override("margin_top", 16)
	head.add_theme_constant_override("margin_bottom", 10)
	outer.add_child(head)
	var hv := HBoxContainer.new()
	head.add_child(hv)
	var title := Inst.header(tr("Photo mode"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(title)
	var hide_ := Button.new()  # the panel folds away to a small tab in the corner
	hide_.text = tr("Hide")
	hide_.custom_minimum_size = Vector2(64, 32)
	hide_.add_theme_font_size_override("font_size", 14)
	hide_.pressed.connect(func() -> void: set_collapsed(true))
	hv.add_child(hide_)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	outer.add_child(_scroll)
	var mc := MarginContainer.new()
	mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s: String in ["margin_left", "margin_right"]:
		mc.add_theme_constant_override(s, 16)
	mc.add_theme_constant_override("margin_bottom", 6)
	_scroll.add_child(mc)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 4)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mc.add_child(_body)
	var foot := MarginContainer.new()
	for s: String in ["margin_left", "margin_right"]:
		foot.add_theme_constant_override(s, 16)
	foot.add_theme_constant_override("margin_top", 12)
	foot.add_theme_constant_override("margin_bottom", 14)
	outer.add_child(foot)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 10)
	foot.add_child(fv)
	var fh := HBoxContainer.new()
	fh.add_theme_constant_override("separation", 8)
	fv.add_child(fh)
	_capture = Button.new()
	_capture.text = tr("Take photo")
	_capture.custom_minimum_size = Vector2(0, 42)
	_capture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_capture.add_theme_font_size_override("font_size", 17)
	Inst.primary(_capture)
	_capture.pressed.connect(func() -> void: capture_pressed.emit())
	fh.add_child(_capture)
	var close := Button.new()
	close.text = tr("Close")
	close.custom_minimum_size = Vector2(84, 42)
	close.pressed.connect(func() -> void: close_pressed.emit())
	fh.add_child(close)
	fv.add_child(_hint_row())
	# Collapsed tab (shown instead of the panel).
	_tab = PanelContainer.new()
	_tab.add_theme_stylebox_override("panel", Inst.panel(8))
	_tab.anchor_left = 1.0
	_tab.anchor_right = 1.0
	_tab.offset_left = -24.0
	_tab.offset_right = -24.0
	_tab.offset_top = 24.0
	_tab.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tab.mouse_filter = Control.MOUSE_FILTER_STOP
	_tab.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			set_collapsed(false))
	_tab.visible = false
	add_child(_tab)
	var folded := HBoxContainer.new()
	folded.add_theme_constant_override("separation", 16)
	folded.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab.add_child(folded)
	folded.add_child(_hint_row(false))
	var shoot := Button.new()  # the photo without the panel in the way
	shoot.text = tr("Take photo")
	shoot.focus_mode = Control.FOCUS_NONE
	shoot.custom_minimum_size = Vector2(0, 36)
	Inst.primary(shoot)
	shoot.pressed.connect(func() -> void: capture_pressed.emit())
	folded.add_child(shoot)
	Settings.input_device_changed.connect(func(_p: bool) -> void: _update_hints())


## Key badges with a word each. `open`: under the open panel; else beside the folded one.
func _hint_row(open: bool = true) -> Container:
	var row: Container = HFlowContainer.new() if open else HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s: String in ["h_separation", "separation"]:
		row.add_theme_constant_override(s, 18)
	row.add_theme_constant_override("v_separation", 4)
	var hints: Array[String] = [tr("{@look}  [k]drag to turn[/k][p]turn[/p]"), tr("{@move}  move"),
		tr("{photo_panel}  hide panel") if open else tr("{photo_panel}  show panel"),
		tr("{pad:photo_take}  [p]take photo[/p]"), tr("{ui_cancel}  close")]
	for i: int in hints.size():
		var l := PromptLabel.new(hints[i], 14, UITheme.CREAM)
		l.set_meta("slot", i)
		row.add_child(l)
	_hint_boxes.append(row)
	return row


## --- Building -------------------------------------------------------------------------------

func section(name_: String, open: bool = true) -> VBoxContainer:
	var hb := Button.new()
	hb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	hb.custom_minimum_size = Vector2(0, 38)
	hb.add_theme_font_size_override("font_size", 16)
	hb.add_theme_font_override("font", UITheme.face("semibold"))
	hb.add_theme_stylebox_override("normal", Inst.box(Color(Inst.ICE, 0.05), Color.TRANSPARENT, 0, 8))
	hb.add_theme_stylebox_override("hover", Inst.box(Color(Inst.ICE, 0.13), Color.TRANSPARENT, 0, 8))
	hb.add_theme_stylebox_override("pressed", Inst.box(Color(Inst.ICE, 0.18), Color.TRANSPARENT, 0, 8))
	_body.add_child(hb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_body.add_child(vb)
	_sections[name_] = [hb, vb]
	var show_: Callable = func() -> void: hb.text = ("▾  " if vb.visible else "▸  ") + name_
	vb.visible = open
	show_.call()
	hb.pressed.connect(func() -> void:
		vb.visible = not vb.visible
		show_.call()
		Audio.play("click", 1.0, -10.0))
	if _first == null:
		_first = hb
	return vb


func open_section(name_: String, open: bool) -> void:
	if _sections.has(name_):
		var vb: VBoxContainer = _sections[name_][1]
		vb.visible = open
		var hb: Button = _sections[name_][0]
		hb.text = ("▾  " if open else "▸  ") + name_


func _row(p: VBoxContainer, text: String, ctl: Control, focus_ctl: Control = null) -> void:
	var row := PanelContainer.new()
	var idle: StyleBoxFlat = Inst.box(Color(Inst.GRAPHITE, 0.62), Color.TRANSPARENT, 1, 5)
	var lit: StyleBoxFlat = Inst.box(Color("#164559b0"), Color(UITheme.GOLD, 0.6), 1, 5)  # the focus colour of every screen
	idle.content_margin_left = 10
	lit.content_margin_left = 10
	row.add_theme_stylebox_override("panel", idle)
	p.add_child(row)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	row.add_child(hb)
	var l := Inst.text(text, 15)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(104, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # [v6screens] long names wrap (tools/ui_audit.gd)
	hb.add_child(l)
	ctl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ctl)
	var f: Control = focus_ctl if focus_ctl else ctl
	f.set_meta("own_focus_ring", true)  # [v6screens] the row lights up on focus
	f.focus_entered.connect(func() -> void: row.add_theme_stylebox_override("panel", lit))
	f.focus_exited.connect(func() -> void: row.add_theme_stylebox_override("panel", idle))


func slider(p: VBoxContainer, text: String, key: String, lo: float, hi: float, step: float, fmt: Callable) -> void:
	var hb := HBoxContainer.new()
	hb.custom_minimum_size = Vector2(CTL_W, ROW_H)
	hb.add_theme_constant_override("separation", 6)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(owner_mode.get_value(key))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(0, 26)
	s.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	s.add_theme_stylebox_override("slider", UITheme.box(Color(Inst.ICE, 0.18), Color.TRANSPARENT, 0, 1, 2))
	s.add_theme_stylebox_override("grabber_area", UITheme.box(Inst.ICE, Color.TRANSPARENT, 0, 1, 2))
	s.add_theme_stylebox_override("grabber_area_highlight", UITheme.box(Inst.ICE.lightened(0.3), Color.TRANSPARENT, 0, 1, 2))
	hb.add_child(s)
	var val := Inst.text(fmt.call(s.value), 14, UITheme.CREAM)
	val.custom_minimum_size = Vector2(52, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(val)
	s.value_changed.connect(func(v: float) -> void:
		val.text = fmt.call(v)
		owner_mode.set_value(key, v))
	_rows[key] = {"kind": "slider", "ctl": s, "val": val, "fmt": fmt}
	_row(p, text, hb, s)


func cycler(p: VBoxContainer, text: String, key: String, options: Array) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(CTL_W, ROW_H)
	b.add_theme_font_size_override("font_size", 15)
	b.clip_text = false  # [v6screens] "Orbite autour de Lumi" was cut: the panel widens instead
	var show_: Callable = func() -> void: b.text = "‹  %s  ›" % tr(str(options[clampi(int(owner_mode.get_value(key)), 0, options.size() - 1)]))
	var step: Callable = func(d: int) -> void:
		owner_mode.set_value(key, wrapi(int(owner_mode.get_value(key)) + d, 0, options.size()))
		show_.call()
		Audio.play("click", 1.0 + 0.05 * d, -10.0)
	show_.call()
	b.pressed.connect(func() -> void: step.call(1))
	b.gui_input.connect(func(e: InputEvent) -> void:
		if Settings.just_pressed(e, "ui_left"):
			step.call(-1)
			b.accept_event()
		elif Settings.just_pressed(e, "ui_right"):
			step.call(1)
			b.accept_event()
		elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			step.call(-1)
			b.accept_event())
	_rows[key] = {"kind": "cycler", "ctl": b, "show": show_}
	_row(p, text, b)


func toggle(p: VBoxContainer, text: String, key: String) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(CTL_W, ROW_H)
	b.add_theme_font_size_override("font_size", 15)
	b.toggle_mode = true
	b.button_pressed = bool(owner_mode.get_value(key))
	b.text = tr("On") if b.button_pressed else tr("Off")
	b.toggled.connect(func(v: bool) -> void:
		b.text = tr("On") if v else tr("Off")
		owner_mode.set_value(key, v)
		Audio.play("click", 1.1 if v else 0.9, -10.0))
	b.gui_input.connect(func(e: InputEvent) -> void:
		if Settings.just_pressed(e, "ui_left") or Settings.just_pressed(e, "ui_right"):
			b.button_pressed = Settings.just_pressed(e, "ui_right")
			b.accept_event())
	_rows[key] = {"kind": "toggle", "ctl": b}
	_row(p, text, b)


func action(p: VBoxContainer, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, ROW_H)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -10.0)
		cb.call())
	p.add_child(b)


## Re-read one value (or all) from the owner without firing change callbacks.
func refresh(key: String = "") -> void:
	for k: String in _rows:
		if key != "" and k != key:
			continue
		var r: Dictionary = _rows[k]
		match str(r["kind"]):
			"slider":
				var s: HSlider = r["ctl"]
				s.set_value_no_signal(float(owner_mode.get_value(k)))
				(r["val"] as Label).text = (r["fmt"] as Callable).call(s.value)
			"cycler":
				(r["show"] as Callable).call()
			"toggle":
				var b: Button = r["ctl"]
				b.set_pressed_no_signal(bool(owner_mode.get_value(k)))
				b.text = tr("On") if b.button_pressed else tr("Off")


func set_collapsed(c: bool) -> void:
	collapsed = c
	_panel.visible = not c
	_tab.visible = c
	if c:
		var f: Control = get_viewport().gui_get_focus_owner()
		if f:
			f.release_focus()
	else:
		focus_first()
	_update_hints()
	collapsed_changed.emit(c)


func focus_first() -> void:
	if _first and _panel.visible and is_inside_tree():
		_first.call_deferred("grab_focus")
		_show_top()


## The first row is the top of the list. Focus taken before the column is laid out scrolled it just
## out of view, so photo mode opened with no focus mark for a pad player.
func _show_top() -> void:
	for i: int in 2:
		await get_tree().process_frame
	if is_inside_tree():
		_scroll.scroll_vertical = 0


## True when the mouse is over the panel (camera drags start only outside it).
func covers(pos: Vector2) -> bool:
	return (_panel.visible and _panel.get_global_rect().has_point(pos)) or (_tab.visible and _tab.get_global_rect().has_point(pos))


func flash_capture() -> void:
	if _capture:
		var tw := create_tween()
		_capture.modulate = Color(1.15, 1.15, 1.15)
		tw.tween_property(_capture, "modulate", Color.WHITE, 0.4)


## "Move" is only for the free camera; round Lumi the same keys turn it, as the mouse does. The
## photo button's badge is for a controller alone.
func _update_hints() -> void:
	for row: Container in _hint_boxes:
		for l: Node in row.get_children():
			match int(l.get_meta("slot")):
				1: (l as Control).visible = int(owner_mode.get_value("cam_mode")) == 1
				3: (l as Control).visible = Settings.last_input_pad
