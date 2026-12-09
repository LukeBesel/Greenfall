class_name EdgeArrow
extends Control
## [onboard2] A filled arrowhead on the screen edge pointing at an off-screen waypoint
## (story/waypoint.gd). No text: the owner wants clean views.
## [guide] It was 18 design px long (about 8 px on a 960x540 screen): with the rocket behind the
## camera it was the only thing pointing and nobody saw it. Now about 40 design px (30 px at
## 960x540), the guide's colour with a soft dark rim, and one slow swell when it appears; then still.

var color := Color(0.74, 0.48, 1.0)
const SIZE: float = 24.0        ## centre to tip
const BACK: float = 16.0        ## centre to the back edge
const HALF_W: float = 17.0
const RIM: float = 3.0
const PULSE_S: float = 1.2      ## the swell on appearing (real seconds)
const PULSE_GROW: float = 0.3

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
	rotation = angle
	modulate.a = alpha
	var k: float = swell((Time.get_ticks_msec() - _appear_ms) / 1000.0, Settings.reduced_motion)
	scale = Vector2.ONE * (1.0 + PULSE_GROW * k)
	queue_redraw()


func _process(_delta: float) -> void:
	if not visible:
		_was_visible = false  # the next time it shows it swells once again


## 0..1..0 over PULSE_S after appearing, 0 from then on (and always with reduced motion).
static func swell(since_s: float, calm: bool = false) -> float:
	if calm or since_s < 0.0 or since_s >= PULSE_S:
		return 0.0
	return sin(PI * since_s / PULSE_S)


## The arrowhead's outline, pointing along +X, grown by `grow` px (the rim).
static func outline(grow: float = 0.0) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(SIZE + grow * 1.6, 0),
		Vector2(-BACK - grow, -HALF_W - grow * 1.3),
		Vector2(-BACK * 0.45 - grow * 0.4, 0),  # a notch: an arrowhead, not a triangle
		Vector2(-BACK - grow, HALF_W + grow * 1.3)])


func _draw() -> void:
	for half: Array in [[0, 1, 2], [0, 2, 3]]:  # two triangles: the notched shape is not convex
		var rim: PackedVector2Array = outline(RIM)
		draw_colored_polygon(PackedVector2Array([rim[half[0]], rim[half[1]], rim[half[2]]]), Color(0, 0, 0, 0.4))
	for half: Array in [[0, 1, 2], [0, 2, 3]]:
		var o: PackedVector2Array = outline()
		draw_colored_polygon(PackedVector2Array([o[half[0]], o[half[1]], o[half[2]]]), color)
