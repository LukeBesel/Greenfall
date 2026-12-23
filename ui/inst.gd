class_name Inst
extends RefCounted
## [g7] The one look of every panel, header, tab, row and button: smoky blue glass with a cyan
## hairline, cool white text, cyan for "this one is open / chosen", amber for the one thing to do,
## signal red for "no", green for "clean" (docs/UI_STYLE.md). No grey plates, no orange bands, no
## scanlines. Every screen builds its parts here, so a change of look is a change in this file.
##
## `--ui-style=a` keeps a lighter variant for comparison: text rows divided by hairlines.

const GRAPHITE := Color("#102531")  # a raised plate on the glass
const SHELL := Color("#14506280")  # the chosen row's glass
const ORANGE := UITheme.ICE  # the mark beside a screen's name (it was an orange band)
const ICE := UITheme.ICE
const AMBER := Color("#ffb342")  # your next step / you can use this
const RED := Color("#e2472f")  # no / danger
const GREEN := Color("#8fa24e")  # clean
const CREAM := UITheme.CREAM
const MUTED := UITheme.MUTED
const DIM := Color(0.46, 0.55, 0.6)
const LINE := UITheme.RUST
const INK := Color(0.055, 0.075, 0.09)  # text on amber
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
		return Color(0.035,0.085,0.115,0.89 if solid else 0.73)
	return Color(0.018,0.06,0.09,0.87 if solid else 0.7)


static func panel(pad: int = 12, solid: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill(solid)
	sb.set_corner_radius_all(radius())
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	if b():
		sb.border_color = Color("66ddef55")
		sb.set_border_width_all(1)
	else:
		sb.border_color = Color("76daf344")
		sb.set_border_width_all(1)
	return sb


## In-play HUD chips: blue glass with a hairline, the same in both variants, so the
## world stays in view behind them.
static func chip_fill(alpha: float = 0.8) -> Color:
	return Color(0.018,0.06,0.09,alpha)


static func chip(pad: int = 0, alpha: float = 0.8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = chip_fill(alpha)
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(pad)
	sb.border_color = Color("76daf344")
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


## A screen's name: a short cyan bar and the name in spaced capitals.
static func header(name_: String) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var band := ColorRect.new()
	band.color = ICE
	band.custom_minimum_size = Vector2(3, 24)
	band.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(band)
	var l: Label = text(name_.to_upper(), 19, CREAM, stencil())
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(l)
	return hb


## The text colour of a tab: the open one stands out from the others in both variants.
static func tab_ink(on: bool) -> Color:
	if b():
		return Color("85f8ff") if on else Color("aec4d3")
	return Color("85f8ff") if on else Color("aec4d3")


## A tab of a tab strip (also the small category switches). `on` = the open one.
static func tab(btn: Button, on: bool) -> void:
	var ink: Color = tab_ink(on)
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	normal = box(Color("103946" if on else "091924"),Color("53eafa" if on else "234252"),1,8)
	normal.border_width_bottom = 3 if on else 1
	hover = normal.duplicate()
	hover.bg_color = Color("164559")
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), CREAM, 1, 8))
	btn.add_theme_font_override("font", strong())
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(k, ink)


## The colour of text and icons on a list row.
static func row_ink(on: bool) -> Color:
	return Color.WHITE if on else CREAM


## A list row's boxes: {normal, hover, focus}. `next` = the row the goal card asks for.
static func row(on: bool, next: bool = false) -> Dictionary:
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	if b():
		normal = box(SHELL if on else Color(GRAPHITE, 0.62), Color(ICE, 0.55 if on else 0.08), 1, 6)
		hover = box(SHELL.lightened(0.06) if on else Color("#164559b0"), Color(ICE, 0.7 if on else 0.35), 1, 6)
	else:
		normal = box(Color(1, 1, 1, 0.09 if on else 0.0), Color(0, 0, 0, 0), 0, 6)
		normal.border_color = LINE
		normal.border_width_bottom = 1
		hover = normal.duplicate()
		hover.bg_color = Color(1, 1, 1, 0.09 if on else 0.05)
	if on or next:  # the bar at the left: cyan = chosen, amber = the row the goal asks for
		for sb: StyleBoxFlat in [normal, hover]:
			sb.border_color = AMBER if next else ICE
			sb.border_width_bottom = 0
			sb.border_width_left = 4
	var focus: StyleBoxFlat = box(Color(0, 0, 0, 0), CREAM, 1, 6)
	return {"normal": normal, "hover": hover, "focus": focus}


## A small readout on a row (a price, DONE, a lock): {bg, fg}.
static func tag(state: String, on: bool) -> Dictionary:
	var well: Color = Color(0.015, 0.05, 0.075, 0.9) if b() else Color(0, 0, 0, 0.0)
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
	btn.add_theme_stylebox_override("normal", box(UITheme.TEAL, LINE, 1, 8))
	btn.add_theme_stylebox_override("hover", box(UITheme.BTN_HOVER, Color(ICE, 0.6), 1, 8))
	btn.add_theme_stylebox_override("pressed", box(UITheme.BTN_PRESSED, Color(ICE, 0.8), 1, 8))
	btn.add_theme_stylebox_override("disabled", box(Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.06), 1, 8))
	btn.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), AMBER, 2, 8))
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(k, CREAM)
	btn.add_theme_color_override("font_disabled_color", DIM)


## A screen arriving: it eases in with a little weight (no flash, no unfold from a line).
static func arrive(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(0.985, 0.985)
	c.modulate = Color(1, 1, 1, 0.0)
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.14)


static func leave(c: Control, done: Callable) -> void:
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 0.0, 0.1)
	tw.tween_callback(done)
