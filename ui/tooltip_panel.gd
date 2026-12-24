class_name TipPanel
extends CanvasLayer
## [focus] The one tooltip of the game (Godot's own popup is made invisible by the theme). It reads
## a control's tooltip_text: one line is a plain tip; with more lines the first is the title, the
## next the body and a third a short cost / key line (TipPanel.text(title, body, foot) builds it).
## On a disabled button the last line is the reason it can't be pressed, in soft red.
## - shows after DELAY s on the hovered control (mouse) or the focused one (keys / pad);
## - fades in, wraps at MAX_W, sits under the control (else above, right, left), never on it and
##   never off the screen; follows it if it moves; goes on a click, a step or when it hides.

const DELAY: float = 0.4
const FADE: float = 0.12
const MAX_W: float = 300.0
const GAP: float = 6.0
const EDGE: float = 8.0
const TITLE_PX: int = 15
const BODY_PX: int = 14
const FOOT_PX: int = 13
const BODY_COL := Color(0.74, 0.76, 0.76)
const FOOT_COL := Color(0.84, 0.82, 0.76)  # the cost / key line: plain, amber stays for the one next step
const NO_COL := Color(1.0, 0.62, 0.52)

var _panel: PanelContainer
var _box: VBoxContainer
var _title: Label
var _body: Label
var _foot: Label
var _target: Control = null
var _shown_for: Control = null
var _since_ms: int = 0
var _sig: String = ""
var _alpha: float = 0.0
var _muted: Control = null  # clicked: no tip again until the pointer leaves it


## Tooltip text with a title, a body line and an optional cost / key line.
static func text(title: String, body: String = "", foot: String = "") -> String:
	var out: PackedStringArray = [title]
	if body != "":
		out.append(body)
	if foot != "":
		if body == "":
			out.append(" ")
		out.append(foot)
	return "\n".join(out)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 12
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.theme = UITheme.get_theme()
	_panel.add_theme_stylebox_override("panel", UITheme.tip_box())
	_panel.visible = false
	add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 2)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_box)
	_title = _line(TITLE_PX, UITheme.CREAM)
	_body = _line(BODY_PX, BODY_COL)
	_foot = _line(FOOT_PX, FOOT_COL)


