extends RefCounted
## What stands at the Cold Store's scales (scales.gd): the big iron balance, the rack, the five goods, the
## motor sledges with the crews' crates, the list on the wall. Everything is kit geometry; each function
## gives one mesh. Metres; y = 0 is the snow (goods and crates: their own bottom).

const ARM: float = 1.6        # from the pivot to a pan's hook
const PIVOT_Y: float = 2.72
const PAN_Y: float = 0.62     # a pan's top when the beam is level
const PAN := Vector2(1.5, 1.3)
const DIAL_R: float = 0.86
const RACK_Y: float = 0.42
const GAP: float = 0.8        # between two goods on the rack
const RAMP := Vector2(-0.68, -1.6)  # the ramp behind the crate's pan: z of its top and its foot
const RAMP_Y: float = 0.52
const IRON := "paint:#39434d"
const BRASS := "paint:#b98d3e"
const ENAMEL := "paint:#d3cdbb"
const INK := "paint:#20262c"
const CHALK := "paint:#f2f1ea"
const CRATES: Array = [
	{"size": Vector3(0.6, 0.5, 0.78), "paint": "#b5632f"},
	{"size": Vector3(0.6, 0.62, 0.86), "paint": "#3f7184"},
	{"size": Vector3(0.62, 0.8, 0.92), "paint": "#56704a"},
	{"size": Vector3(0.36, 0.26, 0.42), "paint": "#c9a24a"},
]


static func builder(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, TideProps.PALETTES["rime"], "repaired")


## clean: food and paint that was looked after; the iron outside may rust a little.
static func made(b: KitMesh.Builder, name_: String, clean: bool = false) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, "restored" if clean else "repaired")
	mi.name = name_
	return mi


