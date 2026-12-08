class_name KeyLabel
extends Label
## [keys] A Label whose keys are real badges inline: "Hold {scoop} to pick up trash" shows the
## scoop's binding as the same keycap / mouse / pad button art as every other prompt (PromptGlyph),
## in the line, wrapping with the words. The badge follows the device in use and a rebind at once.
## It stays a Label for everyone else: `text` is the line as words ("Hold [LMB] to pick up
## trash"), so tools, tests and the Label's own size and line count read as before; the Label's own
## letters are hidden (visible_characters 0 after shaping) and the line is drawn here instead,
## with the theme's font, colour, shadow halo and outline.
## Set the line with set_keyed(); setting `text` directly makes it a plain Label again.

var _src: String = ""
var _plain: String = ""
var _parts: Array = []
var _use_keys: bool = false  # set_keyed was the last writer (not a plain `text =`)
var _keyed: bool = false  # ... and its line has keys: badges are drawn
var _own: bool = false  # our own `text` write (not a caller's)
var _para: TextParagraph
var _para_sig: String = ""
## Object key -> [action, spec] for the laid-out line.
var _objs: Dictionary = {}
## The custom minimum height KeyLabel set itself (-1 = none) and the caller's own, restored when
## the badges' lines no longer need more room than the words.
var _min_set: float = -1.0
var _min_user: float = 0.0


func _init() -> void:
	visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING


## A KeyLabel styled like UITheme.label.
static func make(t: String = "", px: int = 20, color: Color = UITheme.CREAM) -> KeyLabel:
	var l := KeyLabel.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.set_keyed(t)
	return l


func _ready() -> void:
	Settings.input_device_changed.connect(_on_device)
	Settings.changed.connect(_relabel)


func _on_device(_pad: bool) -> void:
	_relabel()


## The line with its keys ("{action}" tokens or [key=action]NAME[/key] marks). Cheap to call
## every frame with the same line.
func set_keyed(t: String) -> void:
	if _use_keys and t == _src and text == _plain:
		return
	_use_keys = true
	_src = t
	_relabel()


## The line as last given to set_keyed (or the plain text when set directly).
func keyed() -> String:
	return _src if _use_keys else text


## True while badges are drawn (the line has keys).
func is_keyed() -> bool:
	return _keyed


func _relabel() -> void:
	if not _use_keys:
		return  # a plain Label someone else writes to
	_parts = KeyText.parts(_src)
	_keyed = _parts.any(func(p: Array) -> bool: return p[0] == "key")
	_plain = KeyText.plain(_src) if _keyed else _src
	_own = true
	text = _plain
	_own = false
	visible_characters = 0 if _keyed else -1
	_para_sig = ""
	if not _keyed:
		_restore_min()
	queue_redraw()


func _set(prop: StringName, value: Variant) -> bool:
	if prop == &"text" and not _own and (not _use_keys or str(value) != _plain):  # a caller's plain words: no badges
		_unkey()
	return false


func _unkey() -> void:
	_use_keys = false
	_keyed = false
	_parts = []
	_plain = ""
	visible_characters = -1
	_restore_min()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_THEME_CHANGED:
		_para_sig = ""


# --- Layout and drawing ----------------------------------------------------------------------

func _px() -> int:
	return get_theme_font_size("font_size")


func _break_flags() -> int:
	match autowrap_mode:
		TextServer.AUTOWRAP_ARBITRARY:
			return TextServer.BREAK_MANDATORY | TextServer.BREAK_GRAPHEME_BOUND | TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES
		TextServer.AUTOWRAP_WORD:
			return TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES
		TextServer.AUTOWRAP_WORD_SMART:
			return TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES
	return TextServer.BREAK_MANDATORY


func _layout() -> void:
	var style: StyleBox = get_theme_stylebox("normal")
	var w: float = size.x - style.get_minimum_size().x
	var pad: bool = Settings.last_input_pad
	var sig: String = "%d|%d|%s|%d|%d|%d|%s" % [int(w), _px(), str(pad), autowrap_mode, max_lines_visible, text_overrun_behavior, _src]
	if sig == _para_sig and _para:
		return
	_para_sig = sig
	_para = TextParagraph.new()
	_para.break_flags = _break_flags()
	_para.width = w if (autowrap_mode != TextServer.AUTOWRAP_OFF or clip_text or text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING) else -1.0
	_para.max_lines_visible = max_lines_visible
	_para.text_overrun_behavior = text_overrun_behavior
	_para.line_spacing = float(get_theme_constant("line_spacing"))
	_objs.clear()
	var f: Font = get_theme_font("font")
	var px: int = _px()
	var bh: float = float(PromptGlyph.badge_h(px))
	var n: int = 0
	for p: Array in _parts:
		if p[0] == "text":
			_para.add_string(str(p[1]), f, px)
		else:
			var sp: Dictionary = PromptGlyph.spec_for(str(p[1]), pad)
			var key: String = "k%d" % n
			n += 1
			_objs[key] = sp
			# A thin space each side so a badge never touches a letter.
			_para.add_object(key, Vector2(PromptGlyph.badge_w(sp, px) + 4.0, bh), INLINE_ALIGNMENT_CENTER, 1)


