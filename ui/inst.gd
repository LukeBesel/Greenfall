class_name Inst
extends RefCounted
## [g7] The one look of every panel: an instrument of the Settlers' hardware, not a hologram
## (docs/ART_DIRECTION.md section 7). Graphite panels with a hairline edge, cream text, amber for
## the one thing to do, signal red for "no", living green for "clean". No cyan (it is Lumi's), no
## glow, no gradients, no scanlines or brackets. Every screen builds its panels, headers, tabs,
## rows and buttons here, so a change of look is a change in this file.
##
## Chosen 8 Dec (main session; the owner may still veto): "b" for every screen, and the lighter
## glass chips of "a" for the in-play HUD (`chip`, `chip_fill`: the goal card, WREN's line, the
## hotbar, the key hints), whatever the variant. `--ui-style=a` stays for comparison:
##   a  "glass":    dark graphite glass, hairline edges, text tabs with an amber underline, rows
##                  divided by hairlines, the selected row marked by an amber bar.
##   b  "hardware": painted plates like the bench and the pod: an off-white header plate with a
##                  stencilled name and one orange band, key-like tabs, rows as plates with seams,
##                  the selected row an off-white plate.

const GRAPHITE := Color("#2b2d30")
const SHELL := Color("#d9d2c4")  # Settler white
const ORANGE := Color("#d9772b")  # the one service band
const AMBER := Color("#ffb342")  # your next step / you can use this
const RED := Color("#e2472f")  # no / danger
const GREEN := Color("#8fa24e")  # clean
const CREAM := Color(0.9, 0.9, 0.87)
const MUTED := Color(0.62, 0.63, 0.61)
const DIM := Color(0.44, 0.45, 0.45)
const LINE := Color(1, 1, 1, 0.14)
const INK := Color(0.09, 0.085, 0.08)  # text on amber and on the off-white plates
const GAP: int = 8

static var _variant: String = ""
static var _stencil: FontVariation
static var _strong: FontVariation


static func variant() -> String:
	if _variant == "":
		_variant = DevHooks.get_s("ui-style", "b") if DevHooks.has("ui-style") else "b"
	return _variant


static func b() -> bool:
	return variant() == "b"


static func radius() -> int:
	return 4 if b() else 2


## Panel fill. `solid` panels hold text over the world (always enough contrast); HUD chips are a
## little lighter so the world stays in view.
static func fill(solid: bool = true) -> Color:
	if b():
		return Color(GRAPHITE, 0.97 if solid else 0.9)
	return Color(0.085, 0.09, 0.098, 0.97 if solid else 0.8)


