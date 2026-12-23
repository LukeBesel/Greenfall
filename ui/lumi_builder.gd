class_name LumiBuilder
extends Control
## [style] Character Builder: a full-screen editor for Lumi's look (systems/lumi_style.gd).
## Left: the look's name with arrows, a big turntable (LumiPreview: drag / right stick turns, wheel /
## triggers zoom, demo laser) and what the look does. Middle: the parts of him you can change, with
## what he wears there now. Right: the choices for that part (swatches and an advanced picker, part
## options, a slider, the bonus, 5 saved looks). Footer: Randomize (Y), Reset to preset, Test laser
## (X), Cancel, Wear look. LB / RB step through the parts in the overlay; the Locker's tabs own them there.
##
## Pointing at a choice (or stepping onto it with a controller) tries it on at once and leaving it
## puts the old one back; a press keeps it. Nothing reaches the real Lumi before "Wear look".
## A locked design shows "???", a silhouette, what earns it and how far along you are.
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

const Swatch := preload("res://ui/locker_list.gd").Swatch
const SIDE_W: float = 212.0
## Parts of the head: the picture comes closer while you choose them.
const CLOSE_UP: Dictionary = {"eye_shape": 0.35, "eyes": 0.35, "head": 0.25, "side": 0.3, "chest": 0.25, "shoulders": 0.2}
const EDIT_W: float = 344.0  # fits 1280x720 at 125% UI scale

