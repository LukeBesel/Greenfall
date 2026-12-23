extends RefCounted
## The light itself: the five rings, the mast they hang on and the lamp (home_light.gd). Reached through
## cast_props.gd: ring(), mast(), lamp(). A ring lies flat, its middle at its origin. On the mast the
## smallest hangs highest, so each next one passes over those before it.

const Kit := preload("res://planet/planets/anvil/cast_kit.gd")
const LENS: Shader = preload("res://planet/planets/anvil/cast_lens.gdshader")

const RING_METALS: Array[String] = ["copper", "glass", "bronze", "cold", "steel"]
const RING_R: Array[float] = [1.5, 1.75, 2.0, 2.3, 2.8]
const SEAT_Y: Array[float] = [13.1, 11.5, 9.8, 8.0, 5.9]
const LAMP_Y: float = 15.0
const HALF_W: float = 0.1          # a ring is this wide either side of its radius
const LENS_Y: float = 0.98         # the middle of the lens over the lamp's foot


static func ring(metal: String, n: int = 0) -> Node3D:
	var r: float = RING_R[clampi(n - 1 if n > 0 else RING_METALS.find(metal), 0, 4)]
	var root := Node3D.new()
	root.name = "Ring_" + metal
	var b: KitMesh.Builder = Kit.builder(8100 + int(r * 10.0))
	var key: String = "cast:" + metal
	match metal:
		"copper":
			_copper(b, key, r)
		"glass":
			_glass(b, key, r)
		"bronze":
			_bronze(b, key, r)
		"cold":
			_cold(b, key, r)
		_:
			_steel(b, key, r)
	var mi: MeshInstance3D = Kit.commit(b, "Metal", root)
	var m: ShaderMaterial = Kit.metal(metal, r)
	for i: int in mi.mesh.get_surface_count():
		if (mi.mesh as ArrayMesh).surface_get_name(i) == key:
			mi.set_surface_override_material(i, m)
	Kit.hot(root, mi)
	root.set_meta("metal", m)
	return root


## The ring takes up the lamp's light: k 0..1, white 0 = its own colour, 1 = the one white of all five.
static func light_ring(one: Node3D, k: float, white: float = 0.0) -> void:
	var m: ShaderMaterial = one.get_meta("metal")
	m.set_shader_parameter("lit", k)
	m.set_shader_parameter("white", white)


## A closed section turned round the ring's middle. p: x out from the radius, y up, z edge wear, w 1 on the
## face .. 0 deep in a groove; it runs up the outside, over the top and down the inside.
static func _turned(b: KitMesh.Builder, key: String, r: float, p: Array[Vector4], sides: int) -> void:
	var line := PackedVector3Array()
	for q: Vector4 in p:
		line.append(Vector3(r + q.x, q.y, q.z))
	line.append(line[0])
	var a: Array = Kit.lathe(line, sides).duplicate(true)
	var col: PackedColorArray = a[KitMesh.ARR_C]
	var row: int = (sides + 1) * 2
	for i: int in col.size():
		var s: int = i / row + i % 2
		col[i].a = p[s % p.size()].w
		col[i].g = 1.0
	a[KitMesh.ARR_C] = col
	b.add(key, a, Transform3D.IDENTITY, 0.5, 0.0)


## Three deep grooves round a heavy copper band.
static func _copper(b: KitMesh.Builder, key: String, r: float) -> void:
	var p: Array[Vector4] = [Vector4(-0.08, -0.17, 1, 1), Vector4(0.075, -0.17, 1, 1), Vector4(0.1, -0.145, 1, 1)]
	for k: int in 3:
		var y: float = -0.085 + k * 0.085
		p.append_array([Vector4(0.1, y - 0.03, 0.7, 1), Vector4(0.064, y - 0.02, 0, 0), Vector4(0.064, y + 0.02, 0, 0), Vector4(0.1, y + 0.03, 0.7, 1)])
	p.append_array([Vector4(0.1, 0.145, 1, 1), Vector4(0.075, 0.17, 1, 1), Vector4(0.03, 0.17, 0.4, 1), Vector4(0.015, 0.145, 0, 0), Vector4(-0.015, 0.145, 0, 0), Vector4(-0.03, 0.17, 0.4, 1), Vector4(-0.08, 0.17, 1, 1), Vector4(-0.1, 0.145, 1, 1), Vector4(-0.1, -0.145, 1, 1)])
	_turned(b, key, r, p, 72)
	_lugs(b, r, 4, 0.785)


