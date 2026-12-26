class_name RoleMark
extends RefCounted
## One small shape for each robot job, so a job can be told apart without its colour: the Command
## view, the heading tape and the badge over a robot all draw these. They show only while
## Settings.show_shapes() is on (docs/ACCESS.md); the callers ask it.
## A mark is a few filled polygons in a box from -1 to 1 (y down), solid enough to read at 4 px.

const INK := Color(0.05, 0.06, 0.07)
## The painted zones: the angle of each job's lines, in degrees (two angles cross).
const HATCH: Dictionary = {
	"clean": [45.0], "water": [0.0], "plant": [90.0], "skim": [135.0], "haul": [45.0, 135.0], "find": [0.0, 90.0],
}
const TEX_PX: int = 48
const TEX_MARK: float = 0.64  ## the mark's share of its round plate

static var _polys: Dictionary = {}
static var _textures: Dictionary = {}


## The polygons of a job's mark, or of the "fuel" and "power" icons. An unknown job gets the
## cleaner's, as BotBadge.role_color does.
static func polygons(role: String) -> Array[PackedVector2Array]:
	if _polys.has(role):
		return _polys[role]
	var out: Array[PackedVector2Array] = []
	match role:
		"any":  # the Multibot's cross (BotSign heart 6), even when assigned to clean
			out.append(_box(-1.0, -0.42, 1.0, 0.42))
			out.append(_box(-0.42, -1.0, 0.42, 1.0))
		"haul":  # a bale
			out.append(_box(-0.78, -0.78, 0.78, 0.78))
		"water":  # a drop
			var drop := PackedVector2Array([Vector2(0.0, -1.0)])
			for i: int in 13:
				drop.append(Vector2(0.0, 0.32) + Vector2.from_angle(lerpf(-PI / 6.0, PI * 7.0 / 6.0, i / 12.0)) * 0.66)
			out.append(drop)
		"plant":  # a stem with two leaves
			out.append(_box(-0.13, -0.1, 0.13, 1.0))
			for side: float in [-1.0, 1.0]:
				out.append(PackedVector2Array([Vector2(0.1 * side, 0.25), Vector2(0.7 * side, 0.05), Vector2(1.0 * side, -0.75), Vector2(0.3 * side, -0.5)]))
		"skim":  # two waves
			for y: float in [-0.42, 0.42]:
				var wave := PackedVector2Array()
				for i: int in 5:
					wave.append(Vector2(-1.0 + i * 0.5, y - 0.18 + (0.2 if i % 2 == 0 else -0.2)))
				for i: int in range(4, -1, -1):
					wave.append(Vector2(-1.0 + i * 0.5, y + 0.18 + (0.2 if i % 2 == 0 else -0.2)))
				out.append(wave)
		"find":  # a glint
			var star := PackedVector2Array()
			for i: int in 8:
				star.append(Vector2.from_angle(-PI * 0.5 + i * PI * 0.25) * (1.0 if i % 2 == 0 else 0.36))
			out.append(star)
		"fuel":  # a can with its cap
			out.append(_box(-0.65, -0.45, 0.65, 0.95))
			out.append(_box(0.05, -0.95, 0.55, -0.62))
		"power":  # a bolt
			out.append(PackedVector2Array([Vector2(0.25, -1.0), Vector2(-0.6, 0.15), Vector2(-0.05, 0.15),
				Vector2(-0.25, 1.0), Vector2(0.6, -0.2), Vector2(0.05, -0.2)]))
		_:  # a scoop
			var bowl := PackedVector2Array()
			for i: int in 11:
				bowl.append(Vector2(0.0, -0.4) + Vector2.from_angle(PI * i / 10.0) * 0.96)
			out.append(bowl)
	_polys[role] = out
	return out