func _line(px: int, col: Color) -> Label:
	var l: Label = UITheme.label("", px, col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("shadow_outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(l)
	return l


## The control the tip is shown for (null when none).
func showing() -> Control:
	return _shown_for if _panel.visible and is_instance_valid(_shown_for) else null


## The panel's rectangle on the screen canvas (for tests and audits).
func panel_rect() -> Rect2:
	return Rect2(_panel.position, _panel.size)


func tip_lines() -> PackedStringArray:
	return PackedStringArray([_title.text, _body.text, _foot.text])


func line_colors() -> Array[Color]:
	return [_title.get_theme_color("font_color"), _body.get_theme_color("font_color"), _foot.get_theme_color("font_color")]


func _input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb and mb.pressed:
		_muted = _target
		_hide()
	elif event is InputEventKey or event is InputEventJoypadButton:
		if event.is_pressed() and not event.is_echo():
			_since_ms = Time.get_ticks_msec()  # a step: wait again before the next tip
			if _panel.visible and not UIFeel.pointer_mode():
				_hide()


## The control whose tip applies under the mouse: the hovered one, or a parent the mouse passes to.
static func tip_owner(c: Control) -> Control:
	while c != null:
		if c.tooltip_text != "":
			return c if not repeats_label(c) else null
		if c.mouse_filter != Control.MOUSE_FILTER_PASS:
			return null
		c = c.get_parent() as Control
	return null


## A tip that only repeats the button's own label, which shows in full, says nothing (some screens
## set the label as the tip for when a long translation is cut short).
static func repeats_label(c: Control) -> bool:
	var b: Button = c as Button
	if b == null or b.tooltip_text.strip_edges() != b.text.strip_edges():
		return false
	var font: Font = b.get_theme_font("font")
	var px: int = b.get_theme_font_size("font_size")
	var w: float = font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var sb: StyleBox = b.get_theme_stylebox("normal")
	var room: float = b.size.x - (sb.get_minimum_size().x if sb else 0.0)
	if b.icon:
		room -= b.icon.get_width() + b.get_theme_constant("h_separation")
	return w <= room + 0.5


func _pick() -> Control:
	var vp: Viewport = get_viewport()
	if vp == null:
		return null
	if UIFeel.pointer_mode():
		if vp.gui_is_dragging() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			return null
		var h: Control = tip_owner(vp.gui_get_hovered_control())
		if h != null and h == _muted:
			return null
		_muted = null
		return h
	var f: Control = vp.gui_get_focus_owner()
	if f == null or not f.has_focus(true) or f.tooltip_text == "" or repeats_label(f):
		return null
	return f


func _process(delta: float) -> void:
	var t: Control = _pick()
	if t != null and (not t.is_visible_in_tree() or t.is_queued_for_deletion()):
		t = null
	if t != _target:
		_target = t
		_since_ms = Time.get_ticks_msec()
		if _panel.visible:
			_hide()
	if _target == null:
		if _panel.visible:  # its control was freed with its screen: a freed one compares equal to null
			_hide()
		return
	if not _panel.visible:
		if Time.get_ticks_msec() - _since_ms < int(DELAY * 1000.0):
			return
		_shown_for = _target
		_sig = ""
		_alpha = 0.0
		_panel.visible = true
		visible = true  # a screen may have hidden the layers under it (HoloFrame.hide_hud)
	_fill(_target)
	_place(_target)
	_alpha = minf(1.0, _alpha + delta / FADE)
	_panel.modulate.a = _alpha * UIFeel.shown_alpha(_target)


func _hide() -> void:
	_panel.visible = false
	_shown_for = null
	_alpha = 0.0


func _fill(c: Control) -> void:
	var raw: String = c.tooltip_text
	var off: bool = c is BaseButton and (c as BaseButton).disabled
	var sig: String = raw + ("|off" if off else "")
	if sig == _sig:
		return
	_sig = sig
	var lines: PackedStringArray = []
	for s: String in raw.split("\n"):
		lines.append(s.strip_edges())
	while not lines.is_empty() and lines[lines.size() - 1] == "":
		lines.remove_at(lines.size() - 1)
	var mode: Node.AutoTranslateMode = c.tooltip_auto_translate_mode
	for l: Label in [_title, _body, _foot]:
		l.auto_translate_mode = mode
		l.text = ""
		l.visible = false
	if lines.size() == 1:
		_put(_title, lines[0], NO_COL if off else UITheme.CREAM)
	elif lines.size() >= 2:
		_put(_title, lines[0], UITheme.CREAM)
		var foot: String = lines[lines.size() - 1] if lines.size() >= 3 else ""
		var body: String = " ".join(lines.slice(1, lines.size() - 1 if lines.size() >= 3 else lines.size())).strip_edges()
		_put(_body, body, NO_COL if off and foot == "" else BODY_COL)
		_put(_foot, foot, NO_COL if off else FOOT_COL)
	# Width: the longest line, up to MAX_W (then it wraps).
	var w: float = 0.0
	for l: Label in [_title, _body, _foot]:
		if l.visible:
			var px: int = l.get_theme_font_size("font_size")
			w = maxf(w, l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 2.0)
	w = minf(ceilf(w), MAX_W)
	for l: Label in [_title, _body, _foot]:
		l.custom_minimum_size.x = w
	_panel.reset_size()


static func _put(l: Label, s: String, col: Color) -> void:
	l.text = s
	l.visible = s != ""
	l.add_theme_color_override("font_color", col)


## Under the control, else above, else to its right, else its left; inside the screen.
func _place(c: Control) -> void:
	var tr_: Rect2 = UIFeel.screen_rect(c)
	if tr_.size.x <= 0.5:
		tr_ = c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
	var scr: Rect2 = get_viewport().get_visible_rect()
	_panel.reset_size()
	var sz: Vector2 = _panel.get_combined_minimum_size()
	_panel.size = sz
	layer = clampi(UIFeel.layer_of(c) + 1, -127, 127)
	var ax: float = tr_.position.x
	if UIFeel.pointer_mode() and tr_.size.x > sz.x * 1.5:
		ax = clampf(get_viewport().get_mouse_position().x - 16.0, tr_.position.x, tr_.end.x - sz.x)
	var spots: Array[Vector2] = [
		Vector2(ax, tr_.end.y + GAP),
		Vector2(ax, tr_.position.y - GAP - sz.y),
		Vector2(tr_.end.x + GAP, tr_.position.y),
		Vector2(tr_.position.x - GAP - sz.x, tr_.position.y),
	]
	var best: Vector2 = spots[0]
	var found: bool = false
	for p: Vector2 in spots:
		var q: Vector2 = _clamp(p, sz, scr)
		if not Rect2(q, sz).intersects(tr_.grow(-1.0)):
			best = q
			found = true
			break
	if not found:
		best = _clamp(spots[0], sz, scr)
	_panel.position = best.round()


static func _clamp(p: Vector2, sz: Vector2, scr: Rect2) -> Vector2:
	return Vector2(clampf(p.x, scr.position.x + EDGE, maxf(scr.position.x + EDGE, scr.end.x - EDGE - sz.x)),
		clampf(p.y, scr.position.y + EDGE, maxf(scr.position.y + EDGE, scr.end.y - EDGE - sz.y)))
