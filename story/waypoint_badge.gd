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
			var area := panel.grow(EDGE_INSET * ReadableUI.drawn())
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
	var grow := ReadableUI.drawn()  # HUD size and Text size: the badge and its number grow as one
	var rect := get_viewport().get_visible_rect().grow(-EDGE_INSET * grow)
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
		rect = rect.grow(-14.0 * grow)
		for i in panels.size():
			panels[i] = panels[i].grow(14.0 * grow)
		at = at.clamp(rect.position, rect.end)
	at = clear_position(at, rect, panels)
	if not at.is_finite():
		hide()
		return
	show()
	position = at
	modulate.a = alpha
	scale = Vector2.ONE * (1.0 + 0.12 * swell) * grow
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


## A hollow diamond distinguishes a side signal from the solid mission badge
## and the player's flag, even when they share a colour.
static func draw_signal(item: CanvasItem, at: Vector2, tint: Color, grow := 1.0) -> void:
	var r := 10.0 * grow
	var rim := PackedVector2Array([at + Vector2.UP * r, at + Vector2.RIGHT * r,
		at + Vector2.DOWN * r, at + Vector2.LEFT * r, at + Vector2.UP * r])
	item.draw_colored_polygon(rim.slice(0, 4), Color(INK, 0.78))
	item.draw_polyline(rim, INK, 4.0 * grow, true)
	item.draw_polyline(rim, tint, 1.8 * grow, true)
	item.draw_circle(at, 2.5 * grow, tint, true, -1, true)


static func draw_badge(item: CanvasItem, bench: bool, stem: bool = true) -> void:
	# Clipped corners leave a flat seat for the small stem beneath the badge.
	var rim := PackedVector2Array([
		Vector2(-2, -17), Vector2(2, -17), Vector2(17, -2), Vector2(17, 2),
		Vector2(2, 17), Vector2(-2, 17), Vector2(-17, 2), Vector2(-17, -2), Vector2(-2, -17)])
	if stem:
		item.draw_line(Vector2(0, 16), Vector2(0, 26), Color(INK, 0.75), 3.0, true)
		item.draw_line(Vector2(0, 16), Vector2(0, 26), LIGHT, 1.4, true)
	HoloFrame.light(item,Vector2.ZERO,Vector2(31,28),Color(GOLD,0.42))
	item.draw_polyline(rim, Color(GOLD, 0.16), 7.0, true)
	item.draw_colored_polygon(rim.slice(0, 8), Color(INK, 0.94))
	item.draw_polyline(rim, Color(INK, 0.82), 3.8, true)
	item.draw_polyline(rim, GOLD, 1.8, true)
	item.draw_polyline(rim.slice(6,9),LIGHT,1.4,true)
	for side in [-1,1]:
		var tip := Vector2(side*21,0)
		item.draw_polyline(PackedVector2Array([tip+Vector2(-side*4,-5),tip,tip+Vector2(-side*4,5)]),GOLD,1.35,true)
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
## The strip is drawn ReadableUI.drawn() times larger from its middle; the sizes below are at 1.
static func home_slot(view: Rect2, avoid: Array[Rect2]) -> Vector2:
	var grow := ReadableUI.drawn()
	var side := view.size.x * 0.5 - 76.0 * grow
	for y: float in [36.0, 82.0, 128.0]:
		for shift: float in [0.0, -140.0 * grow, 140.0 * grow, -280.0 * grow, 280.0 * grow, -side, side]:
			var at := Vector2(view.get_center().x + shift, view.position.y + y * grow)
			var box := strip_box(at)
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


## The strip's box on screen, centred on `at`.
static func strip_box(at: Vector2, strip := COMPACT) -> Rect2:
	var shown := strip * ReadableUI.drawn()
	return Rect2(at - shown * 0.5, shown)


## Expand in place. A new event must never push a clear bearing off screen.
static func route_size(at: Vector2, view: Rect2, avoid: Array[Rect2], font: Font, title: String) -> Vector2:
	if title.is_empty() or font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > 134:
		return COMPACT
	var box := strip_box(at, NAMED)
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


