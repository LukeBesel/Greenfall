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
	var key := Currencies.icon(currency_id)
	if key != "cube" and key != "part":
		HudIcons.draw(canvas, key, center, radius, tint_color, line_width)
		return
	var cube := key == "cube"
	var hue := Color("2acfff") if cube else Color("ffad2d")
	var core := Color("c1fbff") if cube else Color("fff3ab")
	var alpha := tint_color.a
	var r := radius*0.9
	var width := clampf(r*0.026,1.0,2.6)
	if not _bloom:
		_bloom = GradientTexture2D.new()
		_bloom.width = 128
		_bloom.height = 128
		_bloom.fill = GradientTexture2D.FILL_RADIAL
		_bloom.fill_from = Vector2(0.5,0.5)
		_bloom.fill_to = Vector2(1.0,0.5)
		_bloom.gradient = Gradient.new()
		_bloom.gradient.offsets = PackedFloat32Array([0.0,0.46,0.66,1.0])
		_bloom.gradient.colors = PackedColorArray([Color(1,1,1,0.12),Color(1,1,1,0.27),Color(1,1,1,0.09),Color(1,1,1,0)])
	var extent := Vector2.ONE*r*1.55
	canvas.draw_texture_rect(_bloom,Rect2(center-extent,extent*2),false,Color(hue,alpha))
	var outline := PackedVector2Array()
	if cube:
		for i in 6:
			outline.append(center+Vector2.UP.rotated(i*TAU/6)*r)
		for i in [0,2,4]:
			var face := PackedVector2Array([center,outline[(i+5)%6],outline[i],outline[i+1]])
			var glass := [Color("60e9ff"),Color("1377ff"),Color("1bafff")][i/2] as Color
			canvas.draw_colored_polygon(face,Color(glass,alpha*(0.42 if r<13 else 0.26)))
			if r > 13:
				canvas.draw_line(outline[i],center+Vector2.DOWN*r*0.24,Color(hue,alpha*0.36),width*0.7,true)
		for i in [1,3,5]:
			canvas.draw_line(center,outline[i],Color(hue,0.45*alpha),width*3,true)
			canvas.draw_line(center,outline[i],Color(core,alpha),width,true)
		if r > 14:
			# A suspended energy cell inside the glass casing.
			for i in 6:
				var point := outline[i]
				var inner := center.lerp(point,0.44)
				var next := center.lerp(outline[(i+1)%6],0.44)
				canvas.draw_colored_polygon(PackedVector2Array([inner,next,center]),Color(hue,(0.18+0.08*(i%3))*alpha))
				canvas.draw_line(inner,next,Color(core,alpha*0.85),width*0.7,true)
				if i%2:
					canvas.draw_line(center.lerp(point,0.7),point,Color(core,alpha),width*1.8,true)
				if r > 22:
					for j in [-1,1]:
						var near := point.lerp(outline[posmod(i+j,6)],0.24)
						canvas.draw_line(center.lerp(point,0.88),center.lerp(near,0.88),Color(core,alpha*0.91),width*0.8,true)
			canvas.draw_texture_rect(_bloom,Rect2(center-extent*0.43,extent*0.86),false,Color(hue,alpha))
			canvas.draw_circle(center,r*0.094,Color(core,alpha),true,-1,true)
	else:
		var teeth := 10 if r > 18 else 8
		for i in teeth:
			var a := TAU*i/teeth
			for j in 4:
				var angle: float = a+[-0.31,-0.21,0.21,0.31][j]*TAU/teeth
				outline.append(center+Vector2.UP.rotated(angle)*r*(0.78 if j in [0,3] else 1.0))
		if r > 17:
			for i in teeth:
				var k := i*4
				var dir := Vector2.UP.rotated(TAU*i/teeth)
				canvas.draw_colored_polygon(outline.slice(k,k+4),Color(hue,alpha*(0.56 if i%2 else 0.3)))
				canvas.draw_circle(center+dir*r*0.87,r*0.035,Color(core,alpha),true,-1,true)
				canvas.draw_line(center+dir*r*0.5,center+dir*r*0.7,Color(core,alpha*0.8),width,true)
		var ring := r*0.36
		canvas.draw_arc(center,r*0.6,0,TAU,40,Color(hue,alpha*0.27),r*0.37,true)
		canvas.draw_arc(center,ring,0,TAU,40,Color(hue,alpha*0.42),width*3,true)
		canvas.draw_arc(center,ring,0,TAU,40,Color(core,alpha),width,true)
		if r > 12:
			for i in 3:
				canvas.draw_arc(center,r*0.49,i*TAU/3+0.06,(i+1)*TAU/3-0.09,16,Color(core,alpha*0.94),width*0.9,true)
				canvas.draw_arc(center,r*0.63,i*TAU/3+0.12,(i+1)*TAU/3-0.12,18,Color(hue,alpha*0.85),width*0.85,true)
	outline.append(outline[0])
	canvas.draw_polyline(outline,Color(hue,0.16*alpha),width*5,true)
	canvas.draw_polyline(outline,Color(hue,0.8*alpha),width*2,true)
	canvas.draw_polyline(outline,Color(core,0.95*alpha),width*0.85,true)
	if r > 20:
		for i in [0,2,4]:
			var pt := outline[i if cube else i*6+1]
			canvas.draw_texture_rect(_bloom,Rect2(pt-extent*0.24,extent*0.48),false,Color(core,alpha))
			canvas.draw_circle(pt,r*0.026,Color.WHITE*Color(1,1,1,alpha),true,-1,true)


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
