extends RefCounted
## The models of Rime's twenty finds (data/planets/rime/finds.json "kind"; the crew turns them up,
## story/crew_finds.gd): what the day shift and the night shift of one hut left for each other. Drawn
## bigger than life, like story/treasure_props.gd, so they read from the play camera; the ground is y = 0
## and the front looks to +z. One mesh a model (find_sculpt.gd), made once and shared. No words on them:
## the notes say what is written, in the player's language. A sun is the day shift, a moon the night shift.

const Sculpt := preload("res://planet/planets/rime/find_sculpt.gd")
const WOOL := Sculpt.WOOL
const PAINT := Sculpt.PAINT
const METAL := Sculpt.METAL
const ICE := Sculpt.ICE
const GLOW := Sculpt.GLOW

const CREAM := Color(0.87, 0.83, 0.75)
const PAPER := Color(0.93, 0.91, 0.85)
const INK := Color(0.17, 0.18, 0.2)
const DAY := Color(0.88, 0.54, 0.17)     # the day shift's sun
const NIGHT := Color(0.13, 0.2, 0.38)    # the night shift's sky
const RED := Color(0.6, 0.17, 0.13)
const STEEL := Color(0.66, 0.69, 0.71)
const BRASS := Color(0.78, 0.59, 0.27)
const PINE := Color(0.62, 0.44, 0.27)
const DARK_WOOD := Color(0.36, 0.23, 0.14)
const LEAF := Color(0.27, 0.42, 0.25)
const SNOW := Color(0.94, 0.97, 1.0)

const KINDS: Array[String] = ["iced_spoon", "nailed_boot", "complaint_form", "locked_kettle", "short_chair",
	"muffled_bell", "line_tape", "warm_trophy", "soup_tin", "slate_game", "hat_cactus", "rime_globe",
	"shared_mug", "hot_bottle", "ukulele", "ringed_calendar", "party_hats", "sawn_cake", "brass_sun", "star_present"]

static var _meshes: Dictionary = {}
static var _jobs: Dictionary = {}  # kind -> [task, [its mesh]], while another thread makes it


