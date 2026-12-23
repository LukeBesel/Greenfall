extends RefCounted
## [late] The Long Wire: a hanging trolley on steel cable, from a winch tower over the old works round four pylons with
## great wheels, down through a gantry crane, along a channel of glowing slag to a landing by the yard. Lumi rides it
## (systems/late/late_ride.gd). Origin on the ground, +Z towards the yard.
##   stage 1  The Wire: tower, pylons, wheels, cable, trolley, crane, furnace and channel, landing
##   stage 2  The Night Dress: ember panes in the wheels, furnaces in the pylons, lanterns along the cable, embers
## The line: long_wire_path.gd. What stands on the ground under it: long_wire_works.gd. The root: long_wire_root.gd.

const Path := preload("long_wire_path.gd")
const Geo := preload("long_wire_mesh.gd")
const Root := preload("long_wire_root.gd")
const Works := preload("long_wire_works.gd")
const WASH := preload("long_wire_wash.gdshader")
const GLOW := preload("long_wire_glow.gdshader")
const LAMP := preload("long_wire_lamp.gdshader")
const PANE := preload("long_wire_pane.gdshader")

const DEEP: float = -1.7           # how far footings go down
const GLOBE_R: float = 1450.0      # the ground is 0.7 m lower at the far pylons
const MAST: float = 1.3            # half the width of a pylon from its waist up
const FOOT: float = 3.0            # and at the ground
const WAIST: float = 13.0
const RING: float = 2.2            # the hub of a wheel: it turns round the mast
const RIM: float = 7.86            # the bottom of its groove
const CARRIER := Vector2(-0.27, 0.9)  # the upper cable: left of the lower one, over it
const OXIDE := Color(0.27, 0.07, 0.04, 0.0)
const RUST := Color(0.23, 0.075, 0.035, 0.0)
const IRON := Color(0.075, 0.07, 0.072, 0.0)
const CREAM := Color(0.6, 0.48, 0.33, 0.0)
const YELLOW := Color(0.5, 0.27, 0.06, 0.0)
const BRICK := Color(0.21, 0.1, 0.07, 0.0)
const STONE := Color(0.27, 0.24, 0.22, 0.0)
const HAZARD := Color(0.75, 0.42, 0.04, 1.0)
const TIMBER := Color(0.36, 0.21, 0.12, 0.3)
const FIRE := Color(1.0, 0.36, 0.07, 0.55)
const WARM := Color(1.0, 0.58, 0.24, 0.12)
## The pylons: x, z, and up to what height. Two of them carry two wheels.
const PYLONS: Array[Vector3] = [Vector3(30.0, 20.0, 36.2), Vector3(11.0, -28.0, 34.2), Vector3(-26.0, -26.0, 32.2), Vector3(-26.6, 18.0, 30.0)]


static func build(stage: int, opts: Dictionary) -> Node3D:
	stage = clampi(stage, 1, 2)
	var low: bool = opts.get("low", false)
	var root: Root = Root.new()
	root.name = "LongWire"
	root.stage = stage
	var fresh := Node3D.new()
	fresh.name = "New"
	root.add_child(fresh)
	var old: Node3D = fresh if stage == 1 else root
	var glow := ShaderMaterial.new()
	glow.shader = GLOW
	root.night_mats.append(glow)
	var g := Geo.new()        # painted iron, brick, timber: one surface
	var f := Geo.new()        # what burns
	_tower(g, f)
	for p: Vector3 in PYLONS:
		_pylon(g, f, p)
	_cables(g, low)
	Works.build(g, f, old, root, stage, low)
	_paint(old, root, g, "Works")
	_shine(old, f, glow, "Fires")
	_wheels(old, fresh, root, stage, low)
	_lift_car(old, root)
	_trolley(old, fresh, root, stage)
	if stage == 2:
		var g2 := Geo.new()
		var f2 := Geo.new()
		for p: Vector3 in PYLONS:
			_hearth(g2, f2, p)
		Works.dress(g2, f2)
		_paint(fresh, root, g2, "Hearths")
		_shine(fresh, f2, glow, "HearthFires")
		_lanterns(fresh, root, low)
		Works.embers(fresh, root, low)
	_wash(root, stage)
	_lights(old, root, stage, low)
	Works.solid(old, stage)
	root.set_meta("console", Vector3(10.0, 0.0, 36.0))
	root.set_meta("top", Vector3(Root.TOWER.x, 39.4, Root.TOWER.z) if stage == 1 else Vector3(PYLONS[0].x, PYLONS[0].z + 6.0, PYLONS[0].y))
	return root


## The round planet's ground at (x, z), before its bumps.
static func ground(x: float, z: float) -> float:
	return -(x * x + z * z) / (2.0 * GLOBE_R)


static func _paint(parent: Node3D, root: Root, g: Geo, name_: String, state: String = "repaired") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = g.commit()
	mi.material_override = KitMat.paint_vc(state)
	mi.set_meta("no_collide", true)
	parent.add_child(mi)
	if root:
		root.washed.append(mi)
	return mi


