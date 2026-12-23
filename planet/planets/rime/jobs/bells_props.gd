extends RefCounted
## What stands at North Shaft's signal place (bells.gd): the banksman's shelter with its three bells and
## ropes, the chalk on its boards, the cage, the landing, and what comes up. All kit meshes, merged.

const More := preload("res://planet/planets/rime/rime_more_bases.gd")
const CHALK := preload("res://planet/planets/rime/jobs/bells_chalk.gdshader")

const WOOD := "wood:#6b4f36"
const WOOD2 := "wood:#4f3b2a"
const TAR := "paint:#1d2225"

## The shelter, in its own metres: z toward whoever rings. The two side walls stand turned inward.
const HALF := 1.42
const WING := 2.7
const WING_TURN := 0.52
const WALL_H := 3.05
const BELL_X: Array[float] = [-1.05, 0.0, 1.05]
const BELL_R: Array[float] = [0.45, 0.35, 0.27]
const AXLE_Y := 4.12
const AXLE_Z := 0.22
const ROPE_Z := 0.8
const SLATE_Y := 2.42
const SLATE := Vector2(2.72, 1.08)
const BOARD_Y := 1.78
const BOARD := Vector2(2.5, 2.2)
const DECK_Y := 1.42  # the landing, over the shaft's collar
const CAGE_H := 1.86

## What the bells' ropes and their chalk marks share: red, white, blue; large, middle, small.
const TINT: Array[Color] = [Color(0.93, 0.47, 0.34), Color(0.95, 0.94, 0.88), Color(0.5, 0.74, 0.96)]
const SALLY: PackedStringArray = ["paint:#d4553a", "paint:#f2ecdc", "paint:#4c92dc"]
const DOT: Array[float] = [1.0, 0.76, 0.54]
const WHITE := Color(0.93, 0.93, 0.88)

const CELLS: Dictionary = {"raise": 0, "lower": 1, "stop": 2, "men": 3, "load": 4, "slow": 5, "home": 6, "ring": 7,
	"dot": 8, "line": 9, "smear": 10, "bell": 11, "five": 12}

static var _chalk_mat: ShaderMaterial
static var _brass: Dictionary = {}


static func _kit(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, {"main": "#e8eef2", "accent": "navy"}, "repaired")


static func _done(b: KitMesh.Builder, name_: String) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b)
	mi.name = name_
	return mi


# --- The shelter -----------------------------------------------------------------------------------

static func wing(side: float) -> Transform3D:
	var bs := Basis(Vector3.UP, -side * WING_TURN)
	return Transform3D(bs, Vector3(side * HALF, 0, 0) + bs * Vector3(side * WING * 0.5, 0, 0))