static func build(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Find_" + kind
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = mesh(kind)
	root.add_child(body)
	return root


## The model's real height (m).
static func height(kind: String) -> float:
	return mesh(kind).get_aabb().end.y


static func mesh(kind: String) -> ArrayMesh:
	if not _meshes.has(kind):
		if _jobs.has(kind):
			_take(kind)
		else:
			_meshes[kind] = _make(kind)
	return _meshes[kind]


## Making a model takes 5 to 50 ms, a hitch in play. Ask for it some seconds ahead, again and again until
## it says true: it is made on another thread, and build() then costs nothing.
static func prepare(kind: String) -> bool:
	if _meshes.has(kind):
		return true
	if not _jobs.has(kind):
		for k: int in [WOOL, PAINT, METAL, ICE, GLOW]:
			Sculpt.stuff(k)  # the shared materials are made here, not over there
		var out: Array = []
		_jobs[kind] = [WorkerThreadPool.add_task(func() -> void: out.append(_make(kind)), false, "Rime find"), out]
	elif WorkerThreadPool.is_task_completed(_jobs[kind][0]):
		_take(kind)
	return _meshes.has(kind)


static func _take(kind: String) -> void:
	WorkerThreadPool.wait_for_task_completion(_jobs[kind][0])
	_meshes[kind] = _jobs[kind][1][0]
	_jobs.erase(kind)


static func _make(kind: String) -> ArrayMesh:
	var s := Sculpt.new()
	match kind:
		"iced_spoon": _iced_spoon(s)
		"nailed_boot": _nailed_boot(s)
		"complaint_form": _complaint_form(s)
		"locked_kettle": _locked_kettle(s)
		"short_chair": _short_chair(s)
		"muffled_bell": _muffled_bell(s)
		"line_tape": _line_tape(s)
		"warm_trophy": _warm_trophy(s)
		"soup_tin": _soup_tin(s)
		"slate_game": _slate_game(s)
		"hat_cactus": _hat_cactus(s)
		"rime_globe": _snow_globe(s)
		"shared_mug": _shared_mug(s)
		"hot_bottle": _hot_bottle(s)
		"ukulele": _ukulele(s)
		"ringed_calendar": _ringed_calendar(s)
		"party_hats": _party_hats(s)
		"sawn_cake": _sawn_cake(s)
		"brass_sun": _brass_sun(s)
		"star_present": _star_present(s)
		_: s.box(WOOL, CREAM, Vector3(0.24, 0.24, 0.24), _at(0, 0.12, 0))
	return s.mesh()


static func _at(x: float, y: float, z: float, deg := Vector3.ZERO, size := Vector3.ONE) -> Transform3D:
	return Sculpt.put(Vector3(x, y, z), deg, size)


static func _p(pts: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Array in pts:
		out.append(Vector2(p[0], p[1]))
	return out


## Knitting in stripes: these colours by height, one every `tall` metres.
static func _stripes(cols: Array[Color], tall: float) -> Callable:
	return func(p: Vector3) -> Color: return cols[posmod(floori(p.y / tall), cols.size())]


## A sun as a picture: a disc and its rays.
static func _sun_picture(r: float, at: Vector2) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = [Sculpt.oval(r * 1.1, r * 1.1, 2.0, 24, at)]
	for k: int in 8:
		var d: Vector2 = Vector2.from_angle(TAU * k / 8.0 + 0.2)
		var w: Vector2 = d.orthogonal() * r * 0.17
		out.append(PackedVector2Array([at + d * r * 0.7 - w, at + d * r * 0.7 + w, at + d * r * 1.12]))
	return out


# --- The joke war ----------------------------------------------------------------------------------

## A big spoon stuck handle down in a block of clear ice.
static func _iced_spoon(s: Sculpt) -> void:
	var lean := _at(0.0, 0.1, 0.0, Vector3(-5, 0, 11))
	var steel := Color(0.72, 0.74, 0.76)
	s.bent(METAL, steel, Sculpt.path([Vector3(0, -0.06, 0), Vector3(0, 0.05, 0.012), Vector3(0, 0.16, 0.004), Vector3(0, 0.24, 0)]), 0.012, lean * _at(0, 0, 0, Vector3.ZERO, Vector3(1.5, 1, 0.8)))
	# The bowl: a dish stood on edge, longer than it is wide.
	s.turned(METAL, steel,
		_p([[0, 0], [0.03, 0.002], [0.052, 0.012], [0.066, 0.03], [0.062, 0.032], [0.048, 0.017], [0.028, 0.008], [0, 0.006]]),
		lean * _at(0, 0.32, -0.018, Vector3(90, 0, 0), Vector3(0.92, 1, 1.4)), 32)
	s.box(ICE, Color(0.3, 0.62, 0.86, 0.6), Vector3(0.27, 0.22, 0.24), _at(0, 0.11, 0, Vector3(0, 8, 0)), 0.018)
	for k: int in 9:  # air caught in the ice
		var a: float = k * 2.4
		s.ball(WOOL, SNOW, 0.004 + (k % 3) * 0.002, _at(sin(a) * 0.075, 0.03 + k * 0.018, cos(a) * 0.07), 8)
	for k: float in [-1.0, 1.0]:  # its edges, where ice goes white
		for q: float in [-1.0, 1.0]:
			s.box(WOOL, Color(0.8, 0.92, 1.0), Vector3(0.008, 0.19, 0.008), _at(0, 0.11, 0, Vector3(0, 8, 0)) * _at(k * 0.127, 0, q * 0.112), 0.003)


## A left boot, nailed to a board. The label has an arrow: that way is left.
static func _nailed_boot(s: Sculpt) -> void:
	s.box(WOOL, PINE, Vector3(0.52, 0.04, 0.3), _at(0, 0.02, 0), 0.006)
	for x: float in [-0.21, 0.21]:
		s.box(WOOL, PINE.darkened(0.25), Vector3(0.04, 0.006, 0.3), _at(x, 0.042, 0), 0.002)
	var hide := Color(0.4, 0.22, 0.12)
	# The foot goes to -x, so from the front it points the way the arrow says.
	var sole := Sculpt.oval(0.31, 0.125, 2.6, 28)
	s.cut(PAINT, INK, sole, 0.035, _at(-0.035, 0.0625, -0.03, Vector3(90, 0, 0)))
	s.box(PAINT, INK, Vector3(0.1, 0.03, 0.11), _at(0.065, 0.058, -0.03), 0.01)
	var rings: Array = []
	for f: Array in [[0.115, 0.1, 0.09], [0.1, 0.125, 0.12], [0.06, 0.15, 0.13], [0.0, 0.15, 0.13], [-0.05, 0.115, 0.13], [-0.1, 0.092, 0.132], [-0.145, 0.08, 0.12], [-0.172, 0.06, 0.09], [-0.182, 0.035, 0.05]]:
		var row: Array[Vector3] = []
		for j: int in 18:
			var a: float = TAU * j / 18
			row.append(Vector3(f[0], 0.078 + f[1] * (0.5 + 0.5 * signf(sin(a)) * pow(absf(sin(a)), 0.8)), -0.03 + cos(a) * f[2] * 0.5))
		rings.append(row)
	s.skin(PAINT, hide, rings)
	s.turned(PAINT, hide, _p([[0.066, 0.0], [0.068, 0.08], [0.071, 0.185], [0.06, 0.188]]), _at(0.045, 0.15, -0.03, Vector3.ZERO, Vector3(1.05, 1, 0.98)))
	s.turned(WOOL, Color(0.76, 0.66, 0.52), _p([[0.066, 0.0], [0.086, 0.006], [0.09, 0.03], [0.084, 0.055], [0.062, 0.058], [0.056, 0.02], [0, 0.015]]), _at(0.045, 0.335, -0.03), 36, 0.025, 9)
	for k: int in 5:  # laces
		s.bent(WOOL, DAY, [Vector3(-0.028 - k * 0.001, 0.2 + k * 0.03, 0.002), Vector3(-0.036, 0.206 + k * 0.03, -0.03), Vector3(-0.028 - k * 0.001, 0.2 + k * 0.03, -0.062)] as Array[Vector3], 0.006, Transform3D.IDENTITY, 6)
	for n: Array in [[-0.12, 0.15, 4.0], [-0.065, 0.185, -7.0]]:  # two very big nails through the toe
		s.rod(METAL, STEEL, 0.009, 0.1, _at(n[0], n[1] - 0.02, -0.03, Vector3(0, 0, n[2])), 10)
		s.rod(METAL, STEEL, 0.026, 0.012, _at(n[0] - n[2] * 0.0014, n[1] + 0.075, -0.03, Vector3(0, 0, n[2])), 14)
	s.box(WOOL, PAPER, Vector3(0.24, 0.085, 0.008), _at(-0.02, 0.06, 0.156, Vector3(-14, 0, 0)), 0.002)
	s.cut(WOOL, INK, PackedVector2Array([Vector2(-0.085, 0), Vector2(-0.035, 0.03), Vector2(-0.035, 0.011), Vector2(0.075, 0.011), Vector2(0.075, -0.011), Vector2(-0.035, -0.011), Vector2(-0.035, -0.03)]), 0.004, _at(-0.02, 0.06, 0.162, Vector3(-14, 0, 0)))


## A clipboard propped up: a drawing of one boot, many lines, a big red stamp and a pencil.
static func _complaint_form(s: Sculpt) -> void:
	var b := _at(0, 0.235, 0.02, Vector3(-18, 0, 0))
	s.box(WOOL, DARK_WOOD, Vector3(0.33, 0.46, 0.016), b, 0.005)
	s.box(WOOL, DARK_WOOD.darkened(0.2), Vector3(0.05, 0.4, 0.014), _at(0, 0.19, -0.115, Vector3(16, 0, 0)), 0.003)
	s.box(WOOL, PAPER.darkened(0.1), Vector3(0.27, 0.37, 0.004), b * _at(0.008, -0.026, 0.01, Vector3(0, 0, -2.5)), 0.001)
	s.box(WOOL, PAPER, Vector3(0.27, 0.37, 0.004), b * _at(0, -0.022, 0.014), 0.001)
	s.box(METAL, STEEL, Vector3(0.15, 0.045, 0.022), b * _at(0, 0.188, 0.02), 0.006)
	s.rod(METAL, STEEL.darkened(0.15), 0.013, 0.17, b * _at(-0.085, 0.2, 0.034, Vector3(0, 0, -90)), 12)
	s.box(WOOL, INK, Vector3(0.17, 0.016, 0.003), b * _at(-0.03, 0.128, 0.017), 0.001)
	for k: int in 3:  # beside the drawing
		s.box(WOOL, INK.lightened(0.35), Vector3(0.1, 0.006, 0.003), b * _at(0.065, 0.092 - k * 0.024, 0.017), 0.001)
	for k: int in 5:  # below it: there is a lot to say about one boot
		s.box(WOOL, INK.lightened(0.35), Vector3(0.22 - (k % 3) * 0.02, 0.006, 0.003), b * _at(-(k % 3) * 0.01, -0.01 - k * 0.026, 0.017), 0.001)
	var boot := PackedVector2Array()
	for p: Vector2 in [Vector2(0.012, 0.035), Vector2(0.045, 0.035), Vector2(0.045, -0.03), Vector2(-0.045, -0.03), Vector2(-0.047, -0.012), Vector2(-0.03, 0.002), Vector2(0.006, 0.008)]:
		boot.append(p)
	s.cut(WOOL, Color(0.4, 0.22, 0.12), boot, 0.004, b * _at(-0.065, 0.07, 0.017))
	var stamp := b * _at(0.055, -0.12, 0.021, Vector3(0, 0, 16))  # refused: a ring with a cross in it
	s.bent(WOOL, RED, Sculpt.ring(0.056, 26), 0.007, stamp * _at(0, 0, 0, Vector3(90, 0, 0), Vector3(1, 0.4, 1)), 6, true)
	for r: float in [45.0, -45.0]:
		s.box(WOOL, RED, Vector3(0.085, 0.017, 0.004), stamp * _at(0, 0, 0, Vector3(0, 0, r)), 0.001)
	var pen := _at(0.2, 0.012, 0.13, Vector3(0, 28, 90))
	s.rod(PAINT, DAY, 0.012, 0.2, pen, 6)
	s.rod(WOOL, PINE.lightened(0.3), 0.012, 0.035, pen * _at(0, 0.2, 0), 6, 0.002)


## An enamel kettle in a chain with a padlock as big as a fist.
static func _locked_kettle(s: Sculpt) -> void:
	var blue := Color(0.2, 0.38, 0.47)
	s.turned(PAINT, func(p: Vector3) -> Color: return INK if p.y < 0.012 else blue,
		_p([[0, 0], [0.14, 0], [0.15, 0.01], [0.165, 0.04], [0.168, 0.075], [0.155, 0.125], [0.125, 0.17], [0.09, 0.192], [0.085, 0.196]]))
	s.turned(PAINT, blue.lightened(0.08), _p([[0.095, 0.19], [0.096, 0.2], [0.07, 0.214], [0.03, 0.222], [0, 0.224]]))
	s.ball(PAINT, INK, 0.021, _at(0, 0.24, 0))
	s.bent(PAINT, blue, Sculpt.path([Vector3(-0.13, 0.07, 0), Vector3(-0.2, 0.11, 0), Vector3(-0.235, 0.17, 0), Vector3(-0.28, 0.2, 0)]), 0.032, Transform3D.IDENTITY, 14, false, 0.017)
	s.bent(METAL, STEEL, Sculpt.path([Vector3(-0.115, 0.17, 0), Vector3(-0.125, 0.29, 0), Vector3(-0.06, 0.355, 0), Vector3(0.06, 0.355, 0), Vector3(0.125, 0.29, 0), Vector3(0.115, 0.17, 0)]), 0.008)
	s.bent(WOOL, DARK_WOOD, [Vector3(-0.065, 0.354, 0), Vector3(0, 0.366, 0), Vector3(0.065, 0.354, 0)] as Array[Vector3], 0.018)
	for k: int in 26:  # round the belly, each link turned to the last
		_link(s, _ring_at(0.178, k / 26.0, 0.095), k % 2 == 0)
	for k: int in 9:  # and up over the handle, so nobody lifts it
		var t: float = k / 8.0
		_link(s, Transform3D(Basis.from_euler(Vector3(0.45 - t * 0.35, 0, PI * 0.5)), Vector3(0.012, 0.12 + t * 0.245, 0.168 - t * t * 0.145 - t * 0.0)), k % 2 == 0)
	var brass := BRASS
	s.box(METAL, brass, Vector3(0.115, 0.1, 0.045), _at(0.012, 0.07, 0.212, Vector3(-6, 0, 0)), 0.014)
	s.bent(METAL, STEEL, Sculpt.path([Vector3(-0.034, 0.0, 0), Vector3(-0.034, 0.045, 0), Vector3(0, 0.076, 0), Vector3(0.034, 0.045, 0), Vector3(0.034, 0.0, 0)]), 0.0095, _at(0.012, 0.115, 0.208, Vector3(-6, 0, 0)))
	s.cut(WOOL, INK, Sculpt.oval(0.024, 0.024), 0.006, _at(0.012, 0.078, 0.235, Vector3(-6, 0, 0)))
	s.box(WOOL, INK, Vector3(0.009, 0.034, 0.006), _at(0.012, 0.062, 0.237, Vector3(-6, 0, 0)), 0.001)


static func _ring_at(r: float, turn: float, y: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, TAU * turn), Vector3(sin(TAU * turn) * r, y, cos(TAU * turn) * r))


## One chain link, long in x.
static func _link(s: Sculpt, xf: Transform3D, flat: bool) -> void:
	s.bent(METAL, STEEL.darkened(0.22), Sculpt.ring(0.016, 10), 0.0055, xf * _at(0, 0, 0, Vector3(90 if flat else 0, 0, 0), Vector3(1.75, 1, 1)), 5, true)


## A chair sawn level so often that it has hardly any legs left, and what came off them.
static func _short_chair(s: Sculpt) -> void:
	var lean := _at(0, 0.075, 0, Vector3(3, 0, -5))
	var red := Color(0.6, 0.24, 0.16)
	s.box(PAINT, red, Vector3(0.36, 0.035, 0.34), lean, 0.012)
	for x: float in [-0.15, 0.15]:
		s.bent(PAINT, red, [Vector3(x, 0.01, -0.145), Vector3(x, 0.2, -0.16), Vector3(x * 1.02, 0.44, -0.2)] as Array[Vector3], 0.018, lean, 12)
		s.ball(PAINT, red, 0.024, lean * _at(x * 1.02, 0.45, -0.202), 12)
	for k: int in 3:
		s.box(PAINT, red, Vector3(0.3, 0.05, 0.016), lean * _at(0, 0.17 + k * 0.1, -0.158 - k * 0.017, Vector3(-6, 0, 0)), 0.006)
	for leg: Array in [[-0.14, 0.13, 0.055], [0.14, 0.13, 0.034], [-0.14, -0.13, 0.05], [0.14, -0.13, 0.028]]:
		s.rod(PAINT, red, 0.022, leg[2], lean * _at(leg[0], -0.012 - leg[2], leg[1]), 14)
	var wood := PINE.lightened(0.25)
	var slices: Array = [[0.25, 0.03, 0.0], [0.31, 0.12, 40.0], [0.24, 0.2, 80.0], [0.13, 0.27, 10.0], [0.33, -0.05, 0.0]]
	for c: Array in slices:  # the slices: red outside, fresh wood where the saw went
		s.turned(PAINT, func(p: Vector3) -> Color: return red if Vector2(p.x, p.z).length() > 0.0225 else wood,
			_p([[0, 0], [0.022, 0], [0.024, 0.002], [0.024, 0.038], [0.022, 0.04], [0, 0.04]]), _at(c[0], 0, c[1], Vector3(0, c[2], 0)), 14)
	s.turned(PAINT, func(p: Vector3) -> Color: return red if Vector2(p.x, p.z).length() > 0.0225 else wood,
		_p([[0, 0], [0.022, 0], [0.024, 0.002], [0.024, 0.07], [0.022, 0.072], [0, 0.072]]), _at(0.17, 0.024, 0.2, Vector3(90, 60, 0)), 14)
	s.ball(WOOL, wood.lightened(0.15), 0.06, _at(0.21, 0.0, 0.12, Vector3.ZERO, Vector3(1.8, 0.2, 1.3)), 14)  # sawdust


## The wake-up bell in its frame, a striped sock pulled over the clapper.
static func _muffled_bell(s: Sculpt) -> void:
	s.box(WOOL, DARK_WOOD, Vector3(0.44, 0.04, 0.2), _at(0, 0.02, 0), 0.008)
	for x: float in [-0.19, 0.19]:
		s.box(WOOL, DARK_WOOD, Vector3(0.035, 0.48, 0.05), _at(x, 0.27, 0), 0.006)
	s.box(WOOL, DARK_WOOD, Vector3(0.46, 0.04, 0.06), _at(0, 0.52, 0), 0.008)
	s.bent(METAL, STEEL, Sculpt.ring(0.022, 14), 0.006, _at(0, 0.49, 0, Vector3(90, 0, 0)), 6, true)
	s.turned(METAL, BRASS, _p([[0.128, 0.255], [0.14, 0.25], [0.142, 0.258], [0.12, 0.29], [0.1, 0.33], [0.09, 0.38], [0.075, 0.425], [0.045, 0.45], [0.02, 0.456], [0.018, 0.475], [0, 0.476]]), Transform3D.IDENTITY, 36)
	s.turned(METAL, BRASS.darkened(0.45), _p([[0, 0.4], [0.07, 0.38], [0.092, 0.32], [0.128, 0.255]]), Transform3D.IDENTITY, 28)
	for y: float in [0.302, 0.4]:
		s.bent(METAL, BRASS.darkened(0.1), Sculpt.ring(0.114 if y < 0.35 else 0.085), 0.005, _at(0, y, 0), 6, true)
	# The sock hangs heel down, stuffed round.
	var line: Array[Vector3] = Sculpt.path([Vector3(0, 0.34, 0), Vector3(0, 0.27, 0), Vector3(0.004, 0.2, 0), Vector3(0, 0.145, 0), Vector3(-0.03, 0.105, 0), Vector3(-0.085, 0.095, 0), Vector3(-0.135, 0.1, 0)], 5)
	var rings: Array = []
	for i: int in line.size():
		var t: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var u := Vector3(t.y, -t.x, 0)
		var f: float = float(i) / (line.size() - 1)
		var r: float = 0.058 + 0.008 * sin(f * PI) - 0.042 * smoothstep(0.86, 1.0, f)
		var row: Array[Vector3] = []
		for j: int in 20:
			row.append(line[i] + (u * cos(TAU * j / 20) + Vector3.BACK * sin(TAU * j / 20)) * r)
		rings.append(row)
	for i: int in rings.size() - 1:
		var f: float = float(i) / (rings.size() - 1)
		var c: Color = DAY if f > 0.84 else (CREAM if (i / 2) % 2 == 1 else Color(0.3, 0.42, 0.58))
		s.skin(WOOL, c, [rings[i], rings[i + 1]])


## A big roll of striped tape on its edge, its end running off over the ground.
static func _line_tape(s: Sculpt) -> void:
	const R := 0.17
	const W := 0.09
	var hang := func(a: float) -> Color: return DAY.lightened(0.12) if posmod(floori(a), 2) == 0 else INK
	var roll := _at(0, R, 0, Vector3(90, 0, 0))  # its axis along z
	var slant := func(p: Vector3) -> Color:
		if absf(p.y) > W * 0.5 - 0.001:
			return Color(0.75, 0.62, 0.42) if Vector2(p.x, p.z).length() < R * 0.62 else DAY.darkened(0.05)
		return hang.call(atan2(p.x, p.z) / TAU * 18.0)
	s.turned(PAINT, slant, _p([[R * 0.6, -W * 0.5], [R - 0.003, -W * 0.5], [R, -W * 0.5 + 0.003], [R, W * 0.5 - 0.003], [R - 0.003, W * 0.5], [R * 0.6, W * 0.5]]), roll, 54)
	s.turned(WOOL, Color(0.62, 0.48, 0.32), _p([[R * 0.62, W * 0.5 + 0.002], [R * 0.52, W * 0.5 + 0.002], [R * 0.52, -W * 0.5 - 0.002], [R * 0.62, -W * 0.5 - 0.002]]), roll, 36)
	# The loose end: off the top right, down in a bow and along the ground.
	var line: Array[Vector3] = Sculpt.path([Vector3(0.06, 0.333, 0), Vector3(0.16, 0.29, 0), Vector3(0.22, 0.17, 0), Vector3(0.25, 0.05, 0), Vector3(0.31, 0.006, 0), Vector3(0.42, 0.005, 0.01), Vector3(0.54, 0.005, 0.03)], 6)
	var gone: float = 0.0
	for i: int in line.size() - 1:
		var a: Vector3 = line[i]
		var b: Vector3 = line[i + 1]
		var t: Vector3 = (b - a).normalized()
		var n := Vector3(-t.y, t.x, 0).normalized()
		var h := Vector3(0, 0, W * 0.5)
		var c: Color = hang.call(gone / 0.055)
		gone += a.distance_to(b)
		for f: float in [0.0015, -0.0015]:
			var o: Vector3 = n * f
			var m: Vector3 = n * signf(f)
			s._quad(PAINT, c, Transform3D.IDENTITY, a - h + o, b - h + o, b + h + o, a + h + o, m, m, m, m)


## A gold cup with two great ears, a golden mitten standing in it.
static func _warm_trophy(s: Sculpt) -> void:
	var gold := Color(0.88, 0.66, 0.26)
	s.box(PAINT, DARK_WOOD, Vector3(0.19, 0.075, 0.19), _at(0, 0.0375, 0), 0.01)
	s.box(METAL, gold, Vector3(0.12, 0.035, 0.004), _at(0, 0.038, 0.096), 0.001)
	s.turned(METAL, gold, _p([[0, 0.075], [0.075, 0.075], [0.075, 0.085], [0.045, 0.098], [0.018, 0.115], [0.016, 0.14], [0.028, 0.148], [0.018, 0.158], [0.05, 0.175], [0.095, 0.21], [0.115, 0.26], [0.122, 0.32], [0.13, 0.33], [0.122, 0.334], [0.112, 0.32], [0.1, 0.25], [0, 0.22]]), Transform3D.IDENTITY, 36)
	for x: float in [-1.0, 1.0]:
		s.bent(METAL, gold, Sculpt.path([Vector3(x * 0.115, 0.305, 0), Vector3(x * 0.175, 0.325, 0), Vector3(x * 0.2, 0.28, 0), Vector3(x * 0.165, 0.225, 0), Vector3(x * 0.09, 0.205, 0)]), 0.0105)
	var hand := _at(0, 0.29, 0, Vector3(0, 0, -6))
	_mitt(s, METAL, gold.lightened(0.12), hand)
	s.turned(WOOL, _stripes([RED, CREAM], 0.018), _p([[0.03, 0.0], [0.054, 0.0], [0.056, 0.018], [0.056, 0.036], [0.054, 0.054], [0.03, 0.0545]]), hand * _at(0, -0.002, 0, Vector3.ZERO, Vector3(1, 1, 0.72)), 36, 0.05, 14)


## A mitten standing on its cuff, thumb to the right.
static func _mitt(s: Sculpt, kind: int, col: Color, xf: Transform3D) -> void:
	var rings: Array = []
	for f: Array in [[0.03, 0.042], [0.07, 0.054], [0.11, 0.062], [0.15, 0.062], [0.185, 0.054], [0.21, 0.038], [0.222, 0.016]]:
		var row: Array[Vector3] = []
		for j: int in 20:
			row.append(Vector3(cos(TAU * j / 20) * f[1], f[0], sin(TAU * j / 20) * f[1] * 0.58))
		rings.append(row)
	s.skin(kind, col, rings, xf)
	var thumb := xf * _at(0.05, 0.085, 0, Vector3(0, 0, -38))
	s.turned(kind, col, _p([[0.02, -0.02], [0.025, 0.02], [0.025, 0.05], [0.018, 0.068], [0, 0.074]]), thumb * _at(0, 0, 0, Vector3.ZERO, Vector3(1, 1, 0.9)), 16)


## A tin of soup with its lid bent up, a bowl on the label, tied to an evidence tag.
static func _soup_tin(s: Sculpt) -> void:
	const R := 0.13
	var line := _p([[0, 0], [R - 0.004, 0], [R + 0.004, 0.004], [R + 0.004, 0.012], [R - 0.003, 0.016]])
	for k: int in 5:
		line.append(Vector2(R - 0.001, 0.02 + k * 0.004))
	line.append_array(_p([[R - 0.003, 0.04], [R - 0.003, 0.262], [R, 0.268], [R - 0.003, 0.276], [R + 0.004, 0.282], [R + 0.004, 0.292], [R - 0.004, 0.294], [R - 0.008, 0.25], [0, 0.25]]))
	s.turned(METAL, STEEL, line, Transform3D.IDENTITY, 40)
	s.turned(PAINT, Color(0.72, 0.36, 0.13), _p([[R - 0.007, 0.253], [0, 0.255]]), Transform3D.IDENTITY, 24)  # still full
	s.turned(PAINT, func(p: Vector3) -> Color: return RED if p.y > 0.085 else CREAM, _p([[R, 0.045], [R, 0.085], [R, 0.25]]), Transform3D.IDENTITY, 40)
	for side: float in [0.0, 180.0]:
		var face := _at(0, 0.155, 0, Vector3(0, side, 0))
		s.wrap(PAINT, CREAM, Sculpt.oval(0.165, 0.15, 2.0, 32), R + 0.0015, face)
		s.wrap(PAINT, NIGHT, PackedVector2Array([Vector2(-0.055, -0.005), Vector2(0.055, -0.005), Vector2(0.045, -0.03), Vector2(0.022, -0.047), Vector2(-0.022, -0.047), Vector2(-0.045, -0.03)]), R + 0.003, face)
		for k: int in 3:  # steam
			var x: float = (k - 1) * 0.027
			for q: int in 3:
				s.wrap(PAINT, DAY, Sculpt.line(Vector2(x + (0.006 if q % 2 == 0 else -0.006), 0.006 + q * 0.016), Vector2(x + (-0.006 if q % 2 == 0 else 0.006), 0.024 + q * 0.016), 0.007), R + 0.003, face)
	var lid := _at(-0.02, 0.292, -R + 0.01, Vector3(-68, 0, 0))
	s.turned(METAL, STEEL.lightened(0.08), _p([[0, 0], [R - 0.012, 0], [R - 0.006, 0.003], [R - 0.012, 0.006], [0.085, 0.006], [0.08, 0.003], [0, 0.003]]), lid * _at(0, 0, R - 0.01), 32)
	s.bent(WOOL, PINE.lightened(0.2), Sculpt.path([Vector3(R, 0.27, 0.03), Vector3(R + 0.03, 0.2, 0.05), Vector3(R + 0.05, 0.11, 0.07)]), 0.004, Transform3D.IDENTITY, 6)
	var tag := _at(R + 0.06, 0.066, 0.085, Vector3(-12, 24, 8))
	s.cut(WOOL, DAY.lightened(0.25), PackedVector2Array([Vector2(-0.045, -0.06), Vector2(0.045, -0.06), Vector2(0.045, 0.035), Vector2(0.02, 0.06), Vector2(-0.02, 0.06), Vector2(-0.045, 0.035)]), 0.005, tag)
	s.cut(WOOL, INK, Sculpt.line(Vector2(-0.028, 0.005), Vector2(0.028, 0.005), 0.009), 0.008, tag)
	s.cut(WOOL, INK, Sculpt.line(Vector2(-0.028, -0.022), Vector2(0.012, -0.022), 0.009), 0.008, tag)


# --- The truce ------------------------------------------------------------------------------------

## A school slate on its stand: noughts and crosses in chalk, played to a draw.
static func _slate_game(s: Sculpt) -> void:
	var b := _at(0, 0.225, 0.02, Vector3(-15, 0, 0))
	s.box(WOOL, Color(0.15, 0.18, 0.19), Vector3(0.38, 0.38, 0.012), b, 0.002)
	for k: float in [-1.0, 1.0]:
		s.box(WOOL, PINE, Vector3(0.44, 0.035, 0.026), b * _at(0, k * 0.2, 0), 0.006)
		s.box(WOOL, PINE, Vector3(0.035, 0.37, 0.026), b * _at(k * 0.2, 0, 0), 0.006)
	s.box(WOOL, PINE.darkened(0.2), Vector3(0.05, 0.4, 0.016), _at(0, 0.19, -0.11, Vector3(17, 0, 0)), 0.003)
	var chalk := Color(0.92, 0.93, 0.9)
	for k: float in [-0.055, 0.055]:
		s.box(WOOL, chalk, Vector3(0.01, 0.31, 0.003), b * _at(k, 0, 0.007, Vector3(0, 0, k * 30)), 0.001)
		s.box(WOOL, chalk, Vector3(0.31, 0.01, 0.003), b * _at(0, k, 0.007, Vector3(0, 0, -k * 25)), 0.001)
	const GAME: Array[String] = ["XOX", "XOO", "OXX"]
	for r: int in 3:
		for c: int in 3:
			var cell := b * _at((c - 1) * 0.11, (1 - r) * 0.11, 0.007, Vector3(0, 0, (r * 5 + c * 7) % 11 - 5))
			if GAME[r][c] == "X":
				for a: float in [45.0, -45.0]:
					s.box(WOOL, DAY.lightened(0.2), Vector3(0.088, 0.012, 0.003), cell * _at(0, 0, 0, Vector3(0, 0, a)), 0.001)
			else:
				s.bent(WOOL, Color(0.62, 0.78, 0.95), Sculpt.ring(0.031, 20), 0.006, cell * _at(0, 0, 0, Vector3(90, 0, 0), Vector3(1, 0.3, 1.08)), 5, true)
	s.rod(WOOL, DAY.lightened(0.2), 0.011, 0.06, _at(-0.09, 0.011, 0.14, Vector3(0, 20, 90)), 10)
	s.rod(WOOL, Color(0.62, 0.78, 0.95), 0.011, 0.045, _at(0.12, 0.011, 0.15, Vector3(0, -35, 90)), 10)


## A round-armed cactus in a clay pot, in a knitted hat.
static func _hat_cactus(s: Sculpt) -> void:
	var clay := Color(0.66, 0.34, 0.2)
	s.turned(WOOL, clay, _p([[0, 0], [0.085, 0], [0.09, 0.005], [0.112, 0.12], [0.125, 0.122], [0.128, 0.155], [0.114, 0.157], [0.108, 0.135], [0, 0.135]]), Transform3D.IDENTITY, 32)
	s.turned(WOOL, Color(0.24, 0.17, 0.12), _p([[0.11, 0.136], [0.05, 0.146], [0, 0.146]]), Transform3D.IDENTITY, 20)
	s.turned(PAINT, _green, _p([[0.05, 0.13], [0.07, 0.18], [0.076, 0.27], [0.074, 0.36], [0.06, 0.42], [0.03, 0.445], [0, 0.45]]), Transform3D.IDENTITY, 60, 0.09, 10)
	for arm: Array in [[1.0, 0.24, 0.36, 0.042], [-1.0, 0.29, 0.385, 0.036]]:
		var x: float = arm[0]
		s.bent(PAINT, LEAF, Sculpt.path([Vector3(x * 0.05, arm[1], 0), Vector3(x * 0.115, arm[1] + 0.005, 0), Vector3(x * 0.14, arm[1] + 0.045, 0), Vector3(x * 0.142, arm[2], 0)]), arm[3] * 0.85, Transform3D.IDENTITY, 14)
		s.ball(PAINT, LEAF, arm[3] * 0.85, _at(x * 0.142, arm[2], 0), 14)
	for k: int in 40:  # spines
		var a: float = TAU * (k % 10) / 10.0
		var y: float = 0.185 + (k / 10) * 0.05 + (k % 2) * 0.022
		s.rod(WOOL, CREAM, 0.0028, 0.026, _at(sin(a) * 0.081, y, cos(a) * 0.081, Vector3(0, rad_to_deg(a), 0)) * _at(0, 0, 0, Vector3(72, 0, 0)), 4, 0.0004)
	for k: int in 5:  # it is even in flower
		var a: float = TAU * k / 5.0
		s.ball(WOOL, Color(0.9, 0.45, 0.5), 0.014, _at(0.142 + sin(a) * 0.014, 0.402, cos(a) * 0.014), 8)
	s.ball(WOOL, Color(0.96, 0.8, 0.35), 0.009, _at(0.142, 0.412, 0), 8)
	var hat := _at(-0.004, 0.388, 0, Vector3(4, 0, 9))
	s.turned(WOOL, _stripes([CREAM, RED, RED], 0.022), _p([[0.084, 0.022], [0.088, 0.044], [0.087, 0.066], [0.083, 0.088], [0.072, 0.11], [0.054, 0.132], [0.026, 0.15], [0, 0.1535]]), hat, 72, 0.025, 18)
	s.turned(WOOL, CREAM, _p([[0.07, 0.0], [0.092, -0.002], [0.097, 0.012], [0.096, 0.034], [0.088, 0.044], [0.07, 0.044]]), hat, 72, 0.045, 18)
	_pom(s, CREAM, 0.036, hat * _at(0, 0.172, 0))


static func _green(p: Vector3) -> Color:
	return LEAF.lightened(0.1) if Vector2(p.x, p.z).length() > 0.068 else LEAF.darkened(0.1)


## A woollen bobble: a ball of small tufts.
static func _pom(s: Sculpt, col: Color, r: float, xf: Transform3D) -> void:
	s.ball(WOOL, col.darkened(0.12), r * 0.86, xf, 12)
	for k: int in 26:
		var y: float = 1.0 - 2.0 * (k + 0.5) / 26.0
		var a: float = k * 2.39996
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		s.ball(WOOL, col, r * 0.3, xf * _at(d.x * r * 0.8, d.y * r * 0.8, d.z * r * 0.8), 6)


## A glass globe on a turned foot: the hut in it, lamp lit, snow all round.
static func _snow_globe(s: Sculpt) -> void:
	s.turned(PAINT, DARK_WOOD, _p([[0, 0], [0.145, 0], [0.152, 0.008], [0.15, 0.03], [0.128, 0.05], [0.124, 0.085], [0.112, 0.095], [0, 0.095]]), Transform3D.IDENTITY, 36)
	s.turned(METAL, BRASS, _p([[0.153, 0.012], [0.155, 0.018], [0.153, 0.024]]), Transform3D.IDENTITY, 36)
	s.cut(METAL, BRASS, Sculpt.oval(0.09, 0.03, 3.0), 0.005, _at(0, 0.067, 0.127, Vector3(-4, 0, 0)))
	s.turned(WOOL, SNOW, _p([[0.118, 0.105], [0.125, 0.13], [0.09, 0.148], [0.045, 0.152], [0, 0.15]]), Transform3D.IDENTITY, 28)
	var hut := _at(-0.012, 0.15, 0.005, Vector3(0, -24, 0))
	s.box(WOOL, Color(0.66, 0.26, 0.17), Vector3(0.105, 0.065, 0.075), hut * _at(0, 0.03, 0), 0.003)
	s.cut(WOOL, Color(0.66, 0.26, 0.17), PackedVector2Array([Vector2(-0.036, 0), Vector2(0.036, 0), Vector2(0, 0.045)]), 0.1, hut * _at(0, 0.06, 0, Vector3(0, 90, 0)))
	for k: float in [-1.0, 1.0]:
		s.box(WOOL, SNOW, Vector3(0.125, 0.014, 0.066), hut * _at(0, 0.088, k * 0.024, Vector3(k * 50, 0, 0)), 0.005)
	s.box(GLOW, Color(1.0, 0.78, 0.4), Vector3(0.022, 0.022, 0.004), hut * _at(0.025, 0.036, 0.038), 0.001)
	s.box(GLOW, Color(1.0, 0.78, 0.4), Vector3(0.004, 0.022, 0.024), hut * _at(0.053, 0.036, 0), 0.001)
	s.box(WOOL, DARK_WOOD, Vector3(0.022, 0.042, 0.004), hut * _at(-0.022, 0.022, 0.038), 0.001)
	s.box(WOOL, INK, Vector3(0.014, 0.05, 0.014), hut * _at(-0.03, 0.115, -0.012), 0.002)
	for k: int in 34:  # it is still falling
		var a: float = k * 2.39996
		var y: float = 0.16 + (k * 7 % 34) / 34.0 * 0.15
		var r: float = sqrt(maxf(0.0169 - pow(y - 0.21, 2), 0.0)) * (0.45 + 0.45 * ((k * 5) % 7) / 6.0)
		s.ball(WOOL, SNOW, 0.0036, _at(sin(a) * r, y, cos(a) * r), 6)
	s.ball(ICE, Color(0.5, 0.74, 0.92, 0.34), 0.15, _at(0, 0.215, 0), 36)


## One big mug with a handle on each side: a sun on the front, a moon on the back.
static func _shared_mug(s: Sculpt) -> void:
	const R := 0.125
	var enamel := Color(0.9, 0.88, 0.82)
	s.turned(PAINT, func(p: Vector3) -> Color: return NIGHT if p.y > 0.258 else enamel,
		_p([[0, 0], [R - 0.014, 0], [R - 0.004, 0.006], [R, 0.018], [R, 0.258], [R + 0.004, 0.264], [R + 0.002, 0.271], [R - 0.006, 0.271], [R - 0.01, 0.262]]), Transform3D.IDENTITY, 40)
	s.turned(PAINT, enamel.darkened(0.15), _p([[R - 0.01, 0.262], [R - 0.01, 0.22]]), Transform3D.IDENTITY, 40)
	s.turned(PAINT, Color(0.25, 0.14, 0.08), _p([[R - 0.01, 0.232], [0, 0.232]]), Transform3D.IDENTITY, 28)
	for x: float in [-1.0, 1.0]:
		# The second handle came later: another blue, and a blob of solder at each end.
		var col: Color = NIGHT if x > 0.0 else DAY
		s.bent(PAINT, col, Sculpt.path([Vector3(x * (R - 0.004), 0.215, 0), Vector3(x * (R + 0.06), 0.22, 0), Vector3(x * (R + 0.082), 0.15, 0), Vector3(x * (R + 0.055), 0.075, 0), Vector3(x * (R - 0.004), 0.065, 0)]), 0.0155)
		if x < 0.0:
			for y: float in [0.215, 0.065]:
				s.ball(METAL, STEEL, 0.025, _at(-R, y, 0, Vector3.ZERO, Vector3(0.6, 1, 1)), 12)
	for part: PackedVector2Array in _sun_picture(0.07, Vector2(0, 0.14)):
		s.wrap(PAINT, DAY, part, R + 0.0015)
	s.wrap(PAINT, NIGHT, Sculpt.moon(0.062, Vector2(0, 0.14)), R + 0.0015, _at(0, 0, 0, Vector3(0, 180, 0)))
	for st: Vector2 in [Vector2(0.062, 0.185), Vector2(0.075, 0.115)]:
		s.wrap(PAINT, NIGHT, Sculpt.star(0.017, 0.007, 5, st), R + 0.0015, _at(0, 0, 0, Vector3(0, 180, 0)))


## A red rubber hot-water bottle in a knitted jacket, propped on a pillow.
static func _hot_bottle(s: Sculpt) -> void:
	var rows: Array = []
	for f: Array in [[-0.05, 0.3], [-0.045, 0.37], [-0.02, 0.41], [0.02, 0.41], [0.045, 0.37], [0.05, 0.3]]:
		var ring_: Array[Vector3] = []
		for q: Vector2 in Sculpt.oval(f[1], f[1] * 0.62, 3.6, 28):
			ring_.append(Vector3(q.x, f[0], q.y))
		rows.append(ring_)
	s.skin(WOOL, Color(0.72, 0.52, 0.3), rows, _at(0, 0.05, -0.03))
	for k: float in [-0.13, 0.13]:  # its blue stripes
		s.skin(WOOL, CREAM, rows.map(func(r: Array) -> Array: return r.map(func(p: Vector3) -> Vector3: return Vector3(k + p.x * 0.05, p.y * 1.03, p.z * 1.008))), _at(0, 0.05, -0.03))
	var b := _at(0, 0.075, 0.085, Vector3(-32, 0, 5))
	var red := Color(0.7, 0.17, 0.13)
	var body: Array = []
	for f: Array in [[0.0, 0.17, 0.05], [0.012, 0.225, 0.075], [0.05, 0.245, 0.092], [0.12, 0.248, 0.1], [0.19, 0.242, 0.095], [0.225, 0.22, 0.08]]:
		body.append(_oval_ring(f[0], f[1], f[2], 0.02))
	for i: int in body.size() - 1:
		s.skin(WOOL, CREAM if i == 3 else NIGHT, [body[i], body[i + 1]], b)
	s.skin(PAINT, red, [_oval_ring(0.222, 0.215, 0.074, 0.0), _oval_ring(0.25, 0.18, 0.062, 0.0), _oval_ring(0.272, 0.11, 0.05, 0.0), _oval_ring(0.285, 0.066, 0.045, 0.0), _oval_ring(0.315, 0.062, 0.045, 0.0), _oval_ring(0.33, 0.09, 0.056, 0.0), _oval_ring(0.345, 0.1, 0.06, 0.0)], b)
	s.rod(PAINT, INK, 0.022, 0.035, b * _at(0, 0.342, 0), 14)
	s.bent(PAINT, INK, Sculpt.ring(0.016, 12), 0.006, b * _at(0, 0.387, 0, Vector3(90, 0, 0)), 6, true)
	for part: PackedVector2Array in _sun_picture(0.052, Vector2(0, 0.075)):  # knitted in: a sun, for the night shift
		s.cut(WOOL, DAY, part, 0.006, b * _at(0, 0, 0.052))


static func _oval_ring(y: float, w: float, d: float, knit: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var k: int = 0
	for q: Vector2 in Sculpt.oval(w, d, 2.8, 56):
		out.append(Vector3(q.x, y, q.y) * Vector3(1.0 + (knit if k % 4 < 2 else 0.0), 1, 1.0 + (knit * 2.0 if k % 4 < 2 else 0.0)))
		k += 1
	return out


## A small ukulele on its stand: three strings left, a sun and a moon by the sound hole.
static func _ukulele(s: Sculpt) -> void:
	var b := _at(0, 0.03, 0.055, Vector3(-14, 0, 0))
	var body := PackedVector2Array()
	for i: int in 44:
		var a: float = TAU * i / 44 - PI * 0.5
		var y: float = 0.14 + sin(a) * 0.14
		var w: float = 0.112 * sqrt(maxf(0.0, 1.0 - pow((y - 0.09) / 0.09, 2))) if y < 0.09 else 0.0
		w = maxf(w, 0.112 - 0.034 * smoothstep(0.1, 0.165, y) if y >= 0.09 and y < 0.165 else 0.0)
		w = maxf(w, 0.086 * sqrt(maxf(0.0, 1.0 - pow((y - 0.2) / 0.08, 2))) if y >= 0.165 else 0.0)
		body.append(Vector2(signf(cos(a)) * w if absf(cos(a)) > 0.01 else 0.0, y))
	var wood := Color(0.68, 0.38, 0.17)
	s.cut(PAINT, wood.darkened(0.35), body, 0.062, b)
	var top := PackedVector2Array()
	for p: Vector2 in body:
		top.append((p - Vector2(0, 0.14)) * 0.94 + Vector2(0, 0.14))
	s.cut(PAINT, wood.lightened(0.12), top, 0.006, b * _at(0, 0, 0.032))
	s.cut(WOOL, CREAM, Sculpt.oval(0.075, 0.075), 0.004, b * _at(0, 0.165, 0.035))
	s.cut(WOOL, Color(0.1, 0.07, 0.05), Sculpt.oval(0.06, 0.06), 0.004, b * _at(0, 0.165, 0.037))
	s.box(PAINT, DARK_WOOD, Vector3(0.036, 0.27, 0.02), b * _at(0, 0.385, 0.03), 0.004)
	for k: int in 6:
		s.box(METAL, STEEL, Vector3(0.036, 0.003, 0.003), b * _at(0, 0.29 + k * 0.034 - k * k * 0.0012, 0.041), 0.0005)
	s.cut(PAINT, wood, PackedVector2Array([Vector2(-0.02, 0), Vector2(0.02, 0), Vector2(0.034, 0.03), Vector2(0.034, 0.09), Vector2(0.012, 0.1), Vector2(-0.012, 0.1), Vector2(-0.034, 0.09), Vector2(-0.034, 0.03)]), 0.02, b * _at(0, 0.51, 0.026, Vector3(-6, 0, 0)))
	for x: float in [-1.0, 1.0]:
		for y: float in [0.545, 0.585]:
			s.rod(METAL, STEEL, 0.005, 0.03, b * _at(x * 0.03, y, 0.022, Vector3(0, 0, -90 * x)), 8)
			s.ball(PAINT, CREAM, 0.013, b * _at(x * 0.064, y, 0.022, Vector3.ZERO, Vector3(0.8, 1, 0.6)), 10)
	s.box(PAINT, DARK_WOOD, Vector3(0.075, 0.016, 0.014), b * _at(0, 0.075, 0.04), 0.003)
	for k: int in 3:
		var x: float = [-0.012, -0.004, 0.012][k]  # the gap is where the fourth was
		s.box(WOOL, PAPER, Vector3(0.0024, 0.45, 0.0024), b * _at(x, 0.3, 0.046), 0.0004)
	for part: PackedVector2Array in _sun_picture(0.026, Vector2(-0.058, 0.062)):
		s.cut(PAINT, DAY, part, 0.004, b * _at(0, 0, 0.036))
	s.cut(PAINT, NIGHT, Sculpt.moon(0.022, Vector2(0.068, 0.06)), 0.004, b * _at(0, 0, 0.036))
	for x: float in [-1.0, 1.0]:  # the stand
		s.bent(WOOL, INK, Sculpt.path([Vector3(x * 0.07, 0.035, 0.12), Vector3(x * 0.07, 0.022, 0.05), Vector3(x * 0.08, 0.012, -0.05), Vector3(x * 0.05, 0.18, -0.03)]), 0.008, Transform3D.IDENTITY, 8)
	s.bent(WOOL, INK, [Vector3(-0.09, 0.012, 0.02), Vector3(0.09, 0.012, 0.02)] as Array[Vector3], 0.008, Transform3D.IDENTITY, 8)


## A desk calendar on its feet: one day has a ring round it, and a second ring in another colour.
static func _ringed_calendar(s: Sculpt) -> void:
	var b := _at(0, 0.2, 0.06, Vector3(-20, 0, 0))
	s.box(WOOL, NIGHT, Vector3(0.37, 0.4, 0.01), b, 0.002)
	s.box(WOOL, NIGHT.darkened(0.2), Vector3(0.37, 0.4, 0.01), _at(0, 0.2, -0.075, Vector3(20, 0, 0)), 0.002)
	for k: int in 3:
		s.box(WOOL, PAPER.darkened(0.12 - k * 0.06), Vector3(0.34, 0.355, 0.003), b * _at(0, -0.014 + k * 0.002, 0.008 + k * 0.004), 0.001)
	# The month's picture: ridges under a green sky light.
	s.box(WOOL, Color(0.1, 0.17, 0.3), Vector3(0.32, 0.125, 0.003), b * _at(0, 0.088, 0.019), 0.001)
	s.cut(WOOL, Color(0.42, 0.78, 0.62), PackedVector2Array([Vector2(-0.16, 0.012), Vector2(-0.08, 0.03), Vector2(0.0, 0.012), Vector2(0.08, 0.026), Vector2(0.16, 0.01), Vector2(0.16, 0.028), Vector2(0.08, 0.046), Vector2(0.0, 0.03), Vector2(-0.08, 0.05), Vector2(-0.16, 0.03)]), 0.003, b * _at(0, 0.088, 0.0215))
	s.cut(WOOL, SNOW, PackedVector2Array([Vector2(-0.16, -0.062), Vector2(0.16, -0.062), Vector2(0.16, -0.03), Vector2(0.105, -0.004), Vector2(0.05, -0.036), Vector2(-0.02, 0.004), Vector2(-0.07, -0.03), Vector2(-0.115, -0.012), Vector2(-0.16, -0.036)]), 0.003, b * _at(0, 0.088, 0.0225))
	for r: int in 4:
		for c: int in 7:
			var day := b * _at((c - 3) * 0.044, 0.002 - r * 0.046, 0.019)
			s.box(WOOL, Color(0.72, 0.42, 0.34) if c == 6 else Color(0.62, 0.65, 0.68), Vector3(0.028, 0.026, 0.003), day, 0.001)
	var ring_day := b * _at(0.044, -0.09, 0.022)
	s.bent(WOOL, DAY, Sculpt.ring(0.031, 24), 0.0062, ring_day * _at(0, 0, 0, Vector3(90, 0, 8), Vector3(1.08, 0.5, 0.95)), 6, true)
	s.bent(WOOL, Color(0.16, 0.33, 0.72), Sculpt.ring(0.045, 24), 0.0062, ring_day * _at(0.002, 0.001, 0, Vector3(90, 0, -12), Vector3(1.06, 0.5, 0.96)), 6, true)
	for k: int in 9:  # the wire along the top
		s.bent(METAL, STEEL, Sculpt.ring(0.017, 12), 0.0035, _at((k - 4) * 0.038, 0.392, -0.008, Vector3(0, 0, 90)), 5, true)


## Two stacks of paper hats: suns for one shift, stars for the other. The same number of each.
static func _party_hats(s: Sculpt) -> void:
	for side: int in 2:
		var x: float = -0.125 if side == 0 else 0.125
		var base: Color = DAY if side == 0 else NIGHT
		var trim: Color = CREAM if side == 0 else Color(0.95, 0.78, 0.36)
		var top := _at(x, 0, 0.03 if side == 0 else -0.03, Vector3(0, 0, 3 if side == 0 else -4))
		for k: int in 7:  # seven and seven
			s.turned(PAINT, trim if k % 2 == 0 else base.lightened(0.12), _p([[0.108, k * 0.013], [0.1105, k * 0.013 + 0.003], [0.1055, k * 0.013 + 0.013], [0.09, k * 0.013 + 0.013]]), top, 28)
		s.turned(PAINT, base, _p([[0.106, 0.09], [0.004, 0.41], [0, 0.41]]), top, 32)
		# Pictures lie on the paper: turned so far round, so far up.
		for k: int in 11:
			var y: float = 0.13 + (k * 3 % 11) * 0.019
			var a: float = k * 2.2 + side
			var r: float = 0.106 * (0.41 - y) / 0.32
			var lie := top * Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.312), Vector3(sin(a) * (r + 0.001), y, cos(a) * (r + 0.001)))
			if side == 0:
				s.cut(PAINT, trim, Sculpt.oval(0.034, 0.034, 2.0, 14), 0.004, lie)
			else:
				s.cut(PAINT, trim, Sculpt.star(0.023, 0.0095, 5), 0.004, lie)
		_pom(s, trim, 0.034, top * _at(0, 0.42, 0))