## Thick glass, round at the edges, held by four iron clamps.
static func _glass(b: KitMesh.Builder, key: String, r: float) -> void:
	var p: Array[Vector4] = []
	for k: int in 20:
		var a: float = TAU * k / 20.0 - PI * 0.5
		var c := Vector2(cos(a), sin(a))
		var e := Vector2(signf(c.x) * pow(absf(c.x), 0.5) * 0.1, signf(c.y) * pow(absf(c.y), 0.5) * 0.17)
		p.append(Vector4(e.x, e.y, 1.0 if absf(c.x) > 0.45 and absf(c.y) > 0.45 else 0.1, 1))
	_turned(b, key, r, p, 72)
	for k: int in 4:
		var t: Transform3D = _on(r, 0.785 + PI * 0.5 * k)
		for y: float in [-0.19, 0.19]:
			Kit.box(b, Kit.IRON_DARK, Vector3(0.27, 0.03, 0.12), t * Kit.at(Vector3(0, y, 0)), 0.006)
		for x: float in [-0.12, 0.12]:
			Kit.box(b, Kit.IRON_DARK, Vector3(0.03, 0.4, 0.12), t * Kit.at(Vector3(x, 0, 0)), 0.006)
			b.rod("steel", t * Vector3(x, 0.19, 0), t * Vector3(x, 0.24, 0), 0.02, 6)
	_lugs(b, r, 4, 0.785)


## Cast like a bell: a flared lip, moulding lines, and its name round the waist.
static func _bronze(b: KitMesh.Builder, key: String, r: float) -> void:
	var p: Array[Vector4] = [Vector4(-0.07, -0.2, 1, 1), Vector4(0.09, -0.2, 1, 1), Vector4(0.105, -0.18, 1, 1), Vector4(0.092, -0.15, 0.3, 0.6), Vector4(0.07, -0.135, 0, 0.1),
		Vector4(0.084, -0.127, 0.9, 1), Vector4(0.084, -0.113, 0.9, 1), Vector4(0.067, -0.105, 0, 0.2), Vector4(0.066, 0.0, 0, 0.55), Vector4(0.067, 0.105, 0, 0.2),
		Vector4(0.084, 0.113, 0.9, 1), Vector4(0.084, 0.127, 0.9, 1), Vector4(0.07, 0.135, 0, 0.1), Vector4(0.088, 0.16, 0.8, 1), Vector4(0.07, 0.19, 1, 1), Vector4(0.03, 0.19, 0.5, 1), Vector4(0.02, 0.175, 0, 0.1), Vector4(-0.01, 0.175, 0, 0.1), Vector4(-0.02, 0.19, 0.5, 1), Vector4(-0.06, 0.19, 1, 1), Vector4(-0.09, 0.16, 0.6, 1), Vector4(-0.09, -0.17, 0.6, 1)]
	_turned(b, key, r, p, 72)
	# A bell says who it belongs to.
	for k: int in 4:
		Kit.letters(b, key, "TIDEWELL", 0.15, 0.034, Transform3D(Basis(Vector3.UP, PI * 0.5 * k), Vector3.ZERO), r + 0.066)
		var t: Transform3D = _on(r, PI * 0.5 * k + 0.785)
		for y: float in [-0.045, 0.045]:   # a small knot between the words
			b.add(key, KitMesh.bolt(0.03, 0.024), t * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.063, y, 0)), 0.5, 0.0)
	_lugs(b, r, 4, 0.4)