## `ground`: the snow's height at the shelter's own (x, z), for what lies on it.
static func shelter(site: RimeHubSite, ground: Callable) -> MeshInstance3D:
	var b: KitMesh.Builder = _kit(12)
	var o := Vector3.ZERO
	_planks(b, Transform3D(), HALF * 2.0, 9)
	for side: float in [-1.0, 1.0]:
		var w: Transform3D = wing(side)
		_planks(b, w, WING, 9)
		_framed(b, w, Vector2(0, BOARD_Y), BOARD)
		# A post at the outer end, and a cap over the wall's top with snow on it.
		var out: float = side * (WING * 0.5 + 0.06)
		b.rod(WOOD2, w * Vector3(out, -0.4, 0), w * Vector3(out, WALL_H + 0.18, 0), 0.11, 7)
		TideProps.box(b, w.origin, w.basis, Vector3(0, WALL_H + 0.05, 0.1), Vector3(WING + 0.3, 0.1, 0.62), WOOD2, Vector3(9, 0, 0), 0.02)
		TideProps.box(b, w.origin, w.basis, Vector3(0, WALL_H + 0.15, 0.08), Vector3(WING + 0.22, 0.13, 0.54), "snow", Vector3(9, 0, 0), 0.06)
	_framed(b, Transform3D(), Vector2(0, SLATE_Y), SLATE)
	# The bell cote: two posts, a beam, struts, a small roof under snow.
	for side: float in [-1.0, 1.0]:
		var x: float = side * 1.86
		b.rod(WOOD2, Vector3(x, -0.4, AXLE_Z), Vector3(x, 4.7, AXLE_Z), 0.13, 8)
		b.rod(WOOD, Vector3(x, 3.75, AXLE_Z), Vector3(side * 1.3, 4.44, AXLE_Z), 0.07, 6)
		TideProps.box(b, o, Basis(), Vector3(x, 0.02, AXLE_Z), Vector3(0.46, 0.3, 0.46), "concrete", Vector3.ZERO, 0.05)
	TideProps.box(b, o, Basis(), Vector3(0, 4.52, AXLE_Z), Vector3(4.1, 0.24, 0.26), WOOD, Vector3.ZERO, 0.03)
	for x: float in BELL_X:
		for dx: float in [-1.0, 1.0]:
			TideProps.box(b, o, Basis(), Vector3(x + dx * 0.4, 4.26, AXLE_Z), Vector3(0.07, 0.36, 0.14), "dark_steel", Vector3.ZERO, 0.01)
	More._roof(site, b, o, Basis(), Vector3(0, 4.64, AXLE_Z), 4.5, 1.7, 0.62, "#4a4f55")
	# A trodden duckboard to stand on.
	for k: int in 7:
		var z: float = 1.0 + k * 0.24
		var left: float = ground.call(-1.2, z)
		var right: float = ground.call(1.2, z)
		var mid: float = maxf((left + right) * 0.5, float(ground.call(0.0, z)))
		TideProps.box(b, o, Basis(), Vector3(0, mid + 0.07, z), Vector3(2.5, 0.07, 0.19), WOOD if k % 2 else WOOD2, Vector3(0, (k % 3 - 1) * 1.2, rad_to_deg(atan2(right - left, 2.4))), 0.015)
	return _done(b, "Shelter")


static func _planks(b: KitMesh.Builder, w: Transform3D, wide: float, n: int) -> void:
	var one: float = wide / n
	for k: int in n:
		var up: float = WALL_H - 0.06 * ((k * 5) % 3)
		TideProps.box(b, w.origin, w.basis, Vector3(-wide * 0.5 + (k + 0.5) * one, up * 0.5 - 0.25, 0.012 * ((k * 7) % 3)), Vector3(one - 0.018, up + 0.5, 0.06), WOOD if (k * 3) % 4 else WOOD2, Vector3.ZERO, 0.012)
	for y: float in [0.5, 2.9]:
		TideProps.box(b, w.origin, w.basis, Vector3(0, y, -0.07), Vector3(wide, 0.14, 0.07), WOOD2, Vector3.ZERO, 0.015)


static func _framed(b: KitMesh.Builder, w: Transform3D, mid: Vector2, size: Vector2) -> void:
	TideProps.box(b, w.origin, w.basis, Vector3(mid.x, mid.y, 0.075), Vector3(size.x, size.y, 0.05), TAR, Vector3.ZERO, 0.01)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(b, w.origin, w.basis, Vector3(mid.x, mid.y + sd * size.y * 0.5, 0.09), Vector3(size.x + 0.1, 0.08, 0.09), WOOD2, Vector3.ZERO, 0.015)
		TideProps.box(b, w.origin, w.basis, Vector3(mid.x + sd * size.x * 0.5, mid.y, 0.09), Vector3(0.08, size.y, 0.09), WOOD2, Vector3.ZERO, 0.015)


# --- Bells and ropes -------------------------------------------------------------------------------

static func brass(bright: bool) -> StandardMaterial3D:
	if not _brass.has(bright):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.86, 0.6, 0.24) if bright else Color(0.68, 0.5, 0.25)
		m.metallic = 0.5 if bright else 0.25
		m.roughness = 0.3 if bright else 0.44
		m.metallic_specular = 0.6
		_brass[bright] = m
	return _brass[bright]


