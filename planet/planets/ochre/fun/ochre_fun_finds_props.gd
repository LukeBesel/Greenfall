extends RefCounted
## The models of Ochre's odd finds (data/planets/ochre/odd_finds.json), as story/odd_finds.gd asks for them.
##   model(id) -> Node3D      origin on the ground, front on +Z, about 0.4 to 1.2 m: OddFinds makes it small.
##                            Parts that move are children with a name; ochre_fun_finds_acts.gd moves them.
##   act(id, model) -> Tween  what it does once, null for most
##   kept(id) -> Node3D       the model as it is afterwards, for the crate
##   places(world, at)        "haul road", for the finds that belong there

const Acts: GDScript = preload("res://planet/planets/ochre/fun/ochre_fun_finds_acts.gd")
const WOOD: String = "paint:#7a5b3c"
const PAPER: String = "paint:#cfc6b0"  # paler than this glows in the light of two suns
const INK: String = "paint:#2a2622"
const RED: String = "paint:#b3362a"
const TEAL: String = "paint:#2f7f7c"
const YELLOW: String = "paint:#e0a526"
const STEEL: String = "paint:#8b8d8a"
const WHITE: String = "paint:#cfcbc1"
const ROCK: String = "paint:#a56a48"

## Letters as strokes in a box one wide and one high (only what the models need).
const GLYPHS: Dictionary = {
	"0": [[0, 0, 1, 0], [1, 0, 1, 1], [1, 1, 0, 1], [0, 1, 0, 0]],
	"1": [[0.5, 0, 0.5, 1], [0.5, 1, 0.2, 0.75]],
	"2": [[0, 1, 1, 1], [1, 1, 1, 0.5], [1, 0.5, 0, 0.5], [0, 0.5, 0, 0], [0, 0, 1, 0]],
	"4": [[0, 1, 0, 0.45], [0, 0.45, 1, 0.45], [0.8, 1, 0.8, 0]],
	"M": [[0, 0, 0, 1], [0, 1, 0.5, 0.45], [0.5, 0.45, 1, 1], [1, 1, 1, 0]],
	"I": [[0.5, 0, 0.5, 1]],
	"N": [[0, 0, 0, 1], [0, 1, 1, 0], [1, 0, 1, 1]],
	"E": [[0, 0, 0, 1], [0, 1, 1, 1], [0, 0.5, 0.8, 0.5], [0, 0, 1, 0]],
	"O": [[0, 0, 1, 0], [1, 0, 1, 1], [1, 1, 0, 1], [0, 1, 0, 0]],
	"U": [[0, 1, 0, 0], [0, 0, 1, 0], [1, 0, 1, 1]],
}


