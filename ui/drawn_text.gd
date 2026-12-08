class_name DrawnText
extends RefCounted
## [a11y] Text drawn in code (draw_string) gets what ReadableUI gives every Label: the floor
## (Settings.MIN_FONT_PX) and the Text size (Settings.text_factor()). Screens that draw their own
## text ask px() for the size and k() to grow the room around it, so it stays inside its box.
## Also the one small-caps title style (a heading like GOALS 3 / 40): the words go through tr()
## first, then upper case and real letter spacing from the font (spacing_glyph), never spaces
## typed between the letters ("G O A L S" could not be translated and read as five words).

## Letter spacing of the caps title style, in px at any size (about 0.15 em at 13 px).
const CAPS_SPACING: int = 2

static var _caps: Dictionary = {}  # base font -> FontVariation


## The size to draw text the screen asked `asked` px for (floor, then Text size).
static func px(asked: int) -> int:
	return ReadableUI.size_for(asked)


## The Text size multiplier in force (1.0 .. 1.3, held against the interface scale).
static func k() -> float:
	return ReadableUI.scale


## px(asked), stepped down (never under the floor) until `text` fits `width` px: a fixed box
## (a card's corner, a column head) keeps its text inside at a larger Text size.
static func fit_px(font: Font, text: String, asked: int, width: float) -> int:
	var p: int = px(asked)
	var lo: int = mini(p, maxi(asked, Settings.MIN_FONT_PX))
	while p > lo and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, p).x > width:
		p -= 1
	return p


## `base` (default: the UI font) with the caps title's letter spacing.
static func caps_font(base: Font = null) -> FontVariation:
	if base == null:
		base = UITheme.font()
	if _caps.has(base):
		return _caps[base]
	var f: FontVariation
	if base is FontVariation:  # a copy (a variation of a variation would drop the first one's weight)
		f = (base as FontVariation).duplicate() as FontVariation
		f.spacing_glyph += CAPS_SPACING
	else:
		f = FontVariation.new()
		f.base_font = base
		f.spacing_glyph = CAPS_SPACING
	_caps[base] = f
	return f


## Upper case for a caps title (call it on translated text: tr("Goals").to_upper() reads right in
## every language; scripts without case come back unchanged).
static func caps(text: String) -> String:
	return text.to_upper().replace("ß", "SS")  # German capitals write ß as SS (to_upper leaves it)


## Gives a Label the caps title style (keeps its size and colour).
static func caps_label(l: Label, base: Font = null) -> Label:
	l.add_theme_font_override("font", caps_font(base))
	return l