## A bell of mouth radius r hanging from its own zero (the axle). "Clapper" swings by itself.
static func bell(r: float, bright: bool, lever: bool) -> Node3D:
	var n := Node3D.new()
	var tall: float = r * 1.62
	var top: float = -0.1
	var p := PackedVector3Array()
	for q: Array in [[0.0, 1.42], [0.44, 1.32], [0.54, 0.9], [0.68, 0.42], [0.88, 0.05], [0.96, 0.0], [1.0, 0.04], [0.97, 0.14], [0.86, 0.3],
			[0.845, 0.36], [0.825, 0.38], [0.74, 0.56], [0.66, 0.84], [0.615, 1.12], [0.62, 1.15], [0.605, 1.19], [0.57, 1.36], [0.44, 1.52], [0.16, 1.6], [0.0, 1.62]]:
		p.append(Vector3(float(q[0]) * r, float(q[1]) * r - tall + top, 0.0))
	var shell := MeshInstance3D.new()
	shell.mesh = TideProps.kit_mesh(KitMesh.lathe(p, 26))
	shell.material_override = brass(bright)
	n.add_child(shell)
	var b: KitMesh.Builder = _kit(3)
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, 0.0, 0), Vector3(0.72, 0.2, 0.2), WOOD2, Vector3.ZERO, 0.03)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(b, Vector3.ZERO, Basis(), Vector3(sd * r * 0.26, -0.03, 0), Vector3(0.05, 0.3, 0.25), "dark_steel", Vector3.ZERO, 0.01)
	if lever:
		b.rod("dark_steel", Vector3(0, 0.02, 0), Vector3(0, 0.05, ROPE_Z - AXLE_Z + 0.04), 0.032, 6)
	n.add_child(_done(b, "Stock"))
	var tongue := Node3D.new()
	tongue.name = "Clapper"
	tongue.position.y = top - r * 0.25
	var t: KitMesh.Builder = _kit(4)
	t.rod("dark_steel", Vector3.ZERO, Vector3(0, -r * 1.3, 0), 0.02 + r * 0.03, 6)
	TideProps.pipe(t, Vector3.ZERO, Basis(), Vector3(0, -r * 1.24, 0), Vector3(0, -r * 1.48, 0), r * 0.13, "dark_steel", 9)
	tongue.add_child(_done(t, "Iron"))
	n.add_child(tongue)
	return n


## One rope with its woollen grip, hanging from the lever at the shelter's axle height.
static func rope(k: int) -> MeshInstance3D:
	var b: KitMesh.Builder = _kit(20 + k)
	b.state = "restored"  # clean wool: its colour is what tells the bells apart
	b.rod("paint:#a08a60", Vector3(0, 0.82, 0), Vector3(0, AXLE_Y + 0.12, 0), 0.02, 6)
	var y: float = 1.12
	for j: int in 7:
		var fat: float = [0.05, 0.074, 0.084, 0.084, 0.08, 0.066, 0.046][j]
		TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, y, 0), Vector3(0, y + 0.1, 0), fat, SALLY[k] if j != 3 else "paint:#3b3230", 9)
		y += 0.093
	TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, 0.78, 0), Vector3(0, 0.88, 0), 0.05, "paint:#a08a60", 8)
	return _done(b, "Rope%d" % k)


# --- Chalk -----------------------------------------------------------------------------------------

## Chalk drawings on one board: quads of the shared drawing sheet, remade when something is written.
class Chalk:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()

	func put(what: String, at: Vector2, size: Vector2, c: Color, turn: float = 0.0) -> void:
		var cell: int = CELLS[what]
		var from := Vector2(cell % 4, cell / 4) * 0.25
		var span := Vector2(0.25, 0.25)
		if what == "line":
			from += Vector2(0.03, 0.105)
			span = Vector2(0.19, 0.04)
		var first: int = v.size()
		for q: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			var p: Vector2 = at + (q * size).rotated(turn)
			v.append(Vector3(p.x, p.y, 0))
			uv.append(from + Vector2(q.x + 0.5, 0.5 - q.y) * span)
			col.append(c)
		for i: int in [0, 2, 1, 0, 3, 2]:
			idx.append(first + i)

	func line(a: Vector2, b: Vector2, thick: float, c: Color) -> void:
		put("line", (a + b) * 0.5, Vector2(a.distance_to(b), thick), c, (b - a).angle())

	## One stroke's mark: the bell's colour and size.
	func stroke(bell_: int, at: Vector2, size: float, alpha: float = 1.0) -> void:
		put("dot", at, Vector2.ONE * size * DOT[bell_], Color(TINT[bell_], alpha))

	func on(mi: MeshInstance3D) -> void:
		var mesh := ArrayMesh.new()
		if not v.is_empty():
			var nrm := PackedVector3Array()
			nrm.resize(v.size())
			nrm.fill(Vector3.BACK)
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = nrm
			a[Mesh.ARRAY_TEX_UV] = uv
			a[Mesh.ARRAY_COLOR] = col
			a[Mesh.ARRAY_INDEX] = idx
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mi.mesh = mesh