var world: Node
var edit: Dictionary = {}
var _orig: Dictionary = {}
var _trial: Dictionary = {}  # transient hover/focus preview, never the editable or worn style
var _looks_only: bool = false
var _slot: String = "presets"
var _order: Array[String] = []
var _root: Control
var _preset_at := 0
var _preset_title: Label
var _peek: String = ""  # the locked design on show as a silhouette
var _quiet: bool = false  # the focus moves by itself: nothing is tried on
var _bonus_l: Label
var _words: VBoxContainer
var _turn_hint: Label
var _hinting: bool = false  # the line under the picture says why something can't be worn
var _frame: MarginContainer
var _preview: LumiPreview
var _side: VBoxContainer
var _side_btns: Dictionary = {}  # slot -> Button
var _side_vals: Dictionary = {}  # slot -> Control (Label or ColorRect)
var _editor: VBoxContainer
var _ed_title: Label
var _info: Label
var _status: Label
var _done_btn: Button
var _cancel_btn: Button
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
		custom_minimum_size = Vector2(840, 404)
	Settings.input_device_changed.connect(_on_device)
	_rng.randomize()
	Designs.check_unlocks(true)
	_looks_only = Designs.looks_only()
	edit = LumiStyle.current()
	_orig = edit.duplicate(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	_select("presets")
	Audio.play("click", 1.1, -6.0)


## Hosted: the Locker fits the page to what its rows need (longer words, larger text).
func _get_minimum_size() -> Vector2:
	return Vector2.ZERO if standalone or _frame == null else _frame.get_combined_minimum_size()


# --- Layout -----------------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UITheme.get_theme()
	add_child(_root)
	if standalone:
		var bg := ColorRect.new()
		bg.color = Color(0.018, 0.02, 0.026, 0.96)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		_root.add_child(bg)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k: String in ["margin_left", "margin_right"]:
		mc.add_theme_constant_override(k, 28 if standalone else 0)
	for k: String in ["margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(k, 18 if standalone else 0)
	_root.add_child(mc)
	_frame = mc
	mc.minimum_size_changed.connect(update_minimum_size)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	mc.add_child(vb)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	vb.add_child(body)

	var side_scroll := ScrollContainer.new()
	side_scroll.custom_minimum_size = Vector2(SIDE_W * Settings.text_factor(), 0)  # room for larger text
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.follow_focus = true  # [ui7] the D-pad scrolls the side list
	body.add_child(side_scroll)
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_theme_constant_override("separation", 2)
	side_scroll.add_child(_side)
	_build_side()

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	body.add_child(left)
	body.move_child(left, 0)
	var nav := HBoxContainer.new()
	left.add_child(nav)
	nav.add_child(HoloFrame.step_button(-1, tr("Previous design"), _page_preset))
	_preset_title = Inst.text("", 22, Color.WHITE, Inst.strong())
	_preset_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preset_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preset_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nav.add_child(_preset_title)
	nav.add_child(HoloFrame.step_button(1, tr("Next design"), _page_preset))
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	HoloFrame.instrument(frame)
	left.add_child(frame)
	_preview = LumiPreview.new(Vector2i(720, 720))
	_preview.custom_minimum_size = Vector2(240, 190)
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(_preview)
	_preview.show_style(edit)
	# The words have a set height: the picture keeps its size while they change, and the page (which
	# the Locker scales to what it needs) never depends on how a sentence happens to wrap.
	var words := Control.new()
	words.custom_minimum_size = Vector2(240, 94) * Settings.text_factor()
	left.add_child(words)
	var wv := VBoxContainer.new()
	wv.set_anchors_preset(Control.PRESET_FULL_RECT)
	wv.add_theme_constant_override("separation", 3)
	words.add_child(wv)
	_turn_hint = ModelPreview.turn_hint()
	wv.add_child(_turn_hint)
	words.resized.connect(_fit_words)
	_words = wv
	_bonus_l = _caption(15, UITheme.CREAM, wv)
	_info = _caption(14, UITheme.MUTED, wv)

	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(EDIT_W, 0)
	right.add_theme_stylebox_override("panel", Inst.box(Color(Inst.GRAPHITE, 0.62), Color(Inst.ICE, 0.12), 1, 12))
	body.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)
	_ed_title = Inst.text("", 20, Color.WHITE, Inst.strong())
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

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	vb.add_child(foot)
	foot.add_child(_foot_btn(tr("Randomize"), JOY_BUTTON_Y, _randomize))
	foot.add_child(_foot_btn(tr("Reset to preset"), -1, _reset))
	foot.add_child(_foot_btn(tr("Test laser"), JOY_BUTTON_X, func() -> void: _preview.demo_beam()))
	_status = Inst.text("", 14, UITheme.MUTED)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.resized.connect(_fit_status)
	foot.add_child(_status)
	_cancel_btn = _foot_btn(tr("Cancel"), -1, _cancel)
	foot.add_child(_cancel_btn)
	_done_btn = _foot_btn(tr("Done"), JOY_BUTTON_B, _done) if standalone else _foot_btn(tr("Wear look"), -1, _done)
	_done_btn.custom_minimum_size.x = 148
	Inst.primary(_done_btn)
	foot.add_child(_done_btn)
	# Left / right walk the footer: the D-pad's geometric search jumped from "Test laser" up into
	# the editor, so in the Locker a pad could not reach Cancel or Wear look.
	var fb: Array[Node] = foot.get_children().filter(func(n: Node) -> bool: return n is Button)
	for i: int in fb.size() - 1:
		(fb[i] as Button).focus_neighbor_right = fb[i].get_path_to(fb[i + 1])
		(fb[i + 1] as Button).focus_neighbor_left = fb[i + 1].get_path_to(fb[i])


## A centred line under the picture.
func _caption(px: int, col: Color, to: Control) -> Label:
	var l := Inst.text("", px, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	to.add_child(l)
	return l


## `pad`: the controller button that does the same (its badge shows on a controller only), or -1.
func _foot_btn(text: String, pad: int, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(118, 40)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	Inst.secondary(b)
	if pad >= 0:
		var g := PromptGlyph.new("#%d" % pad, 14)
		b.add_child(g)
		g.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		g.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		g.grow_vertical = Control.GROW_DIRECTION_BOTH
		g.offset_right = -8
		var fit := func(on: bool) -> void:
			g.visible = on
			for st: String in ["normal", "hover", "pressed"]:
				b.get_theme_stylebox(st).content_margin_right = 34 if on else 8
			b.update_minimum_size()
		fit.call(Settings.last_input_pad)
		g.visibility_changed.connect(b.queue_redraw)
		b.set_meta("pad_fit", fit)
		_pad_btns.append(b)
	return b


var _pad_btns: Array[Button] = []


func _on_device(pad: bool) -> void:
	for b: Button in _pad_btns:
		(b.get_meta("pad_fit") as Callable).call(pad)
	_fit_words.call_deferred()  # the hint under the picture has other words now


func _build_side() -> void:
	_order.clear()
	_side_entry("presets", tr("Presets"), "")
	_side_entry("looks", tr("Saved looks"), "")
	var group: String = ""
	for s: Dictionary in LumiStyle.slot_defs():
		var g: String = str(s.get("group", ""))
		if g != group:
			group = g
			var gl := Inst.text(tr(g).to_upper(), 12, UITheme.MUTED, Inst.strong())
			gl.custom_minimum_size = Vector2(0, 30)  # room above, so it belongs to the rows under it
			gl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			var gm := MarginContainer.new()
			gm.add_theme_constant_override("margin_left", 12)  # in line with the names below it
			gm.add_child(gl)
			_side.add_child(gm)
		_side_entry(str(s["id"]), tr(str(s["name"])), str(s.get("kind", "")))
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
	b.custom_minimum_size = Vector2(SIDE_W * Settings.text_factor() - 12, 32 * Settings.text_factor())
	b.accessibility_name = text
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 12
	hb.offset_right = -8
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	var l := Inst.text(text, 16, UITheme.CREAM)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(l)
	b.set_meta("label", l)
	if kind == "color":
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var chip := Panel.new()
		chip.custom_minimum_size = Vector2(26, 16)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(chip)
		_side_vals[slot] = chip
	elif kind != "":
		# The part's name shows whole; what he wears there gives way first.
		var v := Inst.text("", 14, UITheme.MUTED)
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(v)
		_side_vals[slot] = v
	b.pressed.connect(func() -> void: _select(slot))
	b.focus_entered.connect(func() -> void: _select(slot, false))
	_side.add_child(b)
	_side_btns[slot] = b
	_order.append(slot)


func _style_side() -> void:
	for slot: String in _side_btns:
		var b: Button = _side_btns[slot]
		var on: bool = slot == _slot
		var plain := StyleBoxEmpty.new()
		var look := Inst.row(on)
		b.add_theme_stylebox_override("normal", look["normal"] if on else plain)
		b.add_theme_stylebox_override("hover", look["hover"])
		b.add_theme_stylebox_override("pressed", look["hover"])
		(b.get_meta("label") as Label).add_theme_color_override("font_color", Inst.row_ink(on))
	for slot: String in _side_vals:
		var c: Control = _side_vals[slot]
		if c is Panel:
			c.add_theme_stylebox_override("panel", Inst.box(LumiStyle.col(edit, slot), Color(1, 1, 1, 0.25), 1, 0))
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
	if changed:
		_preview.look_at_part(CLOSE_UP.get(slot, 0.0))
		if slot == "laser":
			_preview.demo_beam()
	if focus_editor and _first_editor and is_instance_valid(_first_editor):
		_focus_editor.call_deferred(_first_editor.get_instance_id())
	if changed:
		_settle_scroll()


## A new page starts at its top, or at the chosen row further down. The rows get their real height
## a frame after they are made; a focus that came before that had scrolled the first one away.
func _settle_scroll() -> void:
	if not is_inside_tree():
		return
	var page := _slot
	for i: int in 2:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if page == _slot and is_instance_valid(_first_editor):
		var scroll := _editor.get_parent() as ScrollContainer
		scroll.scroll_vertical = 0
		scroll.ensure_control_visible(_first_editor)


## By instance id: a rebuild may free the control before this deferred call runs.
func _focus_editor(id: int) -> void:
	var target := instance_from_id(id) as Control
	if target != null and target == _first_editor and target.is_visible_in_tree():
		_quiet = true  # arriving on a page is not trying something on
		target.grab_focus()
		_quiet = false


## A locked design is "???" until it is earned; only the way to unlock it shows.
func _design_name(id: String) -> String:
	return tr(str(Designs.def(id).get("name", id)) if Designs.is_unlocked(id) else LumiStyle.LOCKED_NAME)


func _clear_editor() -> void:
	_end_trial()
	for c: Node in _editor.get_children():
		_editor.remove_child(c)
		c.queue_free()
	_hsv.clear()
	_hsv_lbl = null
	_first_editor = null


## The same page again after a choice: the scroll and the focus stay where they were.
func _rebuild_editor() -> void:
	var scroll := _editor.get_parent() as ScrollContainer
	var at := scroll.scroll_vertical
	var held: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var n := _choices().find(held)
	_build_editor()
	if n >= 0:
		var now := _choices()
		_first_editor = now[mini(n, now.size() - 1)]
		_quiet = true
		_first_editor.grab_focus()
		_quiet = false
	scroll.set_deferred("scroll_vertical", at)


## Everything in the editor that takes the focus, in reading order.
func _choices() -> Array[Control]:
	var out: Array[Control] = []
	for c: Node in _editor.find_children("*", "Control", true, false):
		if (c as Control).focus_mode == Control.FOCUS_ALL:
			out.append(c)
	return out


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


func _note(text: String, color: Color = UITheme.MUTED, size: int = 14) -> Label:
	var l := UITheme.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(EDIT_W - 40, 0)
	_editor.add_child(l)
	return l


## One choice. `chip`: a colour, the [paint, accent, light] of a design, or null. A locked row shows
## a lock there, what earns it below its name, and how far along you are.
func _row_btn(title: String, sub: String, chip: Variant, on: bool, locked: bool, count: String = "", progress: float = -1.0) -> Button:
	var b := LookRow.new(title, sub, chip if chip is Array else ([] if chip == null else [chip]), on, locked, count, progress)
	b.custom_minimum_size.x = EDIT_W - 40
	_editor.add_child(b)
	if _first_editor == null or on:
		_first_editor = b
	return b


class LookRow extends Button:
	var _box := MarginContainer.new()
	var _on: bool

	func _init(title: String, sub: String, colors: Array, on: bool, locked: bool, count: String, progress: float) -> void:
		_on = on
		accessibility_name = title if sub == "" else title + ". " + sub
		var look := Inst.row(on)
		for st: String in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(st, look["normal" if st == "normal" else "hover"])
		_box.set_anchors_preset(Control.PRESET_FULL_RECT)
		_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for m: Array in [["left", 12], ["right", 34 if on else 12], ["top", 7], ["bottom", 7]]:
			_box.add_theme_constant_override("margin_" + str(m[0]), m[1])
		add_child(_box)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		_box.add_child(hb)
		if locked or not colors.is_empty():
			var sw: Control = Swatch.new([Color(0.02, 0.06, 0.09)] if locked else colors, locked)
			sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(sw)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 1)
		hb.add_child(vb)
		var top := HBoxContainer.new()
		vb.add_child(top)
		var nm := _line(title, 16, UITheme.MUTED if locked else Inst.row_ink(on))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nm)
		if count != "":
			top.add_child(Inst.text(count, 13, UITheme.MUTED))
		if sub != "":
			vb.add_child(_line(sub, 14, UITheme.CREAM if locked else UITheme.MUTED))
		if progress >= 0.0:
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.max_value = 1.0
			bar.step = 0.001
			bar.value = progress
			bar.custom_minimum_size.y = 4
			bar.add_theme_stylebox_override("background", Inst.box(Color(0.015, 0.05, 0.075, 0.9), Color.TRANSPARENT, 0, 0))
			bar.add_theme_stylebox_override("fill", Inst.box(Inst.ICE, Color.TRANSPARENT, 0, 0))
			vb.add_child(bar)
		for c: Node in find_children("*", "Control", true, false):
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.minimum_size_changed.connect(_fit)
		_fit()

	func _line(t: String, px: int, col: Color) -> Label:
		var l := Inst.text(t, px, col)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return l

	## A long line wraps and the row grows with it.
	func _fit() -> void:
		custom_minimum_size.y = maxf(40.0, _box.get_combined_minimum_size().y)

	func _draw() -> void:
		if _on:  # the chosen one: a tick at the end
			var c := Vector2(size.x - 20.0, size.y * 0.5)
			draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-2, 4), c + Vector2(6, -5)]), Inst.ICE, 2.0, true)