static func _at(x: float, y: float, z: float, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(Vector3(x, y, z), rot)


# --- The balance ------------------------------------------------------------------------------------

## What never moves: the timber deck, the cast column, the brass scale with one mark for each step of
## weight (marks: the needle's angles, radians), the bell's bracket, the ramp the sledges use.
static func stand(marks: Array, long_marks: Array) -> MeshInstance3D:
	var b := builder(41)
	var wood: String = TideProps.m(null, "timber")
	var dark: String = TideProps.m(null, "timber2")
	for k: int in 5:
		b.box(wood if k % 2 else dark, Vector3(ARM * 2.0 + PAN.x + 0.2, 0.5, 0.28), _at(0, -0.13, (k - 2) * 0.295), 0.02)
	for sd: float in [-1.0, 1.0]:
		b.box(IRON, Vector3(0.1, 0.05, 1.5), _at(sd * (ARM + 0.45), 0.13, 0), 0.01)
		for z: float in [-0.6, 0.6]:
			b.add(IRON, KitMesh.bolt(0.04, 0.03), _at(sd * (ARM + 0.45), 0.155, z))
	# The column: a stepped foot, a fluted shaft, two cheeks that hold the knife edge.
	b.box(IRON, Vector3(0.78, 0.14, 0.78), _at(0, 0.19, 0), 0.04)
	b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.3, 0.26, 0), Vector3(0.3, 0.32, 1), Vector3(0.2, 0.4, 0), Vector3(0.15, 0.56, 0), Vector3(0.115, 0.8, 0), Vector3(0.1, 2.1, 0), Vector3(0.15, 2.2, 1), Vector3(0.15, 2.28, 1), Vector3(0.09, 2.34, 0), Vector3(0.0, 2.34, 0)]), 16))
	for k: int in 8:
		var a: float = TAU * k / 8.0
		b.rod(IRON, Vector3(cos(a) * 0.118, 0.82, sin(a) * 0.118), Vector3(cos(a) * 0.1, 2.08, sin(a) * 0.1), 0.02, 5)
	b.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0.12, 0.84, 0), Vector3(0.145, 0.88, 1), Vector3(0.12, 0.92, 0)]), 16))
	for sd: float in [-1.0, 1.0]:
		b.box(IRON, Vector3(0.2, 0.5, 0.05), _at(0, PIVOT_Y - 0.2, sd * 0.16), 0.02)
		b.rod(BRASS, Vector3(0, PIVOT_Y, sd * 0.13), Vector3(0, PIVOT_Y, sd * 0.22), 0.07, 14)
	# The scale: an enamel fan in a brass rim, held behind the beam.
	for sd: float in [-1.0, 1.0]:
		b.rod(IRON, Vector3(sd * 0.05, PIVOT_Y - 0.1, -0.18), Vector3(sd * 0.5, PIVOT_Y + 0.6, -0.14), 0.028, 6)
	const SEGS := 22
	var span: float = 1.02
	for k: int in SEGS:
		var a: float = lerpf(-span, span, (k + 0.5) / SEGS)
		var turn := Basis(Vector3.BACK, -a)
		var wide: float = span * 2.0 / SEGS
		b.box(ENAMEL, Vector3(wide * (DIAL_R - 0.08) + 0.012, 0.27, 0.03), Transform3D(turn, Vector3(0, PIVOT_Y, -0.1) + turn * Vector3(0, DIAL_R - 0.135, 0)), 0.002)
		b.box(BRASS, Vector3(wide * (DIAL_R + 0.03) + 0.012, 0.05, 0.07), Transform3D(turn, Vector3(0, PIVOT_Y, -0.09) + turn * Vector3(0, DIAL_R + 0.02, 0)), 0.008)
		b.box(BRASS, Vector3(wide * (DIAL_R - 0.28) + 0.01, 0.03, 0.05), Transform3D(turn, Vector3(0, PIVOT_Y, -0.09) + turn * Vector3(0, DIAL_R - 0.28, 0)), 0.006)
	for m: float in marks:
		for sd: float in [-1.0, 1.0]:
			_mark(b, sd * m, 0.016, 0.1, INK)
	for m: float in long_marks:
		for sd: float in [-1.0, 1.0]:
			_mark(b, sd * m, 0.026, 0.17, INK)
	_mark(b, 0.0, 0.05, 0.2, "paint:#a5382c")
	# The bell's hook on top of the scale.
	var top: float = PIVOT_Y + DIAL_R
	b.rod(IRON, Vector3(0, top, -0.1), Vector3(0, top + 0.36, -0.1), 0.028, 6)
	b.rod(IRON, Vector3(0, top + 0.34, -0.12), Vector3(0, top + 0.34, 0.1), 0.024, 6)
	# The ramp.
	var a0 := Vector3(ARM, RAMP_Y, RAMP.x)
	var a1 := Vector3(ARM, 0.02, RAMP.y)
	for sd: float in [-1.0, 1.0]:
		var side := Vector3(sd * 0.27, 0, 0)
		b.box(wood, Vector3(0.24, 0.07, a0.distance_to(a1) + 0.04), Transform3D(Basis(Vector3.RIGHT, -atan2(a0.y - a1.y, a0.z - a1.z)), (a0 + a1) * 0.5 + side), 0.015)
		b.box(dark, Vector3(0.1, RAMP_Y, 0.1), _at(ARM + sd * 0.27, RAMP_Y * 0.5 - 0.06, RAMP.x - 0.06), 0.01)
	b.box(dark, Vector3(0.78, 0.08, 0.1), _at(ARM, RAMP_Y - 0.1, RAMP.x - 0.06), 0.01)
	return made(b, "Stand")


static func _mark(b: KitMesh.Builder, a: float, wide: float, long: float, key: String) -> void:
	var turn := Basis(Vector3.BACK, -a)
	b.box(key, Vector3(wide, long, 0.012), Transform3D(turn, Vector3(0, PIVOT_Y, -0.079) + turn * Vector3(0, DIAL_R - 0.02 - long * 0.5, 0)), 0.001)


