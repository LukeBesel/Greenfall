extends Control
## A single fixed-size locator, projected over the target even beyond draw range.
## The amber rim stays visible over dark buildings, the blue-black enamel over sky.

const INK := Color("#0b2029")
const GOLD := FxPalette.GUIDE
const LIGHT := Color("#fff3cc")
const LIFT_M: float = 2.85
const EDGE_INSET: float = 34.0
var edge := EdgeArrow.new()
var _bench: bool = false
var _distance := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.color = GOLD
	edge.hide()
	hide()


func clear() -> void:
	hide()
	edge.hide()


## The inset clears the full width of a pulsing needle or the badge's stem.
## Prefer sliding along the original edge, but never send a leftward cue
## across the whole screen just because the radio covers the bottom left.
static func clear_position(at: Vector2, frame: Rect2, panels: Array[Rect2]) -> Vector2:
	var blocked: Array[Rect2] = []
	var covered := false
	for panel: Rect2 in panels:
		if panel.has_area():
			var area := panel.grow(EDGE_INSET)
			blocked.append(area)
			covered = covered or area.has_point(at)
	if not covered:
		return at
	var best := Vector2.INF
	var score := INF
	var horizontal_edge := is_equal_approx(at.y, frame.end.y) or is_equal_approx(at.y, frame.position.y)
	var vertical_edge := is_equal_approx(at.x, frame.end.x) or is_equal_approx(at.x, frame.position.x)
	var edge_bias := frame.size.x * 0.25
	for area: Rect2 in blocked:
		for p: Vector2 in [Vector2(area.position.x - 1.0, at.y), Vector2(area.end.x, at.y),
				Vector2(at.x, area.position.y - 1.0), Vector2(at.x, area.end.y)]:
			if p != p.clamp(frame.position, frame.end):
				continue
			var cost := at.distance_squared_to(p)
			if (horizontal_edge and p.y != at.y) or (vertical_edge and p.x != at.x):
				cost += edge_bias * edge_bias
			if cost >= score:
				continue
			var available := true
			for other: Rect2 in blocked:
				if other.has_point(p):
					available = false
					break
			if available:
				best = p
				score = cost
	return best


func track(cam: Camera3D, point: Vector3, bench: bool, alpha: float, swell: float = 0.0, hud: HUD = null, metres: float = 0.0, reserved := Rect2()) -> void:
	if cam == null or alpha <= 0.0:
		clear()
		return
	var caption := distance_text(metres) if metres >= 10.0 else ""
	if caption != _distance:
		_distance = caption
		queue_redraw()
	var rect := get_viewport().get_visible_rect().grow(-EDGE_INSET)
	var panels: Array[Rect2] = []
	if hud:
		panels = hud.guide_panels()
	if reserved.has_area():
		panels.append(reserved)
	var behind := cam.is_position_behind(point)
	var at := Vector2.ZERO if behind else cam.unproject_position(point)
	if behind or not rect.has_point(at):
		hide()
		var local := cam.to_local(point)
		var dir := Vector2(local.x, -local.y)
		if dir.length_squared() < 0.00001 or (behind and absf(dir.x) < 0.001):
			dir = Vector2.DOWN
		var cue := clear_position(Waypoint.edge_point(rect, dir), rect, panels)
		if not cue.is_finite():
			clear()
			return
		edge.show()
		edge.place(cue, dir.angle(), alpha)
		return
	edge.hide()
	if not _distance.is_empty():
		rect = rect.grow(-14.0)
		for i in panels.size():
			panels[i] = panels[i].grow(14.0)
		at = at.clamp(rect.position, rect.end)
	at = clear_position(at, rect, panels)
	if not at.is_finite():
		hide()
		return
	show()
	position = at
	modulate.a = alpha
	scale = Vector2.ONE * (1.0 + 0.12 * swell)
	if bench != _bench:
		_bench = bench
		queue_redraw()


func _draw() -> void:
	draw_badge(self, _bench, _distance.is_empty())
	if not _distance.is_empty():
		draw_distance(self, get_theme_default_font(), _distance)


static func distance_text(metres: float) -> String:
	return Objectives.dist_text(metres) if metres >= 100.0 else TranslationServer.translate("%d m") % roundi(metres)


static func draw_distance(item: CanvasItem, font: Font, caption: String) -> void:
	var at := Vector2(-42, 35)
	item.draw_string_outline(font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, 84, 16, 5, INK)
	item.draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, 84, 16, LIGHT)


