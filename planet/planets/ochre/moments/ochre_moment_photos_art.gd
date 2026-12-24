extends RefCounted
## Drawn stand-ins for Sam's photographs (ochre_moment_photos.gd): the picture Lumi carries before he has
## found the place, and what hangs on the board when a taken picture's file is gone. Made once each from
## simple shapes. `old`: brown and faded, else in today's colours.

const SIZE := Vector2i(288, 192)

static var _made: Dictionary = {}
static var _wear: Image


static func picture(kind: String, old: bool = true) -> Image:
	var key: String = "%s_%s" % [kind, old]
	if not _made.has(key):
		_made[key] = _draw(kind, old)
	return _made[key]


## Sepia, for a picture of SIZE that was taken in the game. Safe on a worker thread once wear() is made.
static func age(img: Image) -> Image:
	var out: Image = img.duplicate()
	out.convert(Image.FORMAT_RGBA8)
	out.adjust_bcs(1.05, 0.88, 0.0)
	var tint := Image.create(out.get_width(), out.get_height(), false, Image.FORMAT_RGBA8)
	tint.fill(Color(0.62, 0.42, 0.2, 0.34))
	out.blend_rect(tint, Rect2i(Vector2i.ZERO, tint.get_size()), Vector2i.ZERO)
	_edge(out)
	return out


## A closed shape, corners in picture units (0..1, y down).
static func _fill(img: Image, pts: Array, col: Color) -> void:
	var p := PackedVector2Array()
	var top: float = INF
	var low: float = -INF
	for q: Vector2 in pts:
		var v: Vector2 = q * Vector2(SIZE)
		p.append(v)
		top = minf(top, v.y)
		low = maxf(low, v.y)
	for y: int in range(maxi(0, int(top)), mini(SIZE.y, int(ceilf(low)))):
		var xs: Array[float] = []
		for i: int in p.size():
			var a: Vector2 = p[i]
			var b: Vector2 = p[(i + 1) % p.size()]
			if (a.y <= y + 0.5) != (b.y <= y + 0.5):
				xs.append(lerpf(a.x, b.x, (y + 0.5 - a.y) / (b.y - a.y)))
		xs.sort()
		for i: int in range(0, xs.size() - 1, 2):
			var x0: int = int(roundf(xs[i]))
			img.fill_rect(Rect2i(x0, y, maxi(1, int(roundf(xs[i + 1])) - x0), 1), col)