## The beam, its pivot at the origin: a riveted iron truss that thins toward its ends.
static func beam() -> MeshInstance3D:
	var b := builder(42)
	b.rod(IRON, Vector3(0, 0, -0.11), Vector3(0, 0, 0.11), 0.2, 18)
	b.rod(BRASS, Vector3(0, 0, 0.1), Vector3(0, 0, 0.13), 0.13, 16)
	for sd: float in [-1.0, 1.0]:
		var top0 := Vector3(sd * 0.08, 0.2, 0)
		var low0 := Vector3(sd * 0.08, -0.17, 0)
		var end := Vector3(sd * ARM, 0, 0)
		_bar(b, top0, end + Vector3(0, 0.05, 0), 0.085, 0.14)
		_bar(b, low0, end - Vector3(0, 0.05, 0), 0.075, 0.14)
		for k: int in 4:
			var t: float = 0.2 + k * 0.19
			var up: Vector3 = top0.lerp(end + Vector3(0, 0.05, 0), t)
			var down: Vector3 = low0.lerp(end - Vector3(0, 0.05, 0), t + 0.09)
			b.rod(IRON, up, down, 0.022, 5)
			b.rod(IRON, down, top0.lerp(end + Vector3(0, 0.05, 0), t + 0.19), 0.022, 5)
			b.rod(BRASS, up + Vector3(0, 0, 0.06), up + Vector3(0, 0, 0.085), 0.024, 8)
		b.rod(BRASS, end - Vector3(0, 0, 0.1), end + Vector3(0, 0, 0.1), 0.075, 12)
	return made(b, "Beam")


static func _bar(b: KitMesh.Builder, from: Vector3, to: Vector3, high: float, deep: float) -> void:
	var d: Vector3 = to - from
	b.box(IRON, Vector3(d.length(), high, deep), Transform3D(Basis(Vector3.BACK, atan2(d.y, d.x)), (from + to) * 0.5), 0.015)


static func needle() -> MeshInstance3D:
	var b := builder(43)
	b.rod(INK, Vector3(0, -0.12, 0), Vector3(0, DIAL_R - 0.2, 0), 0.02, 6)
	b.add("paint:#a5382c", KitMesh.lathe(PackedVector3Array([Vector3(0.055, 0, 1), Vector3(0.03, 0.12, 0), Vector3(0.0, 0.2, 0)]), 8), _at(0, DIAL_R - 0.27, 0))
	b.rod(BRASS, Vector3(0, 0, -0.02), Vector3(0, 0, 0.05), 0.06, 12)
	return made(b, "Needle", true)


## A pan with its chains. Origin: the hook at the beam's end, so it hangs plumb whatever the beam does.
static func pan() -> MeshInstance3D:
	var b := builder(44)
	var y: float = PAN_Y - PIVOT_Y
	var hx: float = PAN.x * 0.5
	var hz: float = PAN.y * 0.5
	for k: int in 5:
		b.box(TideProps.m(null, "timber"), Vector3(PAN.x - 0.06, 0.06, 0.245), _at(0, y - 0.03, (k - 2) * 0.25), 0.012)
	for sd: float in [-1.0, 1.0]:
		b.box(IRON, Vector3(PAN.x + 0.04, 0.12, 0.05), _at(0, y - 0.05, sd * hz), 0.012)
		b.box(IRON, Vector3(0.05, 0.12, PAN.y + 0.04), _at(sd * hx, y - 0.05, 0), 0.012)
	var ring := Vector3(0, -0.34, 0)
	b.rod(IRON, Vector3(0, 0.03, 0), ring, 0.03, 6)
	b.add(BRASS, KitMesh.bevel_cylinder(0.09, 0.07, 0.02, 12), _at(0, ring.y - 0.05, 0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_chain(b, ring, Vector3(sx * hx, y + 0.02, sz * hz))
			b.add(BRASS, KitMesh.bevel_cylinder(0.045, 0.06, 0.015, 8), _at(sx * hx, y, sz * hz))
	return made(b, "Pan")


## Links, every other one turned: flat little plates read as a chain from the camera's height.
static func _chain(b: KitMesh.Builder, from: Vector3, to: Vector3) -> void:
	b.rod(IRON, from, to, 0.012, 4)
	var n: int = int(from.distance_to(to) / 0.13)
	var along: Transform3D = KitMesh.look_y(from, to - from)
	for k: int in n:
		b.box(IRON, Vector3(0.055, 0.1, 0.018), along * _at(0, (k + 0.5) * from.distance_to(to) / n, 0, Vector3(0, 90.0 * (k % 2), 0)), 0.006)


## The small brass bell; it swings round its own top.
static func bell() -> MeshInstance3D:
	var b := builder(45)
	b.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0.135, -0.24, 1), Vector3(0.115, -0.2, 0), Vector3(0.085, -0.12, 0), Vector3(0.07, -0.05, 0), Vector3(0.03, -0.015, 0), Vector3(0, -0.01, 0)]), 14))
	b.rod(INK, Vector3(0, -0.05, 0), Vector3(0, -0.27, 0), 0.022, 6)
	return made(b, "Bell", true)