static func model(id: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Find_" + id
	match id:
		"glove_left": _part(n, "", 1, _glove_left)
		"glove_left_2": _part(n, "", 2, _glove_left_2)
		"glove_right": _part(n, "", 3, _glove_right)
		"safety_manual": _part(n, "", 4, _safety_manual)
		"incident_report": _part(n, "", 5, _incident_report)
		"zero_days": _zero_days(n)
		"mug_hook": _part(n, "", 7, _mug_hook)
		"mug_iou": _part(n, "", 8, _mug_iou)
		"mug_mine": _part(n, "", 9, _mug_mine)
		"chess_board": _part(n, "", 10, _chess_board)
		"chess_book": _part(n, "", 11, _chess_book)
		"chess_king": _part(n, "", 12, _chess_king)
		"egg_box": _egg_box(n)
		"megaphone": _megaphone(n)
		"alarm_clock": _alarm_clock(n)
		"teeth": _teeth(n)
		"tape_roll": _tape_roll(n)
		"swivel_chair": _swivel_chair(n)
		"card_house": _card_house(n)
		"sun_glasses": _part(n, "", 20, _sun_glasses)
		"key_ring": _part(n, "", 21, _key_ring)
		"pet_rock": _part(n, "", 22, _pet_rock)
		"good_sand": _part(n, "", 23, _good_sand)
		"birthday_nut": _part(n, "", 24, _birthday_nut)
	return n


static func act(id: String, node: Node3D) -> Tween:
	return Acts.act(id, node)


static func kept(id: String) -> Node3D:
	var n: Node3D = model(id)
	Acts.after(id, n)
	return n


static func places(world: Node, at: Vector3) -> Array:
	var land := world.get_node_or_null("OchreLand") as OchreHinter
	return ["haul road"] if land and land.on_road(at) else []


# --- Tools ------------------------------------------------------------------------------------------

static func _part(parent: Node3D, part_name: String, seed_v: int, make: Callable, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m: MeshInstance3D = _mesh(seed_v, make)
	m.name = part_name if part_name != "" else "Body"
	m.position = at
	parent.add_child(m)
	return m


## Like OchreMoment.kit(), but with the edge mask halved: on things this small the kit's chipped edges
## cover everything, and a rusty mug is not white.
static func _mesh(seed_v: int, make: Callable) -> MeshInstance3D:
	var b := KitMesh.Builder.new(5900 + seed_v, OchreSites.KIT_PALETTE, "repaired")
	make.call(b)
	for key: String in b.order:
		var cols: PackedColorArray = b.surf[key][KitMesh.ARR_C]
		for i: int in cols.size():
			cols[i].r *= 0.5
		b.surf[key][KitMesh.ARR_C] = cols
		b.surf[key][KitMesh.ARR_C + 3] = _as_seen(b.surf[key][KitMesh.ARR_C + 3])
	return KitMesh.instance(b, "repaired", false)


## The kit takes a paint's colour for light, not for what is seen on screen: a red glove came out pink and
## a white mug glowed in the sun. The buildings are matched to that by eye; these are written as seen.
static func _as_seen(paint: PackedFloat32Array) -> PackedFloat32Array:
	for i: int in range(0, paint.size(), 4):
		var c := Color(paint[i], paint[i + 1], paint[i + 2]).srgb_to_linear()
		paint[i] = c.r
		paint[i + 1] = c.g
		paint[i + 2] = c.b
	return paint


static func X(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


static func _p(x: float, y: float) -> Vector3:
	return Vector3(x, y, 1.0)


## A flat stroke from a to c on the face of t (its XY plane, looking along +Z).
static func _stroke(b: KitMesh.Builder, key: String, t: Transform3D, a: Vector2, c: Vector2, w: float) -> void:
	var d: Vector2 = c - a
	b.box(key, Vector3(d.length() + w, w, 0.012), t * X(Vector3((a.x + c.x) * 0.5, (a.y + c.y) * 0.5, 0.0), Vector3(0, 0, rad_to_deg(d.angle()))), 0.0)


## Letters, middle on t's origin.
static func _write(b: KitMesh.Builder, key: String, text: String, t: Transform3D, size: Vector2, w: float) -> void:
	var step: float = size.x * 1.45
	for i: int in text.length():
		var o := Vector2((i - (text.length() - 1) * 0.5) * step - size.x * 0.5, -size.y * 0.5)
		for s: Array in GLYPHS.get(text[i], []):
			_stroke(b, key, t, o + Vector2(s[0], s[1]) * size, o + Vector2(s[2], s[3]) * size, w)


## Lines of handwriting: `n` strokes of uneven length down from t's origin (their left end).
static func _lines(b: KitMesh.Builder, key: String, t: Transform3D, n: int, width: float, gap: float, w: float = 0.012) -> void:
	for i: int in n:
		var len_: float = width * (0.62 + 0.38 * fmod(0.37 + i * 0.618, 1.0))
		_stroke(b, key, t, Vector2(0, -gap * i), Vector2(len_, -gap * i), w)


static func _stone(b: KitMesh.Builder, pos: Vector3, s: float, yaw: float, seed_v: int) -> void:
	OchreHinterProps._stone(b, pos, s, yaw, seed_v, ROCK)


static func _mug(b: KitMesh.Builder, t: Transform3D, s: float, key: String, rim: String) -> void:
	var o: Transform3D = t * Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO)
	b.add(key, KitMesh.lathe(PackedVector3Array([_p(0, 0), _p(0.46, 0), _p(0.5, 0.04), _p(0.5, 1.0), _p(0.43, 1.0), _p(0.43, 0.3), _p(0, 0.3)]), 16), o)
	b.add(rim, KitMesh.lathe(PackedVector3Array([_p(0.515, 0.94), _p(0.515, 1.02), _p(0.42, 1.02)]), 16), o)
	b.add(INK, KitMesh.lathe(PackedVector3Array([_p(0.43, 0.7), _p(0, 0.7)]), 12), o)
	b.add(key, KitMesh.sweep(PackedVector3Array([Vector3(0.46, 0.8, 0), Vector3(0.84, 0.8, 0), Vector3(0.84, 0.25, 0), Vector3(0.46, 0.25, 0)]), 0.06, 6, 0.2), o)


## A hand seen from its back, fingers up +Y, facing +Z, the wrist at t's origin. A left hand has its thumb on +X.
static func _glove(b: KitMesh.Builder, t: Transform3D, key: String, palm: String, cuff: String, left: bool, cuff_h: float = 0.13) -> void:
	var s: float = 1.0 if left else -1.0
	b.box(cuff, Vector3(0.27, cuff_h, 0.13), t * X(Vector3(0, cuff_h * 0.5, 0)), 0.03)
	b.box(key, Vector3(0.28, 0.27, 0.11), t * X(Vector3(0, cuff_h + 0.12, 0)), 0.04)
	b.box(palm, Vector3(0.24, 0.05, 0.02), t * X(Vector3(0, cuff_h + 0.2, 0.055)), 0.006)
	for i: int in 4:
		var h: float = [0.17, 0.22, 0.24, 0.2][i]
		var x: float = (-0.105 + 0.07 * i) * s
		b.box(key, Vector3(0.064, h, 0.085), t * X(Vector3(x * 1.12, cuff_h + 0.22 + h * 0.5, 0), Vector3(0, 0, -x * 70.0)), 0.026)
	b.box(key, Vector3(0.075, 0.2, 0.085), t * X(Vector3(0.185 * s, cuff_h + 0.17, 0.01), Vector3(0, 0, -42.0 * s)), 0.03)


# --- The gloves --------------------------------------------------------------------------------------

## Laid out on a crate, so that its owner would see it.
static func _glove_left(b: KitMesh.Builder) -> void:
	for y: float in [0.05, 0.16, 0.27]:
		b.box(WOOD, Vector3(0.62, 0.095, 0.4), X(Vector3(0, y, -0.04)), 0.01)
	for x: float in [-0.26, 0.26]:
		b.box("paint:#8f6d49", Vector3(0.07, 0.34, 0.42), X(Vector3(x, 0.17, -0.04)), 0.01)
	_glove(b, X(Vector3(0.0, 0.36, 0.1), Vector3(-42, 0, 6)), "paint:#c98a45", "paint:#a5642c", RED, true)
	b.box("paint:#8f6d49", Vector3(0.2, 0.26, 0.1), X(Vector3(0, 0.44, -0.2)), 0.012)


## A rubber one with a long cuff, flopped against an oil can.
static func _glove_left_2(b: KitMesh.Builder) -> void:
	b.cyl(STEEL, 0.17, 0.44, X(Vector3(0, 0, -0.16)), 0.02, 14)
	b.cyl(RED, 0.174, 0.2, X(Vector3(0, 0.12, -0.16)), 0.008, 14)
	b.cyl(INK, 0.04, 0.05, X(Vector3(0.07, 0.43, -0.16)), 0.01, 8)
	_glove(b, X(Vector3(0.02, 0.0, 0.14), Vector3(-16, 0, -5)), "paint:#3f8a63", "paint:#6db58a", "paint:#2f6f4e", true, 0.22)


static func _glove_right(b: KitMesh.Builder) -> void:
	var t: Transform3D = X(Vector3(0, 0, 0.0), Vector3(-13, 0, 0))
	b.box(PAPER, Vector3(0.58, 0.88, 0.025), t * X(Vector3(0, 0.45, 0)), 0.006)
	b.box(TEAL, Vector3(0.58, 0.17, 0.03), t * X(Vector3(0, 0.8, 0)), 0.006)
	b.cyl(INK, 0.045, 0.036, t * X(Vector3(0, 0.81, -0.018), Vector3(90, 0, 0)), 0.002, 10)
	_glove(b, t * X(Vector3(0.01, 0.09, 0.07)), "paint:#dba052", "paint:#b87434", RED, false)
	for y: float in [0.2, 0.47]:  # the ties that hold it on the card
		b.box(INK, Vector3(0.34, 0.012, 0.135), t * X(Vector3(0, y, 0.07)), 0.0)
	_stone(b, Vector3(0.0, 0.02, -0.2), 0.16, 40, 4)


# --- Safety first ------------------------------------------------------------------------------------

## A door without its wall, held open by the thickest book on the site.
static func _safety_manual(b: KitMesh.Builder) -> void:
	for x: float in [-0.36, 0.36]:
		b.box(WOOD, Vector3(0.09, 1.2, 0.11), X(Vector3(x, 0.58, -0.12)), 0.012)
	b.box(WOOD, Vector3(0.86, 0.1, 0.12), X(Vector3(0, 1.2, -0.12)), 0.012)
	var d: Transform3D = X(Vector3(-0.31, 0.03, -0.1), Vector3(0, -68, 0))
	b.box(TEAL, Vector3(0.6, 1.1, 0.045), d * X(Vector3(0.3, 0.56, 0)), 0.008)
	for y: float in [0.3, 0.8]:
		b.box("paint:#26686a", Vector3(0.42, 0.34, 0.055), d * X(Vector3(0.3, y, 0)), 0.01)
	b.cyl(YELLOW, 0.03, 0.12, d * X(Vector3(0.53, 0.55, -0.06), Vector3(90, 0, 0)), 0.01, 8)
	# The book lies against the door's foot.
	var k: Transform3D = X(Vector3(0.14, 0.0, 0.34), Vector3(0, 14, 0))
	b.box(PAPER, Vector3(0.44, 0.19, 0.33), k * X(Vector3(0.0, 0.125, 0)), 0.004)
	for y2: float in [0.02, 0.235]:
		b.box(YELLOW, Vector3(0.48, 0.03, 0.37), k * X(Vector3(0, y2, 0)), 0.006)
	b.box(YELLOW, Vector3(0.48, 0.24, 0.03), k * X(Vector3(0, 0.127, 0.18)), 0.008)
	b.box(INK, Vector3(0.06, 0.245, 0.034), k * X(Vector3(-0.16, 0.127, 0.181)), 0.0)
	b.box(INK, Vector3(0.06, 0.245, 0.034), k * X(Vector3(0.16, 0.127, 0.181)), 0.0)
	var top: Transform3D = k * X(Vector3(0, 0.255, 0), Vector3(-90, 0, 0))  # a warning triangle on the cover
	for e: Array in [[-0.12, -0.1, 0.12, -0.1], [0.12, -0.1, 0, 0.11], [0, 0.11, -0.12, -0.1], [0, 0.03, 0, -0.02], [0, -0.06, 0, -0.062]]:
		_stroke(b, INK, top, Vector2(e[0], e[1]), Vector2(e[2], e[3]), 0.024)


static func _clipboard(b: KitMesh.Builder, t: Transform3D, back: String) -> void:
	b.box(back, Vector3(0.6, 0.8, 0.03), t * X(Vector3(0, 0.4, 0)), 0.01)
	b.box(STEEL, Vector3(0.24, 0.07, 0.06), t * X(Vector3(0, 0.78, 0.02)), 0.012)
	b.box(STEEL, Vector3(0.1, 0.06, 0.03), t * X(Vector3(0, 0.83, 0.01)), 0.012)


## The drawing on it: a stick man in mid-air over a book.
static func _incident_report(b: KitMesh.Builder) -> void:
	var t: Transform3D = X(Vector3.ZERO, Vector3(-15, 0, 0))
	_stone(b, Vector3(0.05, 0.03, -0.24), 0.2, 10, 4)
	_clipboard(b, t, WOOD)
	b.box("paint:#d99a9a", Vector3(0.5, 0.68, 0.006), t * X(Vector3(0.03, 0.36, 0.019), Vector3(0, 0, -4)), 0.0)
	b.box("paint:#e3cf74", Vector3(0.5, 0.68, 0.006), t * X(Vector3(-0.015, 0.365, 0.024), Vector3(0, 0, 2)), 0.0)
	b.box(PAPER, Vector3(0.5, 0.68, 0.006), t * X(Vector3(0, 0.375, 0.029)), 0.0)
	var f: Transform3D = t * X(Vector3(0, 0.0, 0.034))
	_stroke(b, INK, f, Vector2(-0.2, 0.36), Vector2(0.2, 0.36), 0.01)
	b.box(YELLOW, Vector3(0.13, 0.05, 0.02), f * X(Vector3(-0.13, 0.39, 0)), 0.0)
	b.add(RED, KitMesh.lathe(PackedVector3Array([_p(0.045, -0.006), _p(0.045, 0.012), _p(0, 0.012)]), 12), f * X(Vector3(0.165, 0.555, 0), Vector3(90, 0, 0)))
	for e: Array in [[0.125, 0.55, -0.01, 0.52], [-0.01, 0.52, -0.1, 0.45], [-0.01, 0.52, -0.13, 0.55], [0.09, 0.545, 0.15, 0.44], [0.09, 0.545, 0.03, 0.63]]:
		_stroke(b, RED, f, Vector2(e[0], e[1]), Vector2(e[2], e[3]), 0.024)
	_lines(b, INK, f * X(Vector3(-0.2, 0.29, 0)), 4, 0.4, 0.06)
	_stroke(b, "paint:#3a5a86", f, Vector2(0.06, 0.07), Vector2(0.2, 0.09), 0.014)


## The number hangs on two rings and turns over the top of the board.
static func _zero_days(n: Node3D) -> void:
	_part(n, "", 6, func(b: KitMesh.Builder) -> void:
		for x: float in [-0.36, 0.36]:
			b.box(STEEL, Vector3(0.05, 1.05, 0.05), X(Vector3(x, 0.5, -0.03)), 0.006)
		b.box(WHITE, Vector3(0.95, 0.72, 0.04), X(Vector3(0, 0.72, 0)), 0.012)
		b.box("paint:#3f7d4c", Vector3(0.95, 0.15, 0.046), X(Vector3(0, 0.44, 0)), 0.01)
		var f: Transform3D = X(Vector3(0, 0, 0.026))
		_stroke(b, WHITE, f, Vector2(-0.38, 0.47), Vector2(0.38, 0.47), 0.026)
		_stroke(b, WHITE, f, Vector2(-0.24, 0.41), Vector2(0.24, 0.41), 0.026)
		b.box(YELLOW, Vector3(0.5, 0.5, 0.012), X(Vector3(0, 0.8, 0.026)), 0.0)
		_write(b, INK, "1", X(Vector3(0, 0.8, 0.036)), Vector2(0.2, 0.34), 0.06)
		for x2: float in [-0.36, 0.36]:  # a green cross to each side, like every safety board
			_stroke(b, "paint:#3f7d4c", f, Vector2(x2 - 0.05, 0.8), Vector2(x2 + 0.05, 0.8), 0.04)
			_stroke(b, "paint:#3f7d4c", f, Vector2(x2, 0.75), Vector2(x2, 0.85), 0.04))
	_part(n, "Card", 61, func(b: KitMesh.Builder) -> void:
		b.box(YELLOW, Vector3(0.5, 0.5, 0.012), X(Vector3(0, -0.29, 0.05)), 0.0)
		_write(b, INK, "0", X(Vector3(0, -0.29, 0.06)), Vector2(0.2, 0.34), 0.06)
		for x: float in [-0.16, 0.16]:
			b.rod(STEEL, Vector3(x, -0.06, 0.055), Vector3(x, 0.03, 0.0), 0.012, 5), Vector3(0, 1.09, 0))


# --- The missing mug ---------------------------------------------------------------------------------

static func _mug_hook(b: KitMesh.Builder) -> void:
	for x: float in [-0.44, 0.44]:
		b.box(WOOD, Vector3(0.07, 1.05, 0.06), X(Vector3(x, 0.5, -0.05)), 0.008)
	b.box("paint:#5f8783", Vector3(1.12, 0.46, 0.04), X(Vector3(0, 0.8, 0)), 0.01)
	for i: int in 3:
		var x2: float = -0.35 + 0.35 * i
		b.rod(STEEL, Vector3(x2, 0.95, 0.02), Vector3(x2, 0.95, 0.12), 0.012, 5)
		b.rod(STEEL, Vector3(x2, 0.95, 0.12), Vector3(x2, 0.99, 0.13), 0.012, 5)
		if i == 1:  # only its painted shadow
			b.box(WHITE, Vector3(0.18, 0.22, 0.01), X(Vector3(x2 - 0.02, 0.76, 0.024)), 0.0)
			for e: Array in [[0.07, 0.82, 0.13, 0.82], [0.13, 0.82, 0.13, 0.71], [0.13, 0.71, 0.07, 0.71]]:
				_stroke(b, WHITE, X(Vector3(0, 0, 0.024)), Vector2(e[0], e[1]), Vector2(e[2], e[3]), 0.025)
		else:
			_mug(b, X(Vector3(x2, 0.77, 0.12), Vector3(0, 0, 90)) * X(Vector3(0, -0.11, 0)), 0.22, RED if i == 0 else YELLOW, WHITE)
	# The note, held by one nail.
	var t: Transform3D = X(Vector3(0.02, 0.4, 0.05), Vector3(4, 0, -5))
	b.box(PAPER, Vector3(0.42, 0.34, 0.01), t, 0.0)
	b.box(WOOD, Vector3(0.9, 0.06, 0.04), X(Vector3(0, 0.5, 0)), 0.006)
	for i2: int in 4:
		var y: float = 0.09 - 0.06 * i2
		_stroke(b, INK, t * X(Vector3(0, 0, 0.007)), Vector2(-0.16, y), Vector2(0.02, y), 0.014)
		_stroke(b, RED, t * X(Vector3(0, 0, 0.007)), Vector2(0.07, y), Vector2(0.15, y), 0.026)


static func _mug_iou(b: KitMesh.Builder) -> void:
	b.cyl(STEEL, 0.17, 0.3, X(Vector3(0, 0, -0.05)), 0.015, 14)
	for y: float in [0.08, 0.15, 0.22]:
		b.cyl("paint:#767874", 0.176, 0.02, X(Vector3(0, y, -0.05)), 0.006, 14)
	b.rod(WOOD, Vector3(0.05, 0.1, -0.05), Vector3(0.17, 0.5, -0.1), 0.02, 6)
	var t: Transform3D = X(Vector3(-0.02, 0.5, 0.0), Vector3(-12, 0, 5))
	b.box(PAPER, Vector3(0.66, 0.46, 0.014), t, 0.0)
	_write(b, INK, "IOU", t * X(Vector3(0, 0.07, 0.01)), Vector2(0.12, 0.2), 0.034)
	# One mug, drawn.
	var f: Transform3D = t * X(Vector3(0, 0, 0.01))
	b.box(TEAL, Vector3(0.09, 0.1, 0.01), f * X(Vector3(-0.17, -0.14, 0)), 0.0)
	for e: Array in [[-0.12, -0.115, -0.09, -0.115], [-0.09, -0.115, -0.09, -0.165], [-0.09, -0.165, -0.12, -0.165]]:
		_stroke(b, TEAL, f, Vector2(e[0], e[1]), Vector2(e[2], e[3]), 0.014)
	_lines(b, INK, f * X(Vector3(0.0, -0.12, 0)), 2, 0.26, 0.05)


static func _mug_mine(b: KitMesh.Builder) -> void:
	_mug(b, X(Vector3.ZERO), 0.56, WHITE, "paint:#2c5a8c")
	for i: int in 4:
		_write(b, "paint:#2c5a8c", "MINE"[i], X(Vector3.ZERO, Vector3(0, -39.0 + 26.0 * i, 0)) * X(Vector3(0, 0.27, 0.281)), Vector2(0.078, 0.2), 0.026)


# --- A shift against B shift -------------------------------------------------------------------------

## The profile of a chess man, s high.
static func _man(kind: String) -> PackedVector3Array:
	var foot: Array = [_p(0.3, 0), _p(0.3, 0.08), _p(0.2, 0.14), _p(0.12, 0.3)]
	match kind:
		"pawn": foot.append_array([_p(0.1, 0.42), _p(0.19, 0.55), _p(0.17, 0.68), _p(0, 0.74)])
		"rook": foot.append_array([_p(0.13, 0.65), _p(0.21, 0.7), _p(0.21, 0.9), _p(0, 0.9)])
		_: foot.append_array([_p(0.1, 0.7), _p(0.19, 0.76), _p(0.1, 0.8), _p(0.18, 0.98), _p(0, 1.04)])
	return PackedVector3Array(foot)


static func _chess(b: KitMesh.Builder, kind: String, t: Transform3D, s: float, white: bool) -> void:
	b.add(WHITE if white else INK, KitMesh.lathe(_man(kind), 9), t * Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO))


static func _chess_board(b: KitMesh.Builder) -> void:
	b.box(WOOD, Vector3(0.62, 0.3, 0.62), X(Vector3(0, 0.15, 0)), 0.02)  # a crate for a table
	for y: float in [0.09, 0.21]:
		b.box("paint:#8f6d49", Vector3(0.65, 0.09, 0.65), X(Vector3(0, y, 0)), 0.012)
	b.box("paint:#5a3f29", Vector3(0.86, 0.035, 0.86), X(Vector3(0, 0.33, 0)), 0.01)
	b.box("paint:#dcc496", Vector3(0.78, 0.01, 0.78), X(Vector3(0, 0.35, 0)), 0.0)
	var c: float = 0.78 / 6.0  # six by six reads better than eight from where the player stands
	for i: int in 36:
		var gx: int = i % 6
		@warning_ignore("integer_division")
		var gz: int = i / 6
		if (gx + gz) % 2 == 0:
			b.box("paint:#5a3f29", Vector3(c, 0.01, c), X(Vector3((gx - 2.5) * c, 0.353, (gz - 2.5) * c)), 0.0)
	for m: Array in [["rook", 0, 5, true], ["pawn", 1, 4, true], ["pawn", 2, 3, true], ["queen", 3, 5, true], ["pawn", 5, 4, true],
			["rook", 5, 0, false], ["pawn", 4, 1, false], ["pawn", 3, 2, false], ["king", 2, 0, false], ["pawn", 0, 1, false]]:
		var k: String = m[0]
		_chess(b, k, X(Vector3((int(m[1]) - 2.5) * c, 0.356, (int(m[2]) - 2.5) * c)), 0.21 if k == "pawn" else 0.25, bool(m[3]))
	# The black queen.
	var q := Vector3(1.5 * c, 0.356, 0.5 * c)
	b.cyl(YELLOW, 0.045, 0.08, X(q), 0.01, 8)
	for sx: float in [-1.0, 1.0]:
		b.box(YELLOW, Vector3(0.05, 0.12, 0.022), X(q + Vector3(0.05 * sx, 0.11, 0), Vector3(0, 0, -24.0 * sx)), 0.01)


## An open book, two hands taking turns, a black pawn to keep the page.
static func _chess_book(b: KitMesh.Builder) -> void:
	_stone(b, Vector3(0, 0.03, -0.2), 0.2, 60, 4)
	var o: Transform3D = X(Vector3(0, 0.03, 0.12), Vector3(-52, 0, 0))
	for s: float in [-1.0, 1.0]:
		var t: Transform3D = o * X(Vector3(0, 0, 0), Vector3(0, -9.0 * s, 0)) * X(Vector3(0.23 * s, 0.31, 0.02))
		b.box(RED, Vector3(0.47, 0.64, 0.02), t * X(Vector3(0, 0, -0.03)), 0.006)
		b.box(PAPER, Vector3(0.44, 0.6, 0.04), t, 0.008)
		for i: int in 7:
			var key: String = "paint:#2c5a8c" if i % 2 == 0 else RED
			var w: float = 0.2 + 0.1 * fmod(i * 0.618 + 0.3 * s + 0.5, 1.0)
			if s > 0.0 and i > 3:
				break
			_stroke(b, key, t * X(Vector3(0, 0, 0.024)), Vector2(-0.16, 0.22 - 0.075 * i), Vector2(-0.13, 0.22 - 0.075 * i), 0.024)
			_stroke(b, key, t * X(Vector3(0, 0, 0.024)), Vector2(-0.08, 0.22 - 0.075 * i), Vector2(-0.08 + w, 0.22 - 0.075 * i), 0.014)
	_chess(b, "pawn", X(Vector3(0.36, 0, 0.3)), 0.36, false)
	_chess(b, "pawn", X(Vector3(-0.42, 0, 0.26)), 0.36, true)


static func _chess_king(b: KitMesh.Builder) -> void:
	var t: Transform3D = X(Vector3(0, 0.02, 0), Vector3(-34, 24, 0))
	_stone(b, Vector3(-0.08, 0.02, -0.26), 0.24, 30, 5)
	# The sleeve below, the tray slid half out of it, the king in the tray.
	b.box("paint:#c8502f", Vector3(0.44, 0.4, 0.17), t * X(Vector3(0, 0.2, 0)), 0.006)
	b.box(YELLOW, Vector3(0.3, 0.22, 0.175), t * X(Vector3(0, 0.2, 0)), 0.0)
	for x: float in [-0.222, 0.222]:
		b.box("paint:#4a3a34", Vector3(0.008, 0.38, 0.12), t * X(Vector3(x, 0.2, 0)), 0.0)
	b.box("paint:#2b3f5c", Vector3(0.4, 0.62, 0.02), t * X(Vector3(0, 0.6, -0.06)), 0.004)
	for x2: float in [-0.19, 0.19]:
		b.box(PAPER, Vector3(0.02, 0.62, 0.13), t * X(Vector3(x2, 0.6, 0)), 0.004)
	b.box(PAPER, Vector3(0.4, 0.02, 0.13), t * X(Vector3(0, 0.9, 0)), 0.004)
	var k: Transform3D = t * X(Vector3(0, 0.3, 0.03))
	b.add(WHITE, KitMesh.lathe(PackedVector3Array([_p(0.13, 0), _p(0.13, 0.05), _p(0.08, 0.09), _p(0.045, 0.3), _p(0.09, 0.33), _p(0.05, 0.36), _p(0.085, 0.46), _p(0, 0.49)]), 12), k)
	b.box(WHITE, Vector3(0.03, 0.12, 0.03), k * X(Vector3(0, 0.53, 0)), 0.004)
	b.box(WHITE, Vector3(0.085, 0.03, 0.03), k * X(Vector3(0, 0.545, 0)), 0.004)


# --- Those that do something ---------------------------------------------------------------------------

static func _egg_box(n: Node3D) -> void:
	_part(n, "", 13, func(b: KitMesh.Builder) -> void:
		b.box("paint:#2c5a8c", Vector3(0.78, 0.24, 0.44), X(Vector3(0, 0.12, 0)), 0.03)
		b.box(STEEL, Vector3(0.8, 0.03, 0.46), X(Vector3(0, 0.235, 0)), 0.006)
		b.box("paint:#a9987a", Vector3(0.7, 0.03, 0.37), X(Vector3(0, 0.25, 0)), 0.006)
		b.box(STEEL, Vector3(0.09, 0.09, 0.03), X(Vector3(0, 0.17, 0.225)), 0.01)
		for i: int in 4:
			var x: float = -0.255 + 0.17 * i
			b.add("paint:#8a7a60", KitMesh.lathe(PackedVector3Array([_p(0.08, 0), _p(0.085, 0.045), _p(0.06, 0.045), _p(0.055, 0.02), _p(0, 0.02)]), 10), X(Vector3(x, 0.262, 0.03)))
			if i == 2:
				continue  # number three
			b.add("paint:#e9cfa8", KitMesh.lathe(PackedVector3Array([_p(0, 0), _p(0.05, 0.02), _p(0.072, 0.07), _p(0.066, 0.12), _p(0.04, 0.17), _p(0, 0.19)]), 12), X(Vector3(x, 0.275, 0.03)))
			_write(b, INK, str(i + 1), X(Vector3(x, 0.355, 0.1), Vector3(-6, 0, 0)), Vector2(0.045, 0.07), 0.016))
	_part(n, "Lid", 131, func(b: KitMesh.Builder) -> void:
		b.add("paint:#2c5a8c", KitMesh.lathe(PackedVector3Array([_p(0, -0.39), _p(0.21, -0.39), _p(0.22, -0.38), _p(0.22, 0.38), _p(0.21, 0.39), _p(0, 0.39)]), 16, 180.0), X(Vector3(0, 0, 0.22), Vector3(0, 0, 90)) * X(Vector3.ZERO, Vector3(0, 90, 0)))
		b.box(INK, Vector3(0.74, 0.012, 0.4), X(Vector3(0, 0.004, 0.22)), 0.0)
		b.box(PAPER, Vector3(0.44, 0.01, 0.28), X(Vector3(0.02, -0.004, 0.22), Vector3(0, 5, 0)), 0.0)
		_lines(b, RED, X(Vector3(-0.15, -0.011, 0.31), Vector3(90, 0, 0)), 4, 0.34, 0.055, 0.018)
		b.tube(STEEL, PackedVector3Array([Vector3(-0.12, 0.2, 0.22), Vector3(-0.12, 0.29, 0.22), Vector3(0.12, 0.29, 0.22), Vector3(0.12, 0.2, 0.22)]), 0.016, 6, 0.04), Vector3(0, 0.25, -0.22))


static func _megaphone(n: Node3D) -> void:
	_part(n, "Horn", 14, func(b: KitMesh.Builder) -> void:
		var turn: Transform3D = X(Vector3.ZERO, Vector3(0, 48, 0))
		var t: Transform3D = turn * X(Vector3(0, 0.36, -0.3), Vector3(82, 0, 0))
		b.add("paint:#d8622a", KitMesh.lathe(PackedVector3Array([_p(0, 0), _p(0.12, 0), _p(0.12, 0.2), _p(0.09, 0.22), _p(0.12, 0.4), _p(0.21, 0.6), _p(0.33, 0.72)]), 18), t)
		b.add(WHITE, KitMesh.lathe(PackedVector3Array([_p(0.33, 0.7), _p(0.36, 0.71), _p(0.36, 0.75), _p(0.32, 0.75)]), 18), t)
		b.add("paint:#7d3517", KitMesh.lathe(PackedVector3Array([_p(0.32, 0.735), _p(0.2, 0.6), _p(0.08, 0.42), _p(0, 0.42)]), 18), t)
		b.cyl(INK, 0.07, 0.16, t * X(Vector3(0, 0.4, 0)), 0.02, 10)
		b.cyl(INK, 0.13, 0.05, t * X(Vector3(0, -0.02, 0)), 0.012, 14)
		b.box(INK, Vector3(0.08, 0.3, 0.1), turn * X(Vector3(0, 0.17, -0.16), Vector3(-10, 0, 0)), 0.02)  # the grip stands in the sand
		b.box(RED, Vector3(0.05, 0.08, 0.03), turn * X(Vector3(0, 0.22, -0.1), Vector3(-10, 0, 0)), 0.01))


static func _alarm_clock(n: Node3D) -> void:
	_part(n, "Clock", 15, func(b: KitMesh.Builder) -> void:
		var f: Transform3D = X(Vector3(0, 0.36, -0.08), Vector3(90, 0, 0))
		b.cyl(TEAL, 0.29, 0.2, f, 0.03, 22)
		b.cyl(WHITE, 0.245, 0.02, f * X(Vector3(0, 0.19, 0)), 0.004, 22)
		var t: Transform3D = X(Vector3(0, 0.36, 0.136))
		for i: int in 12:
			var a: float = TAU * i / 12.0
			var d := Vector2(sin(a), cos(a))
			_stroke(b, INK, t, d * 0.19, d * (0.205 if i % 3 > 0 else 0.215), 0.016 if i % 3 > 0 else 0.026)
		_stroke(b, INK, t, Vector2.ZERO, Vector2(-0.07, -0.1), 0.03)
		_stroke(b, INK, t, Vector2.ZERO, Vector2(0, 0.16), 0.022)
		for s: float in [-1.0, 1.0]:
			b.add(YELLOW, KitMesh.lathe(PackedVector3Array([_p(0.125, 0), _p(0.115, 0.05), _p(0.07, 0.1), _p(0, 0.12)]), 12), X(Vector3(0.17 * s, 0.63, 0.02), Vector3(0, 0, -30.0 * s)))
			b.rod(STEEL, Vector3(0.12 * s, 0.56, 0.02), Vector3(0.18 * s, 0.65, 0.02), 0.018, 5)
			b.rod(TEAL, Vector3(0.17 * s, 0.14, 0.02), Vector3(0.24 * s, 0.0, 0.02), 0.03, 6))
	_part(n.get_node("Clock") as Node3D, "Hammer", 151, func(b: KitMesh.Builder) -> void:
		b.rod(STEEL, Vector3.ZERO, Vector3(0, 0.16, 0), 0.014, 5)
		b.box(STEEL, Vector3(0.09, 0.05, 0.05), X(Vector3(0, 0.17, 0)), 0.012), Vector3(0, 0.62, 0.02))


## A row of teeth on an arch, for the lower jaw. The upper jaw is the same thing turned over.
static func _jaw(b: KitMesh.Builder, up: float) -> void:
	for i: int in 9:
		var a: float = deg_to_rad(-100.0 + 25.0 * i)
		var at := Vector3(sin(a) * 0.24, 0, cos(a) * 0.24 - 0.05)
		var r := Vector3(0, rad_to_deg(a), 0)
		b.box("paint:#c4474a", Vector3(0.125, 0.1, 0.12), X(at + Vector3(0, 0.05 * up, 0), r), 0.03)
		b.box("paint:#f4f0e4", Vector3(0.093, 0.13, 0.07), X(at * 1.06 + Vector3(0, 0.14 * up, 0), r), 0.022)
	b.box("paint:#a8383c", Vector3(0.38, 0.06, 0.32), X(Vector3(0, 0.03 * up, -0.06)), 0.02)


static func _teeth(root: Node3D) -> void:
	var n := Node3D.new()  # all of it walks
	n.name = "Toy"
	root.add_child(n)
	_part(n, "Jaw", 16, func(b: KitMesh.Builder) -> void: _jaw(b, 1.0), Vector3(0, 0.13, 0))
	_part(n, "Top", 161, func(b: KitMesh.Builder) -> void:
		b.add("paint:#c4474a", KitMesh.lathe(PackedVector3Array([_p(0.3, 0), _p(0.28, 0.06), _p(0.16, 0.11), _p(0, 0.12)]), 14), X(Vector3(0, 0.2, 0.17)))
		var t: Transform3D = X(Vector3(0, 0.2, 0.22))
		_jaw_at(b, t), Vector3(0, 0.17, -0.22)).rotation.x = -0.2
	for s: float in [-1.0, 1.0]:
		_part(n, "FootL" if s < 0.0 else "FootR", 162, func(b: KitMesh.Builder) -> void:
			b.box(YELLOW, Vector3(0.18, 0.06, 0.32), X(Vector3(0, 0.03, 0.05)), 0.025)
			b.rod(YELLOW, Vector3(0, 0.04, -0.04), Vector3(0, 0.16, -0.04), 0.035, 6), Vector3(0.13 * s, 0, 0.0))
	_part(n, "Key", 163, func(b: KitMesh.Builder) -> void:
		b.rod(STEEL, Vector3.ZERO, Vector3(0.12, 0, 0), 0.02, 6)
		for z: float in [-0.065, 0.065]:
			b.cyl(STEEL, 0.06, 0.024, X(Vector3(0.13, z, 0), Vector3(90, 0, 0)), 0.006, 10), Vector3(0.25, 0.2, -0.08))


static func _jaw_at(b: KitMesh.Builder, t: Transform3D) -> void:
	for i: int in 9:
		var a: float = deg_to_rad(-100.0 + 25.0 * i)
		var at := Vector3(sin(a) * 0.255, -0.05, cos(a) * 0.255 - 0.05)
		b.box("paint:#f4f0e4", Vector3(0.095, 0.13, 0.07), t * X(at, Vector3(0, rad_to_deg(a), 0)), 0.022)


## The roll stands on its edge at the left end; the strip behind it grows as it goes.
static func _tape_roll(n: Node3D) -> void:
	_part(n, "Roll", 17, func(b: KitMesh.Builder) -> void:
		var t: Transform3D = X(Vector3(0, 0, -0.1), Vector3(90, 0, 0))
		b.add(PAPER, KitMesh.lathe(PackedVector3Array([_p(0.12, 0), _p(0.25, 0), _p(0.25, 0.2), _p(0.12, 0.2), _p(0.12, 0)]), 20), t)
		b.add(WOOD, KitMesh.lathe(PackedVector3Array([_p(0.125, 0.202), _p(0.1, 0.202), _p(0.1, -0.002), _p(0.125, -0.002)]), 14), t)
		for i: int in 8:  # slanting red bars, like the tape's
			var r: Transform3D = X(Vector3.ZERO, Vector3(0, 0, 45.0 * i))
			b.box(RED, Vector3(0.11, 0.012, 0.21), r * X(Vector3(0, 0.244, 0), Vector3(0, 28, 0)), 0.0), Vector3(-0.5, 0.25, 0))
	var strip: MeshInstance3D = _part(n, "Strip", 171, func(b: KitMesh.Builder) -> void:
		b.box(PAPER, Vector3(1.5, 0.014, 0.2), X(Vector3(0.75, 0.012, 0)), 0.0)
		for i: int in 8:
			b.box(RED, Vector3(0.09, 0.016, 0.2), X(Vector3(0.1 + 0.187 * i, 0.013, 0)), 0.0), Vector3(-0.9, 0, 0))
	strip.scale.x = 0.27


static func _swivel_chair(n: Node3D) -> void:
	_part(n, "", 18, func(b: KitMesh.Builder) -> void:
		for i: int in 5:
			var a: float = TAU * i / 5.0
			var e := Vector3(sin(a) * 0.32, 0.09, cos(a) * 0.32)
			b.rod(INK, Vector3(0, 0.15, 0), e, 0.028, 6)
			b.cyl(INK, 0.045, 0.05, X(e + Vector3(0, -0.045, -0.025), Vector3(90, 0, 0)), 0.01, 8)
		b.rod(STEEL, Vector3(0, 0.13, 0), Vector3(0, 0.45, 0), 0.035, 8))
	_part(n, "Seat", 181, func(b: KitMesh.Builder) -> void:
		b.box(TEAL, Vector3(0.52, 0.1, 0.5), X(Vector3(0, 0.05, 0)), 0.04)
		b.box(TEAL, Vector3(0.48, 0.46, 0.09), X(Vector3(0, 0.46, -0.25), Vector3(-8, 0, 0)), 0.04)
		b.box("paint:#d9c7a0", Vector3(0.16, 0.09, 0.1), X(Vector3(0.12, 0.52, -0.25), Vector3(-8, 0, 12)), 0.006)  # taped where it tore
		b.box(INK, Vector3(0.07, 0.3, 0.04), X(Vector3(0, 0.16, -0.27)), 0.01)
		for s: float in [-1.0, 1.0]:
			b.rod(INK, Vector3(0.27 * s, 0.05, 0.05), Vector3(0.29 * s, 0.25, 0.05), 0.02, 5)
			b.box(WOOD, Vector3(0.08, 0.035, 0.32), X(Vector3(0.29 * s, 0.26, 0.02)), 0.012)
		for i: int in 5:
			b.box(PAPER, Vector3(0.05, 0.004, 0.01), X(Vector3(0.29, 0.279, 0.12 - 0.04 * i)), 0.0), Vector3(0, 0.44, 0))


## Every card its own node, "C<storey>_<i>", all with one mesh.
static func _card_house(root: Node3D) -> void:
	var n := Node3D.new()
	n.name = "House"
	n.rotation.y = 0.5  # so the backs of the cards show
	root.add_child(n)
	_part(n, "", 19, func(b: KitMesh.Builder) -> void:
		b.box(WOOD, Vector3(1.05, 0.08, 0.44), X(Vector3(0, 0.12, 0)), 0.012)
		for x: float in [-0.4, 0.4]:
			b.box(WOOD, Vector3(0.09, 0.1, 0.4), X(Vector3(x, 0.05, 0)), 0.012))
	var card: MeshInstance3D = _mesh(19, func(b: KitMesh.Builder) -> void:
		b.box(PAPER, Vector3(0.2, 0.3, 0.008), X(Vector3.ZERO), 0.0)
		for z: float in [-1.0, 1.0]:
			b.box(RED if z > 0.0 else "paint:#2c5a8c", Vector3(0.15, 0.25, 0.003), X(Vector3(0, 0, 0.005 * z)), 0.0)
			b.box(PAPER, Vector3(0.07, 0.07, 0.003), X(Vector3(0, 0, 0.007 * z), Vector3(0, 0, 45)), 0.0))
	for storey: int in 3:
		var pairs: int = 3 - storey
		var y: float = 0.16 + 0.285 * storey
		for i: int in pairs:
			var x: float = (i - (pairs - 1) * 0.5) * 0.24
			for s: float in [-1.0, 1.0]:
				_card(n, card, "C%d_%d%s" % [storey, i, "a" if s < 0.0 else "b"], X(Vector3(x + 0.05 * s, y + 0.14, 0), Vector3(0, 90, 0)), 19.0 * s)
			if i < pairs - 1:
				_card(n, card, "C%d_%df" % [storey, i], X(Vector3(x + 0.12, y + 0.283, 0), Vector3(0, 90, 0)) * X(Vector3.ZERO, Vector3(90, 0, 0)), 0.0)
	card.free()


static func _card(n: Node3D, like: MeshInstance3D, card_name: String, t: Transform3D, lean: float) -> void:
	var c: MeshInstance3D = like.duplicate() as MeshInstance3D
	c.name = card_name
	c.transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(lean)) * t.basis, t.origin)
	n.add_child(c)


