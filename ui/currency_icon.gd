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


func _draw() -> void:
	draw_token(self, currency, size * 0.5, minf(size.x, size.y) * 0.46, color, line_w)
