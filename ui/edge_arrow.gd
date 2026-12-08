class_name EdgeArrow
extends Control
## [onboard2] A small filled triangle on the screen edge pointing at an off-screen waypoint
## (story/waypoint.gd). No text: the owner wants clean views.
## [palette] Amber like the beam it stands for (the next step; it was violet). It is interface, so
## the colour-blind remap (ColorblindPalette) turns it with the rest of the HUD. Its whole shape,
## shadow included, keeps inside the HUD's edge margin (HudReadable.SAFE), and it slides along the
## edge off the HUD's own boxes (clear_of): the corner cards and the hotbar.

var color := ColorblindPalette.NEXT
const SIZE: float = 11.0
## How far the drawn shape (shadow included) reaches from its centre, any way it turns.
const REACH: float = SIZE + 2.5
## Gap kept between the arrow's shape and a HUD box it slides off.
const GAP: float = 6.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ZERO


## Centre on the edge, angle in radians (0 = pointing right), alpha 0..1.
func place(at: Vector2, angle: float, alpha: float) -> void:
	position = at
	rotation = angle
	modulate.a = alpha
	queue_redraw()


## [palette] `at` (a point on `rect`'s border, from Waypoint.edge_point) moved along that edge until
## the arrow's shape clears every box in `avoid` (HUD cards, the hotbar). It stays on the edge and
## inside `rect`; the nearer way round wins. Pure (tests/test_onboard.gd).
static func clear_of(at: Vector2, rect: Rect2, avoid: Array) -> Vector2:
	var horiz: bool = is_equal_approx(at.y, rect.position.y) or is_equal_approx(at.y, rect.end.y)
	var p: Vector2 = at
	for _pass: int in 4:
		var hit: Rect2 = Rect2()
		for r: Rect2 in avoid:
			if r.size.x > 0.0 and r.size.y > 0.0 and r.grow(GAP).intersects(Rect2(p - Vector2.ONE * REACH, Vector2.ONE * REACH * 2.0)):
				hit = r.grow(GAP + REACH)
				break
		if hit.size == Vector2.ZERO:
			return p
		if horiz:
			var lo: float = hit.position.x
			var hi: float = hit.end.x
			var opts: Array[float] = []
			if lo >= rect.position.x:
				opts.append(lo)
			if hi <= rect.end.x:
				opts.append(hi)
			if opts.is_empty():
				return p
			opts.sort_custom(func(a: float, b: float) -> bool: return absf(a - p.x) < absf(b - p.x))
			p.x = opts[0]
		else:
			var top: float = hit.position.y
			var bot: float = hit.end.y
			var vopts: Array[float] = []
			if top >= rect.position.y:
				vopts.append(top)
			if bot <= rect.end.y:
				vopts.append(bot)
			if vopts.is_empty():
				return p
			vopts.sort_custom(func(a: float, b: float) -> bool: return absf(a - p.y) < absf(b - p.y))
			p.y = vopts[0]
	return p


func _draw() -> void:
	var tip := Vector2(SIZE, 0)
	var a := Vector2(-SIZE * 0.6, -SIZE * 0.75)
	var b := Vector2(-SIZE * 0.6, SIZE * 0.75)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(1.5, 0), a + Vector2(-1.5, -1.5), b + Vector2(-1.5, 1.5)]), Color(0, 0, 0, 0.45))
	draw_colored_polygon(PackedVector2Array([tip, a, b]), color)
