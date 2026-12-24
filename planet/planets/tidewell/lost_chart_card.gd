extends Control
## The small chart card at the HUD's edge while the lead is out (lost_run.gd): the pencilled search
## ring round the crossing, the boat, and each cast as a dot from deep blue (nothing near) to warm
## yellow (close to the wreck). North is up. Metres are measured from the crossing, x east, y north.

const Chart := preload("res://planet/planets/tidewell/lost_chart.gd")
const SIDE: float = 230.0
const PAD: float = 11.0
const FOOT: float = 30.0
const DEEP := Color(0.10, 0.27, 0.46)
const WARM := Color(0.96, 0.74, 0.22)

## One line under the chart, already translated.
var caption: String = "":
	set(v):
		if v != caption:
			caption = v
			queue_redraw()
## The search ring's radius; 0 = most of the card.
var ring_m: float = 0.0:
	set(v):
		ring_m = v
		queue_redraw()
var _half: float = 100.0
var _boat: Vector2 = Vector2.ZERO
var _heading: float = 0.0
var _casts: Array = []


func _init() -> void:
	custom_minimum_size = Vector2(SIDE, SIDE + FOOT)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := ColorRect.new()
	paper.show_behind_parent = true
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = Chart.PAPER
	m.set_shader_parameter("px", custom_minimum_size)
	m.set_shader_parameter("folds", Vector2(2.0, 1.0))
	m.set_shader_parameter("chart", Vector4(PAD / SIDE, PAD / (SIDE + FOOT), 1.0 - 2.0 * PAD / SIDE, (SIDE - 2.0 * PAD) / (SIDE + FOOT)))
	paper.material = m
	add_child(paper)


func setup(half_m: float) -> void:
	_half = maxf(half_m, 1.0)
	queue_redraw()


## heading in degrees clockwise from north; casts: [[Vector2, depth: int, near: float 0..1], ...]
func show_at(boat: Vector2, heading: float, casts: Array) -> void:
	# Called every frame: only a move that can be seen is drawn.
	var still: bool = boat.distance_to(_boat) < _half * 0.002 and absf(angle_difference(deg_to_rad(heading), deg_to_rad(_heading))) < 0.01
	if still and casts.size() == _casts.size():
		return
	_boat = boat
	_heading = heading
	_casts = casts.duplicate()
	queue_redraw()


func _at(m: Vector2) -> Vector2:
	return Vector2(SIDE, SIDE) * 0.5 + Vector2(m.x, -m.y) / _half * (SIDE * 0.5 - PAD)


func _draw() -> void:
	var box := Rect2(PAD, PAD, SIDE - PAD * 2.0, SIDE - PAD * 2.0)
	var mid: Vector2 = box.get_center()
	for i: int in range(1, 4):
		var at: float = PAD + box.size.x * i / 4.0
		draw_line(Vector2(at, box.position.y), Vector2(at, box.end.y), Color(Chart.SEPIA, 0.22), 1.0)
		draw_line(Vector2(box.position.x, at), Vector2(box.end.x, at), Color(Chart.SEPIA, 0.22), 1.0)
	draw_rect(box, Chart.INK, false, 1.0)
	draw_rect(box.grow(-3.0), Color(Chart.INK, 0.6), false, 1.0)
	var r: float = (ring_m if ring_m > 0.0 else _half * 0.86) / _half * box.size.x * 0.5
	var ring := PackedVector2Array()
	for s: int in 73:
		var a: float = s / 72.0
		ring.append(mid + Vector2.from_angle(a * TAU) * (r + sin(a * TAU * 3.0) * 0.6))
	draw_polyline(ring, Color(Chart.LEAD, 0.75), 1.6, true)
	for d: Vector2 in [Vector2(4, 4), Vector2(4, -4)]:
		draw_line(mid - d, mid + d, Color(Chart.LEAD, 0.55), 1.3, true)
	_north(Vector2(box.position.x + 16.0, box.position.y + 12.0))
	for c: Array in _casts:
		_dot(_at(c[0]), int(c[1]), clampf(float(c[2]), 0.0, 1.0))
	_draw_boat(box)
	if caption != "":
		var f: Font = UITheme.face("medium")
		var px: int = 15
		while px > 11 and f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > box.size.x:
			px -= 1
		draw_string(f, Vector2(PAD, SIDE + 13.0), caption, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, px, Chart.INK)


func _north(at: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([at, at + Vector2(-4.5, 13.0), at + Vector2(0.0, 10.0)]), Chart.INK)
	draw_polyline(PackedVector2Array([at, at + Vector2(4.5, 13.0), at + Vector2(0.0, 10.0), at]), Chart.INK, 1.0, true)
	draw_string(UITheme.face("bold"), at + Vector2(-10.0, 27.0), tr("N", "compass"), HORIZONTAL_ALIGNMENT_CENTER, 20.0, 13, Chart.INK)


func _dot(at: Vector2, depth: int, near: float) -> void:
	# Through a grey green in the middle, so the way from cold to warm reads without a muddy step.
	var col: Color = DEEP.lerp(Color(0.42, 0.62, 0.55), near * 2.0) if near < 0.5 else Color(0.42, 0.62, 0.55).lerp(WARM, near * 2.0 - 1.0)
	draw_circle(at + Vector2(0.8, 1.4), 11.5, Color(0.10, 0.05, 0.02, 0.22), true, -1.0, true)
	draw_circle(at, 11.0, col.darkened(0.45), true, -1.0, true)
	draw_circle(at, 9.8, col, true, -1.0, true)
	var f: Font = UITheme.face("bold")
	draw_string(f, at + Vector2(-14.0, 4.6), str(depth), HORIZONTAL_ALIGNMENT_CENTER, 28.0, 13, Color(0.97, 0.95, 0.88) if near < 0.4 else Color(0.13, 0.09, 0.05))


## The mail boat from above. Outside the card it waits at the rim, paler.
func _draw_boat(box: Rect2) -> void:
	var at: Vector2 = _at(_boat)
	var inner: Rect2 = box.grow(-14.0)
	var a: float = 1.0 if inner.has_point(at) else 0.55
	var g := Transform2D(deg_to_rad(_heading), at.clamp(inner.position, inner.end))
	var hull: PackedVector2Array = g * PackedVector2Array([Vector2(0, -11), Vector2(3.6, -5), Vector2(4.6, 1), Vector2(3.8, 9), Vector2(-3.8, 9), Vector2(-4.6, 1), Vector2(-3.6, -5)])
	draw_colored_polygon(hull, Color(0.62, 0.16, 0.10, a))
	hull.append(hull[0])
	draw_polyline(hull, Color(0.97, 0.92, 0.80, a), 2.6, true)
	draw_polyline(hull, Color(0.20, 0.08, 0.05, a), 1.1, true)
	draw_colored_polygon(g * PackedVector2Array([Vector2(-2.2, 0), Vector2(2.2, 0), Vector2(2.2, 5), Vector2(-2.2, 5)]), Color(0.96, 0.91, 0.80, a))
