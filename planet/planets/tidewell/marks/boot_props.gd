extends RefCounted
## The rubber boots of Tidewell's small story at the "Clean N%" steps (boot_mark.gd), and what they stand and hang
## on. Kit parts only (KitMesh.Builder): a whole wall of boots is one mesh with the kit's own paint.
## A left boot bends to its big toe, on the wearer's right, and a right one the other way. A little more here than
## in a real boot: which one it is has to be seen from a few metres.

const YELLOW: String = "#d9a23a"
const RED: String = "#b5402f"
const GREEN: String = "#3f6b45"
const BLUE: String = "#2f6f86"
const PLUM: String = "#7a4f72"
const COLORS: Array[String] = [YELLOW, GREEN, RED, BLUE, PLUM]
const CREAM: String = "#efe6d0"
const SOLE: String = "#2b2724"
const WOOD: String = "wood:#8f6a47"
const DARK_WOOD: String = "wood:#664a33"
const INK := Color(0.13, 0.17, 0.2)

const SIZE: float = 1.8        # times a real one: 0.58 m from sole to rim
const SHAFT_Z: float = -0.034  # a real one's shaft stands this far behind its middle
const FAR_M: float = 110.0

static var _shapes: Dictionary = {}


## [foot, shaft, rim, its dark inside, sole, a stripe round the shaft] of a real-sized boot, its toe to +Z.
static func _shape(left: bool) -> Array:
	if _shapes.has(left):
		return _shapes[left]
	var s: float = -1.0 if left else 1.0
	var foot: Array = [Vector3(0, 0.05, -0.095), Vector3(0, 0.052, -0.085), Vector3(0, 0.058, -0.055), Vector3(0, 0.062, 0.0),
		Vector3(s * 0.009, 0.056, 0.06), Vector3(s * 0.026, 0.05, 0.11), Vector3(s * 0.04, 0.045, 0.145), Vector3(s * 0.048, 0.04, 0.166),
		Vector3(s * 0.05, 0.038, 0.174)]
	var sole: Array = foot.map(func(v: Vector3) -> Vector3: return Vector3(v.x, 0.014, v.z * 1.04))
	var up := func(y: float) -> Vector3: return Vector3(0, y, SHAFT_Z)
	_shapes[left] = [
		OddProps.tube(foot, [Vector2(0.012, 0.012), Vector2(0.034, 0.03), Vector2(0.05, 0.05), Vector2(0.05, 0.056), Vector2(0.052, 0.046),
			Vector2(0.056, 0.037), Vector2(0.05, 0.031), Vector2(0.032, 0.022), Vector2(0.01, 0.008)], 10),
		OddProps.tube([up.call(0.05), up.call(0.1), up.call(0.15), up.call(0.23), up.call(0.315)],
			[Vector2(0.05, 0.062), Vector2(0.048, 0.06), Vector2(0.049, 0.056), Vector2(0.056, 0.062), Vector2(0.061, 0.066)], 12),
		OddProps.tube([up.call(0.3), up.call(0.302), up.call(0.32), up.call(0.322)],
			[Vector2(0.061, 0.066), Vector2(0.067, 0.072), Vector2(0.067, 0.072), Vector2(0.061, 0.066)], 12),
		OddProps.tube([up.call(0.3215), up.call(0.3245)], [Vector2(0.055, 0.06), Vector2(0.055, 0.06)], 12),
		OddProps.tube(sole, [Vector2(0.02, 0.01), Vector2(0.042, 0.014), Vector2(0.055, 0.014), Vector2(0.05, 0.014), Vector2(0.057, 0.014),
			Vector2(0.063, 0.014), Vector2(0.056, 0.014), Vector2(0.037, 0.014), Vector2(0.014, 0.01)], 10),
		OddProps.tube([up.call(0.0), up.call(0.028)], [Vector2(0.056, 0.0665), Vector2(0.0575, 0.0665)], 12),
	]
	return _shapes[left]


## A boot standing at xf, its toe to +Z.
static func boot(b: KitMesh.Builder, xf: Transform3D, left: bool, color: String, size: float = SIZE, striped: bool = false) -> void:
	var part: Array = _shape(left)
	var at: Transform3D = xf * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
	TideProps.add_mesh(b, "paint:" + color, part[0], at)
	TideProps.add_mesh(b, "paint:" + color, part[1], at)
	TideProps.add_mesh(b, "paint:#" + Color.html(color).darkened(0.35).to_html(false), part[2], at)
	TideProps.add_mesh(b, "paint:" + SOLE, part[3], at)
	TideProps.add_mesh(b, "paint:" + SOLE, part[4], at)
	if striped:
		for y: float in [0.12, 0.2]:
			TideProps.add_mesh(b, "paint:" + CREAM, part[5], at.translated_local(Vector3(0, y, 0)))


## A boot that moves on its own. The same boot again uses the same mesh.
static func node(left: bool, color: String, size: float = SIZE, striped: bool = false) -> MeshInstance3D:
	return _made("tw_boot:%s:%s:%.2f:%s" % [left, color, size, striped], func(b: KitMesh.Builder) -> void:
		boot(b, Transform3D.IDENTITY, left, color, size, striped))


## The print a boot leaves, flat, its toe to +Z.
static func print_of(b: KitMesh.Builder, xf: Transform3D, left: bool, color: String, size: float = SIZE) -> void:
	TideProps.add_mesh(b, "paint:" + color, _shape(left)[4],
		xf * Transform3D(Basis.from_scale(Vector3(size, size * 0.3, size)), Vector3.ZERO))


## A print on its own, for one that moves.
static func print_node(left: bool, color: String, size: float) -> MeshInstance3D:
	return _made("tw_boot_print:%s:%s:%.2f" % [left, color, size], func(b: KitMesh.Builder) -> void:
		print_of(b, Transform3D.IDENTITY, left, color, size))


static func drop() -> MeshInstance3D:
	return _made("tw_boot_drop", func(b: KitMesh.Builder) -> void:
		b.cyl("paint:#bfe3ea", 0.03, 0.07, Transform3D.IDENTITY, 0.012, 6))


static func _made(key: String, fill: Callable) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = KitMesh.cached(key, func() -> Resource:
		var b := KitMesh.Builder.new(7, {}, "restored")
		fill.call(b)
		return b.commit()) as Mesh
	KitMat.apply(mi, "restored", true)
	mi.visibility_range_end = FAR_M
	return mi


## Upside down over the tip of a peg or a post at the origin, its toe to +Z.
static func over_peg(size: float = SIZE) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, PI), Vector3(0, 0.03 * size, -SHAFT_Z * size))


## Flat on a board that faces +Z: seen from above, its toe up.
static func on_board(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP), at)


static func post(b: KitMesh.Builder, foot: Vector3, high: float, thick: float = 0.07) -> void:
	b.cyl(DARK_WOOD, thick, high, Transform3D(Basis(), foot), 0.02, 10)


## Letters on a board, facing +Z: `high` metres tall, never wider than `wide`.
static func words(text: String, high: float, wide: float, ink: Color = INK) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.face("bold", 1)
	l.font_size = 72
	var w: float = l.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x
	l.pixel_size = minf(high / 52.0, wide / maxf(w, 1.0))  # 52 px: the height of its capitals
	l.outline_size = 0
	l.modulate = ink
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.visibility_range_end = 60.0
	return l