## A birthday cake, half white and half dark, so hard with frost that the saw is still in it.
static func _sawn_cake(s: Sculpt) -> void:
	const R := 0.19
	s.base = _at(0, 0, 0, Vector3(0, 118, 0))  # so the saw is seen from its side
	var white := Color(0.93, 0.89, 0.84)
	var dark := Color(0.29, 0.16, 0.1)
	var half := func(p: Vector3) -> Color: return white if p.x < 0.0 else dark
	var other := func(p: Vector3) -> Color: return dark if p.x < 0.0 else white
	s.turned(PAINT, Color(0.5, 0.62, 0.68), _p([[0, 0], [0.13, 0], [0.15, 0.008], [0.245, 0.018], [0.248, 0.024], [0.2, 0.022], [0, 0.02]]), Transform3D.IDENTITY, 40)
	s.turned(PAINT, half, _p([[R, 0.02], [R, 0.13], [R - 0.008, 0.15], [R - 0.025, 0.158], [0, 0.16]]), Transform3D.IDENTITY, 48)
	for k: int in 20:  # piped round the foot and the rim, each half in the other's colour
		var a: float = TAU * (k + 0.5) / 20.0
		s.ball(PAINT, white if sin(a) > 0.0 else dark, 0.02, _at(sin(a) * R, 0.036, cos(a) * R), 10)
		s.ball(PAINT, white if sin(a) > 0.0 else dark, 0.017, _at(sin(a) * (R - 0.024), 0.166, cos(a) * (R - 0.024)), 10)
	s.turned(PAINT, other, _p([[R + 0.001, 0.085], [R + 0.004, 0.09], [R + 0.001, 0.095]]), Transform3D.IDENTITY, 48)
	for k: int in 10:  # ten candles
		var a: float = TAU * (k + 0.5) / 10.0
		var c := _at(sin(a) * 0.118, 0.158, cos(a) * 0.118)
		s.turned(PAINT, _stripes([RED, CREAM], 0.016), _p([[0.009, 0], [0.009, 0.016], [0.009, 0.032], [0.009, 0.048], [0.009, 0.064], [0.009, 0.08], [0, 0.082]]), c, 10)
		s.rod(WOOL, INK, 0.0025, 0.014, c * _at(0, 0.08, 0), 5)
	# The saw stands in the cut between the halves, along z; its handle leans to the front.
	var saw := _at(0, 0.115, -0.02, Vector3(0, 90, 0)) * _at(0, 0, 0, Vector3(0, 0, -34))
	var blade := PackedVector2Array([Vector2(-0.34, 0.1), Vector2(0.12, 0.125), Vector2(0.12, 0.0)])
	for k: int in 23:
		blade.append(Vector2(0.11 - k * 0.0195, -0.012 if k % 2 == 0 else 0.002 + k * 0.0012))
	blade.append(Vector2(-0.34, 0.04))
	s.cut(METAL, STEEL, blade, 0.006, saw)
	var grip := saw * _at(-0.385, 0.075, 0, Vector3(0, 0, 8))
	var wood := Color(0.66, 0.4, 0.2)
	s.cut(PAINT, wood, PackedVector2Array([Vector2(0.09, 0.05), Vector2(0.04, 0.07), Vector2(0.04, -0.055), Vector2(0.09, -0.03)]), 0.026, grip)
	s.bent(PAINT, wood, Sculpt.path([Vector3(0.05, 0.055, 0), Vector3(-0.02, 0.066, 0), Vector3(-0.07, 0.05, 0), Vector3(-0.055, 0.0, 0), Vector3(-0.065, -0.05, 0), Vector3(-0.02, -0.056, 0), Vector3(0.05, -0.043, 0)], 4), 0.019, grip, 12)
	for y: float in [0.03, -0.015]:
		s.rod(METAL, BRASS, 0.01, 0.032, grip * _at(0.065, y, -0.016, Vector3(90, 0, 0)), 10)