## The arrows over the picture: the next design goes straight into the draft; a locked one shows as
## a silhouette with what earns it.
func _page_preset(step: int) -> void:
	var ids := LumiStyle.preset_ids()
	if ids.is_empty():
		return
	var id := ids[wrapi(_preset_at + step, 0, ids.size())]
	if Designs.is_unlocked(id):
		_end_trial()
		_set_style(LumiStyle.preset(id))
	else:
		Audio.play("click", 1.0, -10.0)
		_try_preset(id)
	if _slot == "presets" and Designs.is_unlocked(id):
		_rebuild_editor()


## On a small screen with long words the least needed lines give way whole: how to turn him, then
## the design's story. What a look does and what earns it always show.
func _fit_words() -> void:
	if _info == null:
		return
	var area := (_words.get_parent() as Control).size
	if area.x <= 1.0:
		return
	# Measured from the words: a hidden label keeps the height of the width it had before.
	var tall := func(l: Label) -> float:
		if l.text == "":
			return 0.0
		var px := l.get_theme_font_size("font_size")
		return l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, area.x, px).y + 4.0
	var bonus: float = tall.call(_bonus_l)
	var story: float = tall.call(_info)
	var needed: bool = _peek != "" or _hinting
	_info.visible = story > 0.0 and (needed or bonus + story <= area.y)
	_turn_hint.visible = bonus + (story if _info.visible else 0.0) + float(tall.call(_turn_hint)) <= area.y


