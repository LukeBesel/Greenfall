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
		"bright":  # polished rims, warm from the glass beside them
			if _bright == null:
				_bright = StandardMaterial3D.new()
				_bright.albedo_color = Color(0.93, 0.85, 0.72)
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
	var white := Geo.new()   # painted: spine, supports, decks
	white.paint = WHITE
	for side: float in [-1.0, 1.0]:
		var p := PackedVector3Array()
		for s: float in _stations(0.0, glass_end, 0.45):
			var th: float = deg_to_rad(_open_at(s, glass_end)) * side
			p.append(Path.frame(s) * Vector3(sin(th) * (R + WALL * 0.5), R - cos(th) * (R + WALL * 0.5), 0.0))
		steel.tube(p, 0.052, 0.052, 7)
	white.along(_frames(2.1, Path.length() - 12.0, 1.1), Vector2(0, KEEL), 0.105, 8)
	_supports(white)
	_start_deck(white, steel)
	_landing(white, steel, stage)
	_part(parent, white, "Frame", "paint")
	_part(parent, steel, "Rims", "bright")


## A hoop of flat steel round the glass at each joint, on two struts to the spine.
static func _ribs(parent: Node3D, glass_end: float) -> void:
	var sk := Geo.new()
	sk.paint = WHITE
	var ro: float = R + WALL + 0.012
	var segs: int = 14
	for face: int in 4:  # outside, front, back; the inside lies on the glass and shows through it
		var base: int = sk.v.size()
		for k: int in segs + 1:
			var th: float = deg_to_rad(OPEN + 3.0) * (float(k) / segs * 2.0 - 1.0)
			var d := Vector3(sin(th), -cos(th), 0.0)
			var c := Vector3(0, R, 0)
			var i0: Vector3 = c + d * ro
			var o0: Vector3 = c + d * (ro + 0.075)
			var z := Vector3(0, 0, 0.038)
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
		sk.rod(Vector3(0, KEEL, 0), Vector3(sin(th2) * (ro + 0.03), R - cos(th2) * (ro + 0.03), 0), 0.034, 5)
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

## Slim tapered masts from the spine to the ground. Where the slide passes below itself the mast opens round the
## lower turn like the eye of a needle and closes again under it.
static func supports() -> Array:
	var out: Array = []
	var s: float = 20.0
	var total: float = Path.length()
	while s < total - 16.0:
		var best: Dictionary = {}
		for off: float in [0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0, 4.0, -4.0]:
			var c: Dictionary = _column(s + off)
			c["cost"] = float(c["cost"]) + absf(off) * 0.12
			if best.is_empty() or float(c["cost"]) < float(best["cost"]):
				best = c
		out.append(best)
		s = float(best["s"]) + 13.4
	return out


static func _column(s: float) -> Dictionary:
	var f: Transform3D = Path.frame(s)
	var top: Vector3 = f * Vector3(0, KEEL, 0)
	var flat := Vector2(top.x, top.z)
	var d: Dictionary = Path.data()
	var pos: PackedVector3Array = d["pos"]
	var near: float = INF
	var low: int = -1
	for i: int in range(0, pos.size(), 2):
		var p: Vector3 = pos[i]
		if p.y < top.y - 3.0:
			var l: float = Vector2(p.x, p.z).distance_to(flat)
			if l < near:
				near = l
				low = i
	var cost: float = 0.0
	if near < 3.1:
		cost += 0.5 + near * 0.6  # straight over it is best, half over it the worst
	cost += maxf(0.0, 3.4 - flat.distance_to(Vector2(LIFT.x, LIFT.z))) * 3.0
	cost += maxf(0.0, 12.6 - flat.length()) * 3.0
	return {"s": s, "top": top, "side": (f.basis.x * Vector3(1, 0, 1)).normalized(), "low": low if near < 3.1 else -1, "cost": cost}


static func _soft(a: float, b: float, x: float) -> float:
	var t: float = clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


## The round planet's ground at (x, z), before its bumps.
static func _ground(x: float, z: float) -> float:
	return -(x * x + z * z) / (2.0 * GLOBE_R)


## [{at: Vector3 on the ground, h}] where the supports of `q` meet it: see _supports().
static func _feet(q: Dictionary) -> Array[Vector3]:
	var top: Vector3 = q["top"]
	var low: int = q["low"]
	var out: Array[Vector3] = []
	if low >= 0:
		var eye: Vector3 = Path.data()["pos"][low]
		if eye.y - 7.5 <= 2.5:
			var side: Vector3 = ((Path.data()["right"][low] as Vector3) * Vector3(1, 0, 1)).normalized()
			for sx: float in [-1.0, 1.0]:
				var p: Vector3 = Vector3(eye.x, 0, eye.z) + side * sx * 1.95
				out.append(Vector3(p.x, _ground(p.x, p.z), p.z))
			return out
	out.append(Vector3(top.x, _ground(top.x, top.z), top.z))
	return out


