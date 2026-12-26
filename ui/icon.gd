class_name UIIcon
extends Control
## Vector icons for upgrades and the Bot Fabricator. See tests/test_icon_names.gd.
## The sled and Juno upgrade symbols are original Greenfall drawings made in code with OpenAI Codex.

@export var kind: String = "cube"
@export var color: Color = Color(1.0, 0.85, 0.35)


func _init(p_kind: String = "cube", p_size: float = 48.0, p_color: Color = Color(1.0, 0.85, 0.35)) -> void:
	kind = p_kind
	color = p_color
	custom_minimum_size = Vector2(p_size, p_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s: Vector2 = size
	var c: Vector2 = s * 0.5
	var r: float = minf(s.x, s.y) * 0.5
	if kind.begins_with("fab_"):
		_draw_fabricator(c, r)
		return
	var outline := Color(0.12, 0.07, 0.18)
	var stroke := maxf(1.5, r * 0.12)
	draw_circle(c, r, Color(color, 0.18))
	match kind:
		"cube":
			var top := PackedVector2Array([c + Vector2(0, -r * 0.75), c + Vector2(r * 0.65, -r * 0.38), c + Vector2(0, 0), c + Vector2(-r * 0.65, -r * 0.38)])
			var left := PackedVector2Array([c + Vector2(-r * 0.65, -r * 0.38), c, c + Vector2(0, r * 0.75), c + Vector2(-r * 0.65, r * 0.38)])
			var right := PackedVector2Array([c, c + Vector2(r * 0.65, -r * 0.38), c + Vector2(r * 0.65, r * 0.38), c + Vector2(0, r * 0.75)])
			draw_colored_polygon(top, color.lightened(0.3))
			draw_colored_polygon(left, color)
			draw_colored_polygon(right, color.darkened(0.25))
		"box":
			draw_rect(Rect2(c - Vector2(r * 0.6, r * 0.45), Vector2(r * 1.2, r * 0.9)), color)
			draw_rect(Rect2(c - Vector2(r * 0.6, r * 0.45), Vector2(r * 1.2, r * 0.25)), color.lightened(0.3))
			draw_rect(Rect2(c + Vector2(r * 0.2, -r * 0.1), Vector2(r * 0.18, r * 0.45)), outline)
		"scoop":
			draw_arc(c + Vector2(0, -r * 0.1), r * 0.6, 0.2, PI - 0.2, 16, color, r * 0.25)
			draw_line(c + Vector2(-r * 0.7, -r * 0.6), c + Vector2(r * 0.7, -r * 0.6), color.lightened(0.3), r * 0.12)
		"beam":  # Scoop Reach uses the same emitter as Scoop Beam in the research tree.
			ResearchIcons.draw(self, kind, c + Vector2(0, 0.18 * r), 0.82 * r, color, stroke)
		"tread":  # The Hover Sled's saddle, handlebars, tapered deck and twin hover pods.
			var trim := color.lightened(0.3)
			draw_line(c + Vector2(-0.58, -0.27) * r, c + Vector2(-0.12, -0.27) * r, trim, stroke, true)
			draw_polyline(PackedVector2Array([c + Vector2(0.34, -0.06) * r,
				c + Vector2(0.17, -0.57) * r, c + Vector2(-0.08, -0.57) * r]), color, stroke, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-0.76, -0.15) * r,
				c + Vector2(0.42, -0.15) * r, c + Vector2(0.84, 0.06) * r,
				c + Vector2(0.57, 0.22) * r, c + Vector2(-0.62, 0.22) * r]), color)
			for x: float in [-0.41, 0.36]:
				draw_line(c + Vector2(x - 0.19, 0.42) * r, c + Vector2(x + 0.19, 0.42) * r, trim, stroke, true)
		"bulb":
			var globe := c + Vector2(0, -0.22) * r
			draw_arc(globe, 0.46 * r, 0.76 * PI, 0.24 * PI + TAU, 30, color, stroke, true)
			for side: float in [-1.0, 1.0]:
				draw_line(c + Vector2(0.34 * side, 0.09) * r, c + Vector2(0.18 * side, 0.4) * r, color, stroke, true)
			draw_line(c + Vector2(-0.23, 0.4) * r, c + Vector2(0.23, 0.4) * r, color, stroke, true)
			draw_line(c + Vector2(-0.15, 0.64) * r, c + Vector2(0.15, 0.64) * r, color, stroke, true)
		"scan":
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var edge := c + corner * (0.6 * r)
				draw_polyline(PackedVector2Array([edge - Vector2(corner.x * 0.34, 0) * r,
					edge, edge - Vector2(0, corner.y * 0.34) * r]), color, stroke, true)
			draw_line(c + Vector2(-0.72, 0) * r, c + Vector2(0.72, 0) * r, color, stroke, true)
		"music":
			draw_polyline(PackedVector2Array([c + Vector2(-0.23, 0.46) * r, c + Vector2(-0.23, -0.42) * r,
				c + Vector2(0.56, -0.64) * r, c + Vector2(0.56, 0.24) * r]), color, stroke, true)
			draw_circle(c + Vector2(-0.39, 0.46) * r, 0.22 * r, color, true, -1, true)
			draw_circle(c + Vector2(0.4, 0.24) * r, 0.22 * r, color, true, -1, true)
		"jets":  # a hovering body on two streams of air
			draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.6), Vector2(r * 1.2, r * 0.45)), color)
			for k: int in 2:
				var x: float = (k - 0.5) * r * 0.75
				draw_colored_polygon(PackedVector2Array([c + Vector2(x - r * 0.2, -r * 0.05), c + Vector2(x + r * 0.2, -r * 0.05), c + Vector2(x, r * 0.7)]), color.lightened(0.3))
		"stack":
			for k: int in 3:
				draw_rect(Rect2(c + Vector2(-r * 0.32 + (k % 2) * r * 0.06, r * 0.35 - k * r * 0.42), Vector2(r * 0.64, r * 0.38)), color.lightened(k * 0.12))
		"press":
			draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.75), Vector2(r * 1.2, r * 0.25)), color.darkened(0.2))
			draw_rect(Rect2(c + Vector2(-r * 0.1, -r * 0.5), Vector2(r * 0.2, r * 0.4)), color.darkened(0.3))
			draw_rect(Rect2(c + Vector2(-r * 0.45, -r * 0.05), Vector2(r * 0.9, r * 0.55)), color)
		"speed":
			for k: int in 3:
				draw_line(c + Vector2(-r * 0.7, (k - 1) * r * 0.35), c + Vector2(r * (0.2 + k * 0.15), (k - 1) * r * 0.35), color, r * 0.15)
		"auto":
			draw_arc(c, r * 0.55, 0.3, TAU - 0.6, 24, color, r * 0.18)
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.55, -r * 0.45), c + Vector2(r * 0.9, -r * 0.05), c + Vector2(r * 0.25, -r * 0.05)]), color)
		"magnet":
			draw_arc(c + Vector2(0, -r * 0.05), r * 0.45, 0.0, PI, 16, color, r * 0.3)
			draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.6), Vector2(r * 0.3, r * 0.5)), Color(0.95, 0.3, 0.3))
			draw_rect(Rect2(c + Vector2(r * 0.3, -r * 0.6), Vector2(r * 0.3, r * 0.5)), Color(0.95, 0.3, 0.3))
		"fan":
			draw_arc(c, r * 0.8, 0.0, TAU, 36, color, r * 0.08, true)
			for k: int in 4:
				var axis := Vector2.UP.rotated(k * PI / 2.0) * r
				var side := axis.orthogonal()
				draw_colored_polygon(PackedVector2Array([c + axis * 0.09, c + axis * 0.35 - side * 0.17,
					c + axis * 0.59 - side * 0.15, c + axis * 0.67 + side * 0.1,
					c + axis * 0.51 + side * 0.32, c + axis * 0.22 + side * 0.15]), color)
			draw_circle(c, r * 0.15, color.lightened(0.3))
		"heater":
			for k: int in 3:
				var wave := PackedVector2Array()
				for j: int in 13:
					wave.append(c + Vector2((k - 1) * 0.45 + sin(j * TAU / 12.0) * 0.10, 0.42 - j * 0.09) * r)
				draw_polyline(wave, color, r * 0.14, true)
			draw_line(c + Vector2(-0.65, 0.64) * r, c + Vector2(0.65, 0.64) * r, color, r * 0.14)
		"lock":
			draw_arc(c + Vector2(0, -r * 0.2), r * 0.3, PI, TAU, 12, color, r * 0.14)
			draw_rect(Rect2(c + Vector2(-r * 0.45, -r * 0.2), Vector2(r * 0.9, r * 0.7)), color)
		"hex":
			var pts := PackedVector2Array()
			for k: int in 6:
				var a: float = TAU * k / 6.0 + PI / 6.0
				pts.append(c + Vector2(cos(a), sin(a)) * r * 0.75)
			draw_colored_polygon(pts, color)
		_:
			draw_circle(c, r * 0.5, color)