# --- The rack and the goods ---------------------------------------------------------------------------

## A low rack for `n` goods, x to the east, its front to the south. A worn outline where each thing lives.
static func rack(n: int) -> MeshInstance3D:
	var b := builder(46)
	var wood: String = TideProps.m(null, "timber")
	var dark: String = TideProps.m(null, "timber2")
	var wide: float = n * GAP + 0.1
	for k: int in 3:
		b.box(wood, Vector3(wide, 0.06, 0.2), _at(0, RACK_Y - 0.03, (k - 1) * 0.215), 0.012)
	b.box(wood, Vector3(wide, 0.16, 0.05), _at(0, RACK_Y + 0.18, -0.33), 0.012)
	for k: int in 4:
		var x: float = lerpf(-wide * 0.5 + 0.12, wide * 0.5 - 0.12, k / 3.0)
		for sd: float in [-1.0, 1.0]:
			b.box(dark, Vector3(0.1, RACK_Y + 0.4, 0.1), _at(x, (RACK_Y - 0.4) * 0.5 - 0.06, sd * 0.24), 0.012)
		b.box(dark, Vector3(0.08, 0.5, 0.06), _at(x, RACK_Y + 0.05, -0.33), 0.012)
		b.box(dark, Vector3(0.08, 0.07, 0.5), _at(x, 0.16, 0), 0.01)
	for k: int in n:
		for sd: float in [-1.0, 1.0]:  # chalked round, so the empty place says what goes there
			b.box("paint:#b9b6a8", Vector3(0.52, 0.008, 0.02), _at((k - (n - 1) * 0.5) * GAP, RACK_Y + 0.002, sd * 0.25), 0.001)
			b.box("paint:#b9b6a8", Vector3(0.02, 0.008, 0.5), _at((k - (n - 1) * 0.5) * GAP + sd * 0.26, RACK_Y + 0.002, 0), 0.001)
	return made(b, "Rack")


