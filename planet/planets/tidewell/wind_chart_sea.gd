extends Control
## The sea chart in the storm chart's panel (wind_chart.gd): home with its light in the middle, the
## five islands round it, and the storm's front, which has come nearer with every island made ready.
## It drifts a little; with Settings.reduced_motion it lies still.

const HOLO := Color("87e7f8")
const DEEP := Color(0.022, 0.115, 0.16, 0.95)
const LINE := Color(0.53, 0.9, 0.97, 0.11)
const LAND := Color(0.33, 0.52, 0.53, 0.95)
const SHORE := Color(0.62, 0.87, 0.89, 0.55)
const TICK := Color("8fd6a0")
const LIGHT := Color(1.0, 0.9, 0.7)
const CLOUD := Color(0.55, 0.66, 0.74)
const NAME_PX: int = 13
const FAR_OUT: float = 0.93      # the front's middle, in chart halves from home: with nothing ready,
const NEAR_IN: float = 0.4       # and with all five
const RATE: float = 0.05         # redraws a second are few: the front is slow

var _rows: Array[Dictionary] = []
var _at: Array[Vector2] = []
var _home: String = ""
var _wind := Vector2.RIGHT
var _near: float = 0.0
var _site: int = -1
var _t: float = 0.0
var _next: float = 0.0


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `at`: wind_chart.gd places(), `wind`: the way it blows on the chart, `near`: 0 far out to 1.
func show_islands(rows: Array[Dictionary], at: Array[Vector2], home: String, wind: Vector2, near: float) -> void:
	_rows = rows
	_at = at
	_home = home
	_wind = Vector2(wind.x, -wind.y)
	_near = near
	queue_redraw()


func mark(site: int) -> void:
	_site = site
	queue_redraw()


func _process(delta: float) -> void:
	if Settings.reduced_motion or not is_visible_in_tree():
		return
	_t += delta
	_next -= delta
	if _next <= 0.0:
		_next = RATE
		queue_redraw()


func _spot(v: Vector2) -> Vector2:
	return size * 0.5 + Vector2(v.x * (size.x * 0.5 - 62.0), -v.y * (size.y * 0.5 - 34.0))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DEEP)
	for k: int in range(1, 8):
		draw_line(Vector2(size.x * k / 8.0, 0), Vector2(size.x * k / 8.0, size.y), LINE, 1.0)
	for k: int in range(1, 6):
		draw_line(Vector2(0, size.y * k / 6.0), Vector2(size.x, size.y * k / 6.0), LINE, 1.0)
	_storm()
	var mid: Vector2 = size * 0.5
	for i: int in _rows.size():
		if int(_rows[i]["site"]) == _site:
			_way(mid, _spot(_at[i]))
	_land(mid, 1.25, 0)
	_lamp(mid)
	_name(_home, mid, Color(LIGHT, 0.95))
	for i: int in _rows.size():
		var p: Vector2 = _spot(_at[i])
		var on: bool = int(_rows[i]["site"]) == _site
		_land(p, 1.0, i + 1)
		if _rows[i]["ready"]:
			draw_polyline(PackedVector2Array([p + Vector2(-5, 0), p + Vector2(-1, 4), p + Vector2(6, -5)]), TICK, 2.5, true)
		elif on:
			draw_circle(p, 4.0, Color.WHITE, true, -1.0, true)
			draw_arc(p, 19.0, 0.0, TAU, 40, HOLO, 1.6, true)
		else:
			draw_circle(p, 3.0, HOLO, true, -1.0, true)
		_name(str(_rows[i]["name"]), p, Color.WHITE if on else (Color(TICK, 0.85) if _rows[i]["ready"] else Color(0.8, 0.92, 0.95, 0.85)))
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Color(HOLO, 0.35), false, 1.0)


## An island's outline: the same one every time for the same number.
func _land(p: Vector2, big: float, seed_: int) -> void:
	var pts := PackedVector2Array()
	for k: int in 18:
		var a: float = TAU * k / 18.0
		var r: float = (11.0 + 2.4 * sin(a * 2.0 + seed_ * 2.1) + 1.5 * sin(a * 3.0 + seed_ * 4.7)) * big
		pts.append(p + Vector2(cos(a) * r * 1.2, sin(a) * r * 0.85))
	draw_colored_polygon(pts, LAND)
	pts.append(pts[0])
	draw_polyline(pts, SHORE, 1.2, true)