## A small monochrome symbol survives the 22 px list and the compact
## detail pane. The large preview still shows the actual table or worker.
func _draw_fabricator(c: Vector2, r: float) -> void:
	var unit := r / 11.0
	draw_set_transform(c, 0.0, Vector2.ONE * unit)
	match kind:
		"fab_line":
			_stroke([Vector2(-9, 8), Vector2(-4, -1), Vector2(3, -6), Vector2(7, -3)])
			_stroke([Vector2(-10, 8), Vector2(1, 8)])
			_stroke([Vector2(4, 3), Vector2(3, 0), Vector2(7, -3), Vector2(10, 0), Vector2(9, 3)])
			draw_circle(Vector2(-4, -1), 2.4, color, true, -1, true)
		"fab_speed":
			draw_arc(Vector2(0, 2), 8.5, PI * 0.84, TAU + PI * 0.16, 32, color, 1.8, true)
			draw_circle(Vector2(0, 2), 2.1, color, true, -1, true)
			_stroke([Vector2(0, 2), Vector2(4.7, -2.7)])
			_stroke([Vector2(-5, 8), Vector2(5, 8)])
		"fab_shuttle":
			_stroke([Vector2(-9, -4), Vector2(9, -4), Vector2(4, -9)])
			_stroke([Vector2(9, 4), Vector2(-9, 4), Vector2(-4, 9)])
		"fab_next":
			for i: int in 3:
				_stroke([Vector2(-9, -6 + 6*i), Vector2(8 if i == 0 else -2, -6 + 6*i)])
			_stroke([Vector2(5, -1), Vector2(5, 9)])
			_stroke([Vector2(0, 4), Vector2(10, 4)])


func _stroke(points: PackedVector2Array) -> void:
	draw_polyline(points, color, 1.9, true)
