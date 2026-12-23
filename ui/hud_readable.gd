class_name HudReadable
extends RefCounted
## [onboard] Readability for in-game HUD text over bright, busy scenes (playtest: "the task bar is
## very hard to read"). The HUD's theme is the shared UI theme with a slightly heavier font and a
## denser dark halo behind every Label, and a soft fading backing for text that sits where no
## corner scrim reaches (the notification stack).
## [hudpro] Also the HUD's one type scale and edge margin, so every corner reads as one system:
## one display size (the cube counter), one title size (the interact prompt, the level readout),
## one body size (card rows, the context line, the event hint) and one caption size (labels,
## rates, counters, distances). Digits are tabular, so counting numbers never shift sideways.

const PX_DISPLAY: int = 28
const PX_TITLE: int = 16
const PX_BODY: int = 14
const PX_CAPTION: int = 12
## Margin from every screen edge, in logical px (the hotbar's lowest line keeps it too).
const SAFE: int = 24
## On screens wider than this the HUD corners stay inside a centred frame of this shape
## (2560x1080: the cards sit over the play area, not at the far edges).
const MAX_ASPECT: float = 16.0 / 9.0

## [hudpro] A tighter, lighter halo than before (7 px at 0.78 read as a dark smudge behind words);
## the corner scrims and the cards' glass carry the rest of the contrast.
const HALO := Color(0, 0, 0, 0.78)  # [hud] 0.78 keeps colour-blind text at 4.5:1 over bright sky (tests/test_colorblind.gd); 5 px keeps it from smudging
const HALO_PX: int = 5

static var _theme: Theme
static var _font: FontVariation


## The thin UI font, a touch heavier: hairline strokes vanish over litter at small sizes.
static func font() -> FontVariation:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.variation_embolden = -0.12
		_font.spacing_glyph = 1
		_font.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}  # [hudpro] tabular digits
	return _font


static func theme() -> Theme:
	if _theme:
		return _theme
	var t: Theme = UITheme.get_theme().duplicate() as Theme
	t.default_font = font()
	t.set_color("font_shadow_color", "Label", HALO)
	t.set_constant("shadow_outline_size", "Label", HALO_PX)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_color("font_shadow_color", "RichTextLabel", HALO)
	t.set_constant("shadow_outline_size", "RichTextLabel", HALO_PX)
	_theme = t
	return t


## A soft dark backing that fades out to the right (left-anchored text rows).
static func fade_backing(alpha: float = 0.5) -> StyleBoxTexture:
	var g := Gradient.new()
	g.set_color(0, Color(0.01, 0.015, 0.02, alpha))
	g.set_color(1, Color(0.01, 0.015, 0.02, 0.0))
	g.add_point(0.6, Color(0.01, 0.015, 0.02, alpha * 0.75))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	var sb := StyleBoxTexture.new()
	sb.texture = gt
	sb.content_margin_left = 8
	sb.content_margin_right = 26
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	return sb


## A rounded dark pill (key hints).
static func pill(alpha: float = 0.66) -> StyleBoxFlat:
	var sb := UITheme.box(Color(0.02, 0.025, 0.03, alpha), Color(1, 1, 1, 0.1), 1, 16, 0)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


## A theme override set again every frame: Godot tells the control and all below it that the theme changed,
## and lays them out and draws them again, also when the value is the one it had. These do it once.
static func put_color(c: Control, what: StringName, value: Color) -> void:
	if not c.has_theme_color_override(what) or c.get_theme_color(what) != value:
		c.add_theme_color_override(what, value)


static func put_constant(c: Control, what: StringName, value: int) -> void:
	if not c.has_theme_constant_override(what) or c.get_theme_constant(what) != value:
		c.add_theme_constant_override(what, value)
