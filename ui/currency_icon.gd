class_name CurrencyIcon
extends Control
## A single mark from a 14px price to a sale flying into the wallet.
## The smaller text changes colour for affordability. Metal and glass keep
## their own silhouettes and finish, even on a selected row.

const CUBE: Texture2D = preload("res://ui/currency/cube.svg")
const PARTS: Texture2D = preload("res://ui/currency/parts.svg")

var currency: String = "cubes"
var color: Color = UITheme.CREAM
var line_w: float = 1.4
var gain := 0.0


func _init(cur: String = "cubes", px: float = 18.0, col: Color = Color(0, 0, 0, 0)) -> void:
	currency = cur
	custom_minimum_size = Vector2(px, px)
	color = col if col.a > 0.0 else tint(cur)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


static func tint(cur: String) -> Color:
	return Color.html(str(Currencies.def(Currencies.canonical(cur)).get("color", "#f4ecd8")))


static func draw_token(canvas: CanvasItem, currency_id: String, center: Vector2, radius: float, tint_color: Color, line_width: float = 1.5) -> void:
	var key := Currencies.icon(currency_id)
	if key != "cube" and key != "part":
		HudIcons.draw(canvas, key, center, radius, tint_color, line_width)
		return
	# The outer 20px in each 128px texture hold the halo. Keep the solid
	# silhouette within the touch target, with a little light beyond it.
	var tex := CUBE if key == "cube" else PARTS
	var extent := Vector2.ONE * (radius * 1.4)
	var lift := clampf(tint_color.r - 0.23, 0.0, 0.45) if key == "cube" else 0.0
	var white := Color(1.0 + lift, 1.0 + lift, 1.0 + lift, tint_color.a)
	canvas.draw_texture_rect(tex, Rect2(center - extent, extent * 2.0), false, white)
	if radius < 8:
		return
	# Crisp edges at wallet scale. Keep small prices free of extra detail.
	var r := radius * 0.56
	if key == "cube":
		var up := Vector2.UP * r
		var side := Vector2.RIGHT * r * 0.87
		var diamond := PackedVector2Array([center + up, center + side + up * 0.5, center, center - side + up * 0.5, center + up])
		canvas.draw_colored_polygon(diamond.slice(0,4), Color(0.77,1,1,0.65 * white.a))
		canvas.draw_polyline(diamond, Color(0.94,1,1,white.a), 1.1, true)
		canvas.draw_line(center, center - up, Color(0.75,1,1,white.a), 1.3, true)
	else:
		canvas.draw_arc(center, r * 0.85, 0, TAU, 24, Color(0.46,0.22,0.01,white.a), 1.3, true)
		canvas.draw_circle(center, r * 0.55, Color(0.04,0.09,0.14,white.a), true, -1, true)
		canvas.draw_arc(center, r * 0.61, 0.25, PI, 12, Color(1,0.96,0.6,white.a), 1, true)


static func gain_sparks(canvas: CanvasItem, center: Vector2, radius: float, amount: float, tint_color: Color) -> void:
	if amount <= 0.0 or Settings.reduced_motion:
		return
	var distance := radius * (1.8 - 0.9 * amount * amount)
	for i: int in 6:
		var dir := Vector2.RIGHT.rotated(i * TAU / 6.0 - 0.38)
		canvas.draw_line(center + dir * distance, center + dir * (distance + 4.0 * amount), Color(tint_color, amount), 1.7, true)


func _draw() -> void:
	var radius := minf(size.x, size.y) * 0.46
	draw_token(self, currency, size * 0.5, radius * (1.0 + gain * 0.2), color, line_w)
	gain_sparks(self, size * 0.5, radius, gain, Color("#ffdd77"))