static func _shine(parent: Node3D, g: Geo, m: Material, name_: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = g.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_collide", true)
	parent.add_child(mi)
	return mi


static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


# --- the winch tower ----------------------------------------------------------------------------------------

## A square of four legs with crossed bracing between them: `lv` = [height, half width] from the bottom up.
static func _lattice(g: Geo, mid: Vector3, lv: PackedVector2Array, leg: float, brace: float, leg_c: Color, brace_c: Color, open: int = -1) -> void:
	const S: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for k: int in lv.size() - 1:
		var a: Vector2 = lv[k]
		var b: Vector2 = lv[k + 1]
		for i: int in 4:
			var j: int = (i + 1) % 4
			var a0: Vector3 = mid + Vector3(S[i].x * a.y, a.x, S[i].y * a.y)
			var b0: Vector3 = mid + Vector3(S[i].x * b.y, b.x, S[i].y * b.y)
			var a1: Vector3 = mid + Vector3(S[j].x * a.y, a.x, S[j].y * a.y)
			var b1: Vector3 = mid + Vector3(S[j].x * b.y, b.x, S[j].y * b.y)
			g.paint = leg_c
			g.beam(a0, b0, leg)
			g.paint = brace_c
			g.beam(b0, b1, brace * 1.15, brace * 1.5)
			if k > 0 or i != open:
				g.beam(a0, b1, brace, brace * 0.6)
				g.beam(a1, b0, brace, brace * 0.6)
				g.beam(a0.lerp(b1, 0.5) - Vector3(0, brace * 1.4, 0), a0.lerp(b1, 0.5) + Vector3(0, brace * 1.4, 0), brace * 2.6, brace * 0.9)


static func _footing(g: Geo, p: Vector3, w: float, top: float = 0.45) -> void:
	var y: float = ground(p.x, p.z)
	g.paint = STONE
	g.at(Vector3(w, top - DEEP, w), Vector3(p.x, y + (top + DEEP) * 0.5, p.z), 0.08)
	g.paint = IRON
	g.at(Vector3(w * 0.62, 0.1, w * 0.62), Vector3(p.x, y + top + 0.05, p.z))


static func _rail(g: Geo, p: PackedVector3Array, h: float = 1.05) -> void:
	for i: int in p.size():
		g.beam(p[i], p[i] + Vector3(0, h, 0), 0.07)
		if i < p.size() - 1:
			for y: float in [h * 0.5, h]:
				g.beam(p[i] + Vector3(0, y, 0), p[i + 1] + Vector3(0, y, 0), 0.055)


static func _tower(g: Geo, f: Geo) -> void:
	var o: Vector3 = Root.TOWER
	var y: float = Root.DECK_Y
	const H: float = 2.7
	var lv := PackedVector2Array([Vector2(0.3, H)])
	for k: int in 8:
		lv.append(Vector2(4.6 + (y - 0.35 - 4.6) * k / 7.0, H))
	_lattice(g, o, lv, 0.44, 0.17, OXIDE, OXIDE, 2)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_footing(g, o + Vector3(sx * H, 0, sz * H), 1.5)
			g.paint = OXIDE  # from the deck up to the head
			g.beam(o + Vector3(sx * H, y - 0.4, sz * H), o + Vector3(sx * H, 36.4, sz * H), 0.4)
			g.beam(o + Vector3(sx * H, 34.6, sz * H), o + Vector3(sx * H, 36.2, sz * (H - 1.6)), 0.16)
	# The winch house between its feet: brick, an iron roof, lit windows.
	g.paint = BRICK
	g.at(Vector3(4.7, 5.2, 4.7), o + Vector3(0, 1.0, 0), 0.05)
	g.paint = STONE
	g.at(Vector3(4.86, 2.2, 4.86), o + Vector3(0, -0.55, 0), 0.05)
	g.paint = IRON
	g.at(Vector3(5.0, 0.24, 5.0), o + Vector3(0, 3.7, 0), 0.05)
	g.at(Vector3(3.6, 0.5, 3.6), o + Vector3(0, 4.05, 0), 0.1)
	for k: int in 4:
		var q := Transform3D(Basis(Vector3.UP, PI * 0.5 * k), o)
		for sx: float in [-1.1, 1.1]:
			_window(g, f, q * Transform3D(Basis(), Vector3(sx, 2.05, 2.36)), Vector2(1.1, 1.7))
	# The drum and the ropes up to the head.
	var dx: float = o.x - 4.5
	g.paint = IRON
	g.tube(PackedVector3Array([Vector3(dx, 1.75, o.z - 1.3), Vector3(dx, 1.75, o.z + 1.3)]), 1.0, 1.0, 16)
	g.paint = OXIDE
	for sz: float in [-1.0, 1.0]:
		g.tube(PackedVector3Array([Vector3(dx, 1.75, o.z + sz * 1.3), Vector3(dx, 1.75, o.z + sz * 1.48)]), 1.45, 1.45, 18)
		g.beam(Vector3(dx - 0.9, -0.4, o.z + sz * 1.75), Vector3(dx, 1.9, o.z + sz * 1.75), 0.26)
		g.beam(Vector3(dx + 0.9, -0.4, o.z + sz * 1.75), Vector3(dx, 1.9, o.z + sz * 1.75), 0.26)
	g.paint = STONE
	g.at(Vector3(2.7, 2.0, 4.3), Vector3(dx, -0.72, o.z), 0.06)
	g.paint = IRON
	for sz: float in [-0.7, 0.7]:
		g.beam(Vector3(dx - 0.4, 2.6, o.z + sz), Vector3(o.x - 1.75, 37.6, o.z + sz), 0.07)
	# The back stays: they hold against the pull of the cable.
	for sz: float in [-1.0, 1.0]:
		var top: Vector3 = o + Vector3(-H, 35.9, sz * H)
		var foot: Vector3 = o + Vector3(-8.0, 0.2, sz * 2.0)
		g.paint = OXIDE
		g.beam(top, foot, 0.42, 0.56)
		_footing(g, foot, 1.5)
	for k: int in 7:
		var u: float = 0.13 + 0.12 * k
		var a: Vector3 = (o + Vector3(-H, 35.9, -H)).lerp(o + Vector3(-8.0, 0.2, -2.0), u)
		var b: Vector3 = (o + Vector3(-H, 35.9, H)).lerp(o + Vector3(-8.0, 0.2, 2.0), u)
		g.paint = OXIDE
		g.beam(a, b, 0.18, 0.24)
	# The deck: timber on iron, hazard edges, rails with one gap for the lift and one for the wire.
	g.paint = IRON
	g.at(Vector3(7.0, 0.3, 7.0), o + Vector3(0, y - 0.21, 0), 0.04)
	_boards(g, o + Vector3(0, y, 0), 6.8, 6.8)
	g.paint = HAZARD
	g.at(Vector3(0.12, 0.34, 2.9), o + Vector3(3.53, y - 0.18, 1.45))
	g.at(Vector3(2.5, 0.34, 0.12), o + Vector3(0, y - 0.18, 3.53))
	g.paint = CREAM
	for r: PackedVector3Array in [PackedVector3Array([Vector3(1.35, y, 3.4), Vector3(3.4, y, 3.4), Vector3(3.4, y, 3.0)]),
			PackedVector3Array([Vector3(3.4, y, -0.1), Vector3(3.4, y, -1.8), Vector3(3.4, y, -3.4), Vector3(0, y, -3.4), Vector3(-3.4, y, -3.4), Vector3(-3.4, y, 0), Vector3(-3.4, y, 3.4), Vector3(-1.35, y, 3.4)])]:
		for i: int in r.size():
			r[i] += o
		_rail(g, r)
	# The head: girders, two great sheaves, and the boom that carries the start of the cable out over the edge.
	g.paint = OXIDE
	for s: float in [-1.0, 1.0]:
		g.beam(o + Vector3(-H - 0.3, 36.4, s * H), o + Vector3(H + 0.3, 36.4, s * H), 0.4, 0.5)
		g.beam(o + Vector3(s * H, 36.4, -H), o + Vector3(s * H, 36.4, H), 0.34, 0.44)
		g.beam(o + Vector3(-H, 36.45, s * 1.25), o + Vector3(H, 36.45, s * 1.25), 0.3, 0.44)
		for sx: float in [-1.0, 1.0]:
			g.beam(o + Vector3(sx * 1.2, 36.5, s * 1.25), o + Vector3(0, 37.75, s * 1.25), 0.24)
	for sz: float in [-0.7, 0.7]:
		_sheave(g, o + Vector3(0, 37.65, sz), 1.75)
	g.paint = IRON
	g.beam(o + Vector3(0, 37.65, -1.45), o + Vector3(0, 37.65, 1.45), 0.26)
	var w: PackedVector3Array = Path.data()["wire"]
	var a0: Vector3 = w[0]
	var dir: Vector3 = ((w[4] - w[0]) * Vector3(1, 0, 1)).normalized()
	var left: Vector3 = Vector3.UP.cross(dir)
	var tip: Vector3 = a0 + dir * 5.5 + left * 0.75
	g.paint = OXIDE
	g.beam(a0 - dir * 2.2 + left * 0.75 + Vector3(0, 1.6, 0), tip + Vector3(0, 1.6, 0), 0.26, 0.4)
	g.beam(Vector3(o.x + H, 36.4, o.z - H), tip + Vector3(0, 1.75, 0), 0.18)
	g.beam(Vector3(o.x + H, 36.4, o.z + H), tip + Vector3(0, 1.75, 0), 0.18)
	for d: float in [0.3, 2.9, 5.4]:
		shoe(g, a0 + dir * d, dir, 1.6)
	# The cable goes on behind him to the girder at the back.
	g.paint = IRON
	g.tube(PackedVector3Array([a0 - dir * 2.7, a0]), 0.075, 0.075, 6)
	g.paint = YELLOW
	g.box(Vector3(0.5, 0.6, 0.8), Transform3D(Basis.looking_at(dir), a0 - dir * 2.6), 0.05)
	g.beam(a0 - dir * 2.6, a0 - dir * 2.6 + Vector3(0, 1.8, 0), 0.24)
	# The guides of the lift, up the yard's side.
	g.paint = IRON
	for sx: float in [-1.0, 1.0]:
		g.beam(o + Vector3(sx * 1.05, -0.5, H + 0.42), o + Vector3(sx * 1.05, y - 0.3, H + 0.42), 0.2, 0.16)
		for k: int in 8:
			g.beam(o + Vector3(sx * 1.05, 4.6 + 3.8 * k, H), o + Vector3(sx * 1.05, 4.6 + 3.8 * k, H + 0.4), 0.14)
	g.paint = STONE  # its pit
	g.at(Vector3(3.4, 1.9, 3.0), Vector3(o.x, -0.89, Root.LIFT.z + 0.1), 0.06)
	g.paint = HAZARD
	g.at(Vector3(3.4, 0.05, 0.16), Vector3(o.x, 0.07, Root.LIFT.z + 1.5))
	# Lamps on the deck's corner posts and by the lift.
	for q: Vector3 in [Vector3(-3.4, y + 1.05, 3.4), Vector3(3.4, y + 1.05, 3.4), Vector3(3.4, y + 1.05, -3.4), Vector3(-3.4, y + 1.05, -3.4)]:
		_lamp(g, f, o + q)
	for sx: float in [-1.0, 1.0]:
		g.paint = IRON
		g.beam(Vector3(o.x + sx * 1.9, -0.6, Root.LIFT.z + 1.3), Vector3(o.x + sx * 1.9, 2.3, Root.LIFT.z + 1.3), 0.12)
		_lamp(g, f, Vector3(o.x + sx * 1.9, 2.3, Root.LIFT.z + 1.3))


## A small square lantern standing on `p`.
static func _lamp(g: Geo, f: Geo, p: Vector3, k: float = 1.0) -> void:
	f.paint = WARM
	f.at(Vector3(0.2, 0.28, 0.2) * k, p + Vector3(0, 0.18, 0) * k)
	g.paint = IRON
	g.at(Vector3(0.3, 0.06, 0.3) * k, p + Vector3(0, 0.02, 0) * k)
	g.at(Vector3(0.34, 0.08, 0.34) * k, p + Vector3(0, 0.36, 0) * k)


## A window in a wall that looks along +z of `t`: a frame, glazing bars, light behind.
static func _window(g: Geo, f: Geo, t: Transform3D, s: Vector2) -> void:
	f.paint = Color(1.0, 0.5, 0.18, 0.1)
	f.box(Vector3(s.x, s.y, 0.04), t)
	g.paint = IRON
	for sx: float in [-0.5, 0.0, 0.5]:
		g.box(Vector3(0.09 if sx != 0.0 else 0.05, s.y + 0.1, 0.12), t * Transform3D(Basis(), Vector3(s.x * sx, 0, 0.02)))
	for sy: float in [-0.5, -0.12, 0.2]:
		g.box(Vector3(s.x, 0.05, 0.1), t * Transform3D(Basis(), Vector3(0, s.y * sy, 0.02)))
	g.paint = STONE
	g.box(Vector3(s.x + 0.3, 0.2, 0.2), t * Transform3D(Basis(), Vector3(0, s.y * 0.5 + 0.08, 0.02)))
	g.box(Vector3(s.x + 0.3, 0.12, 0.26), t * Transform3D(Basis(), Vector3(0, -s.y * 0.5 - 0.05, 0.04)))


## Timber boards across x, their top at p.y.
static func _boards(g: Geo, p: Vector3, wide: float, long: float, on := Transform3D.IDENTITY) -> void:
	var m: int = roundi(long / 0.34)
	for i: int in m:
		var col: Color = TIMBER.darkened(0.25 * fposmod(i * 0.618, 1.0))
		col.a = TIMBER.a
		g.paint = col
		g.box(Vector3(wide, 0.06, long / m - 0.025), on * Transform3D(Basis(), p + Vector3(0, -0.03, ((i + 0.5) / m - 0.5) * long)))


## An upright wheel with a groove and spokes, its axle along z.
static func _sheave(g: Geo, p: Vector3, r: float) -> void:
	g.paint = YELLOW
	g.lathe(PackedVector3Array([Vector3(r - 0.26, -0.13, 0), Vector3(r, -0.13, 1), Vector3(r - 0.08, 0.0, 0), Vector3(r, 0.13, 1), Vector3(r - 0.26, 0.13, 0), Vector3(r - 0.26, -0.13, 0)]), 28,
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p))
	for k: int in 4:
		var d := Vector3(cos(PI * k / 4.0), sin(PI * k / 4.0), 0) * (r - 0.2)
		g.beam(p - d, p + d, 0.12)
	g.drum(p - Vector3(0, 0, 0.17), p + Vector3(0, 0, 0.17), 0.34)