func _lamp(p: Vector2) -> void:
	for k: int in 3:
		draw_circle(p + Vector2(0, -9), 13.0 - 3.5 * k, Color(LIGHT, 0.09), true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 5), p + Vector2(-2.4, -7), p + Vector2(2.4, -7), p + Vector2(4, 5)]), Color(0.93, 0.93, 0.9))
	draw_circle(p + Vector2(0, -9), 3.0, LIGHT, true, -1.0, true)


## The way from home to the marked island, dotted.
func _way(from: Vector2, to: Vector2) -> void:
	var on: Vector2 = (to - from).normalized()
	var m: float = 24.0
	while m < from.distance_to(to) - 24.0:
		draw_circle(from + on * m, 1.5, Color(HOLO, 0.8), true, -1.0, true)
		m += 9.0


## Under the island, always whole inside the chart.
func _name(text: String, p: Vector2, tint: Color) -> void:
	var font: Font = UITheme.face("medium")
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX).x
	var at := Vector2(clampf(p.x - wide * 0.5, 5.0, maxf(5.0, size.x - wide - 5.0)), minf(p.y + 27.0, size.y - 6.0))
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX, 5, Color(DEEP, 0.85))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX, tint)


## Soft bands of cloud across the sea, square to the wind, with a front line of small arrows.
func _storm() -> void:
	var half: float = (_wind * size * 0.5).length()
	var along: Vector2 = _wind.orthogonal()
	var edge: float = half * lerpf(FAR_OUT, NEAR_IN, _near) - 6.0
	var mid: Vector2 = size * 0.5
	var long: float = size.length()
	for band: int in 4:
		var pts := PackedVector2Array()
		for k: int in 25:
			var s: float = lerpf(-0.5, 0.5, k / 24.0)
			pts.append(mid - _wind * (edge + 13.0 * band + _swell(s, band)) + along * s * long)
		pts.append(mid - _wind * long + along * long * 0.5)
		pts.append(mid - _wind * long - along * long * 0.5)
		draw_colored_polygon(pts, Color(CLOUD, 0.17))
	var front := PackedVector2Array()
	for k: int in 49:
		var s: float = lerpf(-0.5, 0.5, k / 48.0)
		front.append(mid - _wind * (edge + _swell(s, 0)) + along * s * long)
	draw_polyline(front, Color(0.86, 0.94, 0.98, 0.7), 1.8, true)
	for k: int in range(2, 48, 4):
		var p: Vector2 = front[k]
		var on: Vector2 = (front[k + 1] - front[k - 1]).normalized() * 5.0
		draw_colored_polygon(PackedVector2Array([p - on, p + on, p + _wind * 7.5]), Color(0.86, 0.94, 0.98, 0.7))


func _swell(s: float, band: int) -> float:
	return 7.0 * sin(s * 9.0 + band * 0.9 + _t * 0.22) + 4.0 * sin(s * 17.0 - band * 1.7 - _t * 0.16)


## How open to the wind an island lies, as one to three strokes of wind; -1 is a tick.
class WindSign extends Control:
	var strength: int = 0

	func _init() -> void:
		custom_minimum_size = Vector2(44, 17)
		size_flags_horizontal = Control.SIZE_SHRINK_END
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var right: float = size.x
		if strength < 0:
			draw_polyline(PackedVector2Array([Vector2(right - 17, 8), Vector2(right - 11, 14), Vector2(right - 1, 3)]), TICK, 2.4, true)
			return
		for k: int in 3:
			var pts := PackedVector2Array()
			for i: int in 13:
				var x: float = i / 12.0
				pts.append(Vector2(right - 40.0 + 12.5 * k + x * 14.0, 8.0 - 3.0 * sin(x * TAU)))
			if k < 2:
				pts.resize(11)
			draw_polyline(pts, Color(HOLO, 0.95 if k <= strength else 0.2), 2.0, true)