static func good(id: String) -> MeshInstance3D:
	var b := builder(50 + hash(id) % 40)
	var wood: String = TideProps.m(null, "timber")
	match id:
		"jars":
			b.box(wood, Vector3(0.44, 0.05, 0.4), _at(0, 0.025, 0), 0.01)
			for sd: float in [-1.0, 1.0]:
				b.box(wood, Vector3(0.44, 0.07, 0.03), _at(0, 0.075, sd * 0.19), 0.008)
				b.box(wood, Vector3(0.03, 0.07, 0.4), _at(sd * 0.21, 0.075, 0), 0.008)
			for k: int in 4:
				var t: Transform3D = _at(-0.1 + (k % 2) * 0.2, 0.05, -0.09 + (k / 2) * 0.18)
				b.cyl(["paint:#8e2440", "paint:#c58a1c", "paint:#b8481d", "paint:#6f8436"][k], 0.082, 0.19, t, 0.02, 12)
				b.cyl("paint:#cfd8d6", 0.066, 0.05, t * _at(0, 0.185, 0), 0.01, 12)
				b.cyl(ENAMEL, 0.078, 0.045, t * _at(0, 0.23, 0), 0.01, 12)
				b.box(ENAMEL, Vector3(0.09, 0.07, 0.01), t * _at(0, 0.1, 0.081), 0.002)
		"tins":
			b.box(wood, Vector3(0.46, 0.05, 0.42), _at(0, 0.025, 0), 0.01)
			for sd: float in [-1.0, 1.0]:
				for y: float in [0.09, 0.19]:
					b.box(wood, Vector3(0.46, 0.075, 0.03), _at(0, y, sd * 0.2), 0.008)
					b.box(wood, Vector3(0.03, 0.075, 0.42), _at(sd * 0.22, y, 0), 0.008)
			for k: int in 6:
				var t: Transform3D = _at(-0.13 + (k % 3) * 0.13, 0.05, -0.08 + (k / 3) * 0.16)
				b.cyl("paint:#aeb8bd", 0.06, 0.27, t, 0.008, 12)
				b.cyl("paint:#a83a2a" if k % 2 else "paint:#2f6f79", 0.062, 0.17, t * _at(0, 0.06, 0), 0.003, 12)
		"flour":
			b.add("paint:#d8ccb0", KitMesh.lathe(PackedVector3Array([Vector3(0.0, 0.0, 0), Vector3(0.17, 0.0, 0), Vector3(0.215, 0.06, 0), Vector3(0.225, 0.18, 0), Vector3(0.2, 0.3, 0), Vector3(0.13, 0.385, 0), Vector3(0.055, 0.42, 0), Vector3(0.05, 0.44, 1), Vector3(0.09, 0.5, 0), Vector3(0.0, 0.47, 0)]), 14), Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.86)), Vector3.ZERO))
			b.add("paint:#8a7752", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0.41, 0), Vector3(0.07, 0.43, 1), Vector3(0.05, 0.45, 0)]), 12))
			# A miller's stripe and an ear of corn printed on the front.
			for k: int in 7:
				var a: float = (k - 3) * 0.2
				b.box("paint:#3f7184", Vector3(0.05, 0.03, 0.01), Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 0.226, 0.1, cos(a) * 0.196)), 0.002)
			for k: int in 3:
				for sd: float in [-1.0, 1.0]:
					b.box("paint:#a8772e", Vector3(0.022, 0.05, 0.01), _at(sd * 0.022, 0.18 + k * 0.045, 0.199 - k * 0.006, Vector3(-6, 0, -sd * 32.0)), 0.002)
		"cheese":
			var t: Transform3D = _at(0, 0.0, 0, Vector3(0, 228, 0))  # the cut to the front
			const CUT: float = 300.0
			b.add("paint:#b3402b", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.2, 0, 0), Vector3(0.23, 0.03, 0), Vector3(0.23, 0.18, 0), Vector3(0.2, 0.21, 0), Vector3(0, 0.21, 0)]), 26, CUT), t)
			for a: float in [0.0, CUT]:
				# The cut faces: butter yellow, with a few holes.
				var face := t * Transform3D(Basis(Vector3.UP, -deg_to_rad(a)), Vector3.ZERO)
				b.box("paint:#e6bd57", Vector3(0.208, 0.185, 0.012), face * _at(0.11, 0.105, 0), 0.002)
				for h: Vector3 in [Vector3(0.07, 0.13, 0.018), Vector3(0.14, 0.07, 0.024), Vector3(0.17, 0.14, 0.014)]:
					b.rod("paint:#b98a2c", face * Vector3(h.x, h.y, -0.009), face * Vector3(h.x, h.y, 0.009), h.z, 8)
		"herring":
			b.add(wood, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.175, 0, 1), Vector3(0.205, 0.12, 0), Vector3(0.215, 0.23, 0), Vector3(0.205, 0.34, 0), Vector3(0.18, 0.46, 1), Vector3(0.16, 0.46, 1), Vector3(0.16, 0.41, 0), Vector3(0, 0.41, 0)]), 16))
			for y: float in [0.05, 0.14, 0.32, 0.41]:
				var r: float = 0.191 if y in [0.05, 0.41] else 0.212
				b.add(IRON, KitMesh.bevel_cylinder(r, 0.032, 0.006, 16), _at(0, y - 0.016, 0))
			for k: int in 5:  # tails up, as they pack them
				var a: float = TAU * k / 5.0 + 0.4
				var f: Transform3D = _at(cos(a) * 0.085, 0.4, sin(a) * 0.085, Vector3(sin(a) * 16.0, 40.0 * k, -cos(a) * 16.0))
				b.add("paint:#9fb4be", KitMesh.lathe(PackedVector3Array([Vector3(0.036, 0, 0), Vector3(0.03, 0.05, 0), Vector3(0.012, 0.12, 0), Vector3(0, 0.13, 0)]), 7), f)
				for sd: float in [-1.0, 1.0]:
					b.box("paint:#7e96a3", Vector3(0.028, 0.075, 0.008), f * _at(sd * 0.022, 0.145, 0, Vector3(0, 0, -sd * 30.0)), 0.002)
	return made(b, id.capitalize(), true)