## Said beside the button only where it fits whole: the amber button says the same.
func _fit_status() -> void:
	var font := _status.get_theme_font("font")
	var say := tr("Unsaved changes") if _changed() else ""
	_status.text = say if font.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, _status.get_theme_font_size("font_size")).x < _status.size.x else ""


func _changed() -> bool:
	return not LumiStyle.same(edit, _orig) or _looks_only != Designs.looks_only()


## Trying on (hover or a controller's focus) changes only the turntable. A press edits the draft.
## Wearing it remains a separate action.
func _try_preset(id: String) -> void:
	_end_trial()
	if not Designs.is_unlocked(id):
		_peek = id
		_preview.blackout(true)
	else:
		_trial = LumiStyle.preset(id)
		_dirty = true
		_preview.show_front()
	_refresh_caption()


## One part or colour tried on over the draft.
func _try_value(slot: String, v: Variant) -> void:
	_end_trial()
	_trial = edit.duplicate(true)
	LumiStyle.set_value(_trial, slot, v)
	_dirty = true
	_preview.show_front()


func _end_trial() -> void:
	_preview.blackout(false)
	_peek = ""
	if not _trial.is_empty():
		_trial = {}
		_dirty = true
	_refresh_caption()


func _preset_of(style: Dictionary) -> String:
	return str(style.get("preset", style["bonus"]))