## A shoe that carries the cable at `p` from its left side, so that the trolley's hook goes by on the right; it hangs
## `up` metres under a girder.
static func shoe(g: Geo, p: Vector3, dir: Vector3, up: float) -> void:
	var left: Vector3 = Vector3.UP.cross(dir).normalized()
	g.paint = YELLOW
	g.beam(p + left * 0.75 + Vector3(0, up, 0), p + left * 0.75 - Vector3(0, 0.12, 0), 0.2)
	g.beam(p + left * 0.75 - Vector3(0, 0.16, 0), p + left * 0.06 - Vector3(0, 0.16, 0), 0.16)
	g.paint = IRON
	g.beam(p - dir * 0.7 - Vector3(0, 0.13, 0) + left * 0.04, p + dir * 0.7 - Vector3(0, 0.13, 0) + left * 0.04, 0.16, 0.1)


# --- the pylons and their wheels --------------------------------------------------------------------------

static func _pylon(g: Geo, f: Geo, p: Vector3) -> void:
	var gy: float = ground(p.x, p.y)
	var o := Vector3(p.x, 0, p.y)
	var lv := PackedVector2Array()
	for k: int in 4:
		var u: float = k / 3.0
		lv.append(Vector2(lerpf(gy + 0.3, WAIST, 1.0 - (1.0 - u) * (1.0 - u * 0.12)), lerpf(FOOT, MAST, u)))
	var ups: int = roundi((p.z - WAIST) / 3.0)
	for k: int in range(1, ups + 1):
		lv.append(Vector2(WAIST + (p.z - WAIST) * k / ups, MAST))
	_lattice(g, o, lv, 0.42, 0.17, OXIDE, OXIDE)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_footing(g, o + Vector3(sx * FOOT, 0, sz * FOOT), 1.7, 0.5)
			g.paint = OXIDE  # a plate boot round each foot
			g.beam(o + Vector3(sx * FOOT, gy + 0.5, sz * FOOT), o + Vector3(sx * (FOOT - 0.26), gy + 2.0, sz * (FOOT - 0.26)), 0.62)
	# A ladder up one side.
	g.paint = IRON
	var a := Vector3(p.x + 0.25, gy, p.y + FOOT + 0.12)
	var b := Vector3(p.x + 0.25, WAIST, p.y + MAST + 0.32)
	var c := Vector3(b.x, p.z, b.z)
	for sx: float in [0.0, 0.5]:
		g.beam(a + Vector3(sx - 0.25, 0, 0), b + Vector3(sx - 0.25, 0, 0), 0.07)
		g.beam(b + Vector3(sx - 0.25, 0, 0), c + Vector3(sx - 0.25, 0, 0), 0.07)
	# Its top: a stout cap, a low roof and a lamp.
	g.at(Vector3(3.3, 0.35, 3.3), Vector3(p.x, p.z + 0.1, p.y), 0.05)
	g.paint = OXIDE
	g.lathe(PackedVector3Array([Vector3(2.15, 0, 0), Vector3(2.2, 0.12, 1), Vector3(0.5, 1.15, 1), Vector3(0.0, 1.2, 0)]), 4, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(p.x, p.z + 0.25, p.y)))
	_lamp(g, f, Vector3(p.x, p.z + 1.4, p.y), 1.9)
	# The collars that the wheels rest on.
	for w: Vector3 in Path.WHEELS:
		if w.x == p.x and w.y == p.y:
			g.paint = IRON
			g.lathe(PackedVector3Array([Vector3(1.5, -1.1, 0), Vector3(RING + 0.1, -0.62, 1), Vector3(RING + 0.1, -0.42, 1), Vector3(1.2, -0.42, 0)]), 20, Transform3D(Basis(), Vector3(p.x, w.z, p.y)))
	for sz: float in [-1.0, 1.0]:  # two small lamps at its foot, to find it in the dark
		_lamp(g, f, Vector3(p.x + 2.2 * sz, gy + 0.62, p.y + FOOT + 0.5), 1.3)
		g.paint = STONE
		g.at(Vector3(0.6, 1.9, 0.6), Vector3(p.x + 2.2 * sz, gy - 0.33, p.y + FOOT + 0.5), 0.04)