static func _supports(w: Geo) -> void:
	var d: Dictionary = Path.data()
	var pos: PackedVector3Array = d["pos"]
	var rt: PackedVector3Array = d["right"]
	for q: Dictionary in supports():
		var top: Vector3 = q["top"]
		var low: int = q["low"]
		var h: float = top.y
		var r0: float = 0.1 + h * 0.0017
		var r1: float = 0.12 + h * 0.0036
		var feet: Array[Vector3] = []
		var rad := func(y: float) -> float: return lerpf(r1, r0, clampf(y / h, 0.0, 1.0))
		var foot := Vector3(top.x, _ground(top.x, top.z), top.z)
		if low < 0:
			w.tube(PackedVector3Array([top, foot + Vector3(0, -DEEP, 0)]), r0, r1, 10)
			feet.append(foot)
		else:
			var eye: Vector3 = pos[low]
			var side: Vector3 = (rt[low] * Vector3(1, 0, 1)).normalized()
			var up_y: float = minf(eye.y + 15.0, h - 1.5)
			var joins: bool = eye.y - 7.5 > 2.5
			var down_y: float = maxf(eye.y - 11.0, 2.0)
			var end_y: float = down_y if joins else -DEEP - 0.6
			w.tube(PackedVector3Array([top, Vector3(top.x, up_y - 0.2, top.z)]), r0, rad.call(up_y), 10)
			for sx: float in [-1.0, 1.0]:
				var p := PackedVector3Array()
				for k: int in 31:
					var y: float = lerpf(up_y, end_y, k / 30.0)
					var e: float = _soft(up_y, eye.y + 1.4, y)
					if joins:
						e *= _soft(down_y, eye.y - 0.4, y)
					var c: Vector3 = Vector3(top.x, y, top.z).lerp(Vector3(eye.x, y, eye.z), e if joins else _soft(up_y, eye.y + 1.4, y))
					p.append(c + side * sx * lerpf(rad.call(y) * 0.45, 1.95, e))
				w.tube(p, float(rad.call(up_y)) * 0.72, float(rad.call(end_y)) * 0.78, 8)
				if not joins:
					feet.append(Vector3(p[30].x, _ground(p[30].x, p[30].z), p[30].z))
			w.tube(PackedVector3Array([Vector3(top.x, up_y + 0.35, top.z), Vector3(top.x, up_y - 0.75, top.z)]), float(rad.call(up_y)) * 1.18, float(rad.call(up_y)) * 1.25, 10)
			if joins:
				w.tube(PackedVector3Array([Vector3(top.x, down_y + 0.75, top.z), Vector3(top.x, down_y - 0.35, top.z)]), float(rad.call(down_y)) * 1.25, float(rad.call(down_y)) * 1.18, 10)
				w.tube(PackedVector3Array([Vector3(top.x, down_y + 0.2, top.z), foot + Vector3(0, -DEEP, 0)]), rad.call(down_y), r1, 10)
				feet.append(foot)
		w.tube(PackedVector3Array([top + Vector3(0, 0.12, 0), top - Vector3(0, 0.6, 0)]), 0.17, r0 * 1.12, 10)
		var keep: Color = w.paint
		w.paint = OCHRE
		for at: Vector3 in feet:
			var r: float = r1 if low < 0 or feet.size() == 1 else r1 * 0.8
			w.lathe(PackedVector3Array([Vector3(r + 0.42, -DEEP, 0), Vector3(r + 0.42, 0.16, 1), Vector3(r + 0.34, 0.26, 1), Vector3(r + 0.07, 0.32, 1), Vector3(r + 0.05, 0.7, 1), Vector3(r - 0.02, 0.74, 1)]), 14, Transform3D(Basis(), at))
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
	w.paint = WHITE
	# Built in its own frame: the car at the origin, the tower and the gangway towards -z.
	var fr: Transform3D = Root.lift_frame()
	var x0: float = 0.0
	var top: float = DECK_Y - 0.2
	var c: Array[Vector2] = [Vector2(x0 - 0.42, -1.63), Vector2(x0 + 0.42, -1.63), Vector2(x0 + 0.42, -1.13), Vector2(x0 - 0.42, -1.13)]
	for i: int in 4:
		w.tube(PackedVector3Array([Vector3(c[i].x, -1.5, c[i].y), Vector3(c[i].x, top, c[i].y)]), 0.062 if i < 2 else 0.075, 0.062 if i < 2 else 0.075, 6)
	var bays: int = 30
	for k: int in bays:
		var y0: float = 0.4 + (top - 0.5) * k / bays
		var y1: float = 0.4 + (top - 0.5) * (k + 1) / bays
		for i: int in 4:
			var j: int = (i + 1) % 4
			w.rod(Vector3(c[i].x, y1, c[i].y), Vector3(c[j].x, y1, c[j].y), 0.024, 4)
			if i != 2:  # the car's side stays open
				var fl: bool = (k + i) % 2 == 0
				w.rod(Vector3(c[i].x, y0 if fl else y1, c[i].y), Vector3(c[j].x, y1 if fl else y0, c[j].y), 0.02, 4)
	# It is held by the tower's three walkways.
	var hub: Vector3 = fr.affine_inverse() * Vector3.ZERO
	for q: Vector2 in TIES:
		var dir: Vector3 = (Vector3(hub.x, 0, hub.z) - Vector3(0, 0, -1.6)).normalized()
		var side: Vector3 = dir.cross(Vector3.UP)
		var far: Vector3 = Vector3(hub.x, q.x, hub.z) - dir * q.y
		for sx: float in [-1.0, 1.0]:
			w.rod(Vector3(sx * 0.42, q.x, -1.63), far + side * sx * 0.7, 0.045, 6)
			w.rod(Vector3(sx * 0.42, q.x - 1.3, -1.63), far + side * sx * 0.7, 0.026, 5)
		w.rod(Vector3(-0.42, q.x, -1.63), far + side * 0.7, 0.022, 5)
		w.rod(Vector3(0.42, q.x, -1.63), far - side * 0.7, 0.022, 5)
	# The gangway from its head to the deck.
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
	hoop.paint = WHITE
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
		for at: Vector3 in _feet(q):
			var h: float = minf(4.0, float((q["top"] as Vector3).y) - at.y - 0.3)
			k.box(Vector3(0.8, h + 1.0, 0.8), Transform3D(Basis(), at + Vector3(0, h * 0.5 - 0.5, 0)))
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