# --- The sledges ------------------------------------------------------------------------------------

## Crew k's crate on its motor sledge, its nose to the north (-z). The lamp is lamp().
static func sledge(k: int) -> MeshInstance3D:
	var b := builder(60 + k)
	for sd: float in [-1.0, 1.0]:
		b.box("steel", Vector3(0.06, 0.05, 1.0), _at(sd * 0.24, 0.03, 0.04), 0.012)
		b.box("steel", Vector3(0.06, 0.05, 0.2), _at(sd * 0.24, 0.08, -0.52, Vector3(-32, 0, 0)), 0.012)
		for z: float in [-0.34, 0.36]:
			b.box("steel", Vector3(0.045, 0.1, 0.045), _at(sd * 0.24, 0.09, z), 0.008)
	b.box(TideProps.m(null, "timber"), Vector3(0.62, 0.05, 1.02), _at(0, 0.155, 0), 0.012)
	# The little motor in the nose, a lamp post on it.
	b.box("paint:orange", Vector3(0.5, 0.16, 0.16), _at(0, 0.25, -0.43), 0.03)
	for x: float in [-0.12, 0.0, 0.12]:
		b.box(INK, Vector3(0.05, 0.08, 0.01), _at(x, 0.26, -0.515), 0.002)
	b.rod(IRON, Vector3(0.24, 0.18, -0.43), Vector3(0.24, _lamp_y(k), -0.43), 0.018, 6)
	b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.075, 0, 1), Vector3(0.03, 0.05, 0), Vector3(0, 0.055, 0)]), 10), _at(0.24, _lamp_y(k) + 0.02, -0.43))
	# The crate, sealed: corner irons, two straps, the crew's number.
	var s: Vector3 = CRATES[k]["size"]
	var mid := Vector3(0, 0.18, 0.08 if k < 3 else 0.12)
	var body: Transform3D = _at(mid.x, mid.y + s.y * 0.5, mid.z)
	b.box("wood:" + str(CRATES[k]["paint"]), s, body, 0.018)
	for n: int in 2:  # the joints between its boards
		b.box(INK, Vector3(s.x + 0.004, 0.008, s.z + 0.004), body * _at(0, (n - 0.5) * s.y * 0.36, 0), 0.001)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(IRON, Vector3(0.05, s.y + 0.015, 0.05), body * _at(sx * (s.x * 0.5 - 0.015), 0, sz * (s.z * 0.5 - 0.015)), 0.008)
	for sz: float in [-0.24, 0.24]:
		b.box(BRASS, Vector3(s.x + 0.02, s.y + 0.02, 0.045), body * _at(0, 0, sz * s.z), 0.006)
	b.decal("num_0%d" % (k + 1), Vector2.ONE * minf(s.x, s.y) * 0.6, body * _at(-s.x * 0.14, 0, s.z * 0.5 + 0.002))
	return made(b, "Sledge%d" % (k + 1), true)