static func board(at: Transform3D, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.material_override = chalk_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = at * Transform3D(Basis(), Vector3(0, y, 0.108))
	return mi


static func chalk_mat() -> ShaderMaterial:
	if _chalk_mat == null:
		var img := Image.new()
		img.load_svg_from_string(sheet(), 2.0)
		img.generate_mipmaps()
		_chalk_mat = ShaderMaterial.new()
		_chalk_mat.shader = CHALK
		_chalk_mat.set_shader_parameter("drawing", ImageTexture.create_from_image(img))
	return _chalk_mat


## The drawings, 128 to a side, four in a row, in the order of CELLS.
static func sheet() -> String:
	var cells: PackedStringArray = [
		# raise, lower: the cage with an arrow
		"<path d='M38 62H90V112H38Z M38 76H90 M64 50V14 M44 33L64 13L84 33'/>",
		"<path d='M38 16H90V66H38Z M38 30H90 M64 78V114 M44 95L64 115L84 95'/>",
		# stop: a raised hand
		"<path d='M36 42V84Q37 115 64 115Q84 115 91 94L108 62 M52 68V22 M68 66V17 M84 70V28 M91 94L84 70'/>",
		# men aboard: two in the cage
		"<path d='M14 16H114V114H14Z M33 114V92Q33 77 46 77Q59 77 59 92V114 M69 114V92Q69 77 82 77Q95 77 95 92V114 M33 50H59 M69 50H95'/><g fill='#fff' stroke-width='4'><path d='M37 48Q37 35 46 35Q55 35 55 48Z M73 48Q73 35 82 35Q91 35 91 48Z'/></g><path d='M39 54Q40 64 46 64Q52 64 53 54 M75 54Q76 64 82 64Q88 64 89 54' stroke-width='6'/>",
		# load: a heaped tub
		"<path d='M16 48H112L100 90H28Z M32 46L46 24L60 40L76 18L96 46'/><circle cx='44' cy='106' r='9'/><circle cx='84' cy='106' r='9'/>",
		# slow: a snail
		"<path d='M14 108H104Q116 107 108 98 M30 106Q12 102 18 70 M18 70L8 52 M20 70L28 52 M44 104Q32 84 40 62Q52 38 76 40Q104 46 104 74Q102 98 78 100Q56 98 56 78Q58 60 74 58Q88 60 88 74Q86 84 76 82'/>",
		# home: the end of the shift
		"<path d='M16 66L64 24L112 66 M30 58V112H98V58 M54 112V80H74V112 M84 38V22H94V46'/>",
		"<circle cx='64' cy='64' r='46' stroke-width='7'/>",
		"<circle cx='64' cy='64' r='54' fill='#fff' stroke='none'/>",
		"<path d='M8 64H120' stroke-width='14'/>",
		# where a sleeve rubbed over the chalk
		"<g stroke='none' fill='#fff'><ellipse cx='64' cy='66' rx='58' ry='24' opacity='0.16'/><ellipse cx='52' cy='60' rx='40' ry='15' opacity='0.16'/><ellipse cx='80' cy='72' rx='34' ry='13' opacity='0.18'/></g>",
		# the shaft bell
		"<path d='M64 12V24 M30 94Q42 78 42 56Q42 24 64 24Q86 24 86 56Q86 78 98 94Z M54 104Q64 116 74 104'/>",
		# five loads
		"<path d='M28 22V106 M51 24V104 M74 21V107 M97 23V105 M10 92L118 38'/>"]
	var out: String = "<svg xmlns='http://www.w3.org/2000/svg' width='512' height='512' viewBox='0 0 512 512'><g fill='none' stroke='#fff' stroke-width='8.5' stroke-linecap='round' stroke-linejoin='round'>"
	for k: int in cells.size():
		out += "<g transform='translate(%d %d)'>%s</g>" % [k % 4 * 128, k / 4 * 128, cells[k]]
	return out + "</g></svg>"


# --- The shaft -------------------------------------------------------------------------------------

## The working cage: its zero is the floor. The rope goes up with it, marked every fathom or so.
static func cage() -> MeshInstance3D:
	var b: KitMesh.Builder = _kit(31)
	var w: float = 0.72
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, -0.05, 0), Vector3(w * 2.0, 0.1, w * 2.0), WOOD2, Vector3.ZERO, 0.015)
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, CAGE_H, 0), Vector3(w * 2.0 + 0.08, 0.08, w * 2.0 + 0.08), "steel", Vector3.ZERO, 0.015)
	for c: int in 4:
		var x: float = (c % 2 - 0.5) * 2.0 * w
		var z: float = (c / 2 - 0.5) * 2.0 * w
		TideProps.box(b, Vector3.ZERO, Basis(), Vector3(x, CAGE_H * 0.5, z), Vector3(0.09, CAGE_H + 0.1, 0.09), "paint:#c9772e", Vector3.ZERO, 0.012)
	for side: float in [-1.0, 1.0]:
		for y: float in [0.45, 0.95]:
			b.rod("steel", Vector3(side * w, y, -w), Vector3(side * w, y, w), 0.022, 5)
		b.rod("dark_steel", Vector3(side * w, CAGE_H, 0), Vector3(0, CAGE_H + 0.62, 0), 0.03, 5)
	b.rod("dark_steel", Vector3(0, CAGE_H + 0.6, 0), Vector3(0, 15.0 - DECK_Y, 0), 0.028, 5)
	for k: int in 8:
		TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, CAGE_H + 1.3 + k * 1.25, 0), Vector3(0, CAGE_H + 1.62 + k * 1.25, 0), 0.055, "paint:#e2dccb", 7)
	return _done(b, "Cage")