# --- The presents ----------------------------------------------------------------------------------

## The day shift's present: a sun of brass on a stand, with a lamp in the middle.
static func _brass_sun(s: Sculpt) -> void:
	s.turned(PAINT, DARK_WOOD, _p([[0, 0], [0.13, 0], [0.138, 0.008], [0.134, 0.03], [0.1, 0.045], [0.03, 0.05], [0, 0.05]]), Transform3D.IDENTITY, 32)
	s.rod(METAL, BRASS, 0.014, 0.23, _at(0, 0.045, -0.022), 14)
	var c := _at(0, 0.36, 0, Vector3(-8, 0, 0))
	for k: int in 12:
		var a: float = TAU * k / 12.0
		var tip: float = 0.235 if k % 2 == 0 else 0.19
		var ray := c * _at(0, 0, 0, Vector3(0, 0, rad_to_deg(a)))
		var tip_p := Vector3(0, tip, 0)  # a ray with a ridge down its middle
		var foot := Vector3(0, 0.105, 0.016)
		for x: float in [-1.0, 1.0]:
			var out := Vector3(x * 0.032, 0.105, 0)
			for z: float in [1.0, -1.0]:
				var f := Vector3(foot.x, foot.y, foot.z * z)
				var n: Vector3 = (tip_p - f).cross(out - f).normalized()
				n = n if n.z * z > 0.0 else -n
				s._tri(METAL, BRASS.lightened(0.06) if k % 2 == 0 else BRASS.darkened(0.08), ray, [f, tip_p, out], [n, n, n])
	s.turned(METAL, BRASS, _p([[0, -0.03], [0.09, -0.026], [0.12, -0.008], [0.124, 0.006], [0.116, 0.02], [0.1, 0.024], [0.096, 0.014]]), c * _at(0, 0, 0, Vector3(90, 0, 0)), 40)
	s.turned(GLOW, Color(1.0, 0.72, 0.3), _p([[0.098, 0.014], [0.088, 0.034], [0.06, 0.052], [0.03, 0.06], [0, 0.062]]), c * _at(0, 0, 0, Vector3(90, 0, 0)), 32)
	s.rod(METAL, BRASS, 0.014, 0.016, _at(0, 0.03, 0.088, Vector3(25, 0, 0)), 12)  # its switch
	s.bent(WOOL, INK, Sculpt.path([Vector3(0.05, 0.02, -0.11), Vector3(0.1, 0.007, -0.17), Vector3(0.19, 0.007, -0.15), Vector3(0.22, 0.007, -0.05)]), 0.007, Transform3D.IDENTITY, 7)