## Pipe from the cold lines of Rime: lengths bent to a round, with couplings and weld beads.
static func _cold(b: KitMesh.Builder, key: String, r: float) -> void:
	_turned(b, key, r, _round(0.098, 14, 1.0), 72)
	for k: int in 8:
		var t: Transform3D = _on(r, TAU * k / 8.0 + 0.2) * Kit.at(Vector3.ZERO, Vector3(90, 0, 0))
		if k % 2 == 0:
			for z: float in [-0.052, 0.012]:
				b.add(key, KitMesh.bevel_cylinder(0.165, 0.04, 0.008, 18), t * Kit.at(Vector3(0, z, 0)), 0.3, 0.0)
			for q: int in 6:
				var a: float = TAU * q / 6.0
				b.rod("steel", t * Vector3(cos(a) * 0.132, -0.08, sin(a) * 0.132), t * Vector3(cos(a) * 0.132, 0.08, sin(a) * 0.132), 0.014, 6)
		else:
			b.add(key, KitMesh.bevel_cylinder(0.11, 0.028, 0.012, 16), t * Kit.at(Vector3(0, -0.014, 0)), 0.8, 0.0)
	_lugs(b, r, 4, 0.59)


## A rolled channel, open to the outside, with stiffeners and bolted joints. Nothing to show off.
static func _steel(b: KitMesh.Builder, key: String, r: float) -> void:
	var p: Array[Vector4] = [Vector4(-0.1, -0.2, 1, 1), Vector4(0.1, -0.2, 1, 1), Vector4(0.1, -0.172, 1, 1), Vector4(-0.05, -0.16, 0, 0.1), Vector4(-0.065, -0.14, 0, 0.35), Vector4(-0.065, 0.14, 0, 0.35), Vector4(-0.05, 0.16, 0, 0.1), Vector4(0.1, 0.172, 1, 1), Vector4(0.1, 0.2, 1, 1), Vector4(-0.1, 0.2, 1, 1)]
	_turned(b, key, r, p, 80)
	for k: int in 16:
		var t: Transform3D = _on(r, TAU * k / 16.0 + 0.1)
		b.add(key, Kit.chamfered(Vector3(0.15, 0.32, 0.018), 0.004), t * Kit.at(Vector3(0.01, 0, 0)), 0.4, 0.0)
	for k: int in 4:
		var a0: float = TAU * k / 4.0 + 0.295
		var t: Transform3D = _on(r, a0)
		b.add(key, Kit.chamfered(Vector3(0.02, 0.24, 0.5), 0.005), t * Kit.at(Vector3(-0.05, 0, 0)), 0.9, 0.0)
		for q: int in 8:
			b.add("steel", KitMesh.bolt(0.022, 0.02), t * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.042, -0.07 + 0.14 * (q % 2), -0.19 + 0.125 * (q / 2))), -1.0, 0.0)
	_lugs(b, r, 4, 0.785)


static func _round(rad: float, n: int, face: float) -> Array[Vector4]:
	var out: Array[Vector4] = []
	for k: int in n:
		var a: float = TAU * k / n - PI * 0.5
		out.append(Vector4(cos(a) * rad, sin(a) * rad, 0.15, face))
	return out


## The frame of a place on the ring: +X out, +Z along it.
static func _on(r: float, a: float) -> Transform3D:
	var out := Vector3(cos(a), 0, sin(a))
	return Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), out * r)


## Eyes the crane's chains hook into.
static func _lugs(b: KitMesh.Builder, r: float, n: int, from: float) -> void:
	for k: int in n:
		var t: Transform3D = _on(r, from + TAU * k / n)
		var eye := PackedVector3Array()
		for q: int in 11:
			var a: float = PI * q / 10.0
			eye.append(t * Vector3(0, 0.17 + sin(a) * 0.12, cos(a) * 0.055))
		b.tube("dark_steel", eye, 0.014, 6)


