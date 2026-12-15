class_name LumiBuilder
extends Control
## [style] Character Builder: a full-screen editor for Lumi's look (systems/lumi_style.gd).
## Left: slot list (presets, colours, face, add-ons, lights, bonus, saved looks). Middle: a big
## turntable (LumiPreview: drag / right stick turns, wheel / triggers zoom, demo laser). Right:
## the selected slot's editor (curated swatches + advanced HSV, part options with how to unlock
## the locked ones, wear slider, bonus picker, 5 saved looks). Footer: Randomize (Y), Reset to
## preset, Test laser (X), Cancel, Done (wears the look). LB / RB step through the slots;
## B / Esc = Done. Opened from the Locker (or --lumi-builder).
##
## Locked presets, parts, swatches and bonuses show only "???" and how to unlock them (owner).
## Other dressable bots plug into the Locker through CosmeticTargets (systems/cosmetic_targets.gd).
##
## Self-contained Control, two ways to host it:
##   Embedded (the Locker):  var b := LumiBuilder.new(); b.world = world; container.add_child(b)
##       Fills its parent (size flags expand), no backdrop, no Esc / LB / RB capture (the host owns
##       those); "Done" becomes "Wear look" and the builder stays open. Emits `worn` and `closed`
##       (Cancel = revert the edit to the worn look).
##   Overlay:  LumiBuilder.open(world, parent) -> wraps it in its own CanvasLayer (layer 100) with a
##       backdrop; Esc / B = Done, LB / RB step slots; frees itself on close.

signal closed
signal worn

## Overlay mode (set by open()): backdrop, input capture, Done closes.
var standalone: bool = false

const SIDE_W: float = 190.0
const EDIT_W: float = 300.0  # [machines] fits 1280x720 at 150% UI scale beside a usable preview

var world: Node
var edit: Dictionary = {}
var _orig: Dictionary = {}
var _trial: Dictionary = {}  # transient hover/focus preview, never the editable or worn style
var _looks_only: bool = false
var _slot: String = "presets"
var _order: Array[String] = []
var _root: Control
var _preview: LumiPreview
var _side: VBoxContainer
var _side_btns: Dictionary = {}  # slot -> Button
var _side_vals: Dictionary = {}  # slot -> Control (Label or ColorRect)
var _editor: VBoxContainer
var _ed_title: Label
var _info: Label
var _status: Label
var _done_btn: Button
var _rng := RandomNumberGenerator.new()
var _dirty: bool = false
var _apply_t: float = 0.0
var _laser_cool: float = 0.0
var _hsv: Array[HSlider] = []
var _hsv_lbl: Label
var _adv_open: bool = false
var _first_editor: Control


