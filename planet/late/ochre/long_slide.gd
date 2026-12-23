extends RefCounted
## [late] The Long Slide: a chute of amber glass from the gallery of Ochre's Night Sun (night_sun.gd) round the
## tower and out to the yard, with a lift up. Lumi rides it (systems/late/late_ride.gd). Same origin as the tower:
## the ground at y = 0, +Z towards the yard; the tower keeps within 11 m of its axis between 12 and 56 m up.
##   stage 1  The Glass Chute: the glass, its steel, the supports, the lift, the decks
##   stage 2  The Lit Run: lights in the rims that run ahead of him, two etched tunnels, a splash pool
## The line itself is long_slide_path.gd; the root's script (what the ride asks for) long_slide_root.gd.

const Path := preload("long_slide_path.gd")
const Geo := preload("long_slide_mesh.gd")
const Root := preload("long_slide_root.gd")
const GLASS := preload("long_slide_glass.gdshader")
const LIGHT := preload("long_slide_light.gdshader")

const R: float = 0.95          # the half pipe, inside
const WALL: float = 0.05       # its glass
const OPEN: float = 84.0       # degrees up each side
const PANEL: float = 2.7       # a sheet; a rib at every joint
const KEEL: float = -0.62      # the spine under the glass
## The tunnels of stage 2: [from, to] along the line, on whole sheets. High enough for the camera behind him.
const TUNNELS: Array[Vector2] = [Vector2(24.3, 43.2), Vector2(164.7, 183.6)]
const TUNNEL_R: float = 1.72
const TUNNEL_Y: float = 1.95
const LIFT := Root.LIFT        # beside the tower's front steps, inside the glass's first turn
const GANG: float = Root.GANG  # m from the car's middle to the start deck's corner
const TIES: Array[Vector2] = [Vector2(14.3, 5.5), Vector2(28.1, 4.4), Vector2(43.1, 3.8)]  # height, metres from the axis
const DECK_Y: float = 58.0
const LAND_Y: float = 0.4
const RAMP_L: float = 6.4      # most of it is in the ground
const POOL := Vector2(40.6, 45.9)   # z from, to
const DEEP: float = 1.6             # footings go this far under the ground's own fall
const GLOBE_R: float = 1564.0      # Ochre: the ground is 0.7 m lower at the landing deck
const WHITE := Color(0.86, 0.83, 0.76, 0.0)
const OCHRE := Color(0.6, 0.23, 0.1, 0.0)
const STEEL := Color(0.23, 0.15, 0.11, 0.0)   # the dark bronze of everything that carries
const STONE := Color(0.62, 0.5, 0.38, 0.0)     # footings
const TIMBER := Color(0.62, 0.42, 0.26, 0.3)   # the kit's weathered timber (KitMat.WOOD_FLAG)


static func build(stage: int, opts: Dictionary) -> Node3D:
	stage = clampi(stage, 1, 2)
	var low: bool = opts.get("low", false)
	var root: Root = Root.new()
	root.name = "LongSlide"
	root.stage = stage
	var fresh := Node3D.new()
	fresh.name = "New"
	root.add_child(fresh)
	var old: Node3D = fresh if stage == 1 else root
	var total: float = Path.length()
	# Where the glass ends: over the deck, or at the pool.
	var glass_end: float = total - (1.6 if stage == 1 else 4.4)
	_glass(old, root, glass_end, low)
	_steel(old, glass_end, stage)
	_ribs(old, glass_end)
	_lift(old, root)
	if stage == 2:
		_rim_lights(fresh, root, glass_end)
		_tunnels(fresh, root, low)
		_pool(fresh, root)
		_lamps(fresh, root, low)
	_solid(old, stage, glass_end)
	root.set_meta("console", Vector3(4.6, 0.0, 47.6))
	root.set_meta("top", Vector3(0.0, 61.0, 6.0))
	return root


# --- the glass --------------------------------------------------------------------------------------

## How far the walls stand open at `s` (degrees up each side): they lower at the start and at the spout.
static func _open_at(s: float, glass_end: float) -> float:
	return lerpf(34.0, OPEN, smoothstep(0.0, 2.6, s) * (1.0 - smoothstep(glass_end - 5.0, glass_end - 0.4, s)))