# --- The mast --------------------------------------------------------------------------------------------

## 15 m: a riveted taper on a concrete foot, a ladder up the back, brackets for five rings, a small
## gallery under the lamp. "Ring0..4", "LampSeat", "Switch" (its blade: rotation.x
## SWITCH_OFF = up and out, 0 = thrown; see set_switch).
static func mast() -> Node3D:
	var root := Node3D.new()
	root.name = "Mast"
	var b: KitMesh.Builder = Kit.builder(8200)
	b.add("concrete", KitMesh.bevel_cylinder(1.25, 0.55, 0.08, 8), Kit.at(Vector3(0, -0.12, 0), Vector3(0, 22.5, 0)))
	b.cyl(Kit.IRON, 0.72, 0.09, Kit.at(Vector3(0, 0.43, 0)), 0.02, 24)
	for k: int in 10:
		var a: float = TAU * k / 10.0
		b.cyl("steel", 0.045, 0.13, Kit.at(Vector3(cos(a) * 0.61, 0.5, sin(a) * 0.61)), 0.01, 6)
		if k % 2 == 0:
			var out := Vector3(cos(a + 0.314), 0, sin(a + 0.314))
			Kit.box(b, Kit.GREY, Vector3(0.24, 0.5, 0.035), Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), out * 0.5 + Vector3(0, 0.76, 0)), 0.01)
	# The shaft: five courses, each a little slimmer, lapped and riveted.
	var y0: float = 0.5
	var line := PackedVector3Array([Vector3(_shaft(y0), y0, 1)])
	for k: int in 5:
		var y1: float = 0.5 + (k + 1) * 2.8
		line.append_array([Vector3(_shaft(y1), y1 - 0.1, 0.2), Vector3(_shaft(y1) + 0.022, y1 - 0.09, 1), Vector3(_shaft(y1) + 0.022, y1 + 0.09, 1), Vector3(_shaft(y1), y1 + 0.1, 0.2)])
	line.append(Vector3(_shaft(14.75), 14.75, 0))
	b.add(Kit.GREY, Kit.lathe(line, 24), Transform3D.IDENTITY)
	for k: int in 5:
		var y: float = 0.5 + (k + 1) * 2.8
		for dy: float in [-0.045, 0.045]:
			if y + dy < 14.7:
				Kit.rivets_round(b, Transform3D.IDENTITY, _shaft(y) + 0.02, y + dy, 16)
	b.add(Kit.RED, Kit.lathe(PackedVector3Array([Vector3(_shaft(1.5) + 0.006, 1.5, 1), Vector3(_shaft(2.3) + 0.006, 2.3, 1)]), 24), Transform3D.IDENTITY)
	Kit.letters(b, Kit.CREAM, "7", 0.5, 0.012, Kit.at(Vector3(0, 1.9, _shaft(1.9) + 0.012)))
	for i: int in 5:
		_brackets(b, RING_R[i], SEAT_Y[i], 3 if i == 0 else 4)
		var m: Marker3D = Kit.marker("Ring%d" % i, Vector3(0, SEAT_Y[i], 0), root)
		m.set_meta("r", RING_R[i])
	# The ladder stops under each bracket's reach: it stands close, inside the smallest ring.
	var t: Transform3D = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.42))
	for x: float in [-0.2, 0.2]:
		b.rod(Kit.IRON, t * Vector3(x, 0.5, 0.12), t * Vector3(x, 14.6, -0.1), 0.022, 6)
	for k: int in 44:
		var y: float = 0.8 + k * 0.31
		var z: float = lerpf(0.12, -0.1, (y - 0.5) / 14.1)
		b.rod("steel", t * Vector3(-0.2, y, z), t * Vector3(0.2, y, z), 0.014, 5)
		if k % 9 == 4:
			for x: float in [-0.2, 0.2]:
				b.rod(Kit.IRON, t * Vector3(x, y, z), Vector3(-x * 0.6, y, -_shaft(y) * 0.8), 0.018, 5)
	# The gallery: small enough for every ring to pass over.
	b.cyl("cast:tread", 1.08, 0.07, Kit.at(Vector3(0, 14.7, 0)), 0.015, 28)
	b.add(Kit.GREY, Kit.lathe(PackedVector3Array([Vector3(_shaft(14.0), 14.0, 1), Vector3(0.42, 14.35, 0), Vector3(0.85, 14.7, 1)]), 24), Transform3D.IDENTITY)
	b.cyl(Kit.IRON, 0.62, 0.23, Kit.at(Vector3(0, 14.77, 0)), 0.02, 24)
	_rail(b, 1.02, 14.77, 0.62, 12)
	# The cable to the lamp comes down the shaft into the switch board.
	var c := PackedVector3Array()
	for k: int in 12:
		var y: float = lerpf(14.6, 1.75, k / 11.0)
		c.append(Vector3(0.12, y, _shaft(y) + 0.03))
	c.append(Vector3(0.12, 1.65, 0.9))
	b.tube("rubber", c, 0.022, 6)
	_switch(b, root)
	Kit.commit(b, "Body", root)
	Kit.marker("LampSeat", Vector3(0, LAMP_Y, 0), root)
	return root