## The furnace that stage 2 puts between a pylon's feet, and its flue up through the mast.
static func _hearth(g: Geo, f: Geo, p: Vector3) -> void:
	var gy: float = ground(p.x, p.y)
	var o := Vector3(p.x, gy, p.y)
	g.paint = BRICK
	g.at(Vector3(3.5, 5.0, 3.5), o + Vector3(0, 0.9, 0), 0.1)
	g.lathe(PackedVector3Array([Vector3(2.3, 3.4, 0), Vector3(1.5, 5.0, 0), Vector3(0.72, 6.6, 1), Vector3(0.72, 6.9, 0)]), 12, Transform3D(Basis(), o))
	g.paint = IRON
	for y: float in [0.35, 2.9, 3.4]:
		g.at(Vector3(3.66, 0.2, 3.66), o + Vector3(0, y, 0), 0.04)
	g.paint = CREAM
	g.tube(PackedVector3Array([o + Vector3(0, 6.6, 0), Vector3(p.x, p.z - 0.05, p.y)]), 0.62, 0.52, 12, false)
	g.paint = IRON
	for k: int in 5:
		var y: float = 9.0 + k * 4.4
		if y < p.z - 1.0:
			g.tube(PackedVector3Array([Vector3(p.x, y, p.y), Vector3(p.x, y + 0.3, p.y)]), 0.74, 0.74, 12)
	# On the cap a lantern house: ember panes all round under a cream hood, the flue's cowl on top.
	var c := Vector3(p.x, p.z + 1.0, p.y)
	g.paint = IRON
	g.lathe(PackedVector3Array([Vector3(1.5, 0, 0), Vector3(1.55, 0.3, 1), Vector3(1.2, 0.36, 0)]), 8, Transform3D(Basis(), c))
	g.paint = CREAM
	g.lathe(PackedVector3Array([Vector3(1.3, 2.3, 0), Vector3(1.75, 2.3, 1), Vector3(1.7, 2.5, 1), Vector3(0.6, 3.5, 0), Vector3(0.5, 4.3, 0), Vector3(0.8, 4.5, 1), Vector3(0.0, 5.0, 0)]), 8, Transform3D(Basis(), c))
	f.paint = Color(1.0, 0.42, 0.1, 0.5)
	f.lathe(PackedVector3Array([Vector3(1.12, 0.3, 0), Vector3(1.12, 2.35, 0)]), 8, Transform3D(Basis(), c))
	g.paint = IRON
	for k: int in 8:
		var d := Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * 1.2
		g.beam(c + d + Vector3(0, 0.2, 0), c + d + Vector3(0, 2.4, 0), 0.13)
	for k: int in 4:
		_fire_mouth(g, f, Transform3D(Basis(Vector3.UP, PI * 0.5 * k), o + Vector3(0, 1.55, 0)) * Transform3D(Basis(), Vector3(0, 0, 1.76)), 1.05)