static func _stations(from: float, to: float, step: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var k: int = maxi(1, roundi((to - from) / step))
	for i: int in k + 1:
		out.append(lerpf(from, to, float(i) / k))
	return out


static func _glass_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLASS
	m.set_shader_parameter("panel_m", PANEL)
	return m


static func _glass(parent: Node3D, root: Root, glass_end: float, low: bool) -> void:
	var m: ShaderMaterial = _glass_mat()
	root.glass.append(m)
	var across: int = 10 if low else 14
	# In lengths, so that the far side of a turn is drawn before the near one.
	var runs: int = 8
	for q: int in runs:
		var a: float = roundf(glass_end / runs * q / PANEL) * PANEL
		var b: float = roundf(glass_end / runs * (q + 1) / PANEL) * PANEL if q < runs - 1 else glass_end
		var sk := Geo.new()
		var st: PackedFloat32Array = _stations(a, b, 1.35 if low else 0.9)
		for shell: int in 2:
			var r: float = R + WALL * shell
			var base: int = sk.v.size()
			for s: float in st:
				var f: Transform3D = Path.frame(s)
				var op: float = deg_to_rad(_open_at(s, glass_end))
				for k: int in across + 1:
					var u: float = float(k) / across * 2.0 - 1.0
					var th: float = u * op
					var d := Vector3(sin(th), -cos(th), 0.0)
					sk._vert(f * (Vector3(0, R, 0) + d * r), (f.basis * d) * (1.0 if shell == 1 else -1.0), 0.0, Vector2(s, u * op / deg_to_rad(OPEN)))
			sk._rows(base, across + 1, st.size(), shell == 1)
		var mi := MeshInstance3D.new()
		mi.name = "Glass%d" % q
		mi.mesh = sk.commit(true)
		_quiet(mi, m)
		parent.add_child(mi)


static var _bright: StandardMaterial3D


static func _mat(key: String) -> Material:
	match key:
		"paint":
			return KitMat.paint_vc("restored")
		"bright":  # the rims: dark polished bronze
			if _bright == null:
				_bright = StandardMaterial3D.new()
				_bright.albedo_color = Color(0.5, 0.3, 0.17)
				_bright.metallic = 0.8
				_bright.roughness = 0.26
			return _bright
	return KitMat.for_key(key, "restored", true)


static func _quiet(mi: MeshInstance3D, m: Material) -> void:
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_collide", true)


# --- the steel --------------------------------------------------------------------------------------

static func _part(parent: Node3D, sk: Geo, name_: String, key: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = sk.commit()
	mi.material_override = _mat(key)
	mi.set_meta("no_collide", true)
	parent.add_child(mi)
	return mi


static func _frames(from: float, to: float, step: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for s: float in _stations(from, to, step):
		out.append(Path.frame(s))
	return out


static func _steel(parent: Node3D, glass_end: float, stage: int) -> void:
	var steel := Geo.new()   # bright: the rims
	var white := Geo.new()   # painted: spine and supports dark, decks pale
	white.paint = WHITE
	for side: float in [-1.0, 1.0]:
		var p := PackedVector3Array()
		for s: float in _stations(0.0, glass_end, 0.45):
			var th: float = deg_to_rad(_open_at(s, glass_end)) * side
			p.append(Path.frame(s) * Vector3(sin(th) * (R + WALL * 0.5), R - cos(th) * (R + WALL * 0.5), 0.0))
		steel.tube(p, 0.052, 0.052, 7)
	white.paint = STEEL
	white.along(_frames(2.1, Path.length() - 12.0, 1.1), Vector2(0, KEEL), 0.14, 8)
	_supports(white)
	white.paint = WHITE
	_start_deck(white, steel)
	_landing(white, steel, stage)
	_part(parent, white, "Frame", "paint")
	_part(parent, steel, "Rims", "bright")


## A hoop of flat steel round the glass at each joint, on two struts to the spine.
static func _ribs(parent: Node3D, glass_end: float) -> void:
	var sk := Geo.new()
	sk.paint = STEEL
	var ro: float = R + WALL + 0.012
	var segs: int = 14
	for face: int in 4:  # outside, front, back; the inside lies on the glass and shows through it
		var base: int = sk.v.size()
		for k: int in segs + 1:
			var th: float = deg_to_rad(OPEN + 3.0) * (float(k) / segs * 2.0 - 1.0)
			var d := Vector3(sin(th), -cos(th), 0.0)
			var c := Vector3(0, R, 0)
			var i0: Vector3 = c + d * ro
			var o0: Vector3 = c + d * (ro + 0.11)
			var z := Vector3(0, 0, 0.055)
			match face:
				0:
					sk._vert(o0 - z, d, 0.4)
					sk._vert(o0 + z, d, 0.4)
				1:
					sk._vert(i0 + z, Vector3.BACK, 0.2)
					sk._vert(o0 + z, Vector3.BACK, 0.2)
				2:
					sk._vert(o0 - z, Vector3.FORWARD, 0.2)
					sk._vert(i0 - z, Vector3.FORWARD, 0.2)
				3:
					sk._vert(i0 + z, -d, 0.2)
					sk._vert(i0 - z, -d, 0.2)
		sk._rows(base, 2, segs + 1, face != 3 and face != 0 and false)
	for sx: float in [-1.0, 1.0]:
		var th2: float = deg_to_rad(40.0) * sx
		sk.rod(Vector3(0, KEEL, 0), Vector3(sin(th2) * (ro + 0.03), R - cos(th2) * (ro + 0.03), 0), 0.046, 5)
	sk.rod(Vector3(0, KEEL, 0), Vector3(0, -WALL - 0.02, 0), 0.03, 5)
	var at: Array[Transform3D] = []
	var s: float = PANEL * 2.0
	while s < glass_end - 5.0:
		at.append(Path.frame(s))
		s += PANEL
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sk.commit()
	mm.instance_count = at.size()
	for i: int in at.size():
		mm.set_instance_transform(i, at[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Ribs"
	mmi.multimesh = mm
	mmi.material_override = _mat("paint")
	parent.add_child(mmi)


# --- the supports ----------------------------------------------------------------------------------

## Lattice towers: [where the upper turn rests on it, where the lower one hangs on its side (under 0: none), degrees
## from +Z, metres from the axis, its own turn in degrees, half its width at the ground, the top of its block]. They
## stand between the tower and the lower turn, some on the edge of the tower's terrace, or outside where a tunnel is
## in the way.
const PYLONS: Array[Array] = [[17.8, 135.2, 43.0, 16.5, 43.0, 1.35, 0.42], [34.0, 153.2, 95.0, 13.8, 95.0, 1.15, 0.78], [49.4, 170.4, 151.0, 18.7, 180.0, 1.15, 0.42],
	[63.6, 187.6, -154.0, 12.85, -154.0, 1.15, 0.78], [80.0, 203.2, -99.0, 12.9, -99.0, 1.15, 0.78], [96.6, -1.0, -50.0, 21.8, -50.0, 1.2, 0.42], [113.0, -1.0, -11.0, 21.6, -11.0, 1.3, 0.42]]
const PIERS: Array[float] = [211.5, 222.5, 233.0, 241.5]   # where the chute runs low: a block and a cradle
const FORK: float = 6.4      # m under the upper turn: here a tower opens into its V
const REACH: float = 3.7     # how far along the line the V holds it, each way
const HEAD_W: float = 0.42   # half a tower's width at its head


## Where everything that carries the glass stands: {s, top: its axis at its highest, low: -1 (none is forked over the
## line), w: half its width at the ground, block: the height of its footing, turn: its frame's turn, at: on the ground}.
static func supports() -> Array:
	var out: Array = []
	for q: Array in PYLONS:
		var a: float = deg_to_rad(q[2])
		var up: Vector3 = Path.frame(q[0]) * Vector3(0, KEEL, 0)
		var g := Vector3(sin(a), 0, cos(a)) * float(q[3])
		g.y = _ground(g.x, g.z)
		out.append({"s": q[0], "top": Vector3(g.x, up.y - FORK, g.z), "low": -1, "side": q[1], "w": q[5], "block": q[6], "turn": deg_to_rad(q[4]), "at": g})
	for s: float in PIERS:
		var f: Transform3D = Path.frame(s)
		var k: Vector3 = f * Vector3(0, KEEL, 0)
		out.append({"s": s, "top": k, "low": -1, "side": -2.0, "w": 0.75, "turn": atan2(f.basis.z.x, f.basis.z.z), "at": Vector3(k.x, _ground(k.x, k.z), k.z)})
	return out


## The round planet's ground at (x, z), before its bumps.
static func _ground(x: float, z: float) -> float:
	return -(x * x + z * z) / (2.0 * GLOBE_R)


static func _supports(w: Geo) -> void:
	for q: Dictionary in supports():
		if float(q["side"]) < -1.5:
			_pier(w, q)
		else:
			_pylon(w, q)


## A square lattice tower that narrows to its head, stands on a block with four shoes and opens into a V under the line.
static func _pylon(w: Geo, q: Dictionary) -> void:
	var at: Vector3 = q["at"]
	var turn := Basis(Vector3.UP, float(q["turn"]))
	var h: float = (q["top"] as Vector3).y - at.y
	var w0: float = q["w"]
	var wide := func(y: float) -> float: return lerpf(w0, HEAD_W, pow(clampf(y / h, 0.0, 1.0), 0.6))
	var p := func(i: int, y: float) -> Vector3:
		var e: float = wide.call(y)
		return at + turn * Vector3([-e, e, e, -e][i % 4], y, [-e, -e, e, e][i % 4])
	# Bays about as high as they are wide.
	var ys := PackedFloat32Array([0.75])
	while ys[ys.size() - 1] < h - 1.4:
		ys.append(ys[ys.size() - 1] + maxf(float(wide.call(ys[ys.size() - 1])) * 2.5, 1.5))
	var k: float = (h - 0.75) / (ys[ys.size() - 1] - 0.75)
	for i: int in ys.size():
		ys[i] = 0.75 + (ys[i] - 0.75) * k
	for i: int in 4:
		var leg := PackedVector3Array()
		for y: float in ys:
			leg.append(p.call(i, y))
		w.tube(leg, 0.17, 0.11, 7)
		for n: int in ys.size() - 1:
			w.rod(p.call(i, ys[n]), p.call(i + 1, ys[n + 1]), 0.058, 4)
			w.rod(p.call(i + 1, ys[n]), p.call(i, ys[n + 1]), 0.058, 4)
			w.rod(p.call(i, ys[n + 1]), p.call(i + 1, ys[n + 1]), 0.06, 4)
	# The head, and the V up to the spine.
	var head: Vector3 = at + Vector3(0, h, 0)
	w.box(Vector3(HEAD_W * 2.0 + 0.34, 0.34, HEAD_W * 2.0 + 0.34), Transform3D(turn, head), 0.05)
	_vee(w, head, float(q["s"]), REACH, 0.2, 0.13)
	if float(q["side"]) > 0.0:
		_bracket(w, q, wide)
	# The block it stands on, deep in the ground, with a shoe under each leg.
	var keep: Color = w.paint
	w.paint = STONE
	var b: float = w0 + 0.42
	var high: float = q["block"]
	w.box(Vector3(b * 2.0, DEEP + high, b * 2.0), Transform3D(turn, at + Vector3(0, (high - DEEP) * 0.5, 0)), 0.09)
	w.paint = OCHRE
	for i: int in 4:
		var c: Vector3 = p.call(i, 0.6)
		c.y = at.y + high - 0.42
		w.box(Vector3(0.52, 0.12, 0.52), Transform3D(turn, c + Vector3(0, 0.47, 0)), 0.02)
		w.lathe(PackedVector3Array([Vector3(0.24, 0.5, 0), Vector3(0.24, 0.66, 1), Vector3(0.18, 0.92, 1), Vector3(0.12, 0.94, 1)]), 10, Transform3D(Basis(), c))
	w.paint = keep


## Two tapered arms from `from` to the spine at s - reach and s + reach, tied by a bar, and a short post between.
static func _vee(w: Geo, from: Vector3, s: float, reach: float, r0: float, r1: float) -> void:
	var tips: Array[Vector3] = []
	for sx: float in [-1.0, 1.0]:
		var tip: Vector3 = Path.frame(s + sx * reach) * Vector3(0, KEEL, 0)
		tips.append(tip)
		w.tube(PackedVector3Array([from, tip]), r0, r1, 9)
		w.along(_frames(s + sx * reach - 0.5, s + sx * reach + 0.5, 0.5), Vector2(0, KEEL), 0.21, 10)
	w.rod(from.lerp(tips[0], 0.55), from.lerp(tips[1], 0.55), r1 * 0.7, 6)
	for t: Vector3 in tips:
		w.rod(from.lerp(t, 0.55), Path.frame(s) * Vector3(0, KEEL, 0), r1 * 0.7, 6)


## The lower turn hangs on the tower's side: a V from two legs, and a strut under it.
static func _bracket(w: Geo, q: Dictionary, wide: Callable) -> void:
	var s: float = q["side"]
	var at: Vector3 = q["at"]
	var keel: Vector3 = Path.frame(s) * Vector3(0, KEEL, 0)
	var out: Vector3 = ((keel - at) * Vector3(1, 0, 1)).normalized()
	var side: Vector3 = out.cross(Vector3.UP)
	var fwd: Vector3 = -Path.frame(s).basis.z
	if side.dot(fwd) < 0.0:
		side = -side
	var hi: float = maxf(keel.y - at.y - 1.0, 1.3)
	var lo: float = maxf(hi - 2.2, 1.0)
	for sx: float in [-1.0, 1.0]:
		var tip: Vector3 = Path.frame(s + sx * 2.4) * Vector3(0, KEEL, 0)
		var e: float = wide.call(hi)
		var a: Vector3 = at + Vector3(0, hi, 0) + (out + side * sx) * e
		var e2: float = wide.call(lo)
		var c: Vector3 = at + Vector3(0, lo, 0) + (out + side * sx) * e2
		w.tube(PackedVector3Array([a, tip]), 0.12, 0.085, 8)
		if hi - lo > 0.8:
			w.tube(PackedVector3Array([c, tip]), 0.1, 0.075, 8)
		w.along(_frames(s + sx * 2.4 - 0.4, s + sx * 2.4 + 0.4, 0.4), Vector2(0, KEEL), 0.2, 10)


## Where the chute runs low: a block across it with two stout arms up to its hoops.
static func _pier(w: Geo, q: Dictionary) -> void:
	var f: Transform3D = Path.frame(q["s"])
	var at: Vector3 = q["at"]
	var turn := Basis(Vector3.UP, float(q["turn"]))
	var top: float = maxf(minf(f.origin.y - 0.62, 1.1), 0.12)
	for sx: float in [-1.0, 1.0]:
		var tip: Vector3 = f * Vector3(sx * 0.72, 0.18, 0)
		w.tube(PackedVector3Array([Vector3(at.x, top - 0.1, at.z) + turn * Vector3(sx * 0.62, 0, 0), tip]), 0.13, 0.09, 8)
	var keep: Color = w.paint
	w.paint = STONE
	w.box(Vector3(1.9, top + DEEP, 1.0), Transform3D(turn, Vector3(at.x, (top - DEEP) * 0.5, at.z)), 0.08)
	w.paint = keep


# --- the start, the lift ------------------------------------------------------------------------------

static func _rail(w: Geo, p: PackedVector3Array) -> void:
	for h: float in [0.52, 1.02]:
		var l := PackedVector3Array()
		for q: Vector3 in p:
			l.append(q + Vector3(0, h, 0))
		w.tube(l, 0.03 if h > 1.0 else 0.02, 0.03 if h > 1.0 else 0.02, 5)
	for i: int in p.size():
		w.rod(p[i], p[i] + Vector3(0, 1.02, 0), 0.028, 5)
		if i < p.size() - 1 and p[i].distance_to(p[i + 1]) > 1.7:
			w.rod(p[i].lerp(p[i + 1], 0.5), p[i].lerp(p[i + 1], 0.5) + Vector3(0, 1.02, 0), 0.022, 5)


## The deck outside the gallery's gap, where the glass begins, and the gangway to the lift.
static func _start_deck(w: Geo, st: Geo) -> void:
	var y: float = DECK_Y
	w.box(Vector3(4.7, 0.16, 2.3), Transform3D(Basis(), Vector3(-0.95, y - 0.09, 7.21)), 0.03)
	_boards(w, Vector3(-0.95, y, 7.2), 4.4, 2.2)
	_rail(w, PackedVector3Array([Vector3(-1.75, y, 6.12), Vector3(-3.24, y, 6.12), Vector3(-3.24, y, 7.05)]))
	_rail(w, PackedVector3Array([Vector3(-2.42, y, 8.28), Vector3(-1.18, y, 8.28)]))
	_rail(w, PackedVector3Array([Vector3(1.34, y, 8.28), Vector3(1.34, y, 6.12)]))
	# Held from below: raking struts back under the gallery.
	for x: float in [-3.0, -1.0, 1.1]:
		w.rod(Vector3(x, y - 0.2, 8.1), Vector3(x * 0.55, y - 2.0, 4.9), 0.07, 6)
	w.rod(Vector3(-3.1, y - 0.26, 8.1), Vector3(1.3, y - 0.26, 8.1), 0.07, 6)
	# A hoop over the start: here it begins.
	var p := PackedVector3Array()
	for k: int in 13:
		var a: float = PI * k / 12.0
		p.append(Vector3(cos(a) * 1.28, y + 1.5 + sin(a) * 1.28, 7.9))
	p.insert(0, Vector3(1.28, y, 7.9))
	p.append(Vector3(-1.1, y, 7.9))
	w.paint = OCHRE
	w.tube(p, 0.055, 0.055, 8)
	w.paint = WHITE


static func _lift(parent: Node3D, root: Root) -> void:
	var w := Geo.new()
	w.paint = STEEL
	# Built in its own frame: the car at the origin, the tower and the gangway towards -z.
	var fr: Transform3D = Root.lift_frame()
	var x0: float = 0.0
	var top: float = DECK_Y - 0.2
	var c: Array[Vector2] = [Vector2(x0 - 0.42, -1.63), Vector2(x0 + 0.42, -1.63), Vector2(x0 + 0.42, -1.13), Vector2(x0 - 0.42, -1.13)]
	for i: int in 4:
		w.tube(PackedVector3Array([Vector3(c[i].x, -1.5, c[i].y), Vector3(c[i].x, top, c[i].y)]), 0.1, 0.085, 8)
	var bays: int = 30
	for k: int in bays:
		var y0: float = 0.4 + (top - 0.5) * k / bays
		var y1: float = 0.4 + (top - 0.5) * (k + 1) / bays
		for i: int in 4:
			var j: int = (i + 1) % 4
			w.rod(Vector3(c[i].x, y1, c[i].y), Vector3(c[j].x, y1, c[j].y), 0.032, 4)
			if i != 2:  # the car's side stays open
				var fl: bool = (k + i) % 2 == 0
				w.rod(Vector3(c[i].x, y0 if fl else y1, c[i].y), Vector3(c[j].x, y1 if fl else y0, c[j].y), 0.03, 4)
	# It is held by the tower's three walkways.
	var hub: Vector3 = fr.affine_inverse() * Vector3.ZERO
	for q: Vector2 in TIES:
		var dir: Vector3 = (Vector3(hub.x, 0, hub.z) - Vector3(0, 0, -1.6)).normalized()
		var side: Vector3 = dir.cross(Vector3.UP)
		var far: Vector3 = Vector3(hub.x, q.x, hub.z) - dir * q.y
		for sx: float in [-1.0, 1.0]:
			w.rod(Vector3(sx * 0.42, q.x, -1.63), far + side * sx * 0.7, 0.07, 6)
			w.rod(Vector3(sx * 0.42, q.x - 1.3, -1.63), far + side * sx * 0.7, 0.04, 5)
		w.rod(Vector3(-0.42, q.x, -1.63), far + side * 0.7, 0.022, 5)
		w.rod(Vector3(0.42, q.x, -1.63), far - side * 0.7, 0.022, 5)
	# The gangway from its head to the deck.
	w.paint = WHITE
	var y: float = DECK_Y + 0.015
	var len_: float = GANG - 0.72
	w.box(Vector3(1.3, 0.12, len_), Transform3D(Basis(), Vector3(0, y - 0.09, -0.92 - len_ * 0.5)), 0.03)
	_boards(w, Vector3(0, y, -0.92 - len_ * 0.5), 1.14, len_ - 0.05)
	_rail(w, PackedVector3Array([Vector3(-0.6, y, -0.98), Vector3(-0.6, y, -GANG * 0.5), Vector3(-0.6, y, -GANG - 0.42)]))
	_rail(w, PackedVector3Array([Vector3(0.6, y, -0.98), Vector3(0.6, y, -GANG * 0.5), Vector3(0.6, y, -GANG + 0.34)]))
	for sx: float in [-0.5, 0.5]:
		w.rod(Vector3(sx, y - 0.2, -1.2), Vector3(sx, y - 0.2, -GANG), 0.05, 5)
		w.rod(Vector3(sx * 0.84, y - 2.6, -1.63), Vector3(sx, y - 0.2, -GANG * 0.55), 0.045, 5)
	# The stand at the bottom.
	w.paint = OCHRE
	w.lathe(PackedVector3Array([Vector3(1.75, -1.5, 0), Vector3(1.75, 0.02, 1), Vector3(1.66, 0.1, 1), Vector3(1.05, 0.1, 1), Vector3(1.0, -0.12, 1), Vector3(0, -0.12, 0)]), 28, Transform3D.IDENTITY)
	w.box(Vector3(1.5, 1.4, 1.1), Transform3D(Basis(), Vector3(x0, -0.62, -1.38)), 0.05)
	# A post with the call button.
	w.paint = WHITE
	w.box(Vector3(0.16, 1.05, 0.12), Transform3D(Basis(), Vector3(1.45, 0.6, 0.55)), 0.02)
	_part(parent, w, "LiftMast", "paint").transform = fr
	# The car: a round cage, open to the front and the gangway.
	var car := Node3D.new()
	car.name = "LiftCar"
	car.transform = fr * Transform3D(Basis(), Vector3(0, 0.12, 0))
	parent.add_child(car)
	root.lift_car = car
	var k1 := Geo.new()
	k1.paint = WHITE
	k1.lathe(PackedVector3Array([Vector3(0.0, -0.14, 0), Vector3(0.62, -0.14, 0), Vector3(0.9, -0.07, 1), Vector3(0.92, 0.0, 1), Vector3(0.86, 0.005, 1), Vector3(0, 0.0, 0)]), 26, Transform3D.IDENTITY)
	for h: float in [0.5, 0.98]:
		for side: float in [-1.0, 1.0]:
			var p := PackedVector3Array()
			for i: int in 11:
				var a: float = deg_to_rad(lerpf(38.0, 142.0, i / 10.0))
				p.append(Vector3(sin(a) * 0.86 * side, h, cos(a) * 0.86))
			k1.tube(p, 0.026, 0.026, 6)
	for side: float in [-1.0, 1.0]:
		for deg: float in [38.0, 90.0, 142.0]:
			var a: float = deg_to_rad(deg)
			var foot := Vector3(sin(a) * 0.86 * side, 0.0, cos(a) * 0.86)
			k1.rod(foot, foot + Vector3(0, 0.98, 0), 0.026, 6)
	# Its carriage on the mast, below the floor so that the way out at the top is free.
	k1.paint = OCHRE
	k1.box(Vector3(0.94, 0.95, 0.14), Transform3D(Basis(), Vector3(0, -0.72, -1.0)), 0.03)
	for sx: float in [-0.3, 0.3]:
		k1.tube(PackedVector3Array([Vector3(sx, -1.05, -0.95), Vector3(sx * 0.9, -0.5, -0.45), Vector3(sx * 0.8, -0.14, 0.2)]), 0.05, 0.045, 6)
	var body: MeshInstance3D = _part(car, k1, "Cage", "paint")
	body.visibility_range_end = 500.0
	var g := Geo.new()
	g.paint = Color(1.0, 0.62, 0.28, 1.0)
	var ring := PackedVector3Array()
	for i: int in 25:
		ring.append(Vector3(sin(TAU * i / 24.0) * 0.8, -0.115, cos(TAU * i / 24.0) * 0.8))
	g.tube(ring, 0.03, 0.03, 5, false)
	_part(car, g, "CarLight", "trim:warm").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Timber boards across x, their top a finger over y.
static func _boards(w: Geo, mid: Vector3, wide: float, long: float, on := Transform3D.IDENTITY) -> void:
	var keep: Color = w.paint
	var n: int = roundi(long / 0.22)
	for i: int in n:
		var c: Color = TIMBER.darkened(0.22 * fposmod(i * 0.618, 1.0))
		c.a = TIMBER.a
		w.paint = c
		w.box(Vector3(wide, 0.05, long / n - 0.018), on * Transform3D(Basis(), mid + Vector3(0, -0.005, ((i + 0.5) / n - 0.5) * long)))
	w.paint = keep


# --- the end ----------------------------------------------------------------------------------------

## The top edge of the ramp, x right, z down along it.
static func _ramp() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(19.0)), Vector3(0, LAND_Y, 49.28))


static func _landing(w: Geo, st: Geo, stage: int) -> void:
	var from: float = POOL.y - 0.1 if stage == 2 else 43.3
	var keep: Color = w.paint
	w.box(Vector3(4.6, 3.2, 49.3 - from), Transform3D(Basis(), Vector3(0, LAND_Y - 1.6, (49.3 + from) * 0.5)), 0.05)
	# The way down to the yard: a timbered ramp with low curbs, deep enough to meet the ground wherever it is.
	var ramp: Transform3D = _ramp()
	w.box(Vector3(3.6, 1.6, RAMP_L), ramp * Transform3D(Basis(), Vector3(0, -0.84, RAMP_L * 0.5)), 0.03)
	_boards(w, Vector3(0, 0, RAMP_L * 0.5), 3.3, RAMP_L - 0.1, ramp)
	w.paint = OCHRE
	for sx: float in [-1.0, 1.0]:
		w.box(Vector3(0.16, 0.2, 49.3 - from), Transform3D(Basis(), Vector3(sx * 2.3, LAND_Y + 0.02, (49.3 + from) * 0.5)), 0.03)
		w.box(Vector3(0.16, 0.24, RAMP_L), ramp * Transform3D(Basis(), Vector3(sx * 1.78, -0.02, RAMP_L * 0.5)), 0.03)
	w.paint = keep
	_boards(w, Vector3(0, LAND_Y, (49.24 + from) * 0.5), 4.4, 49.2 - from)
	# Posts at the corners of the deck, each with a cap (a lamp under it in stage 2).
	for sx: float in [-1.0, 1.0]:
		w.box(Vector3(0.2, 0.75, 0.2), Transform3D(Basis(), Vector3(sx * 2.3, LAND_Y + 0.35, 49.1)), 0.03)
		w.paint = OCHRE
		w.box(Vector3(0.24, 0.06, 0.24), Transform3D(Basis(), Vector3(sx * 2.3, LAND_Y + (0.89 if stage == 2 else 0.74), 49.1)), 0.015)
		w.paint = keep
	# Low saddles carry the last of the glass.
	for z: float in ([41.6, 44.4] if stage == 1 else [39.2]):
		var s: float = _s_at_z(z)
		var f: Transform3D = Path.frame(s)
		for sx: float in [-1.0, 1.0]:
			w.tube(PackedVector3Array([f * Vector3(sx * 0.5, -0.1, 0), Vector3(f.origin.x + sx * 0.8, -2.4, f.origin.z)]), 0.07, 0.09, 6)
		w.rod(f * Vector3(-0.52, -0.12, 0), f * Vector3(0.52, -0.12, 0), 0.06, 6)


## The distance along the line at which it passes z on the way out.
static func _s_at_z(z: float) -> float:
	var pos: PackedVector3Array = Path.data()["pos"]
	for i: int in range(pos.size() - 1, 0, -1):
		if pos[i - 1].z <= z:
			return (i - 1 + inverse_lerp(pos[i - 1].z, pos[i].z, z)) * float(Path.data()["ds"])
	return 0.0


# --- stage 2 ------------------------------------------------------------------------------------------

static func _rim_lights(parent: Node3D, root: Root, glass_end: float) -> void:
	var sk := Geo.new()
	var st: PackedFloat32Array = _stations(1.0, glass_end - 0.5, 0.45)
	for side: float in [-1.0, 1.0]:
		var base: int = sk.v.size()
		for s: float in st:
			var f: Transform3D = Path.frame(s)
			var op: float = deg_to_rad(_open_at(s, glass_end))
			for k: int in 3:
				var th: float = (op - deg_to_rad(lerpf(2.6, 6.4, k * 0.5))) * side
				var d := Vector3(sin(th), -cos(th), 0.0)
				sk._vert(f * (Vector3(0, R, 0) + d * (R - (0.03 if k == 1 else 0.012))), f.basis * -d, 0.0, Vector2(s, k * 0.5))
		sk._rows(base, 3, st.size(), side > 0.0)
	var m := ShaderMaterial.new()
	m.shader = LIGHT
	m.set_shader_parameter("total", Path.length())
	root.lights_mat = m
	var mi := MeshInstance3D.new()
	mi.name = "RimLights"
	mi.mesh = sk.commit(true)
	_quiet(mi, m)
	parent.add_child(mi)


static func _tunnels(parent: Node3D, root: Root, low: bool) -> void:
	var m: ShaderMaterial = _glass_mat()
	root.glass.append(m)
	var hoop := Geo.new()
	hoop.paint = STEEL
	# From the rim up and over: a horseshoe that stands on the chute's own hoops.
	var rim := Vector2(sin(deg_to_rad(OPEN)) * (R + 0.06), R - cos(deg_to_rad(OPEN)) * (R + 0.06))
	var a0: float = atan2(rim.y - TUNNEL_Y, rim.x) + 0.12
	var prof := PackedVector2Array([rim])
	var ks: int = 14 if low else 30
	for k: int in ks + 1:
		var a: float = lerpf(a0, PI - a0, float(k) / ks)
		prof.append(Vector2(cos(a) * TUNNEL_R, TUNNEL_Y + sin(a) * TUNNEL_R))
	prof.append(Vector2(-rim.x, rim.y))
	var w: int = prof.size()
	for q: int in TUNNELS.size():
		var sk := Geo.new()
		var st: PackedFloat32Array = _stations(TUNNELS[q].x, TUNNELS[q].y, 0.9)
		for shell: int in 2:
			var base: int = sk.v.size()
			for s: float in st:
				var f: Transform3D = Path.frame(s)
				for k: int in w:
					var t: Vector2 = (prof[mini(k + 1, w - 1)] - prof[maxi(k - 1, 0)]).normalized()
					var o := Vector2(t.y, -t.x)
					var p: Vector2 = prof[k] + o * (0.04 * shell)
					sk._vert(f * Vector3(p.x, p.y, 0), f.basis * Vector3(o.x, o.y, 0) * (1.0 if shell == 1 else -1.0), 0.0,
						Vector2(s, 1.0 - 2.0 * k / (w - 1.0)), Vector2(1.0, prof[k].y - rim.y))
			sk._rows(base, w, st.size(), shell == 1)
		var mi := MeshInstance3D.new()
		mi.name = "Tunnel%d" % q
		mi.mesh = sk.commit(true)
		_quiet(mi, m)
		parent.add_child(mi)
		var s2: float = TUNNELS[q].x
		while s2 < TUNNELS[q].y + 0.1:
			var end: bool = s2 < TUNNELS[q].x + 0.1 or s2 > TUNNELS[q].y - 0.1
			var f2: Transform3D = Path.frame(s2)
			var p2 := PackedVector3Array()
			for k: int in w:
				p2.append(f2 * Vector3(prof[k].x * 1.03, TUNNEL_Y + (prof[k].y - TUNNEL_Y) * 1.03, 0))
			hoop.tube(p2, 0.075 if end else 0.042, 0.075 if end else 0.042, 6)
			s2 += PANEL
		# A ridge along the top.
		hoop.along(_frames(TUNNELS[q].x, TUNNELS[q].y, 1.35), Vector2(0, TUNNEL_Y + TUNNEL_R * 1.03), 0.04, 5)
	_part(parent, hoop, "TunnelHoops", "paint")


## The splash at the end: a shallow basin the chute lets him down into, with a stone kerb and light under its lip.
static func _pool(parent: Node3D, root: Root) -> void:
	var w := Geo.new()
	w.paint = OCHRE
	var z0: float = POOL.x
	var z1: float = POOL.y
	var mid: float = (z0 + z1) * 0.5
	var half: float = 2.3
	var gap: float = 1.15  # the glass comes in here
	for sx: float in [-1.0, 1.0]:
		w.box(Vector3(0.36, 3.2, z1 - z0 + 0.36), Transform3D(Basis(), Vector3(sx * half, -0.975, mid)), 0.05)
		var in_x: float = _x_at(z0) + sx * gap
		w.box(Vector3(absf(sx * half - in_x) + 0.1, 3.2, 0.36), Transform3D(Basis(), Vector3((sx * half + in_x) * 0.5, -0.975, z0)), 0.05)
	w.box(Vector3(gap * 2.0, 2.75, 0.3), Transform3D(Basis(), Vector3(_x_at(z0), -1.205, z0)))
	w.box(Vector3(half * 2.0, 0.1, z1 - z0), Transform3D(Basis(), Vector3(0, -0.02, mid)))
	_part(parent, w, "Pool", "paint")
	var g := Geo.new()
	g.paint = Color(1.0, 0.62, 0.28, 1.0)
	for sx: float in [-1.0, 1.0]:
		g.box(Vector3(0.03, 0.05, z1 - z0 - 0.3), Transform3D(Basis(), Vector3(sx * (half - 0.19), 0.5, mid)))
	for sx: float in [-1.0, 1.0]:  # lamps on the deck's corner posts
		g.box(Vector3(0.15, 0.16, 0.15), Transform3D(Basis(), Vector3(sx * half, LAND_Y + 0.79, 49.1)))
	root.pool_trim = _part(parent, g, "PoolLight", "trim:warm")
	root.pool_trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water := MeshInstance3D.new()
	water.name = "PoolWater"
	var pm := PlaneMesh.new()
	pm.size = Vector2(half * 2.0 - 0.34, z1 - z0 - 0.1)
	pm.subdivide_depth = 4
	water.mesh = pm
	water.position = Vector3(0, LAND_Y, mid)
	var wm: ShaderMaterial = (OchreSites.mat("water") as ShaderMaterial).duplicate()
	wm.set_shader_parameter("clean", 1.0)
	_quiet(water, wm)
	root.water = wm
	parent.add_child(water)
	root.splash = _splash(mid)
	parent.add_child(root.splash)


static func _x_at(z: float) -> float:
	return Path.frame(_s_at_z(z)).origin.x


static func _splash(z: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Splash"
	p.emitting = false
	p.amount = 150
	p.lifetime = 0.8
	p.local_coords = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 48.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 4.4
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.55, 0.04, 0.3)
	var q := SphereMesh.new()
	q.radius = 0.017
	q.height = 0.045
	q.radial_segments = 6
	q.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.97, 0.98, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	q.material = m
	p.mesh = q
	p.position = Vector3(0, LAND_Y + 0.05, z)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4, -2, -6), Vector3(8, 6, 12))
	return p


static func _lamps(parent: Node3D, root: Root, low: bool) -> void:
	var spots: Array = [[POOL.x + 3.0, 1.5, 9.0], [(TUNNELS[1].x + TUNNELS[1].y) * 0.5, 0.0, 9.0], [(TUNNELS[0].x + TUNNELS[0].y) * 0.5, 0.0, 9.0], [122.0, 0.0, 9.0]]
	for i: int in (2 if low else spots.size()):
		var l := OmniLight3D.new()
		l.name = "Glow%d" % i
		l.light_color = Color(1.0, 0.66, 0.32)
		l.omni_range = spots[i][2]
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 130.0
		l.distance_fade_length = 40.0
		l.position = Vector3(0, spots[i][1], spots[i][0]) if i == 0 else Path.frame(spots[i][0]) * Vector3(0, 1.3, 0)
		parent.add_child(l)
		root.lamps.append(l)


# --- what stands solid ----------------------------------------------------------------------------------

## Plain shapes in a mesh that no camera draws (SitePrefab.collision_for makes the collider from it): what can be
## walked into or onto. The glass high up needs none, and a ride passes through it anyway.
static func _solid(parent: Node3D, stage: int, glass_end: float) -> void:
	var k := Geo.new()
	for q: Dictionary in supports():
		var at: Vector3 = q["at"]
		var turn := Transform3D(Basis(Vector3.UP, float(q["turn"])), at)
		if float(q["side"]) < -1.5:
			var t: float = maxf(minf(Path.frame(q["s"]).origin.y - 0.62, 1.1), 0.12)
			k.box(Vector3(1.9, t + 1.0, 1.0), Transform3D(turn.basis, Vector3(at.x, (t - 1.0) * 0.5, at.z)))
			continue
		var e: float = float(q["w"])
		k.box(Vector3(e * 2.0 + 0.84, 1.0 + float(q["block"]), e * 2.0 + 0.84), turn * Transform3D(Basis(), Vector3(0, (float(q["block"]) - 1.0) * 0.5, 0)))
		k.box(Vector3(e * 2.0 + 0.2, 4.0, e * 2.0 + 0.2), turn * Transform3D(Basis(), Vector3(0, 2.4, 0)))
	# The low end of the chute, as a trough.
	var s: float = 0.0
	while s < glass_end and Path.frame(s).origin.y > 4.4:
		s += 1.0
	var st: PackedFloat32Array = _stations(s, glass_end, 1.4)
	for shell: int in 2:
		var base: int = k.v.size()
		for d: float in st:
			var f: Transform3D = Path.frame(d)
			for i: int in 7:
				var th: float = deg_to_rad(_open_at(d, glass_end)) * (i / 3.0 - 1.0)
				k._vert(f * (Vector3(0, R, 0) + Vector3(sin(th), -cos(th), 0) * (R + 0.12 * shell)), f.basis * Vector3(sin(th), -cos(th), 0))
		k._rows(base, 7, st.size(), shell == 1)
	# Decks, gangway and rails at the top; the glass's mouth is closed to walkers.
	var y: float = DECK_Y
	k.box(Vector3(4.7, 0.16, 2.5), Transform3D(Basis(), Vector3(-0.95, y - 0.08, 7.1)))
	var fr: Transform3D = Root.lift_frame()
	k.box(Vector3(1.3, 0.14, GANG - 0.7), fr * Transform3D(Basis(), Vector3(0, y - 0.055, -0.92 - (GANG - 0.7) * 0.5)))
	for r: Array in [[Vector3(-1.75, y, 6.12), Vector3(-3.24, y, 6.12)], [Vector3(-3.24, y, 6.12), Vector3(-3.24, y, 7.05)],
			[fr * Vector3(-0.6, y, -0.9), fr * Vector3(-0.6, y, -GANG - 0.42)], [fr * Vector3(0.6, y, -0.9), fr * Vector3(0.6, y, -GANG + 0.34)],
			[Vector3(-2.42, y, 8.3), Vector3(1.34, y, 8.3)], [Vector3(1.34, y, 8.3), Vector3(1.34, y, 6.0)], [fr * Vector3(-0.6, y, -0.9), fr * Vector3(0.6, y, -0.9)]]:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var l: Vector3 = b - a
		k.box(Vector3(l.length(), 1.1, 0.06), Transform3D(Basis(Vector3.UP, atan2(-l.z, l.x)), (a + b) * 0.5 + Vector3(0, 0.55, 0)))
	# The lift's foot, the deck and its ramp, the pool.
	k.box(Vector3(0.95, 5.0, 0.6), fr * Transform3D(Basis(), Vector3(0, 1.5, -1.38)))
	k.lathe(PackedVector3Array([Vector3(1.75, -0.5, 0), Vector3(1.75, 0.1, 1), Vector3(0, 0.1, 0)]), 16, fr)
	var from: float = POOL.y - 0.1 if stage == 2 else 43.3
	k.box(Vector3(4.6, 3.2, 49.3 - from), Transform3D(Basis(), Vector3(0, LAND_Y - 1.6, (49.3 + from) * 0.5)))
	k.box(Vector3(3.6, 1.6, RAMP_L), _ramp() * Transform3D(Basis(), Vector3(0, -0.8, RAMP_L * 0.5)))
	if stage == 2:
		k.box(Vector3(4.96, 1.4, POOL.y - POOL.x), Transform3D(Basis(), Vector3(0, -0.35, (POOL.x + POOL.y) * 0.5)))
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(0.36, 3.2, POOL.y - POOL.x + 0.36), Transform3D(Basis(), Vector3(sx * 2.3, -0.975, (POOL.x + POOL.y) * 0.5)))
	var mi := MeshInstance3D.new()
	mi.name = "Solid"
	mi.mesh = k.commit()
	mi.layers = 0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
