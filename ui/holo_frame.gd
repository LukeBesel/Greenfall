class_name HoloFrame
extends RefCounted
## The Locker and workshop share the waypoint display's glass and cyan edge markings.
const EDGE := Color("64eeff")
const GLASS_A: float = 0.74
const GAP: int = 8
const CUT: int = 12



static func glass(_alpha: float = GLASS_A, _edge_a: float = 0.55, pad: int = 12, _cut: int = CUT) -> StyleBoxFlat:
	var plate := Inst.box(Color(0.034,0.107,0.16,clampf(_alpha,0.3,0.88)),Color(EDGE,_edge_a*0.6),1,pad)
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
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_child(Inst.header(name_))
	return pad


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
	cr.color = Color(0.012, 0.038, 0.065, 0.32)  # the world at half behind an open screen (art review 2)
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


## The workbench and the Bot Bay: a centred frame, wide enough for a list and its detail and never
## stretched across an ultra-wide screen. Short logical screens (interface scale 1.5) get every pixel.
static func fit_bench(mc: MarginContainer, vp: Vector2) -> void:
	var small: bool = vp.y < 650.0
	var side: int = int((vp.x - minf(vp.x * (0.93 if small else 0.86), 1240.0)) * 0.5)
	var edge: int = int(vp.y * (0.03 if small else 0.06))
	for m: String in ["margin_left", "margin_right"]:
		mc.add_theme_constant_override(m, side)
	for m: String in ["margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(m, edge)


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


static func mark_locked(b: Button) -> void:
	b.custom_minimum_size.x = maxf(38,b.custom_minimum_size.x)
	b.accessibility_name = TranslationServer.translate("Locked") + " " + b.text
	b.set_meta("locked",true)
	if not b.text.is_empty():
		b.add_theme_constant_override("outline_size",1)
		b.text = "      "+b.text
	b.draw.connect(func() -> void:
		var c := Vector2(14 if not b.text.is_empty() else b.size.x*0.5,b.size.y*0.5)
		draw_lock(b,c))


static func draw_lock(item: CanvasItem,c: Vector2) -> void:
	var tint := Color("b7dfec")
	item.draw_arc(c+Vector2.UP*2,4,PI,TAU,16,tint,1.8,true)
	item.draw_rect(Rect2(c+Vector2(-6,-2),Vector2(12,9)),tint)
	item.draw_circle(c+Vector2.DOWN*2,1.5,Color("0c202b"),true,-1,true)


static func step_button(step: int, tip: String, action: Callable) -> Button:
	var b := nav_button("",action.bind(step))
	b.custom_minimum_size = Vector2(40,36)
	b.tooltip_text = tip
	b.accessibility_name = tip
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.draw.connect(func() -> void:
		var c := b.size*0.5
		var shape := PackedVector2Array([c+Vector2(-step*3,-7),c+Vector2(step*4,0),c+Vector2(-step*3,7)])
		b.draw_polyline(shape,Color("4decff44"),6,true)
		b.draw_polyline(shape,Color.WHITE if b.is_hovered() else EDGE,2,true))
	return b


const SUN := Color("ff9f51")
static var _halo: GradientTexture2D

static func light(canvas: CanvasItem, at: Vector2, radius: Vector2, tint: Color) -> void:
	if not _halo:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0,0.1,0.32,0.65,1.0])
		ramp.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.76),Color(1,1,1,0.33),Color(1,1,1,0.075),Color(1,1,1,0)])
		_halo = GradientTexture2D.new()
		_halo.gradient = ramp
		_halo.width = 192
		_halo.height = 192
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5,0.5)
		_halo.fill_to = Vector2(1.0,0.5)
	canvas.draw_texture_rect(_halo,Rect2(at-radius,radius*2),false,tint)


## The round light behind a turning model: a soft blue glow, two thin circles and one slow, faint
## arc. All cyan and quiet, so the look you try on is the brightest thing there.
class Dial extends Control:
	var rotor := Node2D.new()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		add_child(rotor)
		rotor.draw.connect(_sweep)
		resized.connect(_fit)
		_fit()

	func _fit() -> void:
		rotor.position = size*0.5
		rotor.queue_redraw()
		queue_redraw()

	func _process(dt: float) -> void:
		if not Settings.reduced_motion and is_visible_in_tree():
			rotor.rotation = fposmod(rotor.rotation + minf(dt,0.06)*0.12,TAU)

	func _radius() -> float:
		return minf(size.x,size.y)*0.47

	func _sweep() -> void:
		var r := _radius()
		if r < 1:
			return
		for i in 2:
			rotor.draw_arc(Vector2.ZERO,r,i*PI,i*PI+0.9,48,Color(EDGE,0.42),2,true)

	func _draw() -> void:
		var r := _radius()
		if r < 1:
			return
		draw_set_transform(size*0.5)
		HoloFrame.light(self,Vector2.ZERO,Vector2.ONE*r*1.7,Color("0f5a80b0"))
		draw_arc(Vector2.ZERO,r,0,TAU,128,Color(EDGE,0.16),1,true)
		draw_arc(Vector2.ZERO,r*0.88,0,TAU,128,Color(EDGE,0.08),1,true)
		for i in 60:
			var d := Vector2.from_angle(i*TAU/60)
			draw_line(d*r*0.955,d*r*0.975,Color(EDGE,0.26 if i%5==0 else 0.12),1,true)


static func instrument(host: Control, behind := false) -> void:
	var dial := Dial.new()
	dial.name = "Instrument"
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial.show_behind_parent = behind
	host.add_child(dial)
	dial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Compact action with a drawn tick and a separate focus ring.
static func compact(b: Button) -> void:
	b.custom_minimum_size = Vector2(126,36)
	b.clip_text = false
	b.add_theme_color_override("font_focus_color",Color.WHITE)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_color_override("font_color",Color("dcfbff"))
	b.add_theme_color_override("font_hover_color",Color.WHITE)
	b.add_theme_color_override("font_pressed_color",Color.WHITE)
	b.add_theme_color_override("font_disabled_color",Color("9dbbc5"))
	for state in ["normal","hover","pressed","disabled","focus"]:
		var active: bool = state in ["hover","pressed"]
		var sb := Inst.box(Color("0c5367ed" if active else "061a27bf"),Color(EDGE,0.86 if active else 0.42),1,5)
		if state=="focus":
			sb.bg_color = Color.TRANSPARENT
			sb.border_color = SUN
			sb.set_border_width_all(2)
		sb.content_margin_left = 34
		sb.content_margin_right = 14
		b.add_theme_stylebox_override(state,sb)
	b.draw.connect(func() -> void:
		var p := Vector2(17,roundf(b.size.y*0.5))
		b.draw_rect(Rect2(p-Vector2.ONE*7,Vector2.ONE*14),Color(EDGE,0.32 if b.disabled else 0.88),false,1.2)
		if not b.disabled and (not b.has_meta("selected") or b.get_meta("selected")):
			b.draw_polyline(PackedVector2Array([p+Vector2(-4,0),p+Vector2(-1,3),p+Vector2(5,-4)]),EDGE,2,true))


static func mask_preview(view: SubViewportContainer, locked: bool) -> void:
	if not locked:
		view.material = null
		return
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	float a = texture(TEXTURE, UV).a;
	COLOR = vec4(0.008,0.018,0.035,smoothstep(0.08,0.6,a));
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