## The words round the picture always speak of the look on show: its name, what it does, its story.
func _refresh_caption() -> void:
	_hinting = false
	var look: Dictionary = edit if _trial.is_empty() else _trial
	var id := _preset_of(look) if _peek == "" else _peek
	_preset_at = maxi(0, LumiStyle.preset_ids().find(id))  # the arrows go on from the look on show
	var own: bool = _peek == "" and not LumiStyle.same(look, LumiStyle.preset(id))
	_preset_title.text = tr("Your own look") if own else _design_name(id)
	_info.add_theme_color_override("font_color", UITheme.GOLD if _peek != "" else UITheme.MUTED)
	if _peek != "":
		_bonus_l.text = Designs.progress_text(id)
		_info.text = Designs.unlock_text(id)
		_fit_words()
		return
	_bonus_l.text = tr("Looks only (no bonuses)") if _looks_only else tr("Bonus: %s") % Designs.buff_text(str(look["bonus"]))
	_info.text = "" if own else tr(str(Designs.def(id).get("desc", "")))
	_fit_words()


## Hovering (mouse) or stepping onto (controller) a choice tries it on; leaving ends it.
func _on_try(b: Button, enter: Callable) -> void:
	b.mouse_entered.connect(enter)
	b.focus_entered.connect(func() -> void:
		if not _quiet:
			enter.call())
	b.mouse_exited.connect(_end_trial)
	b.focus_exited.connect(_end_trial)


func _build_presets() -> void:
	for id: String in LumiStyle.preset_ids():
		var unlocked: bool = Designs.is_unlocked(id)
		var sub: String = tr(str(Designs.def(id).get("tagline", ""))) if unlocked else Designs.unlock_text(id)
		var on: bool = unlocked and LumiStyle.same(edit, LumiStyle.preset(id))
		var look := LumiStyle.preset(id)
		var b := _row_btn(_design_name(id), sub, [LumiStyle.col(look, "paint"), LumiStyle.col(look, "accent"), LumiStyle.col(look, "glow")], on, not unlocked,
			"" if unlocked else Designs.progress_text(id), -1.0 if unlocked else Designs.progress(id))
		b.pressed.connect(func() -> void:
			if not Designs.is_unlocked(id):
				_locked_feedback(Designs.unlock_text(id), Designs.progress(id))
				return
			_set_style(LumiStyle.preset(id))
			_rebuild_editor())
		_on_try(b, _try_preset.bind(id))


