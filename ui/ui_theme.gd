class_name UITheme
extends RefCounted
## The interface theme, built in code: smoky blue glass, cyan hairlines, cool white text, and amber
## for the one thing to do (Lucas's choice; docs/UI_STYLE.md). Typeface: Barlow (see face()).

# The palette of every screen. Old names, newest look: the colours were graphite, cream and white lines.
const PLUM := Color(0.025, 0.07, 0.1, 0.7)           # panel background
const PLUM_LIGHT := Color(0.06, 0.15, 0.2, 0.82)     # raised / hovered panel
const RUST := Color(0.475, 0.914, 0.969, 0.2)        # hairline border
const CREAM := Color(0.945, 0.955, 0.945)            # primary text
const TEAL := Color(0.055, 0.137, 0.184, 0.92)       # button
const GOLD := Color(1.0, 0.702, 0.259)               # accent: amber #ffb342 (docs/ART_DIRECTION.md)
const GREEN := Color(0.62, 0.86, 0.66)               # positive numbers
const MUTED := Color(0.62, 0.725, 0.77)              # secondary text
const ICE := Color(0.475, 0.914, 0.969)              # cyan: edges, the open tab, the chosen row

static var _theme: Theme


static var _font: FontVariation
static var _faces: Dictionary = {}

## The interface typeface: Barlow (OFL, ui/fonts/barlow/), a plain grotesque drawn from road and
## rail signage, so text reads like labels on real hardware. project.godot's gui/theme/custom_font
## makes Barlow Medium the engine's fallback font, so every `ThemeDB.fallback_font` in the game is
## Barlow too, and CJKFallback hangs the Chinese / Japanese subsets off it.
const FACES: Dictionary = {
	"regular": "res://ui/fonts/barlow/Barlow-Regular.ttf",
	"medium": "res://ui/fonts/barlow/Barlow-Medium.ttf",
	"semibold": "res://ui/fonts/barlow/Barlow-SemiBold.ttf",
	"bold": "res://ui/fonts/barlow/Barlow-Bold.ttf",
	"cond": "res://ui/fonts/barlow/BarlowSemiCondensed-Medium.ttf",
	"cond_semibold": "res://ui/fonts/barlow/BarlowSemiCondensed-SemiBold.ttf",
}


## One weight of the interface typeface (see FACES). Glyphs Barlow lacks (CJK) come from the
## engine fallback font's own fallbacks. `tracking` adds space between letters (caps headings).
static func face(weight: String = "regular", tracking: int = 0) -> Font:
	var key: String = "%s:%d" % [weight, tracking]
	if _faces.has(key):
		return _faces[key]
	var path: String = str(FACES.get(weight, FACES["regular"]))
	var base: Font = load(path) as Font if ResourceLoader.exists(path) else null
	if base == null:
		base = ThemeDB.fallback_font
	elif base != ThemeDB.fallback_font and ThemeDB.fallback_font != null and not base.fallbacks.has(ThemeDB.fallback_font):
		var fb: Array[Font] = base.fallbacks.duplicate()
		fb.append(ThemeDB.fallback_font)
		base.fallbacks = fb
	var v := FontVariation.new()
	v.base_font = base
	v.spacing_glyph = tracking
	_faces[key] = v
	return v


## The same faces for letters that stand in the world: with mipmaps, so that a small line on a sign
## a few steps off stays a soft line instead of breaking up into bits. (A copy: the screens keep
## theirs sharp.)
static func sign_face(weight: String = "medium", tracking: int = 0) -> Font:
	var key: String = "sign:%s:%d" % [weight, tracking]
	if not _faces.has(key):
		var v := (face(weight, tracking) as FontVariation).duplicate() as FontVariation
		var file := v.base_font as FontFile
		if file:
			file = file.duplicate() as FontFile
			file.generate_mipmaps = true
			v.base_font = file
		_faces[key] = v
	return _faces[key]


## The body font of every themed control (Barlow Regular, a hair of tracking for small sizes).
static func font() -> FontVariation:
	if _font == null:
		_font = face("regular", 0) as FontVariation
		_font.spacing_glyph = 0
	return _font


