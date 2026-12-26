class_name LumiMark
extends RefCounted
## "Lumi is here", the same small mark on the map (ui/globe_view.gd) and in the view from above
## (robots/sphere/command_overlay.gd): his own face on a disc of thin smoky glass with a cyan rim,
## and a small point on the rim for the way he looks. Drawn in screen pixels, so it keeps its size
## however close the player zooms.

const R: float = 11.0
const R_FAR: float = 6.0  # with the whole globe in view he is a bright point: no face fits in there
const GLASS := Color(0.034, 0.107, 0.16, 0.8)
const INK := Color(0.0, 0.02, 0.04, 0.45)
## Lumi's head in ui/pictures/lumi.png, antenna included.
const HEAD := Rect2i(124, 2, 240, 240)
const FACE_PX: int = 96

static var _face: ImageTexture


## His head cut from his portrait, small and with mipmaps (the whole picture shrunk to 26 px sparkles).
static func face() -> Texture2D:
	if _face == null:
		var img: Image = (load("res://ui/pictures/lumi.png") as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img = img.get_region(HEAD)
		img.clear_mipmaps()
		img.resize(FACE_PX, FACE_PX, Image.INTERPOLATE_LANCZOS)
		img.generate_mipmaps()
		_face = ImageTexture.create_from_image(img)
	return _face


## `ci` needs a texture filter with mipmaps. `toward`: the way he looks on screen (ZERO: no point).
## `near`: 1 his face, 0 the bright point.
static func draw(ci: CanvasItem, at: Vector2, toward: Vector2, alpha: float = 1.0, grow: float = 1.0, near: float = 1.0) -> void:
	if alpha <= 0.01:
		return
	var r: float = lerpf(R_FAR, R, near) * grow
	var line: float = 1.5 * grow
	ci.draw_circle(at, r + 2.0 * grow, Color(INK, INK.a * alpha), true, -1.0, true)
	ci.draw_circle(at, r, Color(GLASS, GLASS.a * alpha), true, -1.0, true)
	if near < 1.0:
		ci.draw_circle(at, R_FAR * 0.5 * grow, Color(1, 1, 1, alpha * (1.0 - near)), true, -1.0, true)
	if near > 0.0:
		var side: float = r * 1.62
		ci.draw_texture_rect(face(), Rect2(at - Vector2(side * 0.5, side * 0.53), Vector2(side, side)), false, Color(1, 1, 1, alpha * near))
	ci.draw_arc(at, r, 0.0, TAU, 40, Color(HoloFrame.EDGE, 0.95 * alpha), line, true)
	if toward.length_squared() < 0.0001:
		return
	var d: Vector2 = toward.normalized()
	var n: Vector2 = d.orthogonal()
	var k: float = lerpf(0.65, 0.85, near) * grow
	var tip: Vector2 = at + d * (r + 8.0 * k)
	var base: Vector2 = at + d * (r + 2.5 * k)
	ci.draw_colored_polygon(PackedVector2Array([tip + d * 2.0 * k, base + (n * 6.5 - d) * k, base - (n * 6.5 + d) * k]), Color(INK, 0.7 * alpha))
	ci.draw_colored_polygon(PackedVector2Array([tip, base + n * 4.5 * k, base - n * 4.5 * k]), Color(HoloFrame.EDGE, alpha))


## How much of the mark shows when Lumi himself is `px` pixels tall on screen: gone once he can be seen.
static func fade(px: float) -> float:
	return 1.0 - smoothstep(34.0, 60.0, px)
