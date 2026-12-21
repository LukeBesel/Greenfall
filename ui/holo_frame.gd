class_name HoloFrame
extends RefCounted
## [g7] The frame of the workbench, the Locker and the machines' own screens: floating panels
## with gaps where the world shows, in the one instrument look (ui/inst.gd). It was a cyan
## hologram (chamfers, glow, brackets, ticks, scanlines, LEDs, an unfold): docs/ART_DIRECTION.md
## section 7 retired that. The class keeps its name and API for its callers.

const EDGE := Color(0.9, 0.9, 0.87)  # [g7] was cyan: cyan is Lumi's (docs/ART_DIRECTION.md)
const GLASS_A: float = 0.74
const GAP: int = 8
const CUT: int = 12


## [g7] The panel of the one instrument look (ui/inst.gd): no cyan edge, no glow, no chamfers.
static func glass(_alpha: float = GLASS_A, _edge_a: float = 0.55, pad: int = 12, _cut: int = CUT) -> StyleBoxFlat:
	return Inst.panel(pad)


## A floating module: a panel. Add the content as its next child.
static func module(pad: int = 12, _alpha: float = GLASS_A) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Inst.panel(pad))
	return pc


## The mono "techy" font for labels and numbers (Anonymous Pro, with the CJK fallbacks).
static func mono() -> Font:
	if _mono == null:
		var f: Variant = load("res://ui/fonts/AnonymousPro-Bold.ttf") if ResourceLoader.exists("res://ui/fonts/AnonymousPro-Bold.ttf") else null
		if f is Font:
			_mono = f
		else:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["Anonymous Pro", "DejaVu Sans Mono", "Liberation Mono", "Consolas", "Menlo", "monospace"])
			_mono = sf
	return _mono


static var _mono: Font


## [g7] Numbers use the same face as text (docs/ART_DIRECTION.md): the name stays for callers.
static func mono_label(text: String, px: int, col: Color) -> Label:
	return Inst.text(text, px, col, Inst.strong())


## The screen's name plate.
static func header_title(name_: String) -> Control:
	return Inst.header(name_)


## The HUD layers under the frame (CanvasLayer 1..`below`-1) are hidden while it is open, so no
## HUD text shows through the glass. Returns what was hidden, for show_hud().
static func hide_hud(tree: SceneTree, below: int) -> Array[CanvasLayer]:
	var out: Array[CanvasLayer] = []
	if tree == null or tree.root == null:
		return out
	for n: Node in tree.root.find_children("*", "CanvasLayer", true, false):
		var cl := n as CanvasLayer
		if cl.visible and cl.layer > 0 and cl.layer < below:
			cl.visible = false
			out.append(cl)
	return out


static func show_hud(layers: Array[CanvasLayer]) -> void:
	for cl: CanvasLayer in layers:
		if is_instance_valid(cl):
			cl.visible = true
	layers.clear()


## The full-screen layer behind the modules: a flat, light dim (it also keeps clicks off the
## world). The world stays in view round the panels; the panels themselves carry the contrast.
static func vignette() -> ColorRect:
	var cr := ColorRect.new()
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.color = Color(0.02, 0.022, 0.025, 0.5)  # the world at half behind an open screen (art review 2)
	return cr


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


## The screen arrives and leaves with a little weight (ui/inst.gd): no unfold from a line, no
## colour flash, no scan sweep.
static func unfold(c: Control) -> void:
	Inst.arrive(c)


static func fold(c: Control, done: Callable) -> void:
	Inst.leave(c, done)
