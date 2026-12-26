class_name EdgeArrow
extends Control
## The same amber diamond as the world marker with a slim direction cue.
## Its footprint leaves room for the HUD when the goal is off screen.

var color := FxPalette.GUIDE:
	set(value):
		if value != color:
			color = value
			queue_redraw()
const SIZE: float = 24.0        ## centre to tip
const BACK: float = 16.0        ## centre to the back edge
const HALF_W: float = 17.0
const RIM: float = 3.0
const PULSE_S: float = 1.2      ## the swell on appearing (real seconds)
const PULSE_GROW: float = 0.12

var _appear_ms: int = -1000000
var _was_visible: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ZERO


## Centre on the edge, angle in radians (0 = pointing right), alpha 0..1.
func place(at: Vector2, angle: float, alpha: float) -> void:
	if not _was_visible:
		_appear_ms = Time.get_ticks_msec()
	_was_visible = true
	position = at
	if not is_equal_approx(rotation, angle):
		rotation = angle
		queue_redraw()
	modulate.a = alpha
	var k: float = swell((Time.get_ticks_msec() - _appear_ms) / 1000.0, Settings.reduced_motion)
	scale = Vector2.ONE * (1.0 + PULSE_GROW * k) * ReadableUI.drawn()


func _process(_delta: float) -> void:
	if not visible:
		_was_visible = false  # the next time it shows it swells once again


## 0..1..0 over PULSE_S after appearing, 0 from then on (and always with reduced motion).
static func swell(since_s: float, calm: bool = false) -> float:
	if calm or since_s < 0.0 or since_s >= PULSE_S:
		return 0.0
	return sin(PI * since_s / PULSE_S)


## A chevron pointing along +X. The hollow space points at the goal diamond.
static func outline(grow: float = 0.0) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(SIZE - 2.0 + grow * 1.3, 0),
		Vector2(5.0 - grow, -HALF_W + 1.0 - grow),
		Vector2(14.5 - grow * 1.2, 0),
		Vector2(5.0 - grow, HALF_W - 1.0 + grow)])


func _draw() -> void:
	var ink := Color("#0b2029")
	var light := Color("#fff5d5")
	var arrow := outline()
	var gleam := PackedVector2Array([arrow[1], arrow[0], arrow[3]])
	draw_polyline(gleam, Color(color, 0.13), 7.0, true)
	draw_colored_polygon(outline(1.35), Color(ink, 0.92))
	draw_colored_polygon(arrow, color)
	draw_polyline(gleam, light, 1.35, true)
	# The needle turns. The goal retains the upright diamond on the card.
	draw_set_transform(Vector2(-5, 0), -rotation)
	var gem := PackedVector2Array([Vector2(-10, 0), Vector2(0, -10),
		Vector2(10, 0), Vector2(0, 10), Vector2(-10, 0)])
	draw_colored_polygon(gem.slice(0, 4), Color(ink, 0.42))
	draw_polyline(gem, Color(ink, 0.76), 4.8, true)
	draw_polyline(gem, color, 2.8, true)
	draw_polyline(gem, light, 1.15, true)