## Spokes and a painted rim over the headframe's own wheel, so that its turning shows.
static func wheel() -> MeshInstance3D:
	var b: KitMesh.Builder = _kit(32)
	for face: float in [-1.0, 1.0]:
		var z: float = face * 0.17
		for k: int in 6:
			var a: float = TAU * k / 6.0
			TideProps.box(b, Vector3.ZERO, Basis(Vector3.BACK, a), Vector3(0.62, 0, z), Vector3(0.95, 0.13, 0.06), "paint:#e2dccb", Vector3.ZERO, 0.01)
		for k: int in 18:
			var a: float = TAU * k / 18.0
			TideProps.box(b, Vector3.ZERO, Basis(Vector3.BACK, a), Vector3(1.14, 0, z * 0.72), Vector3(0.15, 0.41, 0.05), "steel" if k else "paint:#a8412f", Vector3.ZERO, 0.01)
		TideProps.pipe(b, Vector3.ZERO, Basis(), Vector3(0, 0, z - 0.05), Vector3(0, 0, z + 0.05), 0.24, "dark_steel", 12)
	return _done(b, "Wheel")


## From the collar's rim down to the snow; zero under the cage door on the ground, z out over the snow.
static func landing() -> MeshInstance3D:
	var b: KitMesh.Builder = _kit(33)
	var a := Vector3(0, DECK_Y - 0.05, 0.0)
	var c := Vector3(0, 0.04, 2.75)
	var run: Vector3 = c - a
	var tilt := Basis(Vector3.RIGHT, atan2(-run.y, run.z))
	var o: Vector3 = (a + c) * 0.5
	for x: float in [-0.7, 0.7]:
		TideProps.box(b, o, tilt, Vector3(x, -0.05, 0), Vector3(0.16, 0.18, run.length() + 0.1), WOOD2, Vector3.ZERO, 0.02)
		TideProps.box(b, o, tilt, Vector3(x * 0.64, 0.1, 0), Vector3(0.07, 0.07, run.length()), "steel", Vector3.ZERO, 0.01)
		b.rod(WOOD2, Vector3(x, -0.3, 0.12), Vector3(x, DECK_Y - 0.15, 0.12), 0.09, 6)
		b.rod(WOOD2, Vector3(x, -0.3, 1.3), Vector3(x, 0.72, 1.3), 0.08, 6)
	b.rod(WOOD, Vector3(-0.7, 0.2, 0.14), Vector3(0.7, 1.1, 0.14), 0.06, 5)
	for k: int in 11:
		TideProps.box(b, o, tilt, Vector3(0, 0.04, (k - 5) * run.length() / 11.0), Vector3(1.66, 0.06, run.length() / 11.0 - 0.03), WOOD if (k * 5) % 3 else WOOD2, Vector3.ZERO, 0.012)
	return _done(b, "Landing")