static func panel(pad: int = 12, solid: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill(solid)
	sb.set_corner_radius_all(radius())
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	if b():
		sb.border_color = Color(0.075, 0.078, 0.085)
		sb.set_border_width_all(2)
	else:
		sb.border_color = LINE
		sb.set_border_width_all(1)
	return sb


## In-play HUD chips: light graphite glass with a hairline, the same in both variants, so the
## world stays in view behind them.
static func chip_fill(alpha: float = 0.8) -> Color:
	return Color(0.085, 0.09, 0.098, alpha)


static func chip(pad: int = 0, alpha: float = 0.8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = chip_fill(alpha)
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(pad)
	sb.border_color = LINE
	sb.set_border_width_all(1)
	sb.anti_aliasing = true
	return sb


## A plain box in the panel language (rows, tags, wells).
static func box(bg: Color, border: Color = Color(0, 0, 0, 0), w: int = 0, pad: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(w)
	sb.set_corner_radius_all(radius())
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	return sb


## Bold caps for names on plates (the stencil on the Settlers' hardware).
static func stencil() -> FontVariation:
	if _stencil == null:
		_stencil = FontVariation.new()
		_stencil.base_font = ThemeDB.fallback_font
		_stencil.variation_embolden = 0.5
		_stencil.spacing_glyph = 3
	return _stencil


## A slightly heavier text face for names and numbers that must read at a glance.
static func strong() -> FontVariation:
	if _strong == null:
		_strong = FontVariation.new()
		_strong.base_font = ThemeDB.fallback_font
		_strong.variation_embolden = 0.15
		_strong.spacing_glyph = 1
	return _strong


static func text(s: String, px: int, col: Color = CREAM, face: Font = null) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("shadow_outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	if face:
		l.add_theme_font_override("font", face)
	return l


## A screen's name. a: quiet spaced caps. b: an off-white plate with the orange band.
static func header(name_: String) -> Control:
	if not b():
		var l: Label = text(name_.to_upper(), 17, CREAM, stencil())
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return l
	# The off-white plate means one thing, "this is the selected one" (art review 2), so the name
	# plate is dark painted metal: the orange band, the stencilled name in cream.
	var plate := PanelContainer.new()
	var sb := box(Color(0.215, 0.225, 0.24), Color(0.075, 0.078, 0.085), 1, 0)
	sb.content_margin_right = 14
	plate.add_theme_stylebox_override("panel", sb)
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	plate.add_child(hb)
	var band := ColorRect.new()
	band.color = ORANGE
	band.custom_minimum_size = Vector2(10, 30)
	hb.add_child(band)
	var l2: Label = text(name_.to_upper(), 17, CREAM, stencil())
	l2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(l2)
	return plate


## The text colour of a tab: the open one stands out from the others in both variants.
static func tab_ink(on: bool) -> Color:
	if b():
		return CREAM if on else MUTED
	return CREAM if on else MUTED


## A tab of a tab strip (also the small category switches). `on` = the open one.
static func tab(btn: Button, on: bool) -> void:
	var ink: Color = tab_ink(on)
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	if b():
		# A key: the open one is pressed in (darker) with the amber edge under it; not off-white.
		normal = box(Color(0.12, 0.125, 0.135) if on else Color(0.215, 0.225, 0.24), Color(0.075, 0.078, 0.085), 1, 8)
		hover = box(Color(0.12, 0.125, 0.135) if on else Color(0.27, 0.28, 0.3), Color(0.075, 0.078, 0.085), 1, 8)
		if on:
			for sbk: StyleBoxFlat in [normal, hover]:
				sbk.border_color = AMBER
				sbk.border_width_left = 0
				sbk.border_width_right = 0
				sbk.border_width_top = 0
				sbk.border_width_bottom = 3
	else:
		normal = box(Color(1, 1, 1, 0.05 if on else 0.0), Color(0, 0, 0, 0), 0, 8)
		normal.border_color = AMBER if on else LINE
		normal.border_width_bottom = 2 if on else 1
		hover = normal.duplicate()
		hover.bg_color = Color(1, 1, 1, 0.08)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), CREAM, 1, 8))
	btn.add_theme_font_override("font", strong())
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(k, ink)


## The colour of text and icons on a list row.
static func row_ink(on: bool) -> Color:
	return INK if (on and b()) else CREAM


## A list row's boxes: {normal, hover, focus}. `next` = the row the goal card asks for.
static func row(on: bool, next: bool = false) -> Dictionary:
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	if b():
		normal = box(SHELL if on else Color(0.215, 0.225, 0.24), Color(0, 0, 0, 0), 0, 6)
		hover = box(SHELL if on else Color(0.27, 0.28, 0.3), Color(0, 0, 0, 0), 0, 6)
	else:
		normal = box(Color(1, 1, 1, 0.09 if on else 0.0), Color(0, 0, 0, 0), 0, 6)
		normal.border_color = LINE
		normal.border_width_bottom = 1
		hover = normal.duplicate()
		hover.bg_color = Color(1, 1, 1, 0.09 if on else 0.05)
	if on or next:  # the amber bar: this is the one (selected, or the goal's row)
		for sb: StyleBoxFlat in [normal, hover]:
			sb.border_color = AMBER
			sb.border_width_bottom = 0
			sb.border_width_left = 4
	var focus: StyleBoxFlat = box(Color(0, 0, 0, 0), CREAM, 1, 6)
	return {"normal": normal, "hover": hover, "focus": focus}


## A small readout on a row (a price, DONE, a lock): {bg, fg}.
static func tag(state: String, on: bool) -> Dictionary:
	var well: Color = Color(0.06, 0.062, 0.068, 0.95) if b() else Color(0, 0, 0, 0.0)
	match state:
		"locked":
			return {"bg": well, "fg": DIM}
		"done":
			return {"bg": well, "fg": GREEN}
		"short":
			return {"bg": well, "fg": MUTED if not (on and not b()) else MUTED}
		"busy":
			return {"bg": well, "fg": CREAM}
	return {"bg": well, "fg": AMBER}


## THE button of a panel: amber, dark text. One per panel.
static func primary(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", box(AMBER, Color(0, 0, 0, 0), 0, 8))
	btn.add_theme_stylebox_override("hover", box(AMBER.lightened(0.18), Color(0, 0, 0, 0), 0, 8))
	btn.add_theme_stylebox_override("pressed", box(AMBER.darkened(0.15), Color(0, 0, 0, 0), 0, 8))
	btn.add_theme_stylebox_override("disabled", box(Color(1, 1, 1, 0.05), LINE, 1, 8))
	btn.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), Color.WHITE, 2, 8))
	btn.add_theme_font_override("font", strong())
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(k, INK)
	btn.add_theme_color_override("font_disabled_color", MUTED)


## Every other button: quiet.
static func secondary(btn: Button) -> void:
	if b():
		btn.add_theme_stylebox_override("normal", box(Color(0.215, 0.225, 0.24), Color(0.075, 0.078, 0.085), 1, 8))
		btn.add_theme_stylebox_override("hover", box(Color(0.27, 0.28, 0.3), Color(0.075, 0.078, 0.085), 1, 8))
		btn.add_theme_stylebox_override("pressed", box(Color(0.3, 0.31, 0.33), Color(0.075, 0.078, 0.085), 1, 8))
	else:
		btn.add_theme_stylebox_override("normal", box(Color(1, 1, 1, 0.04), LINE, 1, 8))
		btn.add_theme_stylebox_override("hover", box(Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.3), 1, 8))
		btn.add_theme_stylebox_override("pressed", box(Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.3), 1, 8))
	btn.add_theme_stylebox_override("disabled", box(Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.06), 1, 8))
	btn.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), AMBER, 2, 8))
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(k, CREAM)
	btn.add_theme_color_override("font_disabled_color", DIM)


## A screen arriving: it eases in with a little weight (no flash, no unfold from a line).
static func arrive(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE if Calm.still() else Vector2(0.985, 0.985)  # [a11y] Reduced motion: a fade alone
	c.modulate = Color(1, 1, 1, 0.0)
	var tw := c.create_tween().set_parallel()
	if not Calm.still():
		tw.tween_property(c, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.14)


static func leave(c: Control, done: Callable) -> void:
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 0.0, 0.1)
	tw.tween_callback(done)