# --- The quiet ones ------------------------------------------------------------------------------------

static func _shades(b: KitMesh.Builder, t: Transform3D, lens: String, frame: String) -> void:
	for s: float in [-1.0, 1.0]:
		b.box(frame, Vector3(0.36, 0.25, 0.04), t * X(Vector3(0.2 * s, 0, 0)), 0.05)
		b.box(lens, Vector3(0.3, 0.19, 0.03), t * X(Vector3(0.2 * s, 0, 0.012)), 0.04)
		_stroke(b, WHITE, t * X(Vector3(0.2 * s, 0, 0.03)), Vector2(-0.09, 0.0), Vector2(-0.04, 0.05), 0.018)
		b.box(frame, Vector3(0.03, 0.05, 0.46), t * X(Vector3(0.37 * s, 0.05, -0.22), Vector3(-5, 0, 0)), 0.01)
	b.box(frame, Vector3(0.1, 0.04, 0.04), t * X(Vector3(0, 0.05, 0)), 0.01)


static func _sun_glasses(b: KitMesh.Builder) -> void:
	_stone(b, Vector3(0, 0.02, -0.2), 0.26, 15, 5)
	var t: Transform3D = X(Vector3(0, 0.17, 0.06), Vector3(-8, 0, 0))
	_shades(b, t, "paint:#26221f", RED)
	_shades(b, t * X(Vector3(0, 0.26, 0.0)), "paint:#c56a1c", TEAL)
	for x: float in [-0.2, 0.0, 0.2]:
		b.box(PAPER, Vector3(0.07, 0.12, 0.06), t * X(Vector3(x, 0.13, 0), Vector3(0, 0, 6)), 0.004)