# --- What comes up ---------------------------------------------------------------------------------

## Round k's load, standing on its zero.
static func load_of(k: int, site: RimeHubSite) -> Node3D:
	match k:
		0: return _tub(site)
		1: return _crate()
		2: return _bench()
	var n := Node3D.new()
	var b: Node3D = bell(0.56, true, false)
	b.position.y = 1.16
	n.add_child(b)
	return n


static func _tub(site: RimeHubSite) -> Node3D:
	var n := Node3D.new()
	var b: KitMesh.Builder = _kit(41)
	More._tub(site, b, Vector3.ZERO, Basis(Vector3.UP, 0.0).scaled(Vector3(0.82, 0.86, 0.7)), 1, false)
	n.add_child(_done(b, "Tub"))
	var ice := PropBatch.Batch.new()
	var one: Mesh = More._unit(site, "box")
	for q: Array in [[-0.2, 1.08, -0.26, 0.44, 0.3], [0.2, 1.1, -0.2, 0.36, 1.0], [-0.14, 1.12, 0.24, 0.42, 0.7], [0.22, 1.05, 0.28, 0.4, 0.2], [0.02, 1.38, 0.0, 0.36, 0.5]]:
		ice.add(one, Transform3D(Basis.from_euler(Vector3(float(q[4]) * 0.3, float(q[4]) * 2.0, 0.15)) * Basis.from_scale(Vector3(1, 0.8, 0.9) * float(q[3])), Vector3(q[0], q[1], q[2])), clear_ice())
	ice.flush(n)
	return n


static var _clear: StandardMaterial3D


## Clear ice right out of the deep: no snow on it, the sky in it.
static func clear_ice() -> StandardMaterial3D:
	if _clear == null:
		_clear = StandardMaterial3D.new()
		_clear.albedo_color = Color(0.2, 0.42, 0.53)
		_clear.roughness = 0.12
		_clear.metallic_specular = 0.8
		_clear.rim_enabled = true
		_clear.rim = 0.25
		_clear.rim_tint = 0.3
	return _clear


static func _crate() -> Node3D:
	var b: KitMesh.Builder = _kit(42)
	var o := Vector3.ZERO
	for k: int in 4:
		var bs := Basis(Vector3.UP, PI * 0.5 * k)
		for y: float in [0.16, 0.38, 0.6]:
			TideProps.box(b, o, bs, Vector3(0, y, 0.46), Vector3(0.98, 0.19, 0.05), "wood:#a07c4e" if y != 0.38 else "wood:#8c6a42", Vector3.ZERO, 0.012)
		TideProps.box(b, o, bs, Vector3(0.45, 0.37, 0.45), Vector3(0.09, 0.74, 0.09), WOOD2, Vector3.ZERO, 0.012)
	TideProps.box(b, o, Basis(), Vector3(0, 0.08, 0), Vector3(0.9, 0.06, 0.9), WOOD2, Vector3.ZERO, 0.01)
	TideProps.add_mesh(b, "dirt", _straw(), Transform3D(Basis.from_scale(Vector3(0.42, 0.12, 0.42)), Vector3(0, 0.6, 0)))
	for q: Vector3 in [Vector3(-0.22, 0.6, -0.2), Vector3(0.22, 0.58, -0.16), Vector3(0.0, 0.6, 0.22)]:
		_lantern(b, q)
	var n := Node3D.new()
	n.add_child(_done(b, "Crate"))
	return n


static func _straw() -> Mesh:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 10
	m.rings = 5
	return m


static func _lantern(b: KitMesh.Builder, p: Vector3) -> void:
	TideProps.pipe(b, p, Basis(), Vector3(0, 0, 0), Vector3(0, 0.06, 0), 0.12, "dark_steel", 10)
	TideProps.pipe(b, p, Basis(), Vector3(0, 0.06, 0), Vector3(0, 0.27, 0), 0.085, "trim:warm", 10)
	for k: int in 4:
		var a: float = TAU * k / 4.0
		b.rod("dark_steel", p + Vector3(cos(a) * 0.1, 0.04, sin(a) * 0.1), p + Vector3(cos(a) * 0.1, 0.29, sin(a) * 0.1), 0.01, 4)
	TideProps.pipe(b, p, Basis(), Vector3(0, 0.27, 0), Vector3(0, 0.34, 0), 0.12, "paint:#3d5a43", 10)
	TideProps.pipe(b, p, Basis(), Vector3(0, 0.34, 0), Vector3(0, 0.4, 0), 0.05, "paint:#3d5a43", 8)