## The lines' total height (for a caller that needs it; the Label's own measure is from `text`).
func keyed_height() -> float:
	if not _keyed:
		return 0.0
	_layout()
	var h: float = 0.0
	for i: int in _para.get_line_count():
		h += _para.get_line_size(i).y
	return h + maxf(0.0, _para.get_line_count() - 1.0) * float(get_theme_constant("line_spacing"))


func _draw() -> void:
	if not _keyed:
		return
	if text != _plain:  # written to behind our back (set_text()): plain from here on
		_unkey.call_deferred()
		return
	_layout()
	var ci: RID = get_canvas_item()
	var style: StyleBox = get_theme_stylebox("normal")
	var px: int = _px()
	var f: Font = get_theme_font("font")
	var col: Color = get_theme_color("font_color")
	var sh_col: Color = get_theme_color("font_shadow_color")
	var sh_ofs := Vector2(get_theme_constant("shadow_offset_x"), get_theme_constant("shadow_offset_y"))
	var sh_out: int = get_theme_constant("shadow_outline_size")
	var out_col: Color = get_theme_color("font_outline_color")
	var out_sz: int = get_theme_constant("outline_size")
	var ls: float = float(get_theme_constant("line_spacing"))
	var lines: int = _para.get_line_count()
	if max_lines_visible >= 0:
		lines = mini(lines, max_lines_visible)
	var total: float = 0.0
	for i: int in lines:
		total += _para.get_line_size(i).y + (ls if i > 0 else 0.0)
	var y: float = style.get_offset().y
	match vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			y = roundf((size.y - total) * 0.5)
		VERTICAL_ALIGNMENT_BOTTOM:
			y = size.y - total - style.get_margin(SIDE_BOTTOM)
	var cap_mid: float = float(px) * PromptGlyph.CAP * 0.5
	for i: int in lines:
		var lw: float = _para.get_line_size(i).x
		var x: float = style.get_offset().x
		match horizontal_alignment:
			HORIZONTAL_ALIGNMENT_CENTER:
				x = floorf((size.x - lw) * 0.5)
			HORIZONTAL_ALIGNMENT_RIGHT:
				x = size.x - style.get_margin(SIDE_RIGHT) - lw
		var pos := Vector2(x, y)
		if sh_col.a > 0.0:
			if sh_out > 0:
				_para.draw_line_outline(ci, pos + sh_ofs, i, sh_out, sh_col)
			_para.draw_line(ci, pos + sh_ofs, i, sh_col)
		if out_sz > 0 and out_col.a > 0.0:
			_para.draw_line_outline(ci, pos, i, out_sz, out_col)
		_para.draw_line(ci, pos, i, col)
		var base: float = y + _para.get_line_ascent(i)
		for key: Variant in _para.get_line_objects(i):
			var r: Rect2 = _para.get_line_object_rect(i, key)
			var sp: Dictionary = _objs.get(str(key), {})
			if sp.is_empty():
				continue
			var bw: float = PromptGlyph.badge_w(sp, px)
			var bh: float = float(PromptGlyph.badge_h(px))
			var br := Rect2(Vector2(roundf(x + r.position.x + 2.0), roundf(base - cap_mid - bh * 0.5)), Vector2(bw, bh))
			PromptGlyph.draw_badge(self, br, sp, Color(UITheme.CREAM, col.a), PromptGlyph.inner_px(px))
		y += _para.get_line_size(i).y + ls
	_ensure_height(total + style.get_minimum_size().y)


## The badges' line can wrap a touch differently from `text`: never let it spill out of the box,
## and give the room back when a later line needs less (the caller's own minimum stays).
func _ensure_height(h: float) -> void:
	var cm: Vector2 = custom_minimum_size
	if _min_set < 0.0 or absf(cm.y - _min_set) > 0.01:
		_min_user = cm.y  # set by the caller, not by us
	var want: float = _min_user
	if h > get_minimum_size().y + 0.5:
		want = maxf(_min_user, ceilf(h))
	if absf(want - cm.y) > 0.01:
		_min_set = want
		set_deferred("custom_minimum_size", Vector2(cm.x, want))


func _restore_min() -> void:
	if _min_set >= 0.0 and absf(custom_minimum_size.y - _min_set) <= 0.01 and absf(_min_set - _min_user) > 0.01:
		custom_minimum_size = Vector2(custom_minimum_size.x, _min_user)
	_min_set = -1.0