const SWITCH_OFF: float = -1.2


static func _shaft(y: float) -> float:
	return lerpf(0.4, 0.2, clampf(y / 14.75, 0.0, 1.0))


## Arms out to a ring with a saddle under it: a flat top bar, a strut, a stop.
static func _brackets(b: KitMesh.Builder, r: float, y: float, n: int) -> void:
	var s: float = _shaft(y)
	b.cyl(Kit.IRON, s + 0.05, 0.16, Kit.at(Vector3(0, y - 0.36, 0)), 0.012, 20)
	b.cyl(Kit.IRON, s + 0.05, 0.1, Kit.at(Vector3(0, y - 0.36 - r * 0.42, 0)), 0.012, 20)
	for k: int in n:
		var a: float = TAU * k / n + (0.785 if n == 4 else 0.5236)
		var out := Vector3(cos(a), 0, sin(a))
		var up := Vector3(0, y - 0.24, 0)
		var in_: Vector3 = out * (s * 0.8)
		Kit.bar(b, Kit.IRON, in_ + up, out * (r + 0.05) + up, 0.075, 0.05)
		Kit.bar(b, Kit.IRON, in_ + up - Vector3(0, r * 0.42, 0), out * (r * 0.8) + up, 0.05, 0.035)
		Kit.box(b, "dark_steel", Vector3(0.22, 0.045, 0.16), Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), out * r + up + Vector3(0, 0.022, 0)), 0.01)
		b.cyl("steel", 0.02, 0.06, Kit.at(out * (r - 0.02) + up - Vector3(0, 0.07, 0)), 0.005, 6)


static func _rail(b: KitMesh.Builder, r: float, y: float, high: float, n: int) -> void:
	for h: float in [high * 0.5, high]:
		var line := PackedVector3Array()
		for k: int in 33:
			line.append(Vector3(cos(TAU * k / 32.0) * r, y + h, sin(TAU * k / 32.0) * r))
		b.tube(Kit.IRON, line, 0.016, 5)
	for k: int in n:
		var out := Vector3(cos(TAU * k / n), 0, sin(TAU * k / n)) * r
		b.rod(Kit.IRON, out + Vector3(0, y, 0), out + Vector3(0, y + high, 0), 0.018, 5)


