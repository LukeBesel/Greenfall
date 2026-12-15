class_name MachineKit
extends RefCounted
## The look of every machine screen (workbench, Bot Bay, Locker, Fabricator, rocket, telescope,
## radio, keepsakes, Glim ...): docs/MACHINE_SCREENS.md.
##
## Owner, 15 Dec (chose between this kit's painted steel and ChatGPT's HUD): "Use smoky cyan." So
## every machine screen now wears the HUD's look (ObjectiveCard.frame, ui/rocket_picker.gd):
##   - Panels are smoky navy glass with a thin cyan hairline and the HUD's cut top-left corner with
##     its short amber trace. No grain, no warm paint.
##   - The selected row / tab is a cyan label with dark ink. Headers carry a cyan stroke.
##   - Amber is the one thing to press next, as in the rest of the game. Red is "no". Olive green
##     is "done / clean".
##   - Type is Barlow (UITheme.face): names in Barlow SemiCondensed SemiBold, body in Regular.
##   - Opening is a short fade and a 10 px settle. Nothing moves once it is open.
## The names below (STEEL, CREAM, paint ...) are kept from the painted look so callers don't change.

# --- Colours -------------------------------------------------------------------------------------

const STEEL := Color(0.031, 0.082, 0.129, 0.92)      # panel: the HUD's smoky navy glass (#081521)
const STEEL_UP := Color(0.075, 0.16, 0.22, 0.94)     # hovered row / raised field
const STEEL_DOWN := Color(0.02, 0.058, 0.094, 0.94)  # inset field (lists, tables)
const SEAM := Color(0.475, 0.914, 0.969, 0.22)       # cyan hairline (ObjectiveCard.ICE)
const BEVEL := Color(0.475, 0.914, 0.969, 0.12)      # the lit top edge of a plate
const CREAM := Color("#f4fbff")                      # text (ObjectiveCard.PAPER)
const INK := Color("#06121c")                        # text on cyan / amber
const MUTED := Color("#b3cdd8")                      # secondary text (ObjectiveCard.SECONDARY)
const FAINT := Color("#6f8794")                      # locked, hints
const AMBER := Color("#ffbf57")                      # the one next step / the main button (ObjectiveCard.ACCENT)
const RED := Color("#d9604c")                        # no / can't
const OLIVE := Color("#a3b56b")                      # done, owned, clean
const ICE := Color("#79e9f7")                        # the HUD's cyan: edges, strokes
const SELECT := ICE                                  # the selected row / tab label (INK on it)

## The machine paints (the colour of the machine in the world), keyed by screen id.
const PAINT: Dictionary = {
	"workbench": Color("#5e9a92"),   # the weathered teal of the Settlers' bench
	"botbay": Color("#e2a93b"),      # industrial yellow
	"fabricator": Color("#c98a4a"),  # rust orange
	"locker": Color("#d9d2c4"),      # Settler livery warm white
	"rocket": Color("#e0662a"),      # the livery's orange band
	"telescope": Color("#8fa3b5"),   # blue-grey enamel
	"radio": Color("#c78f55"),       # walnut / brass
	"keepsakes": Color("#c9a76b"),   # old brass
	"glim": Color("#b9b071"),        # lantern brass
	"requests": Color("#d4c39a"),    # paper
	"build": Color("#a3b56b"),       # olive
}
const DEFAULT_PAINT := Color("#5e9a92")

const RADIUS: int = 4
const GAP: int = 12


static func paint(_id: String) -> Color:
	return ICE  # [smoky] one cyan stroke for every machine (the per-machine paints were the steel look)


# --- Fonts ---------------------------------------------------------------------------------------

## Names, headings, numbers and buttons: Barlow SemiCondensed SemiBold.
static func head_font() -> Font:
	return UITheme.face("cond_semibold", 0)


## Small caps labels (eyebrows, column heads): condensed, a little tracking.
static func caps_font() -> Font:
	return UITheme.face("cond_semibold", 1)


static func body_font() -> Font:
	return UITheme.face("regular", 0)