static func _line(img: Image, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var px: Vector2 = Vector2(SIZE)
	var side: Vector2 = ((b - a) * px).orthogonal().normalized() * w / px
	_fill(img, [a - side, b - side, b + side, a + side], col)


static func _disc(img: Image, c: Vector2, r: float, col: Color, from: float = 0.0, to: float = TAU) -> void:
	var pts: Array = []
	for i: int in 29:
		var a: float = lerpf(from, to, i / 28.0)
		pts.append(c + Vector2(cos(a) * float(SIZE.y) / SIZE.x, sin(a)) * r)
	_fill(img, pts, col)


static func _ring(img: Image, c: Vector2, r: float, w: float, col: Color) -> void:
	for i: int in 28:
		var a: float = TAU * i / 28.0
		var b: float = TAU * (i + 1) / 28.0
		var s := Vector2(float(SIZE.y) / SIZE.x, 1.0) * r
		_line(img, c + Vector2(cos(a), sin(a)) * s, c + Vector2(cos(b), sin(b)) * s, w, col)


static func _draw(kind: String, old: bool) -> Image:
	var img := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	var high: Color = Color(0.71, 0.57, 0.39) if old else Color(0.36, 0.58, 0.78)
	var low: Color = Color(0.93, 0.83, 0.65) if old else Color(0.94, 0.85, 0.7)
	var far: Color = Color(0.67, 0.52, 0.35) if old else Color(0.8, 0.52, 0.36)
	var land: Color = Color(0.56, 0.41, 0.26) if old else Color(0.55, 0.56, 0.3)
	var dark: Color = Color(0.25, 0.16, 0.09) if old else Color(0.34, 0.24, 0.2)
	var mid: Color = Color(0.4, 0.28, 0.17) if old else Color(0.72, 0.4, 0.24)
	for y: int in SIZE.y:
		img.fill_rect(Rect2i(0, y, SIZE.x, 1), high.lerp(low, clampf(y / (SIZE.y * 0.72), 0.0, 1.0)))
	_fill(img, [Vector2(0, 0.66), Vector2(0.16, 0.6), Vector2(0.34, 0.65), Vector2(0.58, 0.61), Vector2(0.8, 0.66), Vector2(1, 0.6), Vector2(1, 0.8), Vector2(0, 0.8)], far)
	_fill(img, [Vector2(0, 0.74), Vector2(0.4, 0.71), Vector2(1, 0.75), Vector2(1, 1), Vector2(0, 1)], land)
	match kind:
		"silo":
			_line(img, Vector2(0.4, 0.55), Vector2(0.38, 0.8), 2.5, dark)
			_line(img, Vector2(0.6, 0.55), Vector2(0.62, 0.8), 2.5, dark)
			_line(img, Vector2(0.4, 0.56), Vector2(0.62, 0.78), 1.2, dark)
			_line(img, Vector2(0.6, 0.56), Vector2(0.38, 0.78), 1.2, dark)
			_fill(img, [Vector2(0.37, 0.24), Vector2(0.63, 0.24), Vector2(0.63, 0.5), Vector2(0.54, 0.62), Vector2(0.46, 0.62), Vector2(0.37, 0.5)], mid)
			_fill(img, [Vector2(0.56, 0.24), Vector2(0.63, 0.24), Vector2(0.63, 0.5), Vector2(0.56, 0.58)], dark)
			_fill(img, [Vector2(0.35, 0.25), Vector2(0.5, 0.15), Vector2(0.65, 0.25)], dark)
			_line(img, Vector2(0.5, 0.18), Vector2(0.94, 0.72), 4.0, dark)
			_line(img, Vector2(0.78, 0.54), Vector2(0.78, 0.76), 1.6, dark)
		"wheel":
			_ring(img, Vector2(0.5, 0.45), 0.32, 5.0, dark)
			_ring(img, Vector2(0.5, 0.45), 0.24, 2.0, dark)
			for i: int in 10:
				var a: float = TAU * i / 10.0 + 0.2
				var out := Vector2(cos(a) * float(SIZE.y) / SIZE.x, sin(a))
				_line(img, Vector2(0.5, 0.45), Vector2(0.5, 0.45) + out * 0.31, 1.3, dark)
				_line(img, Vector2(0.5, 0.45) + out * 0.33, Vector2(0.5, 0.45) + out * 0.39, 7.0, mid)
			_line(img, Vector2(0.5, 0.45), Vector2(0.39, 0.82), 3.5, dark)
			_line(img, Vector2(0.5, 0.45), Vector2(0.61, 0.82), 3.5, dark)
			_disc(img, Vector2(0.5, 0.45), 0.05, dark)
		"dome":
			_disc(img, Vector2(0.5, 0.75), 0.46, mid.lerp(low, 0.55), PI, TAU)
			for k: float in [-0.95, -0.5, 0.0, 0.5, 0.95]:
				var prev := Vector2(0.5, 0.29)
				for i: int in range(1, 9):
					var a: float = PI * 0.5 * i / 8.0
					var at := Vector2(0.5 + sin(a) * k * 0.3067, 0.75 - cos(a) * 0.46)
					_line(img, prev, at, 1.6, dark)
					prev = at
			_line(img, Vector2(0.28, 0.45), Vector2(0.72, 0.45), 1.2, dark)
			_line(img, Vector2(0.21, 0.62), Vector2(0.79, 0.62), 1.2, dark)
			_line(img, Vector2(0.18, 0.76), Vector2(0.82, 0.76), 3.0, dark)
		"pump":
			_fill(img, [Vector2(0, 0.6), Vector2(1, 0.53), Vector2(1, 0.8), Vector2(0, 0.8)], mid)
			_fill(img, [Vector2(0, 0.69), Vector2(1, 0.64), Vector2(1, 0.8), Vector2(0, 0.8)], mid.lerp(dark, 0.45))
			_line(img, Vector2(0.5, 0.25), Vector2(0.43, 0.58), 1.8, dark)
			_line(img, Vector2(0.5, 0.25), Vector2(0.57, 0.58), 1.8, dark)
			for y: float in [0.36, 0.47]:
				_line(img, Vector2(0.5 - (y - 0.25) * 0.21, y), Vector2(0.5 + (y + 0.11 - 0.25) * 0.21, y + 0.11), 1.0, dark)
			for i: int in 14:
				var a: float = TAU * i / 14.0
				_line(img, Vector2(0.5, 0.24), Vector2(0.5, 0.24) + Vector2(cos(a) * float(SIZE.y) / SIZE.x, sin(a)) * 0.17, 2.6, dark)
			_fill(img, [Vector2(0.52, 0.23), Vector2(0.68, 0.16), Vector2(0.7, 0.29), Vector2(0.52, 0.26)], dark)
		"stack":
			_fill(img, [Vector2(0.46, 0.08), Vector2(0.54, 0.08), Vector2(0.585, 0.78), Vector2(0.415, 0.78)], mid)
			_fill(img, [Vector2(0.51, 0.08), Vector2(0.54, 0.08), Vector2(0.585, 0.78), Vector2(0.53, 0.78)], dark)
			for y: float in [0.1, 0.24, 0.4, 0.57]:
				_line(img, Vector2(0.46 - y * 0.06, y), Vector2(0.54 + y * 0.06, y), 1.8, dark)
			_fill(img, [Vector2(0.1, 0.8), Vector2(0.24, 0.63), Vector2(0.42, 0.8)], dark)
			_fill(img, [Vector2(0.62, 0.8), Vector2(0.8, 0.66), Vector2(0.98, 0.8)], dark)
		"mast":
			_line(img, Vector2(0.5, 0.06), Vector2(0.485, 0.78), 1.4, dark)
			_line(img, Vector2(0.5, 0.06), Vector2(0.515, 0.78), 1.4, dark)
			for i: int in 11:
				var y: float = 0.12 + i * 0.06
				_line(img, Vector2(0.487, y), Vector2(0.513, y + 0.05), 0.8, dark)
			for x: float in [0.12, 0.26, 0.76, 0.9]:
				_line(img, Vector2(0.5, 0.2 if absf(x - 0.5) > 0.3 else 0.42), Vector2(x, 0.79), 0.7, dark)
			_line(img, Vector2(0.45, 0.07), Vector2(0.55, 0.07), 1.2, dark)
			_disc(img, Vector2(0.45, 0.07), 0.018, dark)
			_disc(img, Vector2(0.55, 0.07), 0.018, dark)
	if kind == "silo":
		img.flip_x()  # as it stands seen from the north
	if old:
		_edge(img)
	return img


## Grain, and corners that have gone darker: one layer, made once at half the size.
static func _edge(img: Image) -> void:
	img.blend_rect(wear(), Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)


static func wear() -> Image:
	if _wear != null:
		return _wear
	var size: Vector2i = SIZE / 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var data := PackedByteArray()
	data.resize(size.x * size.y * 4)
	for y: int in size.y:
		for x: int in size.x:
			var i: int = (y * size.x + x) * 4
			var k: float = clampf((Vector2(float(x) / size.x - 0.5, float(y) / size.y - 0.5).length() - 0.36) / 0.35, 0.0, 1.0)
			var v: float = rng.randf_range(20.0, 235.0) * (1.0 - k)
			data[i] = int(v)
			data[i + 1] = int(v * lerpf(1.0, 0.75, k))
			data[i + 2] = int(v * lerpf(1.0, 0.5, k))
			data[i + 3] = int(24.0 + 130.0 * k)
	_wear = Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data)
	_wear.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)
	return _wear