## On a nail in a post: a ring as big as a plate, more keys than doors, one paper label.
static func _key_ring(b: KitMesh.Builder) -> void:
	b.box(WOOD, Vector3(0.13, 1.05, 0.1), X(Vector3(0, 0.5, -0.06), Vector3(0, 0, -2)), 0.012)
	b.rod(STEEL, Vector3(0.0, 0.93, -0.02), Vector3(0.0, 0.96, 0.12), 0.016, 5)
	var ring := PackedVector3Array()
	for i: int in 17:
		var a: float = TAU * i / 16.0
		ring.append(Vector3(sin(a) * 0.17, 0.77 + cos(a) * 0.17, 0.07))
	b.tube(STEEL, ring, 0.014, 6)
	for i2: int in 11:
		var out: float = -65.0 + 13.0 * i2  # fanned round the bottom of the ring
		var key: String = [STEEL, YELLOW, "paint:#a5642c"][i2 % 3]
		var long: float = 0.2 + 0.05 * (i2 * 2 % 3)
		var t: Transform3D = X(Vector3(0, 0.77, 0.085 + 0.012 * (i2 % 3)), Vector3(0, 0, out)) * X(Vector3(0, -0.19, 0))
		b.cyl(key, 0.045, 0.016, t * X(Vector3(0, 0, -0.008), Vector3(90, 0, 0)), 0.004, 10)
		b.box(key, Vector3(0.024, long, 0.016), t * X(Vector3(0, -long * 0.5, 0)), 0.003)
		for k: int in 2:
			b.box(key, Vector3(0.05, 0.022, 0.014), t * X(Vector3(0.03, -long + 0.012 + 0.045 * k, 0)), 0.0)
	b.rod(INK, Vector3(-0.17, 0.77, 0.08), Vector3(-0.3, 0.66, 0.1), 0.006, 4)
	var tag: Transform3D = X(Vector3(-0.33, 0.55, 0.11), Vector3(0, 0, -8))
	b.box(PAPER, Vector3(0.2, 0.26, 0.012), tag, 0.0)
	_stroke(b, RED, tag * X(Vector3(0, 0, 0.008)), Vector2(-0.055, -0.06), Vector2(0.055, 0.06), 0.028)
	_stroke(b, RED, tag * X(Vector3(0, 0, 0.008)), Vector2(-0.055, 0.06), Vector2(0.055, -0.06), 0.028)


