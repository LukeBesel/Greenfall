class_name BadgeTexture
extends Texture2D
## [keys] One key badge as a texture (PromptGlyph art, drawn straight onto the canvas: no image,
## no viewport), for places that take a Texture2D: a Button's icon ("Close" with the Esc / B cap
## on its right), a TextureRect. It is the binding of the device in use: `kb` on keyboard and
## mouse, `pad` on a controller ("" = no badge there, the texture is then 0 wide). It changes when
## the device or a binding changes, and Buttons re-lay themselves out (Texture2D.changed).
## Use BadgeTexture.on_button(button, kb, pad) for a shortcut badge on a button.

var kb: String = ""
var pad: String = ""
var px: int = 13
var tint: Color = UITheme.CREAM
var _spec: Dictionary = {}
var _size: Vector2 = Vector2.ZERO


func _init(p_kb: String = "", p_pad: String = "", p_px: int = 13) -> void:
	kb = p_kb
	pad = p_pad
	px = p_px
	Settings.input_device_changed.connect(_on_device)
	Settings.changed.connect(refresh)
	refresh()


func _on_device(_p: bool) -> void:
	refresh()


## The action shown on the device in use ("" = none).
func action() -> String:
	var a: String = pad if Settings.last_input_pad else kb
	if a == "" or not PromptGlyph.has_binding(a, Settings.last_input_pad):
		return ""
	return a


func refresh() -> void:
	var a: String = action()
	var sp: Dictionary = PromptGlyph.spec_for(a, Settings.last_input_pad) if a != "" else {}
	var sz: Vector2 = Vector2(PromptGlyph.badge_w(sp, px), PromptGlyph.badge_h(px) + 2) if a != "" else Vector2.ZERO
	if sp == _spec and sz == _size:
		return
	_spec = sp
	_size = sz
	emit_changed()


## A shortcut badge on the button's right (its text stays the words: "Close", not "Close  [Esc]").
static func on_button(b: Button, p_kb: String, p_pad: String, p_px: int = 13) -> BadgeTexture:
	var t := BadgeTexture.new(p_kb, p_pad, p_px)
	b.icon = t
	b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.expand_icon = false
	return t


func _get_width() -> int:
	return int(_size.x)


func _get_height() -> int:
	return int(_size.y)


func _has_alpha() -> bool:
	return true


func _is_pixel_opaque(_x: int, _y: int) -> bool:
	return false


func _draw(to: RID, pos: Vector2, modulate: Color, _transpose: bool) -> void:
	_paint(to, Rect2(pos, _size), modulate)


func _draw_rect(to: RID, rect: Rect2, _tile: bool, modulate: Color, _transpose: bool) -> void:
	_paint(to, rect, modulate)


func _draw_rect_region(to: RID, rect: Rect2, _src: Rect2, modulate: Color, _transpose: bool, _clip_uv: bool) -> void:
	_paint(to, rect, modulate)


func _paint(to: RID, rect: Rect2, modulate: Color) -> void:
	if _spec.is_empty() or rect.size.x <= 0.0:
		return
	var h: float = float(PromptGlyph.badge_h(px))
	var w: float = PromptGlyph.badge_w(_spec, px)
	var r := Rect2((rect.position + (rect.size - Vector2(w, h)) * 0.5).round(), Vector2(w, h))
	PromptGlyph.draw_badge(RidCanvas.new(to), r, _spec, tint * modulate, PromptGlyph.inner_px(px), modulate.a < 0.75)


## The few CanvasItem draw calls PromptGlyph.draw_badge makes, onto a bare canvas item RID.
class RidCanvas extends RefCounted:
	var rid: RID

	func _init(p_rid: RID) -> void:
		rid = p_rid

	func draw_style_box(sb: StyleBox, r: Rect2) -> void:
		sb.draw(rid, r)

	func draw_string(f: Font, pos: Vector2, t: String, al: int = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0, fs: int = 16, col: Color = Color.WHITE) -> void:
		f.draw_string(rid, pos, t, al as HorizontalAlignment, w, fs, col)

	func draw_circle(c: Vector2, r: float, col: Color) -> void:
		RenderingServer.canvas_item_add_circle(rid, c, r, col, true)

	func draw_arc(c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, w: float = -1.0, aa: bool = false) -> void:
		var pts := PackedVector2Array()
		for i: int in n:
			var t: float = a0 + (a1 - a0) * float(i) / float(maxi(n - 1, 1))
			pts.append(c + Vector2(cos(t), sin(t)) * r)
		RenderingServer.canvas_item_add_polyline(rid, pts, PackedColorArray([col]), w, aa)

	func draw_line(a: Vector2, b: Vector2, col: Color, w: float = -1.0, aa: bool = false) -> void:
		RenderingServer.canvas_item_add_line(rid, a, b, col, w, aa)

	func draw_polyline(pts: PackedVector2Array, col: Color, w: float = -1.0, aa: bool = false) -> void:
		RenderingServer.canvas_item_add_polyline(rid, pts, PackedColorArray([col]), w, aa)

	func draw_rect(r: Rect2, col: Color, filled: bool = true, w: float = -1.0) -> void:
		if filled:
			RenderingServer.canvas_item_add_rect(rid, r, col)
		else:
			RenderingServer.canvas_item_add_polyline(rid, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]), PackedColorArray([col]), w)

	func draw_colored_polygon(pts: PackedVector2Array, col: Color) -> void:
		RenderingServer.canvas_item_add_polygon(rid, pts, PackedColorArray([col]))