## The heading tape lives on the HUD layer. Its midpoint is always the camera,
## even when the goal card leaves more room on the left than on the right.
class Navigator extends Control:
	const HALF_ARC := 75.0
	const SKY := Color("#66efff")
	const AMBER := FxPalette.GUIDE
	const DARK := Color("#04121d")
	const CARDINALS := ["N", "E", "S", "W"]
	var heading := 0.0
	# Keep the same label through small distance changes on a shared bearing.
	const TIE_M := 0.5
	var _preferred := ""
	var goal_m := INF
	var home_m := INF
	var destination := ""
	var home := ""
	var personal := ""
	var personal_angle := 0.0
	## The pin was placed for the player (a USB CD clue), not chosen: the goal keeps its entry.
	var pin_yields := false
	var route_angle := 0.0
	var home_angle := 0.0
	var contacts: Array[Vector2] = []
	var roles: Array[String] = []
	var refresh := 0.0

	const RANGE_M := 55.0

	static func slot(view: Rect2, avoid: Array[Rect2], with_pin := false) -> Rect2:
		var grow := ReadableUI.drawn()  # the tape is drawn this much larger; its own size is the slot's divided by it
		var depth := (106.0 if with_pin else 84.0) * grow
		var middle := view.get_center().x
		var half := minf(310.0 * grow, view.size.x * 0.31)
		var top := view.position.y + 6.0
		for panel: Rect2 in avoid:
			if panel.has_area() and panel.end.y > top and panel.position.y < top + depth:
				half = minf(half, maxf(panel.position.x - middle, middle - panel.end.x) - 8.0)
		if half < 92.0 * grow or view.size.y < depth + 6:
			return Rect2()
		return Rect2(middle - half, top, half * 2, depth)

	static func angle(direction: Vector2) -> float:
		return rad_to_deg(atan2(direction.x, -direction.y))

	func scan(crew: SphereCrew, here: Vector3, camera: Basis, delta: float) -> void:
		refresh -= delta
		if refresh > 0.0:
			return
		refresh = 0.1
		contacts.clear()
		roles.clear()
		if not crew:
			return
		var up := here.normalized()
		var limit := RANGE_M / maxf(here.length(), 1.0)
		for unit: Dictionary in crew.robots():
			var d := crew.unit_dir(unit)
			if up.distance_squared_to(d) > limit * limit:
				continue
			var dir := Waypoint.home_direction(here, d, camera)
			if not dir.is_zero_approx():
				contacts.append(Vector2(heading + angle(dir), up.distance_to(d) / limit))
				roles.append(unit.role)

	func _text(font: Font, s: String, x: float, y: float, px: int, tint: Color) -> void:
		var origin := Vector2(roundf(x - font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5), y)
		draw_string_outline(font, origin, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(DARK, tint.a * 0.87))
		draw_string(font, origin, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)

	func bearing_x(a: float) -> float:
		var mid := size.x * 0.5
		return mid + clampf(a / HALF_ARC, -1, 1) * (mid - 16)

	func _draw() -> void:
		var font := get_theme_default_font()
		var mid := size.x * 0.5
		var scale_x := (mid - 16.0) / HALF_ARC
		var spacing := 15 if size.x >= 450 else (30 if size.x >= 260 else 45)
		var occupied: Array[Rect2] = []
		var start := floori((heading - HALF_ARC) / 5.0)
		# All ticks of one width go to the graphics card together: each line alone was a draw call.
		var under := PackedVector2Array()
		var under_c := PackedColorArray()
		var long := PackedVector2Array()
		var long_c := PackedColorArray()
		var short := PackedVector2Array()
		var short_c := PackedColorArray()
		for k: int in range(start, start + 32):
			var delta_deg := k * 5.0 - heading
			var fade := smoothstep(0.0, 18.0, HALF_ARC - absf(delta_deg))
			if fade <= 0.0:
				continue
			var degree := posmod(k * 5, 360)
			var x := mid + delta_deg * scale_x
			var major := degree % spacing == 0
			var cardinal := degree % 90 == 0
			var p := Vector2(x, 17)
			var tip := p - Vector2(0, 11 if major else 5)
			under.append_array([p, tip])
			under_c.append(Color(DARK, 0.76 * fade))
			(long if major else short).append_array([p, tip])
			(long_c if major else short_c).append(Color(1, 1, 1, fade * (1.0 if major else 0.72)))
			if major:
				var label: String = CARDINALS[degree / 90] if cardinal else str(degree)
				var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18 if cardinal else 13).x
				var bounds := Rect2(x - width * 0.5, 23, width, 20).grow(4)
				if not occupied.is_empty() and occupied.back().intersects(bounds):
					continue
				occupied.append(bounds)
				_text(font, label, x, 38 if cardinal else 36, 18 if cardinal else 13, Color(1, 1, 1, fade))
		if not under.is_empty():
			draw_multiline_colors(under, under_c, 4, true)
		if not long.is_empty():
			draw_multiline_colors(long, long_c, 2, true)
		if not short.is_empty():
			draw_multiline_colors(short, short_c, 1.3, true)
		draw_colored_polygon(PackedVector2Array([Vector2(mid-5,0),Vector2(mid+5,0),Vector2(mid,6)]), SKY)
		_draw_contacts(font, occupied)
		for pin: Dictionary in layout_pins(font):
			_draw_pin(font, pin.angle, pin.label, pin.kind, pin.box)

	# Reserve the player's chosen path first, then nearest world targets.
	# A label stays under its own bearing or yields to a higher priority.
	func reset_priority() -> void:
		_preferred = ""

	func layout_pins(font: Font) -> Array[Dictionary]:
		var goal := {"kind":"goal", "angle":route_angle, "label":destination}
		var base := {"kind":"home", "angle":home_angle, "label":home}
		var pins: Array[Dictionary] = [{"kind":"pin", "angle":personal_angle, "label":personal}]
		if home == "" or destination == "":
			reset_priority()
		elif _preferred == "" or absf(home_m - goal_m) > TIE_M:
			_preferred = "home" if home_m < goal_m else "goal"
		pins.append_array([base, goal] if _preferred == "home" else [goal, base])
		if pin_yields:
			pins.push_back(pins.pop_front())
		var result: Array[Dictionary] = []
		for pin: Dictionary in pins:
			if pin.label == "":
				continue
			var x := bearing_x(pin.angle)
			var w := ceilf(font.get_string_size(pin.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 20
			if w > size.x and pin.kind in ["goal","pin"]:
				pin.label = str(pin.label).split("  ")[-1]
				w = ceilf(font.get_string_size(pin.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 20
			if w > size.x:
				continue
			var box := Rect2(clampf(x - w * 0.5, 0, size.x - w), 45, w, 21)
			var fits := true
			for other: Dictionary in result:
				if box.grow(4).intersects(other.box):
					fits = false
					break
			if fits:
				pin.box = box
				result.append(pin)
		return result

	# Keep unlike roles separate even when a convoy shares a heading.
	func groups() -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		for i: int in contacts.size():
			var a := wrapf(contacts[i].x - heading, -180.0, 180.0)
			if absf(a) > HALF_ARC:
				continue
			var found := false
			for group: Dictionary in result:
				if group.role == roles[i] and absf(group.angle - a) <= 5.0:
					group.n += 1
					group.angle += (a - group.angle) / group.n
					group.distance = minf(group.distance, contacts[i].y)
					found = true
					break
			if not found:
				result.append({"role": roles[i], "angle": a, "distance": contacts[i].y, "n": 1})
		result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
		return result

	func _draw_contacts(font: Font, occupied: Array[Rect2]) -> void:
		var drawn := 0
		var dots := Dots.new()
		var shapes: bool = Settings.show_shapes()  # each job's own mark instead of a coloured dot
		var marks: Array[Dictionary] = []
		for group: Dictionary in groups():
			var tint := BotBadge.role_color(group.role)
			for shift: float in [0.0, 17.0, -17.0, 34.0, -34.0]:
				var x := bearing_x(group.angle) + shift
				var width := font.get_string_size(str(group.n), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 9 if group.n > 1 else 14.0
				var bounds := Rect2(x - width * 0.5, 0, width, 30 if group.n > 1 else 17)
				if bounds.position.x < 0 or bounds.end.x > size.x:
					continue
				if destination != "" and absf(x - bearing_x(route_angle)) < 19:
					continue
				if home != "" and absf(x - bearing_x(home_angle)) < 19:
					continue
				if personal != "" and absf(x - bearing_x(personal_angle)) < 19:
					continue
				var clear := true
				for other: Rect2 in occupied:
					if other.grow(1).intersects(bounds):
						clear = false
						break
				if not clear:
					continue
				var dot := Vector2(x, 7 if group.n > 1 else 10)
				dots.add(dot, 7.0 if shapes else 6.0, DARK)
				if shapes:
					marks.append({"role": group.role, "at": dot, "tint": Color(tint, 1.0 - group.distance * 0.45)})
				else:
					dots.add(dot, 4, Color(tint, 1.0 - group.distance * 0.45))
				if group.n > 1:
					_text(font, str(group.n), x, 23, 12, tint)
				occupied.append(bounds)
				drawn += 1
				break
			if drawn == 10:
				break
		dots.draw(self)
		for mark: Dictionary in marks:
			RoleMark.draw(self, mark.role, mark.at, 5.0, mark.tint)

	## Soft-edged dots in one draw call, in the order they were added.
	class Dots:
		const SIDES := 24
		const SOFT := 0.6  # pixels in and out of the edge
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		var order := PackedInt32Array()

		func add(at: Vector2, radius: float, color: Color) -> void:
			var c := points.size()
			points.append(at)
			colors.append(color)
			for i: int in SIDES:
				var out := Vector2.from_angle(TAU * i / SIDES)
				points.append(at + out * (radius - SOFT))
				colors.append(color)
				points.append(at + out * (radius + SOFT))
				colors.append(Color(color, 0.0))
				var a := c + 1 + i * 2
				var b := c + 1 + (i + 1) % SIDES * 2
				order.append_array([c, a, b, a, a + 1, b, b, a + 1, b + 1])

		func draw(on: CanvasItem) -> void:
			if not order.is_empty():
				RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), order, points, colors)

	const PIN := SKY

	static func draw_destination(item: CanvasItem, at: Vector2, radius: float) -> void:
		var diamond := PackedVector2Array()
		for v: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
			diamond.append(at + v * radius)
		item.draw_polyline(diamond, DARK, radius * 0.26, true)
		item.draw_colored_polygon(diamond.slice(0, 4), PIN)
		var head := at + Vector2.UP * radius * 0.13
		var foot := at + Vector2.DOWN * radius * 0.54
		var half := Vector2.RIGHT * radius * 0.285
		item.draw_colored_polygon(PackedVector2Array([head - half, head + half, foot]), DARK)
		item.draw_circle(head, radius * 0.31, DARK, true, -1, true)
		item.draw_circle(head, radius * 0.135, PIN, true, -1, true)


	func _draw_pin(font: Font, a: float, label: String, kind: String, box: Rect2) -> void:
		var house := kind == "home"
		var tint := PIN if kind == "pin" else (SKY if house else AMBER)
		var mid := size.x * 0.5
		var x := bearing_x(a)
		var c := Vector2(x, box.position.y + 10)
		var icon := Vector2(x, 12)
		var tl := box.position
		var br := box.end
		var cut := PackedVector2Array([tl+Vector2(4,0),Vector2(br.x,tl.y),br-Vector2(0,4),br-Vector2(4,0),Vector2(tl.x,br.y),tl+Vector2(0,4)])
		draw_colored_polygon(cut,Color(DARK,0.9))
		cut.append(cut[0])
		draw_polyline(cut,Color(tint,0.45),1,true)
		HoloFrame.light(self,icon,Vector2(21,17),Color(tint,0.52))
		draw_circle(icon, 14, Color(tint, 0.19), true, -1, true)
		draw_circle(icon, 10, DARK, true, -1, true)
		draw_line(Vector2(x-5,box.position.y),Vector2(x+5,box.position.y),tint,1.5)
		if absf(a) > HALF_ARC:
			var side := signf(a)
			var end := Vector2(mid + side * (mid - 2), icon.y)
			draw_polyline(PackedVector2Array([end+Vector2(-side*4,-5),end,end+Vector2(-side*4,5)]),tint,2,true)
		if kind == "pin":
			draw_destination(self, icon, 10.0)
		elif house:
			draw_polyline(PackedVector2Array([icon+Vector2(-7,0),icon+Vector2(0,-6),icon+Vector2(7,0)]),tint,2,true)
			draw_polyline(PackedVector2Array([icon+Vector2(-5,0),icon+Vector2(-5,5),icon+Vector2(5,5),icon+Vector2(5,0)]),tint,2,true)
		else:
			draw_polyline(PackedVector2Array([icon+Vector2.LEFT*7,icon+Vector2.UP*7,icon+Vector2.RIGHT*7,icon+Vector2.DOWN*7,icon+Vector2.LEFT*7]),tint,2,true)
			draw_circle(icon,2,Color.WHITE)
		_text(font,label,box.get_center().x,c.y+5,14,tint)