static func _pet_rock(b: KitMesh.Builder) -> void:
	b.add(ROCK, OchreHinterProps._rock_prim(4), Transform3D(Basis(Vector3.UP, 0.4) * Basis.from_scale(Vector3(0.36, 0.72, 0.36)), Vector3(0.12, 0.12, 0)), 0.5, 0.0)
	b.add(RED, KitMesh.lathe(PackedVector3Array([_p(0.2, 0), _p(0.36, 0.0), _p(0.36, 0.075), _p(0.2, 0.075)]), 18), X(Vector3(0.12, 0.23, 0), Vector3(8, 0, 0)))
	b.cyl(YELLOW, 0.085, 0.02, X(Vector3(0.12, 0.15, 0.35), Vector3(80, 0, 0)), 0.006, 14)
	b.box(WOOD, Vector3(0.07, 0.56, 0.07), X(Vector3(-0.62, 0.25, -0.1), Vector3(0, 0, 6)), 0.01)
	b.tube(RED, PackedVector3Array([Vector3(-0.63, 0.44, -0.1), Vector3(-0.52, 0.14, -0.02), Vector3(-0.4, 0.05, 0.04), Vector3(-0.29, 0.2, 0.03)]), 0.018, 6, 0.12)
	b.add("paint:#3f79a8", KitMesh.lathe(PackedVector3Array([_p(0, 0), _p(0.17, 0), _p(0.14, 0.1), _p(0.11, 0.1), _p(0.1, 0.05), _p(0, 0.05)]), 16), X(Vector3(-0.22, 0, 0.46)))
	for i: int in 4:  # gravel for dinner
		_stone(b, Vector3(-0.22 + 0.05 * cos(i * 1.7), 0.07, 0.46 + 0.05 * sin(i * 1.7)), 0.045, i * 40.0, 3 + i % 3)