## An old knife switch on a slate board, at Lumi's height in front of the mast.
static func _switch(b: KitMesh.Builder, root: Node3D) -> void:
	for x: float in [-0.24, 0.24]:
		Kit.bar(b, Kit.IRON, Vector3(x, 0.4, 0.92), Vector3(x, 1.78, 0.92), 0.06, 0.05)
	Kit.box(b, "paint:#2b2e31", Vector3(0.66, 0.86, 0.05), Kit.at(Vector3(0, 1.32, 0.97)), 0.01)
	Kit.box(b, Kit.GREEN, Vector3(0.74, 0.07, 0.24), Kit.at(Vector3(0, 1.8, 1.0), Vector3(12, 0, 0)), 0.015)
	for x: float in [-0.12, 0.12]:
		for y: float in [1.04, 1.52]:
			b.cyl(Kit.CREAM, 0.05, 0.04, Kit.at(Vector3(x, y, 0.99), Vector3(90, 0, 0)), 0.012, 12)
			for dx: float in [-0.018, 0.018]:
				Kit.box(b, "cast:copper", Vector3(0.01, 0.07, 0.07), Kit.at(Vector3(x + dx, y, 1.06)), 0.002)
	b.cyl(Kit.CREAM, 0.045, 0.07, Kit.at(Vector3(0.24, 1.62, 0.99), Vector3(90, 0, 0)), 0.01, 10)
	var pivot: Node3D = Kit.frame("Switch", Vector3(0, 1.52, 1.07), root)
	var h: KitMesh.Builder = Kit.builder(8201)
	for x: float in [-0.12, 0.12]:
		Kit.box(h, "cast:copper", Vector3(0.018, 0.5, 0.045), Kit.at(Vector3(x, -0.24, 0)), 0.003)
	Kit.box(h, "paint:#2b2e31", Vector3(0.32, 0.05, 0.05), Kit.at(Vector3(0, -0.46, 0)), 0.01)
	h.rod(Kit.RED, Vector3(0, -0.46, 0.02), Vector3(0, -0.5, 0.26), 0.032, 10)
	Kit.commit(h, "Blade", pivot)
	pivot.rotation.x = SWITCH_OFF


## The switch: 0 = open, the blade stands out towards Lumi; 1 = pressed down flat on the board.
static func set_switch(on: Node3D, k: float) -> void:
	(on.get_node("Switch") as Node3D).rotation.x = SWITCH_OFF * (1.0 - k)


# --- The lamp --------------------------------------------------------------------------------------------

