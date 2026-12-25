extends RefCounted
## Small things people put on their houses and their pavement, made in code for Bellford
## (planet/bellford/home_touches.gd): a pair of tied curtains, a wooden flower box on two irons with
## its blossoms, and chalk drawings. One mesh of each for the whole town, and only plain materials
## that the game compiles while it loads anyway (data/shader_preheat.json).

## The flower box. Its origin is the middle of its upper back edge, +z out of the wall.
const BOX := Vector3(0.72, 0.17, 0.17)
## The chalk drawings: where each is in the texture (pixels) and its size on the ground (metres).
const DRAWINGS: Array[Dictionary] = [
	{"id": "hopscotch", "px": Rect2(0, 0, 512, 141), "size": Vector2(4.0, 1.1)},
	{"id": "sun", "px": Rect2(0, 150, 170, 170), "size": Vector2(1.25, 1.25)},
	{"id": "house", "px": Rect2(170, 150, 170, 170), "size": Vector2(1.25, 1.25)},
	{"id": "fish", "px": Rect2(340, 150, 170, 170), "size": Vector2(1.25, 1.25)},
	{"id": "boat", "px": Rect2(0, 320, 170, 170), "size": Vector2(1.25, 1.25)},
	{"id": "snail", "px": Rect2(170, 320, 170, 170), "size": Vector2(1.25, 1.25)},
	{"id": "kite", "px": Rect2(340, 320, 170, 170), "size": Vector2(1.25, 1.25)},
]
const ATLAS_PX: float = 512.0

const WHITE := "#f3f0e6"
const YELLOW := "#f5d04e"
const PINK := "#e8837c"
const BLUE := "#6db6e2"
const GREEN := "#86c97c"

static var _chalk: StandardMaterial3D


## Flat-shaded triangles, each turned so that its front looks along `hint`.
class Tris:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()

	func tri(a: Vector3, b: Vector3, d: Vector3, hint: Vector3, col: Color) -> void:
		var nrm := Plane(a, b, d).normal
		if nrm.dot(hint) < 0.0:
			var t := b
			b = d
			d = t
			nrm = -nrm
		for p: Vector3 in [a, b, d]:
			v.append(p)
			n.append(nrm)
			c.append(col)

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, hint: Vector3, col: Color) -> void:
		tri(a, b, d, hint, col)
		tri(a, d, e, hint, col)

	func box(at: Vector3, size: Vector3, col: Color, lid: Color) -> void:
		var h := size * 0.5
		for axis: int in 3:
			var out := Vector3.ZERO
			out[axis] = h[axis]
			var side := Vector3.ZERO
			side[(axis + 1) % 3] = h[(axis + 1) % 3]
			var rise := Vector3.ZERO
			rise[(axis + 2) % 3] = h[(axis + 2) % 3]
			for s: float in [-1.0, 1.0]:
				var m := at + out * s
				quad(m - side - rise, m + side - rise, m + side + rise, m - side + rise, out * s, lid if axis == 1 and s > 0.0 else col)

	func mesh() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = c
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return out


## A colour as painted (hex, sRGB) for a vertex or an instance (linear).
static func paint(hex: String) -> Color:
	return Color(hex).srgb_to_linear()


## A pair of curtains in a window of 1 x 1, held back at the sides below the middle. The folds are
## in metres, so a wide window gets wide folds and not deep ones.
static func curtains() -> ArrayMesh:
	const FOLDS: int = 5
	# From the rail down: how far from the middle the cloth's free edge hangs, and the height.
	const ROWS: Array[Vector2] = [Vector2(0.17, 0.5), Vector2(0.24, 0.12), Vector2(0.36, -0.16), Vector2(0.29, -0.5)]
	var t := Tris.new()
	for side: float in [-1.0, 1.0]:
		var at := func(row: int, k: int) -> Vector3:
			return Vector3(side * lerpf(0.5, ROWS[row].x, float(k) / FOLDS), ROWS[row].y, 0.022 if k % 2 else -0.022)
		for row: int in ROWS.size() - 1:
			for k: int in FOLDS:
				var tone := 0.8 if k % 2 else 1.0
				t.quad(at.call(row, k), at.call(row, k + 1), at.call(row + 1, k + 1), at.call(row + 1, k), Vector3.BACK, Color(tone, tone, tone))
	return t.mesh()