static func text(s: String, px: int, col: Color = CREAM, f: Font = null) -> Label:
	var l: Label = UITheme.label(s, px, col)
	l.add_theme_font_override("font", f if f != null else body_font())
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("shadow_outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	return l


static func heading(s: String, px: int = 22, col: Color = CREAM) -> Label:
	return text(s, px, col, head_font())


## A small caps eyebrow ("NEXT LEVEL", "COSTS").
static func eyebrow(s: String, col: Color = MUTED) -> Label:
	return text(s.to_upper(), 12, col, caps_font())


# --- Boxes ---------------------------------------------------------------------------------------

static func plate(bg: Color = STEEL, pad: int = 12, border: Color = SEAM, radius: int = RADIUS) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	sb.shadow_color = Color(0, 0, 0, 0.32)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	return sb


## A flat fill with no shadow (rows, fields, chips).
static func fill(bg: Color, radius: int = 3, pad: int = 8, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1 if border.a > 0.0 else 0)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	return sb


## A panel of painted steel: plate style plus the grain and the lit top edge behind the content.
## Add the content as the panel's next child.
static func panel(pad: int = 12, bg: Color = STEEL) -> PanelContainer:
	# [smoky] The HUD's own frame (ObjectiveCard.frame): navy glass, cyan hairline, the cut corner
	# with its amber trace. `bg` is kept for callers; the glass is the HUD's.
	var pc := PanelContainer.new()
	ObjectiveCard.frame(pc)
	pc.get_theme_stylebox("panel").set_content_margin_all(pad)
	return pc


# --- Header --------------------------------------------------------------------------------------

## The machine's name plate: a slanted brush stroke in the machine's paint, the name, and one
## plain line that says what the machine is for.
static func header(name_: String, sub: String = "", paint_id: String = "workbench") -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var st := Stroke.new()
	st.color = paint(paint_id)
	hb.add_child(st)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var n := heading(name_.to_upper(), 22, CREAM)
	n.add_theme_font_override("font", UITheme.face("cond_semibold", 1))
	vb.add_child(n)
	if sub != "":
		vb.add_child(text(sub, 13, MUTED))
	hb.add_child(vb)
	return hb


# --- Buttons -------------------------------------------------------------------------------------

## The main action ("Build", "Upgrade"): amber paint, dark ink.
static func primary(b: Button) -> void:
	b.add_theme_stylebox_override("normal", fill(AMBER, 3, 10))
	b.add_theme_stylebox_override("hover", fill(AMBER.lightened(0.12), 3, 10))
	b.add_theme_stylebox_override("pressed", fill(AMBER.darkened(0.12), 3, 10))
	b.add_theme_stylebox_override("focus", fill(Color(0, 0, 0, 0), 3, 10, CREAM))
	b.add_theme_stylebox_override("disabled", fill(STEEL_UP, 3, 10, SEAM))
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, INK)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.add_theme_font_override("font", head_font())
	b.add_theme_font_size_override("font_size", 18)


## A plain secondary button ("Close", "Keep for later"): steel with a seam, cream text.
static func quiet(b: Button) -> void:
	b.add_theme_stylebox_override("normal", fill(STEEL_UP, 3, 8, SEAM))
	b.add_theme_stylebox_override("hover", fill(STEEL_UP.lightened(0.06), 3, 8, Color(CREAM, 0.3)))
	b.add_theme_stylebox_override("pressed", fill(STEEL_DOWN, 3, 8, SEAM))
	b.add_theme_stylebox_override("focus", fill(Color(0, 0, 0, 0), 3, 8, Color(CREAM, 0.6)))
	b.add_theme_stylebox_override("disabled", fill(STEEL_DOWN, 3, 8, Color(0, 0, 0, 0)))
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, CREAM)
	b.add_theme_color_override("font_disabled_color", FAINT)
	b.add_theme_font_override("font", head_font())
	b.add_theme_font_size_override("font_size", 16)


