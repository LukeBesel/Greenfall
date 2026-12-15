class_name HoloFrame
extends RefCounted
## [g7] The frame of the workbench, the Locker and the machines' own screens: floating panels
## with gaps where the world shows, in the one instrument look (ui/inst.gd). It was a cyan
## hologram (chamfers, glow, brackets, ticks, scanlines, LEDs, an unfold): docs/ART_DIRECTION.md
## section 7 retired that. The class keeps its name and API for its callers.

## [machines] The look moved to ui/machine_kit.gd (docs/MACHINE_SCREENS.md): painted steel, not
## glass. These helpers keep their names so every screen built on them changes with it.
const EDGE := Color("#ebe1cc")  # was the cyan edge; cyan is Lumi's alone (art direction)
const GLASS_A: float = 0.95
const GAP: int = 12
const CUT: int = 4


## A painted-steel plate (the name is kept from the glass look).
static func glass(alpha: float = GLASS_A, _edge_a: float = 0.55, pad: int = 12, _cut: int = CUT) -> StyleBoxFlat:
	return MachineKit.plate(Color(MachineKit.STEEL, maxf(alpha, 0.9)), pad)


## A panel: the plate with the grain and the lit top edge behind the content. Add the content as
## the panel's next child.
static func module(pad: int = 12, alpha: float = GLASS_A) -> PanelContainer:
	return MachineKit.panel(pad, Color(MachineKit.STEEL, maxf(alpha, 0.9)))


## Numbers and small labels: Barlow SemiCondensed SemiBold (was the mono "techy" font).
static func mono() -> Font:
	var f: Font = MachineKit.head_font()
	if f is FontVariation and (f as FontVariation).base_font != null:
		return (f as FontVariation).base_font
	return f


## [g7] Numbers use the same face as text (docs/ART_DIRECTION.md): the name stays for callers.
static func mono_label(text: String, px: int, col: Color) -> Label:
	var l: Label = MachineKit.text(text, px, col, MachineKit.head_font())
	return l


## The machine's name plate (MachineKit.header): the paint stroke, the name, one plain line.
static func header_title(name_: String, sub: String = "", paint_id: String = "workbench") -> HBoxContainer:
	return MachineKit.header(name_, sub, paint_id)


## The HUD layers under the frame (CanvasLayer 1..`below`-1) are hidden while it is open, so no
## HUD text shows through the glass. Returns what was hidden, for show_hud().
static func hide_hud(tree: SceneTree, below: int) -> Array[CanvasLayer]:
	var out: Array[CanvasLayer] = []
	if tree == null or tree.root == null:
		return out
	for n: Node in tree.root.find_children("*", "CanvasLayer", true, false):
		var cl := n as CanvasLayer
		if cl is FocusRing or cl.has_meta("over_screens"):  # [machines3] the focus mark and tips sit over every screen
			continue
		if cl.visible and cl.layer > 0 and cl.layer < below:
			cl.visible = false
			out.append(cl)
	return out


static func show_hud(layers: Array[CanvasLayer]) -> void:
	for cl: CanvasLayer in layers:
		if is_instance_valid(cl):
			cl.visible = true
	layers.clear()


## The full-screen layer behind the panels (MachineKit.backdrop).
static func vignette() -> ColorRect:
	return MachineKit.backdrop()


## Margins for the floating frame: ~80% of the width and height, centred slightly low (a little
## roomier on small logical screens so nothing has to scroll).
static func fit_margins(mc: MarginContainer, vp: Vector2) -> void:
	var small: bool = vp.y < 650.0
	var side: int = int(vp.x * (0.04 if vp.x < 1000.0 else (0.075 if small else 0.11)))  # [v6screens] narrow (UI scale 1.5): every px for the rows
	var top: int = int(vp.y * (0.045 if small else 0.11))
	var bottom: int = int(vp.y * (0.025 if small else 0.06))
	mc.add_theme_constant_override("margin_left", side)
	mc.add_theme_constant_override("margin_right", side)
	mc.add_theme_constant_override("margin_top", top)
	mc.add_theme_constant_override("margin_bottom", bottom)


## Opening: a short fade and a 10 px settle (MachineKit.open_motion), no hologram unfold.
static func unfold(c: Control) -> void:
	MachineKit.open_motion(c)


## Closing: a quick fade; `done` runs when it has closed.
static func fold(c: Control, done: Callable) -> void:
	MachineKit.close_motion(c, done)