func _build_colors() -> void:
	var cur: Color = LumiStyle.col(edit, _slot)
	var sw_on: Dictionary = LumiStyle.swatch_for(cur)
	var name_l := _note(tr(str(sw_on.get("name", "Custom"))) if not sw_on.is_empty() else tr("Custom colour"), UITheme.CREAM, 15)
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
		b.custom_minimum_size = Vector2(44, 44)
		b.tooltip_text = tr(str(s.get("name", id))) if unlocked else tr(LumiStyle.LOCKED_NAME)
		for st: String in ["normal", "hover", "pressed", "focus"]:
			var lit: bool = st in ["hover", "focus"]
			var sb := UITheme.box(c if unlocked else Color(0.02, 0.06, 0.09), Color.WHITE if on else (Color(1, 1, 1, 0.75) if lit else Color(1, 1, 1, 0.1)), 3 if on else (2 if lit else 1), 22, 0)
			b.add_theme_stylebox_override(st, sb)
		if not unlocked:
			HoloFrame.mark_locked(b)
		grid.add_child(b)
		if _first_editor == null or on:
			_first_editor = b
		var u: Dictionary = s.get("unlock", {})
		var key: String = LumiStyle.key_of("swatch", id)
		var chosen_name := name_l.text
		_on_try(b, func() -> void:
			var open := LumiStyle.swatch_unlocked(id)
			name_l.text = tr(str(s.get("name", id))) if open else tr(LumiStyle.LOCKED_NAME)
			if open:
				_try_value(_slot, c)
			else:
				_end_trial()
				_hint(_lock_line(LumiStyle.unlock_text(u), LumiStyle.unlock_progress(u, key))))
		b.mouse_exited.connect(func() -> void: name_l.text = chosen_name)
		b.focus_exited.connect(func() -> void: name_l.text = chosen_name)
		b.pressed.connect(func() -> void:
			if not LumiStyle.swatch_unlocked(id):
				if u.has("cost") and LumiStyle.buy("swatch", id):
					Audio.play("buy", 1.2, -4.0)
				else:
					_locked_feedback(LumiStyle.unlock_text(u), LumiStyle.unlock_progress(u, key))
					return
			_set_value(_slot, c)
			_rebuild_editor())
	# Advanced HSV picker.
	var adv_u: Dictionary = (LumiStyle.data().get("advanced", {}) as Dictionary).get("unlock", {})
	var sep := HSeparator.new()
	_editor.add_child(sep)
	if not LumiStyle.advanced_unlocked():
		var b2 := _row_btn(tr("Advanced colour picker"), LumiStyle.unlock_text(adv_u), null, false, true)
		b2.pressed.connect(func() -> void:
			if LumiStyle.buy("", "advanced_picker"):
				Audio.play("buy", 1.2, -4.0)
				_adv_open = true
				_rebuild_editor()
			else:
				_locked_feedback(LumiStyle.unlock_text(adv_u), LumiStyle.unlock_progress(adv_u, "advanced_picker")))
		return
	var tg := CheckButton.new()
	tg.text = tr("Advanced (hue, saturation, brightness)")
	tg.button_pressed = _adv_open
	tg.focus_mode = Control.FOCUS_ALL
	tg.toggled.connect(func(on: bool) -> void:
		_adv_open = on
		_rebuild_editor())
	_editor.add_child(tg)
	if not _adv_open:
		return
	var names: Array[String] = [tr("Hue"), tr("Saturation"), tr("Brightness")]
	var vals: Array[float] = [cur.h, cur.s, cur.v]
	for i: int in 3:
		var row := HBoxContainer.new()
		_editor.add_child(row)
		var l := UITheme.label(names[i], 14, UITheme.MUTED)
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
	_hsv_lbl = _note("#" + cur.to_html(false), UITheme.MUTED, 13)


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
		var how := "" if unlocked else LumiStyle.unlock_text(u)
		var far := LumiStyle.unlock_progress(u, key)
		var b := _row_btn(tr(str(o.get("name", id))) if unlocked else tr(LumiStyle.LOCKED_NAME), how, null, on, not unlocked, "", -1.0 if unlocked else far)
		_on_try(b, func() -> void:
			if LumiStyle.option_unlocked(_slot, id):
				_try_value(_slot, id)
			else:
				_end_trial()
				_hint(_lock_line(how, far)))
		b.pressed.connect(func() -> void:
			if not LumiStyle.option_unlocked(_slot, id):
				if u.has("cost") and LumiStyle.buy(_slot, id):
					Audio.play("buy", 1.2, -4.0)
				else:
					_locked_feedback(LumiStyle.unlock_text(u), LumiStyle.unlock_progress(u, key))
					return
			_set_value(_slot, id)
			_rebuild_editor())