static func _good_sand(b: KitMesh.Builder) -> void:
	b.add("paint:#d9a350", KitMesh.lathe(PackedVector3Array([_p(0, 0), _p(0.23, 0), _p(0.26, 0.03), _p(0.26, 0.45), _p(0, 0.46)]), 20), X(Vector3.ZERO))
	b.add("paint:#cfdcd2", KitMesh.lathe(PackedVector3Array([_p(0.262, 0.45), _p(0.262, 0.5), _p(0.2, 0.56), _p(0.2, 0.6)]), 20), X(Vector3.ZERO))
	b.cyl(WOOD, 0.215, 0.1, X(Vector3(0, 0.58, 0)), 0.02, 16)
	# The label goes round the front: a sun over two waves.
	for i: int in 7:
		var a: float = -42.0 + 14.0 * i
		var t: Transform3D = X(Vector3.ZERO, Vector3(0, a, 0)) * X(Vector3(0, 0.2, 0.262))
		b.box(WHITE, Vector3(0.068, 0.25, 0.012), t, 0.0)
		b.box("paint:#3a8fb0", Vector3(0.068, 0.035, 0.016), t * X(Vector3(0, -0.04 + 0.014 * (i % 2), 0)), 0.0)
		b.box("paint:#2c5a8c", Vector3(0.068, 0.035, 0.016), t * X(Vector3(0, -0.09 - 0.014 * (i % 2), 0)), 0.0)
	b.cyl(YELLOW, 0.05, 0.012, X(Vector3(0, 0.265, 0.266), Vector3(90, 0, 0)), 0.002, 12)
	# A shell on the lid.
	for i2: int in 5:
		var r: float = -56.0 + 28.0 * i2
		b.box("paint:#eab7a0", Vector3(0.04, 0.15, 0.03), X(Vector3(0, 0.69, 0.04), Vector3(-20, 0, 0)) * X(Vector3.ZERO, Vector3(0, 0, r)) * X(Vector3(0, 0.075, 0)), 0.014)