## The night shift's present, still wrapped: night blue paper, gold stars, a great orange bow.
static func _star_present(s: Sculpt) -> void:
	const A := 0.36
	const H := 0.27
	s.box(PAINT, NIGHT, Vector3(A, H, A), _at(0, H * 0.5, 0), 0.008)
	s.box(PAINT, NIGHT.lightened(0.07), Vector3(A + 0.018, 0.07, A + 0.018), _at(0, H, 0), 0.007)
	var ribbon := Color(0.9, 0.45, 0.14)
	for turn: float in [0.0, 90.0]:
		s.box(PAINT, ribbon, Vector3(0.055, H + 0.043, A + 0.026), _at(0, H * 0.5 + 0.0215, 0, Vector3(0, turn, 0)), 0.003)
	var y: float = H + 0.043
	for side: int in 4:  # a loop, a loop, and two between them
		var big: float = 1.0 if side % 2 == 0 else 0.8
		var xf := _at(0, y, 0, Vector3(0, side * 90 + 38, 0), Vector3.ONE * big)
		var line: Array[Vector3] = Sculpt.path([Vector3(0, 0.008, 0), Vector3(0.06, 0.07, 0), Vector3(0.125, 0.09, 0), Vector3(0.145, 0.05, 0), Vector3(0.09, 0.016, 0), Vector3(0, 0.006, 0)], 5)
		_band(s, ribbon if side % 2 == 0 else ribbon.lightened(0.08), line, 0.055, xf)
	for turn: float in [-20.0, 205.0]:  # the ends
		_band(s, ribbon, Sculpt.path([Vector3(0, 0.01, 0), Vector3(0.08, 0.02, 0), Vector3(0.15, 0.006, 0), Vector3(0.196, -0.002, 0), Vector3(0.212, -0.05, 0), Vector3(0.222, -0.1, 0)], 4), 0.04, _at(0, y, 0, Vector3(0, turn, 0)))
	s.ball(PAINT, ribbon.lightened(0.05), 0.03, _at(0, y + 0.02, 0, Vector3.ZERO, Vector3(1, 0.85, 1)), 14)
	const STARS: Array = [[-0.105, 0.06, 0.026], [0.1, 0.045, 0.02], [-0.06, 0.15, 0.017], [0.115, 0.14, 0.03], [-0.13, 0.165, 0.018], [0.06, 0.1, 0.013], [-0.05, 0.03, 0.013]]
	for side: int in 4:
		for st: Array in STARS:
			var x: float = st[0] * (-1.0 if side % 2 == 1 else 1.0)
			s.cut(GLOW, Color(1.0, 0.8, 0.36), Sculpt.star(st[2], st[2] * 0.42, 5), 0.004, _at(0, 0, 0, Vector3(0, side * 90, 0)) * _at(x, st[1] + 0.02, A * 0.5 + 0.001, Vector3(0, 0, st[1] * 200)))
	for st: Array in [[-0.11, -0.1, 0.026], [0.12, -0.12, 0.02], [0.1, 0.11, 0.028], [-0.12, 0.11, 0.018]]:
		s.cut(GLOW, Color(1.0, 0.8, 0.36), Sculpt.star(st[2], st[2] * 0.42, 5), 0.004, _at(st[0], H + 0.036, st[1], Vector3(-90, 0, st[0] * 200)))
	var tag := _at(0.1, 0.2, A * 0.5 + 0.03, Vector3(-8, 10, -14))  # to: a sun. from: a moon
	s.bent(WOOL, PAPER, [Vector3(0.02, H + 0.05, 0.03), Vector3(0.05, H + 0.045, 0.16), Vector3(0.088, 0.25, A * 0.5 + 0.03)] as Array[Vector3], 0.003, Transform3D.IDENTITY, 5)
	s.cut(WOOL, PAPER, PackedVector2Array([Vector2(-0.05, -0.07), Vector2(0.05, -0.07), Vector2(0.05, 0.035), Vector2(0.022, 0.06), Vector2(-0.022, 0.06), Vector2(-0.05, 0.035)]), 0.005, tag)
	for part: PackedVector2Array in _sun_picture(0.034, Vector2(0, 0.012)):
		s.cut(WOOL, DAY, part, 0.009, tag)
	s.cut(WOOL, NIGHT, Sculpt.moon(0.018, Vector2(0.02, -0.045)), 0.009, tag)


## A ribbon on its edge along these points (it bends in x and y, its width goes along z).
static func _band(s: Sculpt, col: Color, line: Array[Vector3], wide: float, xf: Transform3D) -> void:
	var h := Vector3(0, 0, wide * 0.5)
	for i: int in line.size() - 1:
		var t0: Vector3 = line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		var t1: Vector3 = line[mini(i + 2, line.size() - 1)] - line[i]
		var n0 := Vector3(-t0.y, t0.x, 0).normalized()
		var n1 := Vector3(-t1.y, t1.x, 0).normalized()
		for f: float in [1.0, -1.0]:
			s._quad(PAINT, col if f > 0.0 else col.darkened(0.2), xf, line[i] - h + n0 * f * 0.0012, line[i + 1] - h + n1 * f * 0.0012, line[i + 1] + h + n1 * f * 0.0012, line[i] + h + n0 * f * 0.0012, n0 * f, n1 * f, n1 * f, n0 * f)