## An arched furnace mouth in a wall that looks along +z of `t`, its middle at the origin, behind a grate.
static func _fire_mouth(g: Geo, f: Geo, t: Transform3D, k: float) -> void:
	var fan := PackedVector2Array([Vector2(-0.8, -0.75), Vector2(0.8, -0.75)])
	for i: int in 9:
		fan.append(Vector2(cos(PI * i / 8.0) * 0.8, 0.1 + sin(PI * i / 8.0) * 0.7))
	f.paint = FIRE
	for i: int in range(1, fan.size() - 1):
		f.quad(t * _f3(fan[0] * k, 0.03), t * _f3(fan[i] * k, 0.03), t * _f3(fan[i + 1] * k, 0.03), t * _f3(fan[i + 1] * k, 0.03), t.basis.z.normalized())
	g.paint = STONE
	for i: int in range(1, fan.size()):
		var a: Vector2 = fan[i]
		var b: Vector2 = fan[(i + 1) % fan.size()]
		g.beam(t * _f3(a * k * 1.08, 0.05), t * _f3(b * k * 1.08, 0.05), 0.24, 0.24)
	g.paint = IRON
	for x: float in [-0.48, -0.16, 0.16, 0.48]:
		g.beam(t * _f3(Vector2(x, -0.75) * k, 0.1), t * _f3(Vector2(x, 0.62) * k, 0.1), 0.07)
	g.beam(t * _f3(Vector2(-0.8, -0.1) * k, 0.1), t * _f3(Vector2(0.8, -0.1) * k, 0.1), 0.08)


static func _f3(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


## One wheel, its groove at y = 0: the cable lies in it from outside. The upper groove is the carrier's.
static func _wheel_mesh(low: bool) -> ArrayMesh:
	var g := Geo.new()
	var seg: int = 40 if low else 64
	g.paint = IRON
	g.lathe(PackedVector3Array([Vector3(RIM - 0.42, -0.34, 0), Vector3(RIM + 0.16, -0.34, 1), Vector3(RIM + 0.16, -0.24, 1), Vector3(RIM, -0.08, 0), Vector3(RIM, 0.1, 0), Vector3(RIM + 0.06, 0.24, 1),
		Vector3(RIM + 0.02, 0.62, 1), Vector3(RIM - 0.19, 0.8, 0), Vector3(RIM - 0.19, 1.0, 0), Vector3(RIM - 0.04, 1.16, 1), Vector3(RIM - 0.42, 1.16, 1), Vector3(RIM - 0.42, -0.34, 0)]), seg, Transform3D.IDENTITY)
	g.lathe(PackedVector3Array([Vector3(RING, -0.42, 0), Vector3(RING + 0.3, -0.42, 1), Vector3(RING + 0.3, 0.7, 1), Vector3(RING, 0.7, 1), Vector3(RING, -0.42, 0)]), 28, Transform3D.IDENTITY)
	g.lathe(PackedVector3Array([Vector3(RING - 0.05, 2.9, 0), Vector3(RING + 0.2, 2.9, 1), Vector3(RING + 0.2, 3.3, 1), Vector3(RING - 0.05, 3.3, 1), Vector3(RING - 0.05, 2.9, 0)]), 28, Transform3D.IDENTITY)
	for k: int in 12:
		var d := Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0))
		var e := Vector3(cos(TAU * (k + 1) / 12.0), 0, sin(TAU * (k + 1) / 12.0))
		g.paint = OXIDE
		g.beam(d * RING + Vector3(0, 0.12, 0), d * (RIM - 0.3) + Vector3(0, 0.12, 0), 0.2, 0.34)
		g.beam(d * (RING + 0.1) + Vector3(0, 0.6, 0), d * (RING + 0.1) + Vector3(0, 3.0, 0), 0.16)
		g.paint = IRON
		g.beam(d * (RING + 0.1) + Vector3(0, 3.1, 0), d * (RIM - 0.35) + Vector3(0, 1.1, 0), 0.09)
		g.beam(d * 5.1 + Vector3(0, 0.14, 0), e * 5.1 + Vector3(0, 0.14, 0), 0.12, 0.2)
		g.beam(d * 5.1 + Vector3(0, 0.2, 0), d * 5.1 + Vector3(0, 2.0, 0), 0.07)
	return g.commit()


