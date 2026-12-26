class_name CurrencyIcon
extends Control
## A single mark from a 14px price to a sale flying into the wallet.
## The smaller text changes colour for affordability. Every planet's money and the
## gear are artwork (assets/currency/README.md) and keep their own colours, even on
## a selected row.

const CUBE: Texture2D = preload("res://assets/currency/cube.png")
const PARTS: Texture2D = preload("res://assets/currency/parts.png")
const GLASS: Texture2D = preload("res://assets/currency/glass.png")
const SALT: Texture2D = preload("res://assets/currency/salt.png")
const ICE: Texture2D = preload("res://assets/currency/ice.png")
const INGOTS: Texture2D = preload("res://assets/currency/ingots.png")
## Dark metal goes black at price size. Below LIFT_FULL px of radius the art gets
## the whole lift, above LIFT_NONE none, so the large picture stays as painted.
const LIFT_FULL := 13.0
const LIFT_NONE := 32.0
## Icon key (data/currencies.json "icon") -> its picture, the lift and the light behind it.
const ART: Dictionary = {
	"cube": {"tex": CUBE, "lift": Color(1.7, 2.05, 2.35), "glow": Color("2acfff")},
	"part": {"tex": PARTS, "lift": Color(1.6, 1.4, 1.35), "glow": Color("ff3b1f")},
	"glass": {"tex": GLASS, "lift": Color(1.25, 1.25, 1.2), "glow": Color("ff9a35")},
	"salt": {"tex": SALT, "lift": Color(1.2, 1.2, 1.2), "glow": Color("cfe6f2")},
	"ice": {"tex": ICE, "lift": Color(1.35, 1.35, 1.35), "glow": Color("5fb4ff")},
	"ingot": {"tex": INGOTS, "lift": Color(1.6, 1.5, 1.42), "glow": Color("ff8a50")},
}

var currency: String = "cubes"
## Whose money "cubes" is here. "" = the planet Lumi is on; a save slot names its own.
var planet: String = ""
var color: Color = UITheme.CREAM
var line_w: float = 1.4
static var _bloom: GradientTexture2D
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
	draw_art(canvas, Currencies.icon(currency_id), center, radius, tint_color, line_width)


## The same by icon key ("cube", "part", "glass", "salt", "ice", "ingot").
static func draw_art(canvas: CanvasItem, key: String, center: Vector2, radius: float, tint_color: Color, line_width: float = 1.5) -> void:
	if not ART.has(key):
		HudIcons.draw(canvas, key, center, radius, tint_color, line_width)
		return
	var art: Dictionary = ART[key]
	var alpha := tint_color.a
	var small := 1.0 - smoothstep(LIFT_FULL, LIFT_NONE, radius)
	var halo := Vector2.ONE * radius * 1.5
	canvas.draw_texture_rect(_glow_texture(), Rect2(center - halo, halo * 2.0), false, Color(art["glow"] as Color, alpha * lerpf(0.5, 0.6, small)))
	var lift := Color.WHITE.lerp(art["lift"] as Color, small)
	var extent := Vector2.ONE * radius
	canvas.draw_texture_rect(art["tex"] as Texture2D, Rect2(center - extent, extent * 2.0), false, Color(lift, alpha))


## A soft light behind the metal that keeps its outline off a dark panel. Its middle
## is empty, so the gear's bore stays open.
static func _glow_texture() -> GradientTexture2D:
	if not _bloom:
		_bloom = GradientTexture2D.new()
		_bloom.width = 128
		_bloom.height = 128
		_bloom.fill = GradientTexture2D.FILL_RADIAL
		_bloom.fill_from = Vector2(0.5, 0.5)
		_bloom.fill_to = Vector2(1.0, 0.5)
		_bloom.gradient = Gradient.new()
		_bloom.gradient.offsets = PackedFloat32Array([0.24, 0.5, 0.7, 1.0])
		_bloom.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.34), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
	return _bloom


static func gain_sparks(canvas: CanvasItem, center: Vector2, radius: float, amount: float, tint_color: Color) -> void:
	if amount <= 0.0 or Settings.reduced_motion:
		return
	var distance := radius * (1.8 - 0.9 * amount * amount)
	for i: int in 6:
		var dir := Vector2.RIGHT.rotated(i * TAU / 6.0 - 0.38)
		canvas.draw_line(center + dir * distance, center + dir * (distance + 4.0 * amount), Color(tint_color, amount), 1.7, true)


func _draw() -> void:
	var radius := minf(size.x, size.y) * 0.46
	var key := Currencies.local_icon(planet) if planet != "" and currency == Currencies.CUBES else Currencies.icon(currency)
	draw_art(self, key, size * 0.5, radius * (1.0 + gain * 0.2), color, line_w)
	gain_sparks(self, size * 0.5, radius, gain, color.lerp(Color.WHITE, 0.35))