static func draw_badge(item: CanvasItem, bench: bool, stem: bool = true) -> void:
	# Clipped corners leave a flat seat for the small stem beneath the badge.
	var rim := PackedVector2Array([
		Vector2(-2, -17), Vector2(2, -17), Vector2(17, -2), Vector2(17, 2),
		Vector2(2, 17), Vector2(-2, 17), Vector2(-17, 2), Vector2(-17, -2), Vector2(-2, -17)])
	if stem:
		item.draw_line(Vector2(0, 16), Vector2(0, 26), Color(INK, 0.75), 3.0, true)
		item.draw_line(Vector2(0, 16), Vector2(0, 26), LIGHT, 1.4, true)
	item.draw_polyline(rim, Color(GOLD, 0.12), 8.0, true)
	item.draw_colored_polygon(rim.slice(0, 8), Color(INK, 0.94))
	item.draw_polyline(rim, Color(INK, 0.82), 3.8, true)
	item.draw_polyline(rim, GOLD, 1.8, true)
	item.draw_line(Vector2(-7, -12), Vector2(-2, -17), LIGHT, 1.8, true)
	if bench:
		# Open jaw, shank, and eye of a diagonal spanner.
		item.draw_line(Vector2(-5, 5), Vector2(3, -3), LIGHT, 3.5, true)
		item.draw_circle(Vector2(-5, 5), 2.6, LIGHT, true, -1.0, true)
		item.draw_circle(Vector2(-5, 5), 1.05, INK, true, -1.0, true)
		item.draw_arc(Vector2(3.6, -3.6), 3.25, -0.14, PI * 1.54, 20, LIGHT, 2.7, true)
	else:
		item.draw_colored_polygon(PackedVector2Array([Vector2(0, -6), Vector2(6, 0),
			Vector2(0, 6), Vector2(-6, 0)]), LIGHT)


## Use a free stretch of the top edge. The mission, wallet and events have priority.
static func home_slot(view: Rect2, avoid: Array[Rect2]) -> Vector2:
	for y: float in [36.0, 82.0, 128.0]:
		for shift: float in [0.0, -140.0, 140.0, -280.0, 280.0, 76.0 - view.size.x * 0.5, view.size.x * 0.5 - 76.0]:
			var at := Vector2(view.get_center().x + shift, view.position.y + y)
			var box := Rect2(at - Vector2(68, 22), Vector2(136, 44))
			if not view.encloses(box):
				continue
			var clear := true
			for panel: Rect2 in avoid:
				if panel.has_area() and box.intersects(panel):
					clear = false
					break
			if clear:
				return at
	return Vector2.INF


const COMPACT := Vector2(136, 44)
const NAMED := Vector2(288, 44)


## Expand in place. A new event must never push a clear bearing off screen.
static func route_size(at: Vector2, view: Rect2, avoid: Array[Rect2], font: Font, title: String) -> Vector2:
	if title.is_empty() or font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > 134:
		return COMPACT
	var box := Rect2(at - NAMED * 0.5, NAMED)
	if not view.encloses(box):
		return COMPACT
	for panel: Rect2 in avoid:
		if panel.has_area() and box.intersects(panel):
			return COMPACT
	return NAMED


static func draw_home(item: CanvasItem, font: Font, label: String, direction: Vector2, route := false, title := "") -> void:
	var tint := GOLD if route else Color("#66efff")
	var span := (COMPACT.x if title.is_empty() else NAMED.x) * 0.5 - 3.0
	var rim := PackedVector2Array([Vector2(-span,-10),Vector2(7-span,-17),Vector2(span,-17),
		Vector2(span,10),Vector2(span-7,17),Vector2(-span,17),Vector2(-span,-10)])
	item.draw_colored_polygon(rim.slice(0, 6), Color(INK, 0.94))
	item.draw_polyline(rim, Color(tint, 0.4), 1.0, true)
	item.draw_line(rim[1], rim[1] + Vector2(27,0), tint, 2.0, true)
	if route:
		var badge := Vector2(20-span,0)
		item.draw_polyline(PackedVector2Array([badge+Vector2.LEFT*10,badge+Vector2.UP*10,badge+Vector2.RIGHT*10,
			badge+Vector2.DOWN*10,badge+Vector2.LEFT*10]), tint, 2, true)
		item.draw_circle(badge, 3, Color.WHITE)
	else:
		item.draw_polyline(PackedVector2Array([Vector2(-54,0),Vector2(-45,-8),Vector2(-36,0)]), tint, 2, true)
		item.draw_polyline(PackedVector2Array([Vector2(-51,0),Vector2(-51,7),Vector2(-39,7),Vector2(-39,0)]), tint, 2, true)
	if not title.is_empty():
		item.draw_string(font, Vector2(38-span,6), title, HORIZONTAL_ALIGNMENT_LEFT, 134, 16, Color.WHITE)
		item.draw_line(Vector2(span-103,-9), Vector2(span-103,9), Color(tint,0.55), 1.0)
	item.draw_string(font, Vector2(span-99, 6), label, HORIZONTAL_ALIGNMENT_CENTER, 69, 16, Color.WHITE if title.is_empty() else tint)
	var c := Vector2(span-18, 0)
	var side := direction.orthogonal() * 6
	item.draw_colored_polygon(PackedVector2Array([c + direction * 10, c - direction * 6 + side,
		c - direction * 3, c - direction * 6 - side]), tint)