static func _box(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


## Draws the mark, `r` from its middle to its edge. Call it from the canvas's own _draw.
static func draw(canvas: CanvasItem, role: String, pos: Vector2, r: float, color: Color) -> void:
	var at := Transform2D(Vector2(r, 0.0), Vector2(0.0, r), pos)
	for poly: PackedVector2Array in polygons(role):
		var p: PackedVector2Array = at * poly
		canvas.draw_colored_polygon(p, color)
		p.append(p[0])
		canvas.draw_polyline(p, color, 1.0, true)  # softens the edge


## A disc in the job's colour with its mark in dark ink.
static func token(canvas: CanvasItem, role: String, pos: Vector2, r: float, color: Color) -> void:
	canvas.draw_circle(pos, r, color, true, -1.0, true)
	draw(canvas, role, pos, r * 0.66, INK)


## Lines at the job's angle over one painted hex (`poly` is convex and not closed), and its mark in
## the middle once the hex is large enough on screen. The lines belong to the hex, so they stay
## still on the ground while the view moves.
static func hatch_zone(canvas: CanvasItem, poly: PackedVector2Array, role: String, color: Color) -> void:
	var lines: PackedVector2Array = hatch(poly, role)
	if lines.size() >= 2:
		canvas.draw_multiline(lines, color, 1.5, true)
	var mid := _middle(poly)
	var reach: float = INF
	for p: Vector2 in poly:
		reach = minf(reach, mid.distance_to(p))
	if reach > 16.0 and reach < INF:
		draw(canvas, role, mid, minf(reach * 0.3, 9.0), color)


## The hatch lines, as pairs of points.
static func hatch(poly: PackedVector2Array, role: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	if poly.size() < 3:
		return out
	var mid := _middle(poly)
	for deg: float in HATCH.get(role, HATCH["clean"]):
		var n := Vector2.from_angle(deg_to_rad(deg)).orthogonal()
		var reach: float = 0.0
		for p: Vector2 in poly:
			reach = maxf(reach, absf((p - mid).dot(n)))
		for share: float in [-0.5, 0.5]:
			var ends := PackedVector2Array()
			for i: int in poly.size():
				var a: Vector2 = poly[i]
				var b: Vector2 = poly[(i + 1) % poly.size()]
				var da: float = (a - mid).dot(n) - reach * share
				var db: float = (b - mid).dot(n) - reach * share
				if (da < 0.0) != (db < 0.0):
					ends.append(a.lerp(b, da / (da - db)))
			if ends.size() == 2:
				out.append_array(ends)
	return out


static func _middle(poly: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for p: Vector2 in poly:
		sum += p
	return sum / maxf(poly.size(), 1.0)


## The mark in white on a round dark plate, for a sprite in the world (tint it with modulate).
static func texture(role: String) -> ImageTexture:
	if _textures.has(role):
		return _textures[role]
	var img := Image.create(TEX_PX, TEX_PX, false, Image.FORMAT_RGBA8)
	var c: float = TEX_PX * 0.5
	for y: int in TEX_PX:
		for x: int in TEX_PX:
			var p := Vector2(x + 0.5 - c, y + 0.5 - c) / c
			var col := Color(INK, clampf((1.0 - p.length()) * c, 0.0, 1.0))
			for poly: PackedVector2Array in polygons(role):
				if Geometry2D.is_point_in_polygon(p / TEX_MARK, poly):
					col = Color.WHITE
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	_textures[role] = ImageTexture.create_from_image(img)
	return _textures[role]


## A mark as a small control, for a row of a panel.
class Icon extends Control:
	var kind: String
	var tint: Color

	func _init(p_kind: String, p_tint: Color, px: float = 12.0) -> void:
		kind = p_kind
		tint = p_tint
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		RoleMark.draw(self, kind, size * 0.5, minf(size.x, size.y) * 0.5 - 0.5, tint)


## The hatch of trash on the map, over the round swatch of a legend row (UITheme.stat_row).
class Swatch extends Control:
	static func on(row: HBoxContainer) -> Swatch:
		var s := Swatch.new()
		s.name = "Hatch"
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.get_child(0).add_child(s)
		s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		Settings.changed.connect(s._follow)
		s._follow()
		return s

	func _follow() -> void:
		visible = Settings.show_shapes()

	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.5
		var along := Vector2.from_angle(PI * 0.25)
		for k: int in [-1, 0, 1]:
			var off: float = k * r * 0.6
			var half: float = sqrt(maxf(r * r - off * off, 0.0))
			var mid: Vector2 = size * 0.5 + along.orthogonal() * off
			draw_line(mid - along * half, mid + along * half, RoleMark.INK, 1.5, true)