static func _birthday_nut(b: KitMesh.Builder) -> void:
	b.cyl("paint:#b9b6aa", 0.44, 0.04, X(Vector3.ZERO), 0.012, 22)  # a tin plate
	for i3: int in 3:  # three slabs crossed make a crisp hexagon
		b.box(STEEL, Vector3(0.3, 0.2, 0.52), X(Vector3(0, 0.14, 0), Vector3(0, 12.0 + 60.0 * i3, 0)), 0.008)
	b.cyl("paint:#a3a5a1", 0.24, 0.02, X(Vector3(0, 0.23, 0)), 0.008, 18)
	b.cyl(INK, 0.13, 0.02, X(Vector3(0, 0.234, 0)), 0.002, 14)
	b.cyl(WHITE, 0.05, 0.42, X(Vector3(0, 0.1, 0)), 0.01, 10)
	for i: int in 4:
		b.cyl(RED, 0.053, 0.035, X(Vector3(0, 0.27 + 0.07 * i, 0), Vector3(12, 0, 8)), 0.004, 10)
	b.rod(INK, Vector3(0, 0.52, 0), Vector3(0.012, 0.58, 0), 0.01, 4)
	# The card stands beside it, open.
	for s: float in [-1.0, 1.0]:
		var t: Transform3D = X(Vector3(0.5, 0.17, 0.0), Vector3(0, -14.0 - 26.0 * s, 0)) * X(Vector3(0.13 * s, 0, 0))
		b.box(PAPER, Vector3(0.26, 0.34, 0.012), t, 0.0)
		for i2: int in 5:
			_stroke(b, [RED, TEAL, "paint:#2c5a8c", INK, YELLOW][i2], t * X(Vector3(0, 0, 0.008)), Vector2(-0.08 + 0.02 * (i2 % 3), 0.12 - 0.058 * i2), Vector2(0.05 + 0.02 * (i2 % 2), 0.13 - 0.058 * i2), 0.018)
