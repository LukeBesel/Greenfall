extends Control
## The six town lights trace the arc of Lumi's flight. The same mark blooms
## into a leaf at full restoration. Draw on the existing cover or town title.

const GOLD := Color("ffc366")
const PEARL := Color("ffefd2")
const MINT := Color("8ff4c5")
const LEAF_OPEN_S := 0.85
const LEAF_FULL_S := 1.25


static var _halo: GradientTexture2D
var restored := true
var keepsake := false
var _seconds := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not keepsake:
		custom_minimum_size = Vector2(0, 43)
	if keepsake or Settings.reduced_motion:
		_seconds = 1.8
	else:
		create_tween().tween_method(_reveal, 0.0, 1.8, 1.8)


func _reveal(t: float) -> void:
	_seconds = t
	queue_redraw()


func _draw() -> void:
	if keepsake:
		# The archive and map keep the finished image, without replaying
		# the arrival animation or taking another line on the card.
		draw_mark(self, size * 0.5, minf(1.0, minf(size.x / 240.0, size.y / 38.0)), _seconds, restored, true)
	else:
		draw_mark(self, Vector2(size.x * 0.5, 21), minf(1.0, size.x / 270.0), _seconds, restored, Settings.reduced_motion)


static func _glow(c: Control, p: Vector2, r: float, tint: Color, strength: float) -> void:
	if not _halo:
		_halo = GradientTexture2D.new()
		_halo.width = 96
		_halo.height = 96
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
		var light := Gradient.new()
		light.offsets = PackedFloat32Array([0.0, 0.12, 0.32, 0.67, 1.0])
		light.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.64), Color(1, 1, 1, 0.26),
				Color(1, 1, 1, 0.056), Color(1, 1, 1, 0.0)])
		_halo.gradient = light
	var extent := Vector2.ONE * (r * 1.65)
	c.draw_texture_rect(_halo, Rect2(p - extent, extent * 2.0), false, Color(tint, strength * 0.74))


## The six lights travel inwards. A shoot rises first, then the leaves
## unfold from the stem as the last pair reaches it.
static func leaf_scale(seconds: float, still: bool) -> Vector2:
	if still:
		return Vector2.ONE
	return Vector2(lerpf(0.15, 1.0, smoothstep(LEAF_OPEN_S, LEAF_FULL_S, seconds)),
		lerpf(0.25, 1.0, smoothstep(0.36, LEAF_OPEN_S, seconds)))


## Vertical offset and scale. The nose starts on the horizon. Lift as
## the outer lights come on and clear the arc with the innermost pair.
static func shuttle_pose(seconds: float, still: bool) -> Vector2:
	var lift := 1.0 if still else smoothstep(0.42, 1.28, seconds)
	return Vector2(12.0 * (1.0 - lift), lerpf(0.4, 1.0, lift))


static func draw_mark(c: Control, center: Vector2, mark_scale: float, seconds: float, restored: bool, still: bool) -> void:
	var tint := MINT if restored else GOLD
	var reveal := 1.0 if still else smoothstep(0.0, 1.75, seconds)
	c.draw_set_transform(center, 0.0, Vector2.ONE * mark_scale)
	# Keep the warm halo on the ship as it clears the horizon.
	var ship := Vector2(0, 1) if restored else shuttle_pose(seconds, still)
	_glow(c, Vector2(0, ship.x - 2.0 * ship.y), 22.0 * ship.y, tint, 0.46)
	var rim := Vector2(0.0, 232.0)
	for side: int in [-1, 1]:
		for i: int in 12:
			var a := 0.085 + i * 0.038
			var end := a + 0.039
			var x := rim + Vector2.from_angle(-PI * 0.5 + side * a) * 227.0
			var y := rim + Vector2.from_angle(-PI * 0.5 + side * end) * 227.0
			c.draw_line(x, y, Color(tint, 0.6 * (1.0 - i / 12.0)), 1.15, true)
		for i: int in 3:
			var p := rim + Vector2.from_angle(-PI * 0.5 + side * (0.15 + i * 0.127)) * 227.0
			var level := smoothstep(0.015, 0.33, reveal - (2 - i) * 0.23)
			_glow(c, p, 6.6, tint, level)
			c.draw_circle(p, 2.15, tint.darkened((1.0 - level) * 0.70), true, -1.0, true)
			c.draw_circle(p, 1.12, Color(PEARL, level), true, -1.0, true)
		if restored:
			var stem := Vector2(0, 6)
			var growth := leaf_scale(seconds, still)
			var leaf := PackedVector2Array()
			for v: Vector2 in [Vector2(1, 3), Vector2(3, -5), Vector2(9, -10), Vector2(17, -12), Vector2(14, -3), Vector2(8, 2)]:
				var end := Vector2(side * v.x, v.y + (4 if side < 0 else 0))
				leaf.append(stem + (end - stem) * growth)
			c.draw_colored_polygon(leaf, MINT if side > 0 else Color("44c5a8"))
			c.draw_line(stem, stem + Vector2(side * 11, -11 if side > 0 else -7) * growth, Color("205965"), 1.4, true)
	if restored:
		c.draw_line(Vector2(0, 3), Vector2(0, 11), MINT, 2.0, true)
	else:
		c.draw_set_transform(center + Vector2.DOWN * ship.x * mark_scale, 0.0, Vector2.ONE * ship.y * mark_scale)
		for side: int in [-1, 1]:
			c.draw_colored_polygon(PackedVector2Array([Vector2(0, -17), Vector2(side * 13, 6),
					Vector2(side * 4, 2)]), PEARL if side < 0 else GOLD)
		c.draw_colored_polygon(PackedVector2Array([Vector2(-2, 4), Vector2(2, 4),
			Vector2(0, 9 + reveal * 7)]), Color("8febff"))
	var pulse := 0.0 if still else smoothstep(0.65, 0.92, reveal) * (1.0 - smoothstep(0.92, 1.0, reveal))
	_glow(c, Vector2(0, -15), 9.0 + pulse * 14.0, PEARL, 0.2 + pulse * 0.8)
	c.draw_set_transform(Vector2.ZERO)
