extends PanelContainer
## Shared housing for radio traffic and notifications. The container owns layout, so
## the same outline follows a single-line hint or a translated, large-print message.

const SIGNAL := Color("#76edff")
const INK := Color("#071521")

var ink: Color
var accent: Color
var badge: Control
var gap: float


func configure(color: Color, side: Control, separation: float, compact: bool = false) -> void:
	badge = side
	gap = separation
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margins := StyleBoxEmpty.new()
	margins.content_margin_left = 14 if compact else 20
	margins.content_margin_right = 14 if compact else 24
	margins.content_margin_top = 5 if compact else 7
	margins.content_margin_bottom = 5 if compact else 8
	add_theme_stylebox_override("panel", margins)
	tint(color, SIGNAL)


func tint(color: Color, light: Color) -> void:
	ink = color
	accent = light
	queue_redraw()


func _draw() -> void:
	if ink.a <= 0.0 or size.x < 36 or size.y < 20:
		return
	var w := size.x
	var h := size.y
	var edge := PackedVector2Array([Vector2(11, 0), Vector2(w, 0), Vector2(w, h - 11),
		Vector2(w - 11, h), Vector2(0, h), Vector2(0, 11)])
	# Smoky glass, with a narrow reflection along its bevel.
	draw_colored_polygon(edge, ink)
	edge.append(edge[0])
	draw_polyline(edge, Color("#c4eaff55"), 1.0, true)
	draw_line(Vector2(12, 1), Vector2(w - 1, 1), Color("#c4eaff20"), 1.0)
	if not badge.visible:
		return
	var x := get_theme_stylebox("panel").content_margin_left + badge.get_combined_minimum_size().x + gap * 0.5
	var bay := PackedVector2Array([Vector2(11, 0), Vector2(x + 4, 0),
		Vector2(x - 4, h), Vector2(0, h), Vector2(0, 11)])
	draw_colored_polygon(bay, Color(accent, 0.08))
	draw_line(bay[1], bay[2], Color(accent, 0.34), 1.0, true)
	draw_polyline(PackedVector2Array([Vector2(1, h - 8), Vector2(1, 11), Vector2(11, 1),
		Vector2(24, 1)]), accent, 2.0, true)
	draw_line(Vector2(w - 11, h - 1), Vector2(w - 1, h - 11), Color(accent, 0.85), 2.0, true)


## A little radio equalizer above the call sign, or a single pictogram for a toast.
class SignalMark extends Control:
	const BARS := [4, 8, 16, 9, 20, 12, 6, 13, 5]
	var icon: String
	var tint: Color
	var _phase: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # the currency art
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func show_mark(symbol: String, light: Color) -> void:
		icon = symbol
		tint = light
		custom_minimum_size = Vector2(36, 20) if icon == "" else Vector2(26, 26)
		_phase = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if icon != "" or Settings.reduced_motion or not is_visible_in_tree():
			return
		_phase += delta * 6.0
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		if icon != "":
			StepIcons.draw(self, icon, c, 12.0, tint, 1.8)
			return
		for i: int in BARS.size():
			var gain := 0.8 + 0.2 * sin(_phase + float(i) * 1.8)
			var h := roundf(float(BARS[i]) * gain)
			var x := roundf(c.x) + (i - 4) * 4 - 1
			draw_rect(Rect2(x, roundf(c.y - h * 0.5), 2, h), tint)
