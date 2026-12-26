class_name MapGlyphs
extends RefCounted
## [v2map] Small hand-drawn glyphs for the seed-keeper's survey hologram (ui/globe_view.gd), painted
## once into textures from soft-edged shapes (no art files, no text): a base's state
## (a padlock, a litter heap, a half-full ring, a sprout once it is restored), a Lumi head for "you are here", a smoke plume for the crashed pod. Also drawn on the legend rows.

const SIZE: int = 64
const TEAL := Color(0.47, 0.86, 0.78)
const CREAM := Color(0.98, 0.93, 0.8)
const LEAF := Color(0.58, 0.92, 0.45)
const SMOKE := Color(0.36, 0.37, 0.4)  # dark, so it reads against the pale hologram
const LITTER := Color(0.68, 0.6, 0.5)
const LOCKED := Color(0.74, 0.76, 0.78)
const EMBER := Color(1.0, 0.66, 0.32)

static var _cache: Dictionary = {}


## `badge`: the glyph smaller, on a disc of thin smoky glass (on the globe, beside ui/lumi_mark.gd).
const BADGE_K: float = 0.62


static func _layers(kind: String) -> Array:
	var shapes: Array = []
	match kind:
		"sprout":
			shapes = [[_seg.bind(Vector2(32, 58), Vector2(32, 30), 3.2), CREAM],
				[_leaf.bind(Vector2(21, 26), Vector2(-1.0, -0.55), 13.0, 6.5), LEAF],
				[_leaf.bind(Vector2(43, 20), Vector2(1.0, -0.75), 15.0, 7.0), LEAF],
				[_seg.bind(Vector2(18, 58), Vector2(46, 58), 3.0), TEAL]]
		"lumi":
			shapes = [[_seg.bind(Vector2(32, 16), Vector2(32, 6), 2.2), CREAM],
				[_circle.bind(Vector2(32, 6), 3.5), EMBER],
				[_box.bind(Vector2(32, 36), Vector2(22, 18), 9.0), CREAM],
				[_circle.bind(Vector2(24, 35), 6.0), TEAL],
				[_circle.bind(Vector2(40, 35), 6.0), TEAL]]
		"locked":
			shapes = [[_ring.bind(Vector2(32, 25), 8.0, 2.4), LOCKED],
				[_box.bind(Vector2(32, 42), Vector2(14, 11), 4.0), LOCKED],
				[_circle.bind(Vector2(32, 41), 3.4), SMOKE]]
		"dirty":
			shapes = [[_box.bind(Vector2(32, 26), Vector2(8, 9), 2.0), CREAM],
				[_circle.bind(Vector2(18, 45), 11.0), SMOKE],
				[_box.bind(Vector2(44, 43), Vector2(13, 12), 3.0), LITTER],
				[_seg.bind(Vector2(32, 43), Vector2(56, 43), 1.4), SMOKE],
				[_seg.bind(Vector2(8, 58), Vector2(58, 58), 3.0), LITTER]]
		"progress":
			shapes = [[_circle.bind(Vector2(32, 36), 18.0), Color(SMOKE, 0.9)],
				[_filled.bind(Vector2(32, 36), 15.0, 36.0), TEAL],
				[_ring.bind(Vector2(32, 36), 18.0, 3.0), CREAM]]
		# At the far zoom a base has six pixels. A cross, half a disc and a tick.
		"point_dirty":
			shapes = [[_seg.bind(Vector2(7, 7), Vector2(57, 57), 6.0), CREAM],
				[_seg.bind(Vector2(57, 7), Vector2(7, 57), 6.0), CREAM]]
		"point_progress":
			shapes = [[_filled.bind(Vector2(32, 32), 31.0, 32.0), TEAL]]
		"point_sprout":
			shapes = [[_seg.bind(Vector2(9, 33), Vector2(25, 49), 8.0), LEAF],
				[_seg.bind(Vector2(25, 49), Vector2(55, 14), 8.0), LEAF]]
		"spot":  # a patch still dirty, near the end of a planet
			shapes = [[_circle.bind(Vector2(32, 32), 28.0), CREAM],
				[_circle.bind(Vector2(32, 32), 20.0), EMBER]]
		"plume":
			shapes = [[_circle.bind(Vector2(30, 46), 9.0), SMOKE],
				[_circle.bind(Vector2(36, 31), 11.0), SMOKE],
				[_circle.bind(Vector2(29, 15), 12.0), Color(SMOKE, 0.85)],
				[_box.bind(Vector2(32, 57), Vector2(12, 5), 3.0), EMBER]]
	return shapes