## A timber box with a lip, on two irons, full of leaves; some hang over its front.
static func flower_box() -> ArrayMesh:
	var t := Tris.new()
	var wood := paint("8b6f58")
	var lip := wood.lightened(0.12)
	t.box(Vector3(0, -BOX.y * 0.5, BOX.z * 0.5), BOX, wood, paint("40301f"))
	t.box(Vector3(0, -0.016, BOX.z + 0.006), Vector3(BOX.x + 0.03, 0.036, 0.024), lip, lip)
	var iron := paint("3a3d3c")
	for side: float in [-0.26, 0.26]:
		t.box(Vector3(side, -BOX.y - 0.013, 0.04), Vector3(0.028, 0.026, 0.25), iron, iron)
		t.box(Vector3(side, -BOX.y - 0.08, -0.035), Vector3(0.028, 0.12, 0.03), iron, iron)
	var greens: Array[Color] = [paint("4f6b3a"), paint("67813f"), paint("3f5a36"), paint("7c9152")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i: int in 38:
		var x := lerpf(-0.33, 0.33, (float(i) + rng.randf()) / 38.0)
		var at := Vector3(x, rng.randf_range(0.01, 0.12), rng.randf_range(0.04, BOX.z))
		var tip := Vector3(rng.randf_range(-0.6, 0.6), 1.0, rng.randf_range(0.0, 0.6)).normalized()
		if i % 4 == 0:  # over the lip
			at = Vector3(x, rng.randf_range(-0.03, 0.02), BOX.z + 0.022)
			tip = Vector3(rng.randf_range(-0.35, 0.35), -1.0, 0.16).normalized()
		tip *= rng.randf_range(0.06, 0.1)
		var wide := tip.cross(Vector3.BACK).normalized() * 0.024
		var mid := at + tip * 0.45 + Vector3.BACK * 0.008
		t.quad(at, mid - wide, at + tip, mid + wide, Vector3(0, 0.3, 1), greens[rng.randi() % greens.size()])
	return t.mesh()


## The box's blossoms, white: each box's own colour is the instance's.
static func blossoms() -> ArrayMesh:
	var t := Tris.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for i: int in 8:
		var at := Vector3(-0.3 + 0.086 * i, rng.randf_range(0.07, 0.18), rng.randf_range(0.09, BOX.z))
		var out := Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.0, 0.5), 1.0).normalized()
		var right := Vector3.UP.cross(out).normalized()
		var up := out.cross(right)
		var r := rng.randf_range(0.032, 0.046)
		var turn := rng.randf() * TAU
		for k: int in 5:
			var from := turn + TAU * k / 5.0
			var to := from + TAU / 5.0
			var tone := 0.84 if k % 2 else 1.0
			t.tri(at + out * 0.012, at + (right * cos(from) + up * sin(from)) * r, at + (right * cos(to) + up * sin(to)) * r, out, Color(tone, tone, tone))
	return t.mesh()


static func chalk() -> StandardMaterial3D:
	if _chalk == null:
		_chalk = StandardMaterial3D.new()
		_chalk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_chalk.albedo_texture = ImageTexture.create_from_image(chalk_image())
		_chalk.albedo_color = Color(0.68, 0.68, 0.68, 0.95)  # full white burns out in the sun and takes the colours with it
		_chalk.roughness = 1.0
	return _chalk