static func _wheels(old: Node3D, fresh: Node3D, root: Root, stage: int, low: bool) -> void:
	for w: Vector3 in Path.WHEELS:
		root.wheel_at.append(Vector3(w.x, w.z, w.y))
	var iron: MultiMeshInstance3D = _multi(old, _wheel_mesh(low), "Wheels", root.wheel_at.size())
	iron.material_override = KitMat.paint_vc("repaired")
	root.wheels.append(iron.multimesh)
	if stage == 2:
		var g := Geo.new()
		for k: int in 12:
			g._seed = k / 12.0
			for part: int in 2:  # inside and outside the middle hoop
				var r0: float = RING + 0.42 if part == 0 else 5.22
				var r1: float = 4.98 if part == 0 else RIM - 0.52
				var a0: float = TAU * k / 12.0
				var a1: float = TAU * (k + 1) / 12.0
				var c: Array[Vector3] = []
				for q: Vector2 in [Vector2(a0, r0), Vector2(a1, r0), Vector2(a1, r1), Vector2(a0, r1)]:
					var mid: float = (a0 + a1) * 0.5
					c.append(Vector3(cos(q.x), 0, sin(q.x)) * q.y + Vector3(-sin(q.x), 0, cos(q.x)) * (0.13 if q.x < mid else -0.13) + Vector3(0, 0.16, 0))
				var u0: float = inverse_lerp(RING, RIM, r0)
				var u1: float = inverse_lerp(RING, RIM, r1)
				g.quad(c[0], c[1], c[2], c[3], Vector3.UP, PackedVector2Array([Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0)]))
		var panes: MultiMeshInstance3D = _multi(fresh, g.commit(), "Panes", root.wheel_at.size())
		var m := ShaderMaterial.new()
		m.shader = PANE
		panes.material_override = m
		root.night_mats.append(m)
		root.wheels.append(panes.multimesh)
		var bulbs := Geo.new()
		bulbs.paint = Color(1.0, 0.6, 0.27, 0.15)
		for k: int in 12:
			var d := Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0)) * (RIM - 0.28)
			bulbs.lathe(PackedVector3Array([Vector3(0.0, -0.3, 0), Vector3(0.12, -0.22, 0), Vector3(0.15, -0.08, 0), Vector3(0.09, 0.06, 0)]), 8, Transform3D(Basis(), d + Vector3(0, -0.4, 0)))
		var lamps: MultiMeshInstance3D = _multi(fresh, bulbs.commit(), "Bulbs", root.wheel_at.size())
		lamps.material_override = root.night_mats[0]
		lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.wheels.append(lamps.multimesh)
	root.turn_wheels()