## A tab or category chip: plain text; the chosen one is a cream label with dark ink.
static func tab(b: Button, chosen: bool) -> void:
	var on := fill(SELECT, 3, 8)
	var off := fill(Color(0, 0, 0, 0), 3, 8)
	var hov := fill(STEEL_UP, 3, 8)
	b.add_theme_stylebox_override("normal", on if chosen else off)
	b.add_theme_stylebox_override("hover", on if chosen else hov)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("focus", fill(Color(0, 0, 0, 0), 3, 8, Color(CREAM, 0.6)))
	b.add_theme_stylebox_override("disabled", off)
	var c: Color = INK if chosen else MUTED
	for k: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, c)
	b.add_theme_color_override("font_hover_color", INK if chosen else CREAM)
	b.add_theme_color_override("font_disabled_color", FAINT)
	b.add_theme_font_override("font", head_font())


## List row styles: [normal, hover, selected]. Selected is the cream label (use INK text on it).
static func row_styles() -> Array[StyleBoxFlat]:
	return [fill(Color(0, 0, 0, 0), 3, 8), fill(STEEL_UP, 3, 8), fill(SELECT, 3, 8)]


## A small price / state tag ("40", "BUILT", "LOCKED").
static func tag(s: String, col: Color) -> Label:
	var l := text(s, 13, col, caps_font())
	return l


# --- Backdrop and motion -------------------------------------------------------------------------

## The full-screen layer behind the panels: the world stays visible, a little darker and warmer at
## the edges (it also keeps clicks off the world).
static func backdrop() -> ColorRect:
	var cr := ColorRect.new()
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment() {
	vec2 d = (UV - vec2(0.5, 0.52)) * vec2(1.0, 1.15);
	COLOR = vec4(0.012, 0.05, 0.094, 0.30 + smoothstep(0.25, 0.85, length(d)) * 0.30);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	cr.material = m
	return cr


## [machines3] The workbench key (Tab) closes any machine screen, as it closes the workbench. Only
## the key: the same action's pad button (Y) means something on some screens (the Locker's
## Randomize), and B closes them all already. Call it from _input: the focus would take Tab first.
static func tab_closes(event: InputEvent) -> bool:
	return event is InputEventKey and event.is_action_pressed("open_upgrades") and not event.is_echo()


## Open: a short fade while the frame settles 10 px into place.
static func open_motion(c: Control) -> void:
	var y: float = c.position.y
	c.modulate.a = 0.0
	var tw := c.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.16)
	if Settings.reduced_motion:  # [a11y] reduced motion: the fade alone, no slide
		return
	c.position.y = y + 10.0
	tw.tween_property(c, "position:y", y, 0.2)


## Close: a quicker fade; `done` runs when it is gone.
static func close_motion(c: Control, done: Callable) -> void:
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "modulate:a", 0.0, 0.1)
	tw.chain().tween_callback(done)


# --- Drawn parts ---------------------------------------------------------------------------------

static var _grain_tex: ImageTexture


## A small tiling grain (fixed seed, so every panel has the same quiet texture).
static func grain_texture() -> ImageTexture:
	if _grain_tex == null:
		var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for y: int in 96:
			for x: int in 96:
				var v: float = rng.randf()
				var a: float = 0.0
				if v > 0.9:
					a = 0.05
				elif v < 0.08:
					a = 0.045
				img.set_pixel(x, y, Color(1, 0.95, 0.85, a) if v > 0.5 else Color(0, 0, 0, a))
		_grain_tex = ImageTexture.create_from_image(img)
	return _grain_tex


## Behind a panel's content: the grain over the whole plate and the lit top edge.
class Grain extends Control:
	var inset: float = 12.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2(-inset, -inset), size + Vector2(inset, inset) * 2.0).grow(-1.0)
		draw_texture_rect(MachineKit.grain_texture(), r, true)
		draw_line(Vector2(r.position.x + MachineKit.RADIUS, r.position.y + 0.5),
				Vector2(r.end.x - MachineKit.RADIUS, r.position.y + 0.5), MachineKit.BEVEL, 1.0)


## The slanted brush stroke before a machine's name (the paint of the machine).
class Stroke extends Control:
	var color: Color = MachineKit.DEFAULT_PAINT

	func _init() -> void:
		custom_minimum_size = Vector2(12, 30)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var h: float = size.y
		var w: float = 5.0
		var lean: float = 5.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(lean + 1.0, 0.0), Vector2(lean + 1.0 + w, 0.0),
			Vector2(1.0 + w, h), Vector2(1.0, h)]), color)