static func box(bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0, radius: int = 3, pad: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(mini(radius, Inst.radius()))  # [g7] one corner for every box: no round "toy" buttons or pills (docs/ART_DIRECTION.md 7)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s


static func get_theme() -> Theme:
	UIFeel.ensure()  # [focus] one focus ring, tooltip and menu stick feel for every screen
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 17
	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.5))
	# Soft dark halo so HUD text stays readable over bright litter and sky.
	t.set_constant("shadow_outline_size", "Label", 5)
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_constant("outline_size", "Label", 0)
	# [g7] Panels of every screen come from the one look (ui/inst.gd); button states and the
	# focus ring are the HUD track's ([focus] below).
	t.set_stylebox("panel", "PanelContainer", Inst.panel(12))
	t.set_stylebox("panel", "Panel", Inst.panel(12))
	# [focus] One set of button states: a quiet brighten on hover, cyan when chosen, clearly dim
	# when disabled. The focus is drawn by the FocusRing (ui/focus_ring.gd) once a control has it.
	t.set_stylebox("normal", "Button", box(TEAL, RUST, 1, 2, 8))
	t.set_stylebox("hover", "Button", box(BTN_HOVER, Color(ICE, 0.6), 1, 2, 8))
	t.set_stylebox("pressed", "Button", box(CHOSEN, Color(ICE, 0.75), 1, 2, 8))
	t.set_stylebox("hover_pressed", "Button", box(CHOSEN.lightened(0.06), Color(ICE, 0.9), 1, 2, 8))
	t.set_stylebox("disabled", "Button", box(BTN_DISABLED, Color(ICE, 0.08), 1, 2, 8))
	t.set_color("font_color", "Button", CREAM)
	t.set_color("font_focus_color", "Button", CREAM)
	t.set_color("font_disabled_color", "Button", FONT_DISABLED)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", CHOSEN_INK)
	t.set_color("font_hover_pressed_color", "Button", CHOSEN_INK)
	t.set_constant("outline_size", "Button", 0)
	t.set_font_size("font_size", "Button", 16)
	for ty: String in FOCUS_TYPES:
		t.set_stylebox("focus", ty, focus_box())
	t.set_stylebox("background", "ProgressBar", box(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 0, 1, 0))
	t.set_stylebox("fill", "ProgressBar", box(GOLD, Color(0, 0, 0, 0), 0, 1, 0))
	t.set_color("font_color", "ProgressBar", CREAM)
	_silence_tooltips(t)  # [focus] TipPanel (ui/tooltip_panel.gd) draws every tooltip
	t.set_stylebox("slider", "HSlider", box(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 0, 1, 2))
	t.set_stylebox("grabber_area", "HSlider", box(ICE, Color(0, 0, 0, 0), 0, 1, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ICE.lightened(0.2), Color(0, 0, 0, 0), 0, 1, 2))
	t.set_color("font_color", "CheckButton", CREAM)
	t.set_font_size("font_size", "CheckButton", 16)
	# A text field: a dark well with a cyan edge while it is typed in.
	t.set_stylebox("normal", "LineEdit", box(Color(0.012, 0.04, 0.06, 0.95), Color(ICE, 0.35), 1, 3, 10))
	t.set_stylebox("read_only", "LineEdit", box(BTN_DISABLED, Color(ICE, 0.08), 1, 3, 10))
	t.set_color("font_color", "LineEdit", CREAM)
	t.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.75))
	t.set_color("caret_color", "LineEdit", ICE)
	t.set_color("selection_color", "LineEdit", Color(ICE, 0.3))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	_theme = t
	return t


## [focus] Button states shared by the theme (and by screens that style their own buttons).
const BTN_HOVER := Color(0.086, 0.27, 0.35, 0.95)
const CHOSEN := Color(0.063, 0.224, 0.275, 0.96)  # the open tab, a switch that is on
const CHOSEN_INK := Color(0.52, 0.973, 1.0)
const BTN_PRESSED := Color(0.03, 0.1, 0.13, 0.96)
const BTN_DISABLED := Color(0.04, 0.085, 0.11, 0.5)
const FONT_DISABLED := Color(0.46, 0.55, 0.6, 0.85)
## Control types that get the theme's focus box (the FocusRing takes over once one has the focus).
const FOCUS_TYPES: Array[String] = ["Button", "CheckBox", "CheckButton", "OptionButton", "MenuButton", "LinkButton",
	"HSlider", "VSlider", "LineEdit", "TextEdit", "SpinBox", "ItemList", "Tree", "TabBar", "TabContainer",
	"ScrollContainer", "ColorPickerButton"]


## [focus] The focus look (what the FocusRing draws, as a box for anything it isn't drawing): an
## amber hairline just outside the control with a 2 px underline. No glow, no fill.
static func focus_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(GOLD, 0.6)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(4)
	sb.set_expand_margin_all(3)
	sb.anti_aliasing = true
	return sb