func _build_wear() -> void:
	_note(tr("How weathered the paint looks: fresh from the ark, or three hundred years of dust."))
	var row := HBoxContainer.new()
	_editor.add_child(row)
	row.add_child(UITheme.label(tr("Fresh"), 14, UITheme.MUTED))
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = float(edit.get("wear", 0.6))
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sl)
	row.add_child(UITheme.label(tr("Weathered"), 14, UITheme.MUTED))
	sl.value_changed.connect(func(v: float) -> void: _set_value("wear", v))
	_first_editor = sl


func _build_bonus() -> void:
	_note(tr("A custom look can use the bonus of any design you have unlocked."))
	for id: String in Designs.ids():
		var unlocked: bool = Designs.is_unlocked(id)
		var on: bool = str(edit["bonus"]) == id
		var sub: String = Designs.buff_text(id) if unlocked else Designs.unlock_text(id)
		var b := _row_btn(_design_name(id), sub, PatchModel.glow_of(id), on, not unlocked,
			"" if unlocked else Designs.progress_text(id), -1.0 if unlocked else Designs.progress(id))
		b.pressed.connect(func() -> void:
			if not Designs.is_unlocked(id):
				_locked_feedback(Designs.unlock_text(id), Designs.progress(id))
				return
			_set_value("bonus", id)
			_rebuild_editor())
	var looks := CheckButton.new()
	looks.text = tr("Looks only (no bonuses)")
	looks.button_pressed = _looks_only
	looks.focus_mode = Control.FOCUS_ALL
	looks.toggled.connect(func(on: bool) -> void:
		_looks_only = on
		Audio.play("click", 1.0, -6.0)
		_refresh_caption()
		_update_status())
	_editor.add_child(looks)


func _build_looks() -> void:
	_note(tr("Keep up to %d looks. Load one to try it on, then press Wear look.") % LumiStyle.MAX_LOOKS)
	for i: int in LumiStyle.MAX_LOOKS:
		var lk: Dictionary = LumiStyle.look(i)
		var nm: String = str(lk.get("name", "")) if not lk.is_empty() else ""
		if nm == "" and not lk.is_empty():
			nm = tr("Look %d") % (i + 1)
		# One line when it fits, else the buttons go under the name.
		var line := HFlowContainer.new()
		line.add_theme_constant_override("h_separation", 6)
		line.add_theme_constant_override("v_separation", 4)
		_editor.add_child(line)
		var who := HBoxContainer.new()
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.add_theme_constant_override("separation", 6)
		line.add_child(who)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		line.add_child(row)
		if not lk.is_empty():
			var chip: Control = Swatch.new([LumiStyle.col(lk, "paint"), LumiStyle.col(lk, "accent"), LumiStyle.col(lk, "glow")])
			chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			who.add_child(chip)
		var l := UITheme.label("%d.  %s" % [i + 1, nm if nm != "" else tr("Empty")], 15, UITheme.CREAM if not lk.is_empty() else UITheme.MUTED)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.add_child(l)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ld := Button.new()
		ld.text = tr("Load", "saved look")
		ld.visible = not lk.is_empty()
		ld.pressed.connect(func() -> void:
			var saved := LumiStyle.look(i)
			if not LumiStyle.allowed(saved):
				_hint(tr("Part of this look is still locked."))
				return
			_set_style(saved)
			_rebuild_editor())
		ld.mouse_entered.connect(func() -> void:
			var saved := LumiStyle.look(i)
			if LumiStyle.allowed(saved):
				_trial = LumiStyle.normalize(saved)
				_dirty = true
				_refresh_caption())
		ld.mouse_exited.connect(_end_trial)
		row.add_child(ld)
		var sv := Button.new()
		sv.text = tr("Save here")
		sv.pressed.connect(func() -> void:
			LumiStyle.save_look(i, edit, tr("Look %d") % (i + 1))
			Audio.play("buy", 1.3, -6.0)
			_rebuild_editor())
		row.add_child(sv)
		var cl := Button.new()
		cl.text = tr("Clear", "saved look")
		cl.visible = not lk.is_empty()
		cl.pressed.connect(func() -> void:
			LumiStyle.delete_look(i)
			Audio.play("click", 0.8, -6.0)
			_rebuild_editor())
		row.add_child(cl)
		if _first_editor == null:
			_first_editor = sv