static func _lamp_y(k: int) -> float:
	return maxf(0.62, 0.36 + (CRATES[k]["size"] as Vector3).y)


static func lamp(k: int) -> MeshInstance3D:
	var b := builder(70 + k)
	b.cyl("trim:warm", 0.05, 0.085, _at(0.24, _lamp_y(k) - 0.065, -0.43), 0.012, 10)
	return made(b, "Lamp")


## The chalk mark on a crate's face (its place on sledge k), `high` metres tall.
static func tick(high: float) -> MeshInstance3D:
	var b := builder(80)
	b.box(CHALK, Vector3(high * 0.17, high * 0.5, 0.006), _at(-high * 0.2, -high * 0.16, 0, Vector3(0, 0, 40)), 0.001)
	b.box(CHALK, Vector3(high * 0.17, high * 0.98, 0.006), _at(high * 0.18, 0, 0, Vector3(0, 0, -32)), 0.001)
	var mi := made(b, "Tick", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func tick_on_crate(k: int) -> Vector3:
	var s: Vector3 = CRATES[k]["size"]
	return Vector3(s.x * 0.27, 0.18 + s.y * 0.52, (0.08 if k < 3 else 0.12) + s.z * 0.5 + 0.008)


# --- The list ----------------------------------------------------------------------------------------

const BOARD := Vector2(2.2, 1.75)


## The slate on a post of the dock's canopy (post_x: from its middle), facing +z. Rows and boxes for four ticks.
static func board(post_x: float) -> MeshInstance3D:
	var b := builder(90)
	for sd: float in [-1.0, 1.0]:
		b.box(IRON, Vector3(0.3, 0.09, 0.26), _at(post_x, sd * 0.55, -0.13), 0.012)
	b.box(TideProps.m(null, "timber2"), Vector3(BOARD.x + 0.16, BOARD.y + 0.16, 0.06), _at(0, 0, 0), 0.02)
	b.box("wood:#27343b", Vector3(BOARD.x, BOARD.y, 0.03), _at(0, 0, 0.03), 0.004)
	b.box(CHALK, Vector3(BOARD.x - 0.3, 0.02, 0.006), _at(0, BOARD.y * 0.5 - 0.4, 0.047), 0.001)
	for k: int in 4:
		for sd: float in [-1.0, 1.0]:
			var at: Vector3 = board_box(k)
			b.box(CHALK, Vector3(0.2, 0.016, 0.006), _at(at.x, at.y + sd * 0.1, 0.047), 0.001)
			b.box(CHALK, Vector3(0.016, 0.2, 0.006), _at(at.x + sd * 0.1, at.y, 0.047), 0.001)
	return made(b, "List", true)


static func board_box(k: int) -> Vector3:
	return Vector3(-BOARD.x * 0.5 + 0.28, BOARD.y * 0.5 - 0.6 - k * 0.3, 0.052)


## A line of chalk on it. row -1: the title.
static func words(text: String, row: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.face("bold", 1)
	l.font_size = 64
	l.outline_size = 0
	l.modulate = Color(0.95, 0.95, 0.9)
	l.double_sided = false
	l.shaded = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.visibility_range_end = 60.0
	var wide: float = BOARD.x - (0.3 if row < 0 else 0.7)
	l.pixel_size = minf(0.0044 if row < 0 else 0.0038, wide / maxf(1.0, l.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x))
	if row < 0:
		l.position = Vector3(0, BOARD.y * 0.5 - 0.23, 0.05)
	else:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.position = board_box(row) + Vector3(0.22 , 0, 0)
	return l


## The strip light under the dock's canopy, lit when all is weighed.
static func hall_light(long: float) -> MeshInstance3D:
	var b := builder(91)
	b.box("trim:warm", Vector3(long, 0.05, 0.08), Transform3D.IDENTITY, 0.01)
	var mi := made(b, "HallLight")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