## [focus] Godot's own tooltip popup, drawn as nothing (TipPanel shows the tip instead).
static func _silence_tooltips(t: Theme) -> void:
	t.set_stylebox("panel", "TooltipPanel", StyleBoxEmpty.new())
	for c: String in ["font_color", "font_shadow_color", "font_outline_color"]:
		t.set_color(c, "TooltipLabel", Color(0, 0, 0, 0))
	t.set_constant("outline_size", "TooltipLabel", 0)
	t.set_constant("shadow_outline_size", "TooltipLabel", 0)


## [focus] A theme with only the silent tooltip, for the root window (UIFeel).
static func silent_tooltip_theme() -> Theme:
	var t := Theme.new()
	_silence_tooltips(t)
	return t


## [focus] The tooltip's panel: dark glass, a neutral hairline, a little lift off the screen.
static func tip_box() -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(Color(0.02, 0.055, 0.08, 0.96), Color(ICE, 0.35), 1, 3, 0)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 7
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
	return sb


static func label(text: String, size: int = 20, color: Color = CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


# --- Station panels (map screens): dark card, hazard-stripe top, bold caps title -----------

const ORANGE := Color(1.0, 0.5, 0.15)
const CARD_BG := Color(0.03, 0.08, 0.115, 0.94)
static var _stripe_tex: ImageTexture


## [g7] It was a yellow-and-black hazard strip on top of cards: hazard stripes are paint on
## machines, not interface (docs/ART_DIRECTION.md 4). Now a hairline; the name stays for callers.
static func hazard_strip(_height: int = 7) -> TextureRect:
	if _stripe_tex == null:
		var img := Image.create(4, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color(ICE, 0.22))
		_stripe_tex = ImageTexture.create_from_image(img)
	var tr_ := TextureRect.new()
	tr_.texture = _stripe_tex
	tr_.stretch_mode = TextureRect.STRETCH_SCALE
	tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_.custom_minimum_size = Vector2(0, 1)
	tr_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr_


## A titled card. Returns [PanelContainer, VBoxContainer body].
static func card(title: String, width: float = 300.0, subtitle: String = "") -> Array:
	var pc := PanelContainer.new()
	var sb := Inst.panel(0)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(width, 0)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)
	pc.add_child(outer)
	var strip := hazard_strip()
	outer.add_child(strip)
	var mc := MarginContainer.new()
	for side: String in ["margin_left", "margin_right"]:
		mc.add_theme_constant_override(side, 14)
	mc.add_theme_constant_override("margin_top", 8)
	mc.add_theme_constant_override("margin_bottom", 12)
	outer.add_child(mc)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	mc.add_child(body)
	if subtitle != "":
		body.add_child(label(subtitle.to_upper(), 11, MUTED))
	var t := label(title.to_upper(), 21, Color.WHITE)
	t.add_theme_constant_override("outline_size", 0)
	body.add_child(t)
	return [pc, body]


## Row: coloured icon dot, name, right-aligned value.
static func stat_row(col: Color, name: String, value: String = "") -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(12, 12)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", box(col, Color(0, 0, 0, 0), 0, 6, 0))
	hb.add_child(dot)
	var n := label(name, 14, CREAM)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(n)
	var v := label(value, 14, Color.WHITE)
	v.name = "Value"
	hb.add_child(v)
	return hb


static func orange_button(b: Button) -> void:
	Inst.primary(b)  # [g7] the one amber action (it was a second, orange accent)


## Dark row box used for list entries (waypoints, destinations, crews).
static func row_box() -> StyleBoxFlat:
	return box(Color(0.035, 0.095, 0.13, 0.9), Color(ICE, 0.12), 1, 5, 8)