## The drawings, by a child's hand: every line is a soft smear with three broken lines side by
## side on it, as chalk leaves them on rough stone.
static func chalk_image() -> Image:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512"><g fill="none" stroke-linecap="round" stroke-linejoin="round">'
	svg += '<g transform="scale(1.7655)">' + _hopscotch() + "</g>"
	var pictures: Array[String] = [
		_line("M35 51 C33 30 64 28 66 49 C67 69 36 71 35 51", YELLOW)
			+ _line("M50 22 L51 9 M69 31 L79 21 M75 50 L90 51 M69 68 L80 79 M50 77 L49 91 M31 68 L20 79 M25 50 L10 49 M31 32 L21 20", YELLOW)
			+ _line("M44 46 V48 M57 45 V47 M42 56 C46 62 55 62 59 55", WHITE),
		_line("M24 87 L25 47 L76 46 L77 87 Z", WHITE) + _line("M17 50 L50 20 L83 48", PINK)
			+ _line("M45 86 L45 65 L58 64 L59 86 M31 56 H40 V65 H31 Z M65 56 H73", BLUE) + _line("M67 32 L67 20 M68 14 C74 10 66 6 72 2", WHITE),
		_line("M16 50 C30 25 60 27 74 50 C61 72 31 74 16 50 M74 50 L91 33 L88 68 Z", BLUE)
			+ _line("M31 44 V46 M42 37 C48 45 48 55 42 63 M54 40 C58 46 58 54 54 60 M12 30 C9 26 15 23 16 27 C16 31 13 32 12 30 M20 15 C16 11 23 7 25 11 C25 16 22 17 20 15", WHITE),
		_line("M15 64 L85 63 L73 81 L28 82 Z", PINK) + _line("M50 63 V15 L78 54 L50 55 M46 22 L25 55 L46 55", WHITE)
			+ _line("M8 91 C14 85 20 96 27 91 C33 85 40 96 47 91 C53 85 60 96 67 91 C73 85 80 96 88 91", BLUE),
		_line("M14 80 H72 C87 79 89 62 84 48 M84 48 L79 36 M84 48 L93 37", GREEN) + _line("M24 78 C10 48 40 27 59 43 C74 58 60 78 46 71 C33 63 41 48 51 54", PINK),
		_line("M57 8 L82 33 L52 60 L33 29 Z", YELLOW) + _line("M57 8 L52 60 M33 29 L82 33 M52 60 C44 71 62 76 51 86 C46 91 38 92 32 95", WHITE)
			+ _line("M47 68 L57 72 M57 66 L48 74 M50 82 L60 86 M60 80 L51 88", PINK),
	]
	for i: int in pictures.size():
		var px: Rect2 = DRAWINGS[i + 1]["px"]
		svg += '<g transform="translate(%d %d) scale(1.6)">%s</g>' % [int(px.position.x) + 5, int(px.position.y) + 5, pictures[i]]
	svg += "</g></svg>"
	var image := Image.new()
	var result := image.load_svg_from_string(svg)
	assert(result == OK)
	image.fix_alpha_edges()  # or the small versions of the picture get dark rims
	image.generate_mipmaps()
	return image


static func _line(d: String, col: String) -> String:
	var out := '<path d="%s" stroke="%s" stroke-width="4.2" opacity="0.6"/>' % [d, col]
	for pass_: Array in [["-0.9 -0.5", "7 2.4 3 1.3 9 3"], ["0.2 0.7", "4 1.7 8 2.2 2.5 1.6"], ["0.9 -0.7", "2.6 2.8 6 1.5 3.6 2.1"]]:
		out += '<path d="%s" transform="translate(%s)" stroke="%s" stroke-width="1.5" stroke-dasharray="%s" opacity="0.85"/>' % [d, pass_[0], col, pass_[1]]
	return out


## Eight squares and a home, in centimetres (290 x 80), the figures upright for whoever hops along it.
static func _hopscotch() -> String:
	const FIGURES: Array[String] = ["M-2 -5 L1 -8 V8", "M-4 -5 C-3 -10 5 -9 4 -3 C3 1 -3 4 -4 8 H5", "M-4 -7 C2 -11 6 -3 -1 -1 C7 0 5 10 -4 7", "M2 8 V-8 L-5 3 H5",
		"M4 -8 H-3 L-4 -1 C3 -4 7 4 1 7 C-1 8 -3 8 -4 6", "M3 -8 C-5 -4 -6 7 0 8 C6 7 5 -1 -3 2", "M-4 -8 H4 L-1 8", "M0 -1 C-6 -4 -3 -9 0 -8 C4 -9 5 -4 0 -1 C-7 2 -4 9 0 8 C5 9 6 2 0 -1"]
	const SQUARES: Array[Vector2] = [Vector2(8, 22), Vector2(45, 21), Vector2(82, 3), Vector2(82, 40), Vector2(119, 22), Vector2(156, 3), Vector2(156, 40), Vector2(193, 22)]
	var out := ""
	for i: int in SQUARES.size():
		var p := SQUARES[i]
		out += _line("M%d %d l36 1 l-1 35 l-35 0 Z" % [int(p.x), int(p.y)], WHITE)
		out += '<g transform="translate(%d %d) rotate(90)">%s</g>' % [int(p.x) + 18, int(p.y) + 18, _line(FIGURES[i], [YELLOW, PINK, BLUE][i % 3])]
	return out + _line("M230 12 C284 6 284 74 230 68 Z", WHITE)
