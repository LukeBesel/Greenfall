extends RefCounted
## Draw Lumi directly on the loader's canvas. The marker follows actual
## progress. His hands can keep sorting the pile while a job is running,
## without loading another 3D scene, model, texture or animation player.

const PERIOD := 1.85
const IVORY := Color("f8e7cd")
const SHADE := Color("a77a65")
const VISOR := Color("122330")
const CYAN := Color("97f9fb")
const COPPER := Color("ee9661")


static func phase(time_s: float, reduced: bool) -> float:
	return 0.0 if reduced else fposmod(time_s / PERIOD, 1.0)


## Local coordinates, with the top edge of the bar at y = 0. The piece
## rolls up, arcs into the hopper and disappears before the cycle wraps.
static func pickup_at(p: float) -> Vector2:
	var lift := smoothstep(0.2, 0.84, p)
	return Vector2(13.0 - smoothstep(0.0, 0.22, p) * 3.0, -5.0).lerp(Vector2(-18, -17), lift) \
		- Vector2(0.0, sin(PI * lift) * 8.0)


static func _pill(c: Control, center: Vector2, w: float, h: float, color: Color) -> void:
	var r := h * 0.5
	var end := Vector2((w - h) * 0.5, 0.0)
	c.draw_rect(Rect2(center - end - Vector2(0, r), Vector2(w - h, h)), color)
	c.draw_circle(center - end, r, color, true, -1.0, true)
	c.draw_circle(center + end, r, color, true, -1.0, true)


static func _piece(c: Control, kind: int, a: float) -> void:
	if kind == 0:  # tin can
		c.draw_rect(Rect2(-3.5, -4, 7, 8), Color(COPPER, a))
		c.draw_rect(Rect2(-4, -4, 8, 1.5), Color(IVORY, a))
		c.draw_rect(Rect2(-4, 3, 8, 1), Color(IVORY, a))
	elif kind == 1:  # tyre
		c.draw_circle(Vector2.ZERO, 3.4, Color("95a69e", a), false, 2.6, true)
	else:  # taped box
		c.draw_rect(Rect2(-5, -4, 10, 8), Color("c59365", a))
		c.draw_rect(Rect2(-1, -4, 2, 4), Color(IVORY, a))


static func draw(c: Control, start: Vector2, width: float, scale: float, progress: float, time_s: float, reduced: bool) -> void:
	var head := width * clampf(progress, 0.0, 1.0)
	var marker := start + Vector2(head, 0.0)
	var unit := Vector2.ONE * scale
	var p := phase(time_s, reduced)
	var lift := smoothstep(0.2, 0.84, p)
	var working := 1.0 - smoothstep(0.95, 1.0, progress)
	var reach := sin(PI * smoothstep(0.0, 0.82, p)) * working
	var bob := 0.0 if reduced else sin(TAU * p) * 1.35
	# The remaining debris stays planted on the unfilled strip.
	for i: int in 7:
		var x := width * (i + 0.65) / 7.0
		var a := smoothstep(17.0, 36.0, (x - head) / scale)
		if a > 0.0:
			c.draw_set_transform(start + Vector2(x, -4.0 * scale), 0.28 if i % 2 == 0 else -0.12, unit * 0.82)
			_piece(c, i % 3, a * 0.7)
	c.draw_set_transform(marker, 0.0, unit)
	# Hover jets, belly and hopper.
	c.draw_line(Vector2(-26, -9 + bob), Vector2(-27, -3), Color(CYAN, 0.48), 2.0, true)
	c.draw_line(Vector2(-18, -9 + bob), Vector2(-17, -3), Color(CYAN, 0.48), 2.0, true)
	_pill(c, Vector2(-22, -11 + bob), 16, 5, SHADE)
	_pill(c, Vector2(-22, -16 + bob), 21, 11, IVORY)
	_pill(c, Vector2(-19, -16 + bob), 10, 6, VISOR)
	c.draw_circle(Vector2(-19, -16 + bob), 1.3 + lift * (1.0 - smoothstep(0.86, 1.0, p)), CYAN)
	# An elbow that bends as the grabber reaches toward the next item.
	var elbow := Vector2(-8, -12 + bob)
	var claw := Vector2(-3 + reach * 6.0, -16 + reach * 5.0 + bob)
	c.draw_line(Vector2(-13, -17 + bob), elbow, SHADE, 3.4, true)
	c.draw_line(elbow, claw, IVORY, 3.0, true)
	c.draw_circle(elbow, 2.4, COPPER, true, -1.0, true)
	c.draw_circle(claw, 2.0, CYAN, true, -1.0, true)
	# Visor and two round eyes, tilted toward the piece.
	c.draw_set_transform(marker + Vector2(-21, -33 + bob) * scale, reach * 0.11, unit)
	c.draw_line(Vector2(-10, -7), Vector2(-14, -16), SHADE, 1.5, true)
	c.draw_circle(Vector2(-14, -16), 2, COPPER, true, -1.0, true)
	_pill(c, Vector2(0, 1), 37, 23, SHADE)
	_pill(c, Vector2.ZERO, 37, 22, IVORY)
	_pill(c, Vector2(4.0, 0.0), 27, 17, VISOR)
	c.draw_circle(Vector2(-14, 1), 3, COPPER, true, -1.0, true)
	for x: float in [1.5, 11.0]:
		c.draw_circle(Vector2(x, 1.0 + reach), 2.65, CYAN, true, -1.0, true)
	c.draw_set_transform(marker, 0.0, unit)
	if working > 0.0:
		var piece := pickup_at(p)
		if reach > 0.02:
			c.draw_line(claw, piece, Color(CYAN, reach * 0.18), 5.0, true)
			c.draw_line(claw, piece, Color(CYAN, reach), 1.2, true)
		var size := 1.0 if reduced else smoothstep(0.0, 0.13, p) * (1.0 - smoothstep(0.55, 0.84, p))
		if size > 0.01:
			c.draw_set_transform(marker + piece * scale, -0.23 - lift * 1.4, unit * size)
			_piece(c, 0 if reduced else int(time_s / PERIOD) % 3, working)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