## A mine lamp on a hook: its zero is where it hangs.
static func lamp() -> MeshInstance3D:
	var b: KitMesh.Builder = _kit(43)
	b.rod("dark_steel", Vector3.ZERO, Vector3(0, -0.24, 0), 0.014, 5)
	_lantern(b, Vector3(0, -0.62, 0))
	return _done(b, "Lamp")


## The crew's bench: two worn planks and a back rail; its zero stands on the snow, z is where one looks.
static func _bench() -> Node3D:
	var b: KitMesh.Builder = _kit(44)
	var o := Vector3.ZERO
	for z: float in [-0.12, 0.12]:
		TideProps.box(b, o, Basis(), Vector3(0, 0.5, z), Vector3(1.34, 0.07, 0.21), "wood:#8c6a42" if z > 0.0 else WOOD, Vector3.ZERO, 0.02)
	for y: float in [0.82, 1.02]:
		TideProps.box(b, o, Basis(), Vector3(0, y, -0.29), Vector3(1.34, 0.14, 0.05), "wood:#8c6a42" if y < 1.0 else WOOD, Vector3(-8, 0, 0), 0.02)
	for x: float in [-0.52, 0.52]:
		TideProps.box(b, o, Basis(), Vector3(x, 0.24, 0.14), Vector3(0.1, 0.48, 0.1), WOOD2, Vector3.ZERO, 0.015)
		TideProps.box(b, o, Basis(), Vector3(x, 0.54, -0.24), Vector3(0.1, 1.1, 0.1), WOOD2, Vector3(-6, 0, 0), 0.015)
		TideProps.box(b, o, Basis(), Vector3(x, 0.42, -0.04), Vector3(0.08, 0.08, 0.46), WOOD2, Vector3.ZERO, 0.012)
	var n := Node3D.new()
	n.add_child(_done(b, "Bench"))
	return n


# --- The bells' own note ---------------------------------------------------------------------------

const RATE := 11025
## The note of a cast bell, as [ratio, loudness, decay per second]; pitch 1 is the middle bell (C4).
const PARTIALS: Array = [[0.5, 0.62, 0.62], [1.0, 1.0, 0.95], [1.002, 0.35, 0.9], [1.25, 0.26, 1.7], [1.5, 0.16, 2.0], [2.0, 0.42, 2.3], [2.98, 0.13, 4.2], [4.1, 0.07, 7.0], [5.4, 0.035, 11.0]]
const NOTE_HZ := 261.63
const NOTE_S := 5.0


## Adds a stretch of partial k to the samples (a few thousand a frame: nothing stutters).
static func partial(b: PackedFloat32Array, k: int, from: int, to: int) -> PackedFloat32Array:
	var p: Array = PARTIALS[k]
	var turn: float = TAU * NOTE_HZ * float(p[0]) / RATE
	var twice: float = 2.0 * cos(turn)
	var y1: float = sin(turn * (from - 1))
	var y2: float = sin(turn * (from - 2))
	var amp: float = float(p[1]) * exp(-float(p[2]) * from / RATE)
	var fall: float = exp(-float(p[2]) / RATE)
	if amp < 0.0004:
		return b
	for i: int in range(from, mini(to, b.size())):
		var y: float = twice * y1 - y2
		y2 = y1
		y1 = y
		b[i] += y * amp
		amp *= fall
	return b


## The samples as 16 bit sound, eased in and out so that it neither clicks nor stops short.
static func pcm(b: PackedFloat32Array, data: PackedByteArray, from: int, to: int) -> PackedByteArray:
	var n: int = b.size()
	for i: int in range(from, mini(to, n)):
		var g: float = minf(i / 40.0, 1.0) * minf((n - i) / (RATE * 1.2), 1.0)
		data.encode_s16(i * 2, int(clampf(b[i] * g * 0.26, -1.0, 1.0) * 32000.0))
	return data


static func wav(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