static func _multi(parent: Node3D, mesh: Mesh, name_: String, count: int, custom: bool = false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.name = name_
	mi.multimesh = mm
	parent.add_child(mi)
	return mi


# --- the cables --------------------------------------------------------------------------------------------

static func _on_wheel(s: float, more: float = 0.0) -> bool:
	for w: Dictionary in Path.data()["wheels"]:
		if s > float(w["from"]) - more and s < float(w["to"]) + more:
			return true
	return false


## The track cable that the trolley runs on, a carrier over it, and droppers between the two on the left.
static func _cables(g: Geo, low: bool) -> void:
	var w: PackedVector3Array = Path.data()["wire"]
	var ds: float = Path.data()["ds"]
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	var i: int = 0
	while i < w.size():
		var f: Transform3D = Path.wire(i * ds)
		a.append(w[i])
		b.append(w[i] + Vector3(f.basis.x.x, 0, f.basis.x.z).normalized() * CARRIER.x + Vector3(0, CARRIER.y, 0))
		if i == w.size() - 1:
			break
		i = mini(i + (2 if _on_wheel(i * ds, 5.0) else 5), w.size() - 1)
	g.paint = IRON
	g.tube(a, 0.075, 0.075, 5 if low else 6)
	g.tube(b, 0.055, 0.055, 4 if low else 5)
	var s: float = 9.0
	while s < Path.length() - 7.0:
		if not _on_wheel(s, 1.0):
			var f: Transform3D = Path.wire(s)
			var l: Vector3 = Vector3(f.basis.x.x, 0, f.basis.x.z).normalized() * CARRIER.x
			g.beam(f.origin + l + Vector3(0, CARRIER.y, 0), f.origin + l - Vector3(0, 0.1, 0), 0.05)
			g.beam(f.origin + l - Vector3(0, 0.08, 0), f.origin - Vector3(0, 0.08, 0), 0.06)
		s += 3.0


## Stage 2: a lantern on the carrier every few metres.
static func _lanterns(parent: Node3D, root: Root, low: bool) -> void:
	var at: Array[Transform3D] = []
	var way := PackedFloat32Array()
	var s: float = 9.0
	while s < Path.length() - 7.0:
		var f: Transform3D = Path.wire(s)
		var r: Vector3 = Vector3(f.basis.x.x, 0, f.basis.x.z).normalized()
		at.append(Transform3D(Basis(r, Vector3.UP, r.cross(Vector3.UP)).scaled(Vector3.ONE * 1.3), f.origin + r * CARRIER.x + Vector3(0, CARRIER.y, 0)))
		way.append(s)
		s += 9.0 if low else 6.0
	var g := Geo.new()
	g.paint = IRON
	g.at(Vector3(0.34, 0.07, 0.34), Vector3(0, 0.09, 0))
	g.lathe(PackedVector3Array([Vector3(0.3, 0.6, 0), Vector3(0.31, 0.65, 1), Vector3(0.06, 0.82, 1), Vector3(0, 0.83, 0)]), 8, Transform3D.IDENTITY)
	for k: int in 4:
		var d := Vector3(cos(PI * (0.25 + 0.5 * k)), 0, sin(PI * (0.25 + 0.5 * k))) * 0.21
		g.beam(d + Vector3(0, 0.1, 0), d + Vector3(0, 0.62, 0), 0.035)
	var f := Geo.new()
	f.lathe(PackedVector3Array([Vector3(0.12, 0.12, 0), Vector3(0.19, 0.24, 0), Vector3(0.2, 0.44, 0), Vector3(0.13, 0.6, 0)]), 8, Transform3D.IDENTITY)
	var body: MultiMeshInstance3D = _multi(parent, g.commit(), "LanternIron", at.size())
	body.material_override = KitMat.paint_vc("repaired")
	var glass: MultiMeshInstance3D = _multi(parent, f.commit(), "Lanterns", at.size(), true)
	var m := ShaderMaterial.new()
	m.shader = LAMP
	glass.material_override = m
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.lamp_mat = m
	root.night_mats.append(m)
	for i: int in at.size():
		body.multimesh.set_instance_transform(i, at[i])
		glass.multimesh.set_instance_transform(i, at[i])
		glass.multimesh.set_instance_custom_data(i, Color(way[i], 0, 0, 0))


# --- what moves with him ------------------------------------------------------------------------------------

## The freight lift: an open platform with a frame, on the guides of the tower. Its floor is the car's y = 0.
static func _lift_car(parent: Node3D, root: Root) -> void:
	var car := Node3D.new()
	car.name = "LiftCar"
	car.position = Root.LIFT
	parent.add_child(car)
	root.lift_car = car
	var g := Geo.new()
	g.paint = IRON
	g.at(Vector3(2.5, 0.12, 2.5), Vector3(0, -0.1, 0), 0.03)
	_boards(g, Vector3.ZERO, 2.4, 2.4)
	g.paint = HAZARD
	g.at(Vector3(2.56, 0.16, 0.08), Vector3(0, -0.09, 1.27))
	for sx: float in [-1.0, 1.0]:
		g.paint = HAZARD
		g.at(Vector3(0.08, 0.16, 2.5), Vector3(sx * 1.27, -0.09, 0))
		g.paint = YELLOW
		g.beam(Vector3(sx * 1.17, 0, -1.12), Vector3(sx * 1.17, 2.7, -1.12), 0.14)
		g.beam(Vector3(sx * 1.17, 2.6, -1.12), Vector3(sx * 1.17, 0.95, 1.12), 0.09)
		_rail(g, PackedVector3Array([Vector3(sx * 1.17, 0, -1.1), Vector3(sx * 1.17, 0, 0.0), Vector3(sx * 1.17, 0, 1.15)]), 0.95)
	g.beam(Vector3(-1.24, 2.7, -1.12), Vector3(1.24, 2.7, -1.12), 0.18, 0.24)
	g.paint = IRON
	g.beam(Vector3(0, 2.7, -1.12), Vector3(0, 3.1, -1.12), 0.2)
	_paint(car, null, g, "Cage")


## The seat he rides in, the hook that holds it and the carriage on the cable. The car's origin is under his feet.
static func _trolley(parent: Node3D, fresh: Node3D, root: Root, stage: int) -> void:
	var car := Node3D.new()
	car.name = "Trolley"
	car.set_meta("seat", Vector3(0, 0.02, 0))
	var w: Transform3D = Path.wire(0.0)
	car.transform = Transform3D(Basis.looking_at((-w.basis.z * Vector3(1, 0, 1)).normalized()), Path.feet(0.0))
	parent.add_child(car)
	root.car = car
	var g := Geo.new()
	g.paint = YELLOW
	var top: float = Root.PIVOT
	for sx: float in [-1.0, 1.0]:  # a slim hoop at each side of him, from the foot plate up to the bar
		g.tube(PackedVector3Array([Vector3(sx * 0.4, -0.02, -0.2), Vector3(sx * 0.5, 0.05, -0.02), Vector3(sx * 0.56, 0.5, 0.24), Vector3(sx * 0.54, 1.1, 0.26), Vector3(sx * 0.42, 1.55, 0.14), Vector3(sx * 0.2, top - 0.06, 0.03), Vector3(0, top, 0)]), 0.036, 0.036, 6)
	g.tube(PackedVector3Array([Vector3(-0.56, 0.5, 0.24), Vector3(0.56, 0.5, 0.24)]), 0.03, 0.03, 6)
	g.paint = IRON
	g.at(Vector3(0.86, 0.045, 0.5), Vector3(0, -0.02, 0.0), 0.02)
	g.at(Vector3(0.62, 0.07, 0.3), Vector3(0, 0.47, 0.36), 0.03)
	g.paint = OXIDE
	g.box(Vector3(0.7, 0.26, 0.05), Transform3D(Basis(Vector3.RIGHT, -0.14), Vector3(0, 0.74, 0.5)), 0.02)
	g.beam(Vector3(-0.3, 0.45, 0.46), Vector3(-0.3, 0.72, 0.5), 0.04)
	g.beam(Vector3(0.3, 0.45, 0.46), Vector3(0.3, 0.72, 0.5), 0.04)
	g.paint = HAZARD
	g.at(Vector3(0.88, 0.07, 0.04), Vector3(0, -0.02, -0.26))
	_paint(car, null, g, "Seat", "restored")
	# The hook: hangs from the cable (y = 0) down to the bar, on the right of the cable until it is under it.
	var h := Geo.new()
	h.paint = IRON
	h.tube(PackedVector3Array([Vector3(0.2, 0.2, 0), Vector3(0.2, -0.2, 0), Vector3(0.12, -0.36, 0), Vector3(0, -0.46, 0), Vector3(0, top - Path.HANG + 0.45, 0)]), 0.045, 0.05, 7)
	var hang := Node3D.new()
	hang.name = "Rod"
	car.add_child(hang)
	_paint(hang, null, h, "Mesh", "restored")
	root.hanger = hang
	var k := Geo.new()
	k.paint = YELLOW
	k.at(Vector3(0.24, 0.34, 0.3), Vector3(0, 0.5, 0), 0.04)
	k.paint = IRON
	var hook := PackedVector3Array([Vector3(0, 0.36, 0), Vector3(0, 0.2, 0)])
	for i: int in 9:
		var a: float = lerpf(PI * 0.5, -PI * 0.95, i / 8.0)
		hook.append(Vector3(0, 0.03 + sin(a) * 0.12, cos(a) * 0.12))
	k.tube(hook, 0.05, 0.024, 7)
	root.hook = Node3D.new()
	root.hook.name = "Hook"
	car.add_child(root.hook)
	_paint(root.hook, null, k, "Mesh", "restored")
	var c := Geo.new()
	c.paint = OXIDE
	c.box(Vector3(0.05, 0.26, 1.0), Transform3D(Basis(), Vector3(0.2, 0.22, 0)), 0.015)
	for z: float in [-0.34, 0.34]:
		c.paint = IRON
		c.tube(PackedVector3Array([Vector3(-0.06, 0.24, z), Vector3(0.06, 0.24, z)]), 0.17, 0.17, 14)
		c.paint = CREAM
		c.tube(PackedVector3Array([Vector3(-0.075, 0.24, z), Vector3(0.24, 0.24, z)]), 0.05, 0.05, 8)
	var run := Node3D.new()
	run.name = "Carriage"
	car.add_child(run)
	_paint(run, null, c, "Mesh", "restored")
	root.carriage = run
	if stage == 2:  # a lantern on the back of the seat
		var f := Geo.new()
		f.paint = Color(1.0, 0.6, 0.26, 0.35)
		f.at(Vector3(0.16, 0.16, 0.05), Vector3(0, 0.74, 0.55))
		_shine(car, f, root.night_mats[0], "Lantern")
	root._rest()


# --- the night ---------------------------------------------------------------------------------------------

static func _wash(root: Root, stage: int) -> void:
	var at: PackedVector4Array = []
	var tone: PackedVector4Array = []
	var add := func(p: Vector3, reach: float, c: Color, k: float) -> void:
		at.append(Vector4(p.x, p.y, p.z, reach))
		tone.append(Vector4(c.r * k, c.g * k, c.b * k, 0.0))
	var fire := Color(1.0, 0.46, 0.16)
	var warm := Color(1.0, 0.62, 0.32)
	var o: Vector3 = Root.TOWER
	add.call(o + Vector3(0, 6.5, 0), 20.0, warm, 7.0)
	add.call(Root.LIFT + Vector3(0, 2.6, 3.2), 14.0, warm, 4.0)
	add.call(o + Vector3(0, 21.0, 0), 13.0, warm, 3.5)
	add.call(o + Vector3(0, 34.0, 0), 11.0, warm, 6.0)
	add.call(Vector3(Works.X0, 1.6, -8.0), 13.0, fire, 5.0)
	add.call(Vector3(Works.X0, 1.6, 2.0), 17.0, fire, 5.0)
	add.call(Vector3(Works.X0, 1.6, 12.0), 15.0, fire, 5.0)
	add.call(Vector3(Works.X0, 3.4, 31.0), 10.0, warm, 4.0)
	add.call(Vector3(Works.X0, 3.2, 39.0), 9.0, warm, 4.0)
	add.call(Vector3(Works.X0, 11.0, Path.CRANE_Z), 11.0, fire, 2.6)
	for p: Vector3 in PYLONS:
		var y: float = ground(p.x, p.y)
		if stage == 1:
			add.call(Vector3(p.x, y + 2.2, p.y + 5.6), 18.0, warm, 6.0)
			add.call(Vector3(p.x, p.z - 5.0, p.y), 14.0, warm, 6.0)
		else:
			add.call(Vector3(p.x, y + 2.2, p.y + 5.6), 15.0, fire, 5.0)
			add.call(Vector3(p.x, y + 8.5, p.y), 15.0, fire, 9.0)
			add.call(Vector3(p.x, p.z - 6.0, p.y), 15.0, fire, 7.0)
	root.wash = _wash_mat(root, at, tone)
	# The wheels are copies of one mesh: their own two lamps, over and under the hub.
	var ring := _wash_mat(root, [Vector4(0, 4.2, 0, 13.0), Vector4(0, -4.0, 0, 13.0)], [Vector4(1.0, 0.6, 0.3, 0) * (4.0 if stage == 1 else 5.0), Vector4(1.0, 0.5, 0.2, 0) * (4.0 if stage == 1 else 6.0)])
	(root.find_child("Wheels", true, false) as Node).set_meta("wash", ring)
	root.washed.append(root.find_child("Wheels", true, false))


static func _wash_mat(root: Root, at: PackedVector4Array, tone: PackedVector4Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WASH
	m.set_shader_parameter("lamps", at.size())
	at.resize(24)
	tone.resize(24)
	m.set_shader_parameter("lamp", at)
	m.set_shader_parameter("tone", tone)
	root.night_mats.append(m)
	return m


static func _lights(parent: Node3D, root: Root, stage: int, low: bool) -> void:
	var fire := Color(1.0, 0.4, 0.13)
	var spots: Array = [[Vector3(Works.X0, 2.4, 6.0), fire, 14.0, 2.6], [Vector3(Works.X0, 3.0, 31.5), Root.AMBER, 9.0, 1.4]]
	if not low:
		spots.append([Vector3(Works.X0, 2.4, -6.0), fire, 14.0, 2.6])
		if stage == 2:
			spots.append([Vector3(-26.0, 2.2, 23.0), fire, 11.0, 2.0])
	for i: int in spots.size():
		parent.add_child(_light(root, "Light%d" % i, spots[i]))
	if not low:  # one goes up with the lift
		root.lift_car.add_child(_light(root, "LiftLight", [Vector3(0.4, 2.6, 1.9), Root.AMBER, 9.0, 1.6]))
	if not low:  # and one goes with him, so that he is seen in the dark between the towers
		root.car.add_child(_light(root, "Lantern", [Vector3(0.7, 1.7, 1.0), Root.AMBER, 5.0, 1.1]))


static func _light(root: Root, name_: String, q: Array) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = name_
	l.position = q[0]
	l.light_color = q[1]
	l.omni_range = q[2]
	l.set_meta("full", q[3])
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 140.0
	l.distance_fade_length = 40.0
	root.lights.append(l)
	return l