## Subtle hover/focus feedback: the control brightens a little (and grows a hair, at most 1 %, not
## with Reduced motion), and dips for a moment when pressed. Works inside containers (only scale
## and modulate are animated, which containers leave alone). A disabled button stays as it is.
## [focus] Calmer than before (owner: nothing gimmicky): the grow is capped, the brighten is 8 %.
static func juice(c: Control, grow: float = 1.01) -> void:
	var g: float = 1.0 + clampf(grow - 1.0, 0.0, 0.01)
	c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
	var to: Callable = func(s: float, bright: float, dur: float) -> void:
		if not c.is_inside_tree():
			return
		if Settings.reduced_motion:
			s = 1.0
		var tw: Tween = c.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "scale", Vector2(s, s), dur)
		tw.tween_property(c, "modulate", Color(bright, bright, bright, 1.0), dur)
	var off_: Callable = func() -> bool: return c is BaseButton and (c as BaseButton).disabled
	var on: Callable = func() -> void:
		if not off_.call():
			to.call(g, 1.08, 0.12)
	var off: Callable = func() -> void:
		if c is BaseButton and (c as BaseButton).is_hovered() and not off_.call():
			return
		to.call(1.0, 1.0, 0.12)
	c.mouse_entered.connect(on)
	c.focus_entered.connect(on)
	c.mouse_exited.connect(func() -> void:
		if not c.has_focus():
			to.call(1.0, 1.0, 0.12))
	c.focus_exited.connect(off)
	if c is BaseButton:
		(c as BaseButton).button_down.connect(func() -> void:
			if not off_.call():
				to.call(1.0, 0.9, 0.05))
		(c as BaseButton).button_up.connect(func() -> void:
			var lit: bool = (c.has_focus() or (c as BaseButton).is_hovered()) and not off_.call()
			to.call(g if lit else 1.0, 1.08 if lit else 1.0, 0.1))


# --- Colour-blind friendly palette (Settings.colorblind) ------------------------------------
# Okabe-Ito: distinguishable under protanopia, deuteranopia and tritanopia. Every helper returns
# the normal art colour when the option is off. [a11y] For what is not 2D interface (the survey
# globe and its legend, part rarity in the world); the interface itself is remapped per mode by
# ColorblindPalette.

const OKABE_ORANGE := Color("#E69F00")
const OKABE_SKY := Color("#56B4E9")
const OKABE_GREEN := Color("#009E73")
const OKABE_YELLOW := Color("#F0E442")
const OKABE_BLUE := Color("#0072B2")
const OKABE_VERMILLION := Color("#D55E00")
const OKABE_PURPLE := Color("#CC79A7")

const _PROGRESS: Dictionary = {
	"junk": [Color(1.0, 0.5, 0.2), OKABE_VERMILLION],
	"cleaning": [Color(0.3, 0.6, 1.0), OKABE_SKY],
	"clean": [Color(0.3, 0.8, 0.45), OKABE_GREEN],
	"growing": [Color(0.35, 0.95, 0.4), OKABE_YELLOW],
}
const _CB_RARITY: Array[Color] = [OKABE_VERMILLION, Color(0.78, 0.78, 0.78), OKABE_GREEN, OKABE_SKY, OKABE_YELLOW]
## Globe cell states (PlanetData.State order: JUNK, CLEAN, PLANTED, GROWING, RESTORED, WATER).
const _CB_GLOBE: Dictionary = {
	0: OKABE_VERMILLION, 1: OKABE_SKY, 2: OKABE_GREEN, 3: Color("#7FD6B5"), 4: OKABE_YELLOW,
}


static func colorblind() -> bool:
	return Settings.colorblind


## Hex progress colour: "junk" (untouched), "cleaning", "clean", "growing".
static func progress_color(kind: String) -> Color:
	var pair: Array = _PROGRESS.get(kind, [Color.WHITE, Color.WHITE])
	return pair[1] if colorblind() else pair[0]


## Globe cell colour for a PlanetData.State; `normal` is the regular art colour.
static func globe_state_color(state: int, normal: Color) -> Color:
	return _CB_GLOBE.get(state, normal) if colorblind() else normal


## Hopper meter colours: band (Perfect zone tint), good (fill inside the band), over (overfilled).
## [a11y] One set for every mode: the HUD's colour-blind remap (ColorblindPalette) turns this red.
static func meter_colors() -> Dictionary:
	return {"band": Color(1.0, 0.7, 0.26, 0.18), "good": Color(1.0, 0.7, 0.26), "over": Color(0.95, 0.4, 0.35)}


## Part rarity colour (index into data/parts.json rarities).
static func rarity_color(idx: int) -> Color:
	if colorblind():
		return _CB_RARITY[clampi(idx, 0, _CB_RARITY.size() - 1)]
	return Color.html(str(Economy.rarity(idx).get("color", "#ffffff")))


## Subtitle font sizes for Settings.subtitle_size: [speaker/header, body] ([a11y] Subtitles.font_sizes).
static func subtitle_sizes() -> Array[int]:
	return Subtitles.font_sizes()