## The lens lamp, 2.2 m tall, standing on its origin: "Glass" is the optic, "Light" shines when it is lit.
static func lamp() -> Node3D:
	var root := Node3D.new()
	root.name = "Lamp"
	var b: KitMesh.Builder = Kit.builder(8300)
	b.add(Kit.IRON, Kit.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.6, 0, 1), Vector3(0.6, 0.06, 1), Vector3(0.46, 0.1, 0.5), Vector3(0.4, 0.2, 0), Vector3(0.56, 0.28, 1), Vector3(0.56, 0.34, 1), Vector3(0, 0.34, 0)]), 32), Transform3D.IDENTITY)
	Kit.rivets_round(b, Kit.at(Vector3(0, 0.055, 0), Vector3(0, 0, 0)), 0.53, 0.005, 12)
	# Eight standards and two hoops hold the glass, inside a wire guard.
	for k: int in 8:
		var a: float = TAU * k / 8.0
		var out := Vector3(cos(a), 0, sin(a))
		Kit.box(b, "cast:bronze", Vector3(0.026, 1.3, 0.04), Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), out * 0.545 + Vector3(0, LENS_Y, 0)), 0.005)
	for y: float in [LENS_Y - 0.2, LENS_Y + 0.2]:
		var hoop := PackedVector3Array()
		for k: int in 41:
			hoop.append(Vector3(cos(TAU * k / 40.0) * 0.55, y, sin(TAU * k / 40.0) * 0.55))
		b.tube("cast:bronze", hoop, 0.014, 6)
	# The hood: a coned roof, a vent under a ball, a rain lip.
	b.add(Kit.RED, Kit.lathe(PackedVector3Array([Vector3(0.45, 1.6, 0), Vector3(0.68, 1.6, 1), Vector3(0.7, 1.64, 1), Vector3(0.6, 1.72, 0.3), Vector3(0.36, 1.88, 0), Vector3(0.19, 1.95, 1), Vector3(0.17, 2.04, 0), Vector3(0.24, 2.06, 1), Vector3(0.2, 2.13, 0.4), Vector3(0.08, 2.19, 0.2), Vector3(0, 2.2, 0)]), 32), Transform3D.IDENTITY)
	for k: int in 8:
		var a: float = TAU * (k + 0.5) / 8.0
		var out := Vector3(cos(a), 0, sin(a))
		Kit.bar(b, Kit.IRON_DARK, out * 0.63 + Vector3(0, 1.72, 0), out * 0.2 + Vector3(0, 1.96, 0), 0.02, 0.025)
	b.rod("steel", Vector3(0, 2.18, 0), Vector3(0, 2.5, 0), 0.012, 6)
	var eye := PackedVector3Array()
	for k: int in 13:
		eye.append(Vector3(cos(PI * k / 12.0) * 0.16, 2.02 + sin(PI * k / 12.0) * 0.3, 0))
	b.tube("dark_steel", eye, 0.018, 6)
	# The burner behind the glass.
	b.cyl("steel", 0.09, 0.5, Kit.at(Vector3(0, 0.34, 0)), 0.02, 12)
	b.cyl(Kit.CREAM, 0.06, 0.3, Kit.at(Vector3(0, 0.84, 0)), 0.02, 12)
	Kit.commit(b, "Body", root)
	var g: KitMesh.Builder = Kit.builder(8301)
	var p: Array[Vector4] = []
	for side: int in 5:   # prisms under the belt, each leaning in towards the foot
		var y: float = -0.6 + side * 0.085
		var x: float = lerpf(0.4, 0.5, side / 4.0)
		p.append_array([Vector4(x - 0.045, y, 0.2, 0), Vector4(x + 0.012, y + 0.062, 1, 1), Vector4(x - 0.005, y + 0.08, 0.5, 0.6)])
	p.append(Vector4(0.47, -0.17, 0, 0))
	for k: int in 9:      # the belt bulges
		var a: float = lerpf(-1.0, 1.0, k / 8.0)
		p.append(Vector4(0.49 + 0.045 * (1.0 - a * a), a * 0.16, 0.6 if k == 0 or k == 8 else 0.0, 1))
	p.append(Vector4(0.47, 0.17, 0, 0))
	for side: int in 5:
		var y: float = 0.18 + side * 0.085
		var x: float = lerpf(0.5, 0.4, side / 4.0)
		p.append_array([Vector4(x - 0.005, y, 0.5, 0.6), Vector4(x + 0.012, y + 0.018, 1, 1), Vector4(x - 0.045, y + 0.08, 0.2, 0)])
	p.append_array([Vector4(0.3, 0.6, 0, 0), Vector4(0.3, -0.6, 0, 0)])
	_turned(g, "cast:lens", 0.0, p, 48)
	var glass: MeshInstance3D = Kit.commit(g, "Glass", root)
	glass.position.y = LENS_Y
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.set_surface_override_material(0, Kit.shader_mat(LENS))
	var l: OmniLight3D = Kit.light("Light", Vector3(0, LENS_Y, 0), Color(1.0, 0.9, 0.74), 0.0, 26.0, root)
	l.distance_fade_enabled = false   # it is meant to be seen from afar
	return root


## k 0..1. The glow in the glass comes with it; the light round it reaches the rings and the yard.
static func light_lamp(one: Node3D, k: float) -> void:
	((one.get_node("Glass") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("lit", k)
	(one.get_node("Light") as OmniLight3D).light_energy = 3.2 * k
