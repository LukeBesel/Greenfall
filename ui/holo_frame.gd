class_name HoloFrame
extends RefCounted
## The Locker and workshop share the waypoint display's glass and cyan edge markings.
const EDGE := Color("64eeff")
const GLASS_A: float = 0.74
const GAP: int = 8
const CUT: int = 12



static func glass(_alpha: float = GLASS_A, _edge_a: float = 0.55, pad: int = 12, _cut: int = CUT) -> StyleBoxFlat:
	var plate := Inst.box(Color(0.034,0.107,0.16,maxf(_alpha,0.93)),Color(EDGE,_edge_a*0.6),1,pad)
	plate.shadow_color = Color(0.0,0.01,0.035,0.45)
	plate.shadow_size = 5
	return plate


## A floating module: a panel. Add the content as its next child.
static func module(pad: int = 12, _alpha: float = GLASS_A) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", glass(_alpha,0.55,pad))
	pc.draw.connect(_edges.bind(pc))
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
	var title := Inst.text("  //  " + name_.to_upper() + "  ",19,EDGE,Inst.stencil())
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return title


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

static func _edges(pc: Control) -> void:
	var w := pc.size.x
	var h := pc.size.y
	var span := minf(38,w*0.15)
	for start in [Vector2(1,1), Vector2(w-1,h-1)]:
		var side := 1.0 if start.x < 2 else -1.0
		pc.draw_line(start,start+Vector2.RIGHT*span*side,EDGE,2)
		pc.draw_line(start,start+Vector2.DOWN*minf(h*0.2,10)*side,EDGE,2)


static func nav_button(title: String, action: Callable, wide := false) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(132 if wide else 48,42)
	b.add_theme_font_size_override("font_size",17 if wide else 28)
	b.add_theme_color_override("font_color",EDGE)
	b.add_theme_color_override("font_hover_color",Color.WHITE)
	b.add_theme_stylebox_override("normal",glass(0.92,0.7,4))
	b.add_theme_stylebox_override("hover",Inst.box(Color("104957"),EDGE,1,4))
	b.add_theme_stylebox_override("focus",Inst.box(Color.TRANSPARENT,Inst.AMBER,2,4))
	b.pressed.connect(action)
	return b


## Broken arcs leave room for the figure, even in a narrow preview.
static func draw_stage(stage: Control) -> void:
	var c := stage.size*0.5
	var r := minf(c.x,c.y)
	stage.draw_rect(Rect2(Vector2.ZERO,stage.size),Color("123349"))
	for i in 48:
		stage.draw_circle(c,r*(1.55-i*0.026),Color(0.22,0.77,0.87,0.019))
	for side in [0.0, PI]:
		stage.draw_arc(c,r*0.9,side-0.88,side+0.88,64,Color(EDGE,0.32),1.3,true)
		stage.draw_arc(c,r*0.94,side-0.16,side+0.16,24,EDGE,2,true)
		for i in range(-9,10):
			var d := Vector2.from_angle(side+i*0.087)
			stage.draw_line(c+d*r*0.97,c+d*(r*0.97+(9 if i%3==0 else 4)),Color(EDGE,0.55),1,true)
		var x := c.x + (c.x-25)*cos(side)
		if c.x > r+48:
			for y in [20,stage.size.y-20]:
				var pt := Vector2(x,y)
				stage.draw_line(pt-Vector2(6,0),pt+Vector2(6,0),EDGE,1)
				stage.draw_line(pt-Vector2(0,6),pt+Vector2(0,6),EDGE,1)


static func mask_preview(view: SubViewportContainer, locked: bool) -> void:
	if not locked:
		view.material = null
		return
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	float a = texture(TEXTURE, UV).a;
	COLOR = vec4(mix(vec3(0.08,0.23,0.32),vec3(0.008,0.018,0.035),smoothstep(0.08,0.6,a)),1.0);
}"""
	mat.shader = shader
	view.material = mat


## Overlay controls follow the model's frame rather than the window edges.
static func cycle_arrows(view: Control, change: Callable) -> Control:
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for step in [-1,1]:
		var b := nav_button("",change.bind(step))
		b.tooltip_text = TranslationServer.translate("Previous") if step<0 else TranslationServer.translate("Next")
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.custom_minimum_size = Vector2(56,64)
		b.add_theme_stylebox_override("normal",Inst.box(Color("105471ce"),Color("76faff"),1,0))
		b.add_theme_stylebox_override("hover",Inst.box(Color("168ca9"),Color.WHITE,2,0))
		b.draw.connect(func() -> void:
			var c := b.size*0.5
			var pts := PackedVector2Array([c+Vector2(-6*step,-13),c+Vector2(7*step,0),c+Vector2(-6*step,13)])
			b.draw_polyline(pts,Color("36dfff65"),9,true)
			b.draw_polyline(pts,Color.WHITE,3.6,true))
		overlay.add_child(b)
		var place := func() -> void:
			var half := overlay.size*0.5
			var offset := minf(half.x-31,half.y*0.88+54)
			b.size = Vector2(56,64)
			b.position = (half+Vector2(offset*step,0)-b.size*0.5).round()
		overlay.resized.connect(place)
		place.call()
	return overlay