static func open(w: Node, parent: Node) -> LumiBuilder:
	var cl := CanvasLayer.new()
	cl.layer = 100  # above the HUD and the workbench
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	var b := LumiBuilder.new()
	b.world = w
	b.standalone = true
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(b)
	parent.add_child(cl)
	b.closed.connect(cl.queue_free)
	return b


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not standalone:
		custom_minimum_size = Vector2(SIDE_W + EDIT_W + 260.0, 320)
	_rng.randomize()
	Designs.check_unlocks(true)
	_looks_only = Designs.looks_only()
	edit = LumiStyle.current()
	_orig = edit.duplicate(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	_select("presets")
	Audio.play("click", 1.1, -6.0)


# --- Layout -----------------------------------------------------------------------------------

## [machines] The Locker's look (docs/MACHINE_SCREENS.md): the slots as a plain list on the left
## (cream label = the one you are changing), Lumi big in the middle, the choices for that slot on
## the right with one amber button under them.
func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UITheme.get_theme()
	add_child(_root)
	if standalone:
		_root.add_child(MachineKit.backdrop())
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k: String in ["margin_left", "margin_right"]:
		mc.add_theme_constant_override(k, 28 if standalone else 0)
	for k: String in ["margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(k, 18 if standalone else 0)
	_root.add_child(mc)
	var host: Control = mc
	if standalone:  # its own steel plate over the world
		var pl: PanelContainer = MachineKit.panel(14)
		mc.add_child(pl)
		host = pl
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	host.add_child(vb)
	if standalone:
		vb.add_child(MachineKit.header(tr("LOCKER"), tr("Pick who to dress, then pick a look."), "locker"))

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	vb.add_child(body)

	# Left: the slots, one plain line each.
	var side_scroll := ScrollContainer.new()
	side_scroll.custom_minimum_size = Vector2(SIDE_W, 0)
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.follow_focus = true  # [ui7] the D-pad scrolls the side list
	body.add_child(side_scroll)
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_theme_constant_override("separation", 1)
	side_scroll.add_child(_side)
	_build_side()

	# Middle: Lumi, big, on a dark inset; the two small tools under it.
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 8)
	body.add_child(mid)
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", MachineKit.fill(MachineKit.STEEL_DOWN, MachineKit.RADIUS, 0, MachineKit.SEAM))
	frame.clip_contents = true
	mid.add_child(frame)
	_preview = LumiPreview.new(Vector2i(720, 720))
	_preview.custom_minimum_size = Vector2(220, 200)
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(_preview)
	_preview.show_style(edit)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	mid.add_child(tools)
	var rnd: Button = _foot_btn(tr("Randomize"), "Y", _randomize)
	MachineKit.quiet(rnd)
	tools.add_child(rnd)
	var las: Button = _foot_btn(tr("Test laser"), "X", func() -> void: _preview.demo_beam())
	MachineKit.quiet(las)
	tools.add_child(las)
	# How to turn him: a faint line along the bottom of the preview.
	var hint: Label = MachineKit.text(tr("Drag to turn  ·  Wheel to zoom"), 13, Color(MachineKit.MUTED, 0.75))
	Settings.bind_text(hint, func() -> String:  # [g4pad] the preview takes the right stick and the triggers too: say so on a pad
		return tr("Right stick to turn  ·  Triggers to zoom") if Settings.last_input_pad else tr("Drag to turn  ·  Wheel to zoom"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.clip_text = true
	_preview.add_child(hint)
	_preview.resized.connect(func() -> void:
		hint.position = Vector2(0, _preview.size.y - 26)
		hint.size = Vector2(_preview.size.x, 20))

	# Right: the choices for the chosen slot, then what it gives, then the one button.
	var rv := VBoxContainer.new()
	rv.custom_minimum_size = Vector2(EDIT_W, 0)
	rv.add_theme_constant_override("separation", 8)
	body.add_child(rv)
	_ed_title = MachineKit.heading("", 22)
	rv.add_child(_ed_title)
	var ed_scroll := ScrollContainer.new()
	ed_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ed_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ed_scroll.follow_focus = true
	rv.add_child(ed_scroll)
	_editor = VBoxContainer.new()
	_editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor.add_theme_constant_override("separation", 6)
	ed_scroll.add_child(_editor)
	_info = MachineKit.text("", 14, MachineKit.MUTED)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(EDIT_W, 0)
	rv.add_child(_info)
	_status = MachineKit.text("", 13, MachineKit.MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(EDIT_W, 0)
	rv.add_child(_status)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	rv.add_child(foot)
	var cancel: Button = _foot_btn(tr("Cancel"), "", _cancel)
	cancel.custom_minimum_size = Vector2(96, 44)
	MachineKit.quiet(cancel)
	foot.add_child(cancel)
	_done_btn = _foot_btn(tr("Done"), "B", _done) if standalone else _foot_btn(tr("Wear look"), "", _done)
	_done_btn.custom_minimum_size = Vector2(0, 44)
	_done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MachineKit.primary(_done_btn)
	foot.add_child(_done_btn)


func _foot_btn(text: String, pad: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	if pad != "":  # [machines3] the controller's button only on a controller (a keyboard has no Y)
		Settings.bind_text(b, func() -> String: return "%s  (%s)" % [text, pad] if Settings.last_input_pad else text)
	b.custom_minimum_size = Vector2(0, 34)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(cb)
	return b


func _build_side() -> void:
	_order.clear()
	_side_entry("presets", tr("Presets"), "")
	var group: String = ""
	for s: Dictionary in LumiStyle.slot_defs():
		var g: String = str(s.get("group", ""))
		if g != group:
			group = g
			var gl: Label = MachineKit.eyebrow(tr(g))
			gl.custom_minimum_size = Vector2(0, 26)
			gl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			_side.add_child(gl)
		_side_entry(str(s["id"]), tr(str(s["name"])), str(s.get("kind", "")))
	var gl2: Label = MachineKit.eyebrow(tr("Saved"))
	gl2.custom_minimum_size = Vector2(0, 26)
	gl2.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_side.add_child(gl2)
	_side_entry("looks", tr("Saved looks"), "")
	# [ui7] Explicit up / down links: in the Locker's floating frame the side list scrolls, and the
	# D-pad's geometric search can't reach entries scrolled out of view.
	var sb: Array[Button] = []
	for c: Node in _side.get_children():
		if c is Button:
			sb.append(c as Button)
	for i: int in sb.size():
		if i > 0:
			sb[i].focus_neighbor_top = sb[i].get_path_to(sb[i - 1]) if sb[i].is_inside_tree() else NodePath("../" + str(sb[i - 1].name))
		if i < sb.size() - 1:
			sb[i].focus_neighbor_bottom = sb[i].get_path_to(sb[i + 1]) if sb[i].is_inside_tree() else NodePath("../" + str(sb[i + 1].name))


func _side_entry(slot: String, text: String, kind: String) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(SIDE_W - 12, 30)
	b.focus_mode = Control.FOCUS_ALL
	b.toggle_mode = false
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8
	hb.offset_right = -8
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	var l: Label = MachineKit.text(text, 15, MachineKit.CREAM, MachineKit.head_font())
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	hb.add_child(l)
	b.set_meta("name_label", l)
	if kind == "color":
		var chip := Panel.new()
		chip.custom_minimum_size = Vector2(16, 16)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(chip)
		_side_vals[slot] = chip
	elif kind != "":
		var v: Label = MachineKit.text("", 13, MachineKit.MUTED)
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.custom_minimum_size = Vector2(70, 0)
		v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.clip_text = true
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(v)
		_side_vals[slot] = v
	b.pressed.connect(func() -> void: _select(slot))
	b.focus_entered.connect(func() -> void: _select(slot, false))
	_side.add_child(b)
	_side_btns[slot] = b
	_order.append(slot)


func _style_side() -> void:
	var rs: Array[StyleBoxFlat] = MachineKit.row_styles()
	for slot: String in _side_btns:
		var b: Button = _side_btns[slot]
		var on: bool = slot == _slot
		b.add_theme_stylebox_override("normal", rs[2] if on else rs[0])
		b.add_theme_stylebox_override("hover", rs[2] if on else rs[1])
		b.add_theme_stylebox_override("pressed", rs[2])
		b.add_theme_stylebox_override("focus", MachineKit.fill(Color(0, 0, 0, 0), 3, 8, Color(MachineKit.CREAM, 0.5)))
		var nl: Variant = b.get_meta("name_label", null)
		if nl is Label:
			(nl as Label).add_theme_color_override("font_color", MachineKit.INK if on else MachineKit.CREAM)
		var vc: Variant = _side_vals.get(slot, null)
		if vc is Label:
			(vc as Label).add_theme_color_override("font_color", Color(MachineKit.INK, 0.7) if on else MachineKit.MUTED)
	for slot: String in _side_vals:
		var c: Control = _side_vals[slot]
		if c is Panel:
			c.add_theme_stylebox_override("panel", MachineKit.fill(LumiStyle.col(edit, slot), 2, 0, Color(0, 0, 0, 0.35)))
		elif c is Label:
			(c as Label).text = _value_text(slot)


func _value_text(slot: String) -> String:
	if slot == "wear":
		return "%d%%" % int(round(float(edit.get("wear", 0.6)) * 100.0))
	if slot == "bonus":
		return tr(str(Designs.def(str(edit["bonus"])).get("name", edit["bonus"])))
	var o: Dictionary = LumiStyle.option(slot, str(edit.get(slot, "")))
	return tr(str(o.get("name", ""))) if not o.is_empty() else ""


# --- Editors ----------------------------------------------------------------------------------

func _select(slot: String, focus_editor: bool = true) -> void:
	var changed: bool = slot != _slot or _editor.get_child_count() == 0
	_slot = slot
	if changed:
		_build_editor()
	_style_side()
	_update_status()
	if slot == "laser" and changed:
		_preview.demo_beam()
	if focus_editor and _first_editor and is_instance_valid(_first_editor):
		_first_editor.grab_focus.call_deferred()


func _clear_editor() -> void:
	_end_trial()
	for c: Node in _editor.get_children():
		c.queue_free()
	_hsv.clear()
	_hsv_lbl = null
	_first_editor = null
	_info.text = ""
	_info.add_theme_color_override("font_color", MachineKit.MUTED)


func _build_editor() -> void:
	_clear_editor()
	if _slot == "presets":
		_ed_title.text = tr("Presets")
		_build_presets()
		return
	if _slot == "looks":
		_ed_title.text = tr("Saved looks")
		_build_looks()
		return
	var sd: Dictionary = LumiStyle.slot_def(_slot)
	_ed_title.text = tr(str(sd.get("name", _slot)))
	match str(sd.get("kind", "")):
		"color":
			_build_colors()
		"part":
			_build_parts()
		"amount":
			_build_wear()
		"bonus":
			_build_bonus()


func _note(text: String, color: Color = MachineKit.MUTED, size: int = 14) -> Label:
	var l: Label = MachineKit.text(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(EDIT_W - 16, 0)
	_editor.add_child(l)
	return l


## A choice row: name (and a second line); the chosen one is the cream label, locked ones are faint.
## `accent` is kept for callers (a design's glow): it shows as a small paint chip, not a glow.
func _row_btn(title: String, sub: String, accent: Color, on: bool, locked: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(EDIT_W - 16, 52 if sub != "" else 36)
	b.focus_mode = Control.FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = title if sub == "" else "%s\n%s" % [title, sub]
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var rs: Array[StyleBoxFlat] = MachineKit.row_styles()
	for sb: StyleBoxFlat in rs:
		sb.content_margin_left = 12
	b.add_theme_stylebox_override("normal", rs[2] if on else rs[0])
	b.add_theme_stylebox_override("hover", rs[2] if on else rs[1])
	b.add_theme_stylebox_override("pressed", rs[2] if on else rs[1])
	b.add_theme_stylebox_override("focus", MachineKit.fill(Color(0, 0, 0, 0), 3, 8, Color(MachineKit.CREAM, 0.5)))
	var fc: Color = MachineKit.INK if on else (MachineKit.FAINT if locked else MachineKit.CREAM)
	for k: String in ["font_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(k, fc)
	b.add_theme_color_override("font_hover_color", MachineKit.INK if on else (MachineKit.MUTED if locked else MachineKit.CREAM))
	b.add_theme_font_override("font", MachineKit.head_font() if sub == "" else MachineKit.body_font())
	b.add_theme_font_size_override("font_size", 16 if sub == "" else 14)
	b.add_theme_constant_override("outline_size", 0)
	if not locked and accent.a > 0.0 and accent != MachineKit.MUTED:
		var chip := Panel.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", MachineKit.fill(Color(accent, 1.0), 2, 0, Color(0, 0, 0, 0.3)))
		chip.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		chip.offset_left = -22
		chip.offset_right = -10
		chip.offset_top = -6
		chip.offset_bottom = 6
		b.add_child(chip)
	_editor.add_child(b)
	if _first_editor == null or on:
		_first_editor = b
	return b


## A hover (or a controller focus) changes only the turntable. Pressing an
## unlocked card edits the draft. Wearing it remains a separate action.
func _try_preset(id: String) -> void:
	if not Designs.is_unlocked(id):
		_end_trial()
		_info.text = Designs.unlock_text(id)
		return
	_trial = LumiStyle.preset(id)
	_dirty = true
	_info.text = Designs.buff_text(id)


func _end_trial() -> void:
	if not _trial.is_empty():
		_trial = {}
		_dirty = true
	_info.text = ""


func _build_presets() -> void:
	_note(tr("A design's full look. Every slot can be changed afterwards."))
	for id: String in LumiStyle.preset_ids():
		var unlocked: bool = Designs.is_unlocked(id)
		var nm: String = tr(str(Designs.def(id).get("name", id))) if unlocked else tr(LumiStyle.LOCKED_NAME)
		var sub: String = tr(str(Designs.def(id).get("tagline", ""))) if unlocked else Designs.unlock_text(id)
		var on: bool = unlocked and LumiStyle.same(edit, LumiStyle.preset(id))
		if not unlocked:
			nm += "    " + Designs.progress_text(id)
		var b := _row_btn(nm, sub, PatchModel.glow_of(id) if unlocked else MachineKit.MUTED, on, not unlocked)
		if not unlocked:
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.max_value = 1.0
			bar.step = 0.001
			bar.value = Designs.progress(id)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.add_theme_stylebox_override("background", MachineKit.fill(Color(1, 1, 1, 0.07), 2, 0))
			bar.add_theme_stylebox_override("fill", MachineKit.fill(MachineKit.AMBER, 2, 0))
			b.add_child(bar)
			bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			bar.offset_left = 8
			bar.offset_right = -8
			bar.offset_top = -6
			bar.offset_bottom = -3
			b.tooltip_text = sub
		b.pressed.connect(func() -> void:
			if not Designs.is_unlocked(id):
				_locked_feedback(Designs.unlock_text(id), Designs.progress(id))
				return
			_set_style(LumiStyle.preset(id))
			_build_editor())
		b.mouse_entered.connect(_try_preset.bind(id))
		b.focus_entered.connect(_try_preset.bind(id))
		b.mouse_exited.connect(_end_trial)
		b.focus_exited.connect(_end_trial)


func _build_colors() -> void:
	var cur: Color = LumiStyle.col(edit, _slot)
	var sw_on: Dictionary = LumiStyle.swatch_for(cur)
	var name_l := _note(tr(str(sw_on.get("name", "Custom"))) if not sw_on.is_empty() else tr("Custom colour"), MachineKit.CREAM, 15)
	name_l.add_theme_font_override("font", MachineKit.head_font())
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	_editor.add_child(grid)
	for s: Dictionary in LumiStyle.swatches():
		var id: String = str(s["id"])
		var c: Color = LumiStyle.swatch_color(s)
		var unlocked: bool = LumiStyle.swatch_unlocked(id)
		var on: bool = not sw_on.is_empty() and str(sw_on["id"]) == id
		var b := Button.new()
		b.custom_minimum_size = Vector2(40, 40)
		b.focus_mode = Control.FOCUS_ALL
		b.tooltip_text = tr(str(s.get("name", id))) if unlocked else tr(LumiStyle.LOCKED_NAME)
		# [machines] Painted chips: the chosen one has a cream border, locked ones are bare steel
		# with a small lock (what opens them shows under the grid).
		for st: String in ["normal", "hover", "pressed", "focus"]:
			var lit: bool = st in ["hover", "focus"]
			var bc: Color = MachineKit.SELECT if on else (Color(MachineKit.SELECT, 0.55) if lit else Color(0, 0, 0, 0.35))
			var sb: StyleBoxFlat = MachineKit.fill(c if unlocked else MachineKit.STEEL_UP, 3, 0, bc)
			sb.set_border_width_all(3 if on else (2 if lit else 1))
			b.add_theme_stylebox_override(st, sb)
		if not unlocked:
			var lk := BenchKit.Glyph.new("lock", 16, MachineKit.FAINT)
			lk.set_anchors_preset(Control.PRESET_CENTER)
			lk.offset_left = -8
			lk.offset_top = -8
			lk.offset_right = 8
			lk.offset_bottom = 8
			b.add_child(lk)
		grid.add_child(b)
		if _first_editor == null or on:
			_first_editor = b
		var u: Dictionary = s.get("unlock", {})
		var key: String = LumiStyle.key_of("swatch", id)
		b.focus_entered.connect(func() -> void:
			name_l.text = tr(str(s.get("name", id))) if LumiStyle.swatch_unlocked(id) else tr(LumiStyle.LOCKED_NAME)
			_info.text = "" if LumiStyle.swatch_unlocked(id) else _lock_line(LumiStyle.unlock_text(u), LumiStyle.unlock_progress(u, key)))
		b.mouse_entered.connect(func() -> void: b.grab_focus())
		b.pressed.connect(func() -> void:
			if not LumiStyle.swatch_unlocked(id):
				if u.has("cost") and LumiStyle.buy("swatch", id):
					Audio.play("buy", 1.2, -4.0)
				else:
					_locked_feedback(LumiStyle.unlock_text(u), LumiStyle.unlock_progress(u, key))
					return
			_set_value(_slot, c)
			_build_editor())
	# Advanced HSV picker.
	var adv_u: Dictionary = (LumiStyle.data().get("advanced", {}) as Dictionary).get("unlock", {})
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(0, 6)
	_editor.add_child(sep)
	if not LumiStyle.advanced_unlocked():
		var b2 := _row_btn(tr("Advanced colour picker"), LumiStyle.unlock_text(adv_u), Color(0, 0, 0, 0), false, true)
		b2.pressed.connect(func() -> void:
			if LumiStyle.buy("", "advanced_picker"):
				Audio.play("buy", 1.2, -4.0)
				_adv_open = true
				_build_editor()
			else:
				_locked_feedback(LumiStyle.unlock_text(adv_u), LumiStyle.unlock_progress(adv_u, "advanced_picker")))
		return
	var tg := CheckButton.new()
	tg.text = tr("Advanced (hue, saturation, brightness)")
	tg.button_pressed = _adv_open
	tg.focus_mode = Control.FOCUS_ALL
	tg.toggled.connect(func(on: bool) -> void:
		_adv_open = on
		_build_editor())
	_editor.add_child(tg)
	if not _adv_open:
		return
	var names: Array[String] = [tr("Hue"), tr("Saturation"), tr("Brightness")]
	var vals: Array[float] = [cur.h, cur.s, cur.v]
	for i: int in 3:
		var row := HBoxContainer.new()
		_editor.add_child(row)
		var l: Label = MachineKit.text(names[i], 14, MachineKit.MUTED)
		l.custom_minimum_size = Vector2(96, 0)
		row.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.005
		sl.value = vals[i]
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.focus_mode = Control.FOCUS_ALL
		sl.value_changed.connect(func(_v: float) -> void: _hsv_changed())
		row.add_child(sl)
		_hsv.append(sl)
	_hsv_lbl = _note("#" + cur.to_html(false), MachineKit.MUTED, 13)


func _hsv_changed() -> void:
	if _hsv.size() < 3:
		return
	var c := Color.from_hsv(_hsv[0].value, _hsv[1].value, _hsv[2].value)
	_set_value(_slot, c)
	if _hsv_lbl:
		_hsv_lbl.text = "#" + c.to_html(false)


func _build_parts() -> void:
	for o: Dictionary in LumiStyle.options(_slot):
		var id: String = str(o["id"])
		var unlocked: bool = LumiStyle.option_unlocked(_slot, id)
		var on: bool = str(edit.get(_slot, "")) == id
		var u: Dictionary = o.get("unlock", {})
		var key: String = LumiStyle.key_of(_slot, id)
		var sub: String = tr("Equipped") if on else ("" if unlocked else (tr("Locked: %s") % LumiStyle.unlock_text(u)))
		var b := _row_btn(tr(str(o.get("name", id))) if unlocked else tr(LumiStyle.LOCKED_NAME), sub, Color(0, 0, 0, 0), on, not unlocked)
		b.focus_entered.connect(func() -> void:
			_info.text = "" if LumiStyle.option_unlocked(_slot, id) else _lock_line(LumiStyle.unlock_text(u), LumiStyle.unlock_progress(u, key)))
		b.pressed.connect(func() -> void:
			if not LumiStyle.option_unlocked(_slot, id):
				if u.has("cost") and LumiStyle.buy(_slot, id):
					Audio.play("buy", 1.2, -4.0)
				else:
					_locked_feedback(LumiStyle.unlock_text(u), LumiStyle.unlock_progress(u, key))
					return
			_set_value(_slot, id)
			_build_editor())


func _build_wear() -> void:
	_note(tr("How weathered the paint looks: fresh from the ark, or three hundred years of dust."))
	var row := HBoxContainer.new()
	_editor.add_child(row)
	row.add_child(MachineKit.text(tr("Fresh"), 14, MachineKit.MUTED))
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = float(edit.get("wear", 0.6))
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.focus_mode = Control.FOCUS_ALL
	row.add_child(sl)
	row.add_child(MachineKit.text(tr("Weathered"), 14, MachineKit.MUTED))
	sl.value_changed.connect(func(v: float) -> void: _set_value("wear", v))
	_first_editor = sl


func _build_bonus() -> void:
	_note(tr("A custom look can use the bonus of any design you have unlocked."))
	for id: String in Designs.ids():
		var unlocked: bool = Designs.is_unlocked(id)
		var on: bool = str(edit["bonus"]) == id
		var sub: String = Designs.buff_text(id) if unlocked else (tr("Locked: %s") % Designs.unlock_text(id))
		var b := _row_btn(tr(str(Designs.def(id).get("name", id))) if unlocked else tr(LumiStyle.LOCKED_NAME), sub, PatchModel.glow_of(id) if unlocked else MachineKit.MUTED, on, not unlocked)
		b.pressed.connect(func() -> void:
			if not Designs.is_unlocked(id):
				_locked_feedback(Designs.unlock_text(id), Designs.progress(id))
				return
			_set_value("bonus", id)
			_build_editor())
	var looks := CheckButton.new()
	looks.text = tr("Looks only (no bonuses)")
	looks.button_pressed = _looks_only
	looks.focus_mode = Control.FOCUS_ALL
	looks.toggled.connect(func(on: bool) -> void:
		_looks_only = on
		Audio.play("click", 1.0, -6.0)
		_update_status())
	_editor.add_child(looks)


func _build_looks() -> void:
	_note(tr("Keep up to %d looks. Load one to edit it, then press Done to wear it.") % LumiStyle.MAX_LOOKS)
	for i: int in LumiStyle.MAX_LOOKS:
		var lk: Dictionary = LumiStyle.look(i)
		var nm: String = str(lk.get("name", "")) if not lk.is_empty() else ""
		if nm == "" and not lk.is_empty():
			nm = tr("Look %d") % (i + 1)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_editor.add_child(row)
		var chip := ColorRect.new()
		chip.custom_minimum_size = Vector2(10, 36)
		chip.color = LumiStyle.col(lk, "paint") if not lk.is_empty() else MachineKit.STEEL_UP
		row.add_child(chip)
		var l: Label = MachineKit.text("%d.  %s" % [i + 1, nm if nm != "" else tr("Empty")], 15, MachineKit.CREAM if not lk.is_empty() else MachineKit.FAINT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(l)
		var ld := Button.new()
		ld.text = tr("Load")
		ld.disabled = lk.is_empty()
		ld.focus_mode = Control.FOCUS_ALL
		MachineKit.quiet(ld)
		ld.add_theme_font_size_override("font_size", 14)
		ld.pressed.connect(func() -> void:
			var saved := LumiStyle.look(i)
			if not LumiStyle.allowed(saved):
				_info.text = tr("Part of this look is still locked.")
				return
			_set_style(saved)
			_build_editor())
		row.add_child(ld)
		var sv := Button.new()
		sv.text = tr("Save here")
		sv.focus_mode = Control.FOCUS_ALL
		MachineKit.quiet(sv)
		sv.add_theme_font_size_override("font_size", 14)
		sv.pressed.connect(func() -> void:
			LumiStyle.save_look(i, edit, tr("Look %d") % (i + 1))
			Audio.play("buy", 1.3, -6.0)
			_build_editor())
		row.add_child(sv)
		var cl := Button.new()
		cl.text = tr("Clear")
		cl.disabled = lk.is_empty()
		cl.focus_mode = Control.FOCUS_ALL
		MachineKit.quiet(cl)
		cl.add_theme_font_size_override("font_size", 14)
		cl.pressed.connect(func() -> void:
			LumiStyle.delete_look(i)
			Audio.play("click", 0.8, -6.0)
			_build_editor())
		row.add_child(cl)
		if _first_editor == null:
			_first_editor = sv


func _lock_line(how: String, p: float) -> String:
	if p > 0.0 and p < 1.0:
		return tr("Locked: %s") % how + "  (%d%%)" % int(p * 100.0)
	return tr("Locked: %s") % how


func _locked_feedback(how: String, p: float) -> void:
	Audio.play("buzz", 1.2, -8.0)  # [GF-125] "error" is no sound: the refusal buzz
	_info.text = _lock_line(how, p)
	_info.add_theme_color_override("font_color", MachineKit.RED)


# --- Editing ----------------------------------------------------------------------------------

func _set_value(slot: String, v: Variant) -> void:
	LumiStyle.set_value(edit, slot, v)
	_dirty = true
	if slot == "laser" or slot == "hover":
		if _laser_cool <= 0.0:
			_laser_cool = 0.9
			_preview.demo_beam()
	_style_side()
	_update_status()


func _set_style(s: Dictionary) -> void:
	edit = LumiStyle.normalize(s)
	edit.erase("name")
	_dirty = true
	Audio.play("click", 1.2, -6.0)
	_style_side()
	_update_status()


func _randomize() -> void:
	_set_style(LumiStyle.randomized(_rng, edit))
	_build_editor()
	_preview.demo_beam()


func _reset() -> void:
	_set_style(LumiStyle.preset(str(edit.get("preset", edit["bonus"]))))
	_select("presets")


func _update_status() -> void:
	var b: String = str(edit["bonus"])
	var bt: String = Designs.buff_text(b)
	var bits: Array[String] = []
	bits.append(tr("Bonus: %s") % bt + ("  " + tr("(off: looks only)") if _looks_only else ""))
	if not LumiStyle.same(edit, _orig) or _looks_only != Designs.looks_only():
		bits.append(tr("Unsaved changes"))
	_status.text = "  ·  ".join(bits)


func _process(delta: float) -> void:
	_laser_cool = maxf(0.0, _laser_cool - delta)
	_apply_t -= delta
	if _dirty and _apply_t <= 0.0:
		_dirty = false
		_apply_t = 0.08
		_preview.show_style(edit if _trial.is_empty() else _trial)


func _done() -> void:
	_end_trial()
	if not LumiStyle.allowed(edit):
		Audio.play("buzz", 1.2, -8.0)  # [GF-125] "error" is no sound: the refusal buzz
		_info.text = tr("Part of this look is still locked.")
		_info.add_theme_color_override("font_color", MachineKit.RED)
		return
	var changed: bool = not LumiStyle.same(edit, _orig) or not LumiStyle.same(edit, LumiStyle.current())
	Designs.set_looks_only(_looks_only)
	LumiStyle.set_current(edit)
	if changed:
		LumiStyle.refresh_player(world)
		var p: Variant = world.get("patch") if world else null
		if p is Node3D:
			Vfx.burst("sparkle", (p as Node3D).global_position + Vector3(0, 0.8, 0), LumiStyle.col(edit, "glow"))
		Audio.play("buy", 1.2, -4.0)
	worn.emit()
	if standalone:
		_close()
	else:
		_orig = LumiStyle.current()
		_update_status()


func _cancel() -> void:
	if standalone:
		_close()
		return
	_looks_only = Designs.looks_only()
	_set_style(LumiStyle.current())
	_dirty = true
	_build_editor()
	closed.emit()


func _close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if not standalone:
		# Hosted: the Locker owns Esc and LB / RB; only the pad shortcuts are ours.
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			var jb2: InputEventJoypadButton = event
			if jb2.button_index == JOY_BUTTON_Y:
				_randomize()
				get_viewport().set_input_as_handled()
			elif jb2.button_index == JOY_BUTTON_X:
				_preview.demo_beam()
				get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		_done()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_upgrades"):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_tab_next") or event.is_action_pressed("ui_tab_prev"):
		var i: int = maxi(0, _order.find(_slot))
		var n: int = _order.size()
		var nxt: String = _order[(i + (1 if event.is_action_pressed("ui_tab_next") else n - 1)) % n]
		_select(nxt, false)
		(_side_btns[nxt] as Button).grab_focus()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		var jb: InputEventJoypadButton = event
		if jb.button_index == JOY_BUTTON_Y:
			_randomize()
			get_viewport().set_input_as_handled()
		elif jb.button_index == JOY_BUTTON_X:
			_preview.demo_beam()
			get_viewport().set_input_as_handled()