static func texture(kind: String, badge: bool = false) -> ImageTexture:
	var key: String = kind + ("|badge" if badge else "")
	if _cache.has(key):
		return _cache[key]
	var shapes := _layers(kind)
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y: int in SIZE:
		for x: int in SIZE:
			var p := Vector2(x + 0.5, y + 0.5)
			var out := Color(0, 0, 0, 0)
			var disc: float = 0.0
			if badge:
				disc = p.distance_to(Vector2(32, 32)) - 29.0
				p = (p - Vector2(32, 32)) / BADGE_K + Vector2(32, 33)
			var edge: float = 0.0
			for sh: Array in shapes:
				var d: float = (sh[0] as Callable).call(p)
				var col: Color = sh[1]
				var a: float = clampf(0.5 - (d * BADGE_K if badge else d), 0.0, 1.0) * col.a
				edge = maxf(edge, clampf(2.0 - d, 0.0, 1.0))  # within ~2 px outside any shape
				var na: float = a + out.a * (1.0 - a)
				if na > 0.0:
					var rgb: Color = (col * a + out * out.a * (1.0 - a)) / na
					out = Color(rgb.r, rgb.g, rgb.b, na)
			# A soft dark keyline so the glyph reads over bright hexes.
			var k: float = edge * 0.6 * (1.0 - out.a)
			if k > 0.0:
				var ka: float = out.a + k
				var kc: Color = (out * out.a + Color(0.03, 0.09, 0.09) * k) / ka
				out = Color(kc.r, kc.g, kc.b, ka)
			if badge:
				out = Color(LumiMark.GLASS, LumiMark.GLASS.a * clampf(0.5 - disc, 0.0, 1.0)).blend(out)
				out = out.blend(Color(HoloFrame.EDGE, 0.55 * clampf(1.5 - absf(disc + 0.5), 0.0, 1.0)))
			img.set_pixel(x, y, out)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t


static func _ring(p: Vector2, c: Vector2, r: float, half_w: float) -> float:
	return absf(p.distance_to(c) - r) - half_w


## The lower part of a disc, below the height `top`.
static func _filled(p: Vector2, c: Vector2, r: float, top: float) -> float:
	return maxf(p.distance_to(c) - r, top - p.y)


static func _circle(p: Vector2, c: Vector2, r: float) -> float:
	return p.distance_to(c) - r


static func _seg(p: Vector2, a: Vector2, b: Vector2, r: float) -> float:
	var ab: Vector2 = b - a
	var t: float = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t) - r


static func _box(p: Vector2, c: Vector2, half: Vector2, r: float) -> float:
	var q: Vector2 = (p - c).abs() - half + Vector2(r, r)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r


## A leaf: an ellipse along `dir` (half-length a, half-width b) centred at c.
static func _leaf(p: Vector2, c: Vector2, dir: Vector2, a: float, b: float) -> float:
	var u: Vector2 = dir.normalized()
	var v := Vector2(-u.y, u.x)
	var q := Vector2((p - c).dot(u) / a, (p - c).dot(v) / b)
	return (q.length() - 1.0) * minf(a, b)


## A billboard glyph for the hologram (depth-tested, so it hides behind the globe).
static func sprite(kind: String, px: float, badge: bool = true) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = texture(kind, badge)
	s.pixel_size = px
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.render_priority = 2
	s.offset = Vector2(0, SIZE * 0.5)  # the glyph stands on its point
	return s