func _lock_line(how: String, p: float) -> String:
	if p > 0.0 and p < 1.0:
		return tr("Locked: %s") % how + "  (%d%%)" % int(p * 100.0)
	return tr("Locked: %s") % how


func _locked_feedback(how: String, p: float) -> void:
	Audio.play("error", 1.0, -6.0)
	_hint(_lock_line(how, p))


## Why something can't be worn yet, in amber under the picture.
func _hint(text: String) -> void:
	_hinting = true
	_info.text = text
	_info.add_theme_color_override("font_color", UITheme.GOLD)
	_fit_words()


# --- Editing ----------------------------------------------------------------------------------

func _set_value(slot: String, v: Variant) -> void:
	LumiStyle.set_value(edit, slot, v)
	_dirty = true
	_preview.show_front()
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
	_end_trial()
	_set_style(LumiStyle.randomized(_rng, edit))
	_rebuild_editor()
	_preview.demo_beam()


func _reset() -> void:
	_set_style(LumiStyle.preset(str(edit.get("preset", edit["bonus"]))))
	_select("presets")


func _update_status() -> void:
	var changed := _changed()
	_fit_status()
	if not standalone:  # amber only when there is something new to put on him
		_done_btn.disabled = not changed
		_cancel_btn.disabled = not changed
	if _trial.is_empty() and _peek == "":
		_refresh_caption()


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
		Audio.play("error", 1.0, -6.0)
		_hint(tr("Part of this look is still locked."))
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
		if changed:
			_preview.celebrate()


func _cancel() -> void:
	if standalone:
		_close()
		return
	_looks_only = Designs.looks_only()
	_set_style(LumiStyle.current())
	_dirty = true
	_rebuild_editor()
	closed.emit()


func _close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if not standalone:
		# Hosted: the Locker owns Esc and LB / RB; only the pad shortcuts are ours.
		_shortcut(event)
		return
	if Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause"):
		_done()
		get_viewport().set_input_as_handled()
	elif Settings.just_pressed(event, "open_globe"):
		get_viewport().set_input_as_handled()
	elif Settings.just_pressed(event, "ui_tab_next") or Settings.just_pressed(event, "ui_tab_prev"):
		var i: int = maxi(0, _order.find(_slot))
		var n: int = _order.size()
		var nxt: String = _order[(i + (1 if Settings.just_pressed(event, "ui_tab_next") else n - 1)) % n]
		_select(nxt, false)
		(_side_btns[nxt] as Button).grab_focus()
		get_viewport().set_input_as_handled()
	else:
		_shortcut(event)


## Y and X are quick ways to two buttons of the footer. A player who made one of them Confirm, Back
## or a tab button (Settings > More controls) keeps that, and has the buttons.
func _shortcut(event: InputEvent) -> void:
	var jb := event as InputEventJoypadButton
	if jb == null or not jb.pressed:
		return
	for action: String in ["ui_accept", "ui_cancel", "ui_tab_next", "ui_tab_prev", "pause"]:
		if jb.is_action(action):
			return
	if jb.button_index == JOY_BUTTON_Y:
		_randomize()
	elif jb.button_index == JOY_BUTTON_X:
		_preview.demo_beam()
	else:
		return
	get_viewport().set_input_as_handled()
