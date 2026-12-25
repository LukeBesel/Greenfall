extends RefCounted
## The pieces the scenes of life at Anvil's bases are put together from (life_scenes.gd). Each adds
## to a builder at a transform: y = 0 is what it stands on, +Z is its front.

const Props := preload("res://planet/planets/anvil/foundry_job_props.gd")
const IRON := Props.IRON
const DARK := Props.IRON_DARK
const CREAM := Props.CREAM
const YELLOW := Props.YELLOW
const TIMBER := "wood:#8a6546"
const PLANK := "wood:#a07a55"
const OLD_PLANK := "wood:#6d5743"
const ENAMEL: Array[String] = ["paint:#e9e2cf", "paint:#3f6f8f", "paint:#b5452f", "paint:#5f7d4a", "paint:#d9a441"]
const CLOTH: Array[String] = ["paint:#48678a", "paint:#c9bfa6", "paint:#a8553d", "paint:#6f8265", "paint:#d2a94e"]


static func at(x: float, y: float, z: float, yaw: float = 0.0) -> Transform3D:
	return KitMesh.xf(Vector3(x, y, z), Vector3(0, yaw, 0))


## An enamel mug with its ear; full: dark warm oil in it.
static func mug(b: KitMesh.Builder, t: Transform3D, k: int = 0, full: bool = true, s: float = 1.0) -> void:
	var u: Transform3D = t * Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO)
	var paint: String = ENAMEL[k % ENAMEL.size()]
	b.add(paint, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.075, 0, 1), Vector3(0.085, 0.17, 1), Vector3(0.075, 0.17, 1), Vector3(0.068, 0.02, 1), Vector3(0, 0.02, 0)]), 14), u)
	b.cyl(DARK, 0.088, 0.014, u * at(0, 0.162, 0), 0.003, 14)
	b.cyl("paint:#4a2a14" if full else paint, 0.074, 0.01, u * at(0, 0.168 if full else 0.03, 0), 0.002, 12)
	var ear := PackedVector3Array()
	for q: int in 6:
		var a: float = -PI * 0.5 + PI * q / 5.0
		ear.append(u * Vector3(0.08 + cos(a) * 0.055, 0.09 + sin(a) * 0.05, 0))
	b.tube(paint, ear, 0.012 * s, 5)


static func kettle(b: KitMesh.Builder, t: Transform3D, paint: String = "paint:#3f6f8f") -> void:
	b.add(paint, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.15, 0, 1), Vector3(0.17, 0.08, 0), Vector3(0.13, 0.2, 0), Vector3(0.07, 0.24, 1), Vector3(0, 0.25, 0)]), 16), t)
	b.cyl(DARK, 0.022, 0.04, t * at(0, 0.24, 0), 0.006, 8)
	b.tube(paint, PackedVector3Array([t * Vector3(0.13, 0.08, 0), t * Vector3(0.22, 0.13, 0), t * Vector3(0.26, 0.22, 0)]), 0.022, 7)
	var grip := PackedVector3Array()
	for q: int in 7:
		var a: float = PI * q / 6.0
		grip.append(t * Vector3(cos(a) * 0.12, 0.2 + sin(a) * 0.17, 0))
	b.tube(DARK, grip, 0.012, 5)


## Planks on two trestles; h is the height of the top.
static func table(b: KitMesh.Builder, t: Transform3D, size: Vector2, h: float) -> void:
	var n: int = maxi(2, roundi(size.y / 0.24))
	for k: int in n:
		b.box(PLANK if k % 2 else TIMBER, Vector3(size.x, 0.05, size.y / n - 0.012), t * at(0.01 * sin(k * 2.1), h - 0.025, (k + 0.5 - n * 0.5) * size.y / n), 0.008)
	for x: float in [-1.0, 1.0]:
		var px: float = x * (size.x * 0.5 - 0.18)
		b.box(TIMBER, Vector3(0.08, 0.08, size.y * 0.9), t * at(px, h - 0.09, 0), 0.01)
		for z: float in [-1.0, 1.0]:
			b.rod(TIMBER, t * Vector3(px + x * 0.07, -0.06, z * size.y * 0.42), t * Vector3(px, h - 0.08, z * size.y * 0.32), 0.032, 6)
		b.rod(IRON, t * Vector3(px, h * 0.4, -size.y * 0.36), t * Vector3(px, h * 0.4, size.y * 0.36), 0.014, 5)


## An empty cable drum on its side: every works' best table.
static func drum_table(b: KitMesh.Builder, t: Transform3D, r: float = 0.5, h: float = 0.55) -> void:
	b.cyl(TIMBER, r, 0.07, t, 0.012, 22)
	b.cyl(OLD_PLANK, r * 0.45, h - 0.1, t * at(0, 0.05, 0), 0.01, 14)
	b.cyl(PLANK, r, 0.07, t * at(0, h - 0.07, 0), 0.012, 22)
	for k: int in 4:
		var a: float = TAU * k / 4.0 + 0.4
		b.cyl(IRON, 0.03, 0.02, t * at(cos(a) * r * 0.6, h - 0.005, sin(a) * r * 0.6), 0.004, 6)


static func bench(b: KitMesh.Builder, t: Transform3D, long: float, paint: String) -> void:
	for x: float in [-1.0, 1.0]:
		var px: float = x * (long * 0.5 - 0.22)
		b.box(DARK, Vector3(0.07, 0.42, 0.42), t * at(px, 0.2, 0), 0.015)
		b.rod(DARK, t * Vector3(px, 0.4, -0.19), t * Vector3(px, 0.86, -0.3), 0.028, 6)
	for k: int in 3:
		b.box(paint, Vector3(long, 0.045, 0.125), t * at(0, 0.435, -0.14 + k * 0.14), 0.01)
	for k: int in 2:
		b.box(paint, Vector3(long, 0.12, 0.04), t * KitMesh.xf(Vector3(0, 0.6 + k * 0.17, -0.235 - k * 0.04), Vector3(-13, 0, 0)), 0.01)


## A low brick wall with a stone coping, h to the top of it.
static func low_wall(b: KitMesh.Builder, t: Transform3D, long: float, h: float) -> void:
	b.box("brick", Vector3(long, h, 0.36), t * at(0, h * 0.5 - 0.1, 0), 0.01)
	b.box("concrete", Vector3(long + 0.12, 0.09, 0.48), t * at(0, h - 0.045, 0), 0.02)


## A post in a foot that reaches under uneven ground.
static func post(b: KitMesh.Builder, p: Vector3, h: float, key: String = TIMBER, r: float = 0.05) -> void:
	b.cyl("concrete", r * 2.6, 0.34, KitMesh.xf(p + Vector3(0, -0.26, 0)), 0.02, 10)
	b.rod(key, p, p + Vector3(0, h, 0), maxf(r, 0.061), 8)


static func shelf(b: KitMesh.Builder, t: Transform3D, wide: float, levels: int, step: float = 0.45) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.13, 0.13]:
			b.box(TIMBER, Vector3(0.05, levels * step + 0.2, 0.05), t * at(x * wide * 0.5, (levels * step + 0.2) * 0.5 - 0.05, z), 0.008)
	for k: int in levels:
		b.box(PLANK, Vector3(wide + 0.06, 0.035, 0.36), t * at(0, step * (k + 1), 0), 0.006)
	b.rod(IRON, t * Vector3(-wide * 0.5, 0.15, -0.15), t * Vector3(wide * 0.5, levels * step, -0.15), 0.012, 5)


## A round pot by its profile (radius, height pairs), hollow at the top.
static func pot(b: KitMesh.Builder, t: Transform3D, shape: int, paint: String, s: float = 1.0) -> void:
	var forms: Array = [
		[[0.1, 0.0], [0.17, 0.1], [0.18, 0.2], [0.11, 0.3], [0.13, 0.35]],
		[[0.12, 0.0], [0.15, 0.14], [0.19, 0.26], [0.2, 0.28]],
		[[0.08, 0.0], [0.15, 0.08], [0.14, 0.18], [0.06, 0.3], [0.06, 0.4], [0.08, 0.43]],
		[[0.14, 0.0], [0.23, 0.09], [0.25, 0.15]],
	]
	var form: Array = forms[posmod(shape, forms.size())]
	var line := PackedVector3Array([Vector3(0, 0, 0)])
	for p: Array in form:
		line.append(Vector3(float(p[0]) * s, float(p[1]) * s, 0))
	var lip: Array = form[-1]
	line.append(Vector3((float(lip[0]) - 0.022) * s, float(lip[1]) * s, 1))
	line.append(Vector3((float(lip[0]) - 0.03) * s, (float(lip[1]) - 0.06) * s, 0))
	line.append(Vector3(0, (float(lip[1]) - 0.07) * s, 0))
	b.add(paint, KitMesh.lathe(line, 18), t)


static func pot_height(shape: int) -> float:
	return [0.35, 0.28, 0.43, 0.15][posmod(shape, 4)]


## A slatted crate of vegetables: 0 cabbages, 1 carrots, 2 potatoes, 3 tomatoes, 4 pumpkins, 5 leeks.
static func veg_crate(b: KitMesh.Builder, t: Transform3D, what: int) -> void:
	for z: float in [-0.21, 0.21]:
		for y: float in [0.06, 0.17]:
			b.box(PLANK, Vector3(0.62, 0.085, 0.022), t * at(0, y, z), 0.005)
	for x: float in [-0.3, 0.3]:
		b.box(TIMBER, Vector3(0.03, 0.22, 0.42), t * at(x, 0.11, 0), 0.006)
	b.box(OLD_PLANK, Vector3(0.58, 0.02, 0.4), t * at(0, 0.02, 0), 0.004)
	b.box(Props.SOIL, Vector3(0.56, 0.1, 0.38), t * at(0, 0.08, 0), 0.02)
	for k: int in 12:
		var p := Vector3(-0.21 + (k % 4) * 0.14, 0.19 + 0.03 * sin(k * 2.7), -0.12 + (k / 4) * 0.12)
		var turn := Basis(Vector3.UP, k * 1.7)
		match posmod(what, 6):
			0:
				if k % 2 == 0:
					b.add(Props.LEAF[k % 3], KitMesh.pebble(k % 4), t * Transform3D(turn.scaled(Vector3(0.105, 0.1, 0.105)), p))
			1:
				b.rod("paint:#d9762b", t * (p + Vector3(0, 0.02, 0.09)), t * (p + Vector3(0.01, 0.02, -0.05)), 0.03, 7)
				b.add(Props.LEAF[1], KitMesh.pebble(k % 4), t * Transform3D(turn.scaled(Vector3(0.035, 0.03, 0.06)), p + Vector3(0, 0.03, -0.09)))
			2:
				b.add("paint:#b08a58", KitMesh.pebble(k % 4), t * Transform3D(turn.scaled(Vector3(0.075, 0.05, 0.055)), p))
			3:
				b.add("paint:#c23f2c", KitMesh.pebble(k % 4), t * Transform3D(turn.scaled(Vector3(0.062, 0.056, 0.062)), p))
				b.add(Props.LEAF[0], KitMesh.pebble(1), t * Transform3D(turn.scaled(Vector3(0.022, 0.01, 0.022)), p + Vector3(0, 0.055, 0)))
			4:
				if k in [0, 3, 9, 6]:
					b.add("paint:#d4822a", KitMesh.pebble(k % 4), t * Transform3D(turn.scaled(Vector3(0.14, 0.105, 0.14)), p + Vector3(0, 0.02, 0)))
					b.rod("paint:#5f7d4a", t * (p + Vector3(0, 0.1, 0)), t * (p + Vector3(0.02, 0.17, 0)), 0.014, 5)
			5:
				b.rod(CREAM, t * (p + Vector3(0, 0, 0.14)), t * (p + Vector3(0, 0.01, 0.0)), 0.024, 6)
				b.rod(Props.LEAF[0], t * p, t * (p + Vector3(0.01, 0.04, -0.16)), 0.028, 6)


## A striped cloth roof, high at the back.
static func awning(b: KitMesh.Builder, t: Transform3D, wide: float, deep: float, paint_a: String, paint_b: String) -> void:
	var n: int = maxi(4, roundi(wide / 0.34))
	for k: int in n:
		var x: float = (k + 0.5 - n * 0.5) * wide / n
		var paint: String = paint_a if k % 2 else paint_b
		b.box(paint, Vector3(wide / n, 0.025, deep), t * KitMesh.xf(Vector3(x, 0, 0), Vector3(14, 0, 0)), 0.004)
		var lip: Vector3 = Basis(Vector3.RIGHT, deg_to_rad(14)) * Vector3(0, 0, deep * 0.5)
		b.add(paint, AnvilHubs.prism(PackedVector2Array([Vector2(-wide / n * 0.5, 0), Vector2(wide / n * 0.5, 0), Vector2(wide / n * 0.36, -0.13), Vector2(0, -0.18), Vector2(-wide / n * 0.36, -0.13)]), 0.016), t * KitMesh.xf(lip + Vector3(x, 0, 0)))


## A hut of planks with a window to the front, big enough to look lived in: w x d, a tin roof.
static func hut(b: KitMesh.Builder, t: Transform3D, paint: String) -> void:
	b.box("concrete", Vector3(2.3, 0.4, 1.9), t * at(0, -0.08, 0), 0.03)
	# Walls round a real opening, so the room behind the sill is seen.
	for x: float in [-0.78, 0.78]:
		b.box(paint, Vector3(0.54, 2.1, 0.08), t * at(x, 1.15, 0.8), 0.01)
	b.box(paint, Vector3(1.04, 0.86, 0.08), t * at(0, 0.53, 0.8), 0.01)
	b.box(paint, Vector3(1.04, 0.3, 0.08), t * at(0, 2.05, 0.8), 0.01)
	for x: float in [-1.01, 1.01]:
		b.box(paint, Vector3(0.08, 2.1, 1.6), t * at(x, 1.15, 0), 0.01)
	b.box("paint:#7a5a40", Vector3(2.0, 2.1, 0.08), t * at(0, 1.15, -0.8), 0.01)
	b.box("trim:#e08a3a", Vector3(1.85, 1.9, 0.02), t * at(0, 1.12, -0.74), 0.005)
	for k: int in 7:
		b.box(OLD_PLANK, Vector3(0.022, 2.08, 0.012), t * at(-0.96 + k * 0.32, 1.15, 0.846) if absf(-0.96 + k * 0.32) > 0.52 else t * at(-0.96, 1.15, 0.846), 0.003)
	for x: float in [-0.54, 0.54]:
		b.box(CREAM, Vector3(0.08, 1.04, 0.12), t * at(x, 1.43, 0.82), 0.01)
	b.box(CREAM, Vector3(1.16, 0.08, 0.12), t * at(0, 1.93, 0.82), 0.01)
	b.box(CREAM, Vector3(1.3, 0.06, 0.34), t * at(0, 0.96, 0.9), 0.012)
	for z: float in [-1.0, 1.0]:
		b.box("roofing", Vector3(2.5, 0.05, 1.12), t * KitMesh.xf(Vector3(0, 2.4, z * 0.5), Vector3(20 * z, 0, 0)), 0.01)
	b.box(DARK, Vector3(2.54, 0.07, 0.12), t * at(0, 2.6, 0), 0.015)
	for x: float in [-1.0, 1.0]:
		b.add(paint, AnvilHubs.prism(PackedVector2Array([Vector2(-0.82, 0), Vector2(0.82, 0), Vector2(0, 0.36)]), 0.06), t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, 2.2, 0)))
	b.cyl(IRON, 0.08, 0.75, t * at(-0.7, 2.35, -0.35), 0.01, 10)
	b.cyl(DARK, 0.13, 0.05, t * at(-0.7, 3.12, -0.35), 0.01, 10)


static func radio(b: KitMesh.Builder, t: Transform3D) -> void:
	b.box("paint:#7a4a2c", Vector3(0.44, 0.26, 0.16), t * at(0, 0.13, 0), 0.035, 2)
	b.box("paint:#c9b27c", Vector3(0.2, 0.17, 0.02), t * at(-0.09, 0.13, 0.08), 0.008)
	b.box("trim:#ffb45a", Vector3(0.13, 0.05, 0.02), t * at(0.11, 0.18, 0.078), 0.004)
	for x: float in [0.07, 0.15]:
		b.cyl(CREAM, 0.022, 0.03, t * KitMesh.xf(Vector3(x, 0.09, 0.075), Vector3(90, 0, 0)), 0.005, 10)
	b.rod("steel", t * Vector3(0.16, 0.26, 0), t * Vector3(0.36, 0.66, -0.05), 0.007, 5)


## The outline of a small railway: two straights and two half circles, first point again at the end.
static func oval(straight: float, r: float, y: float = 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	for side: float in [1.0, -1.0]:
		for q: int in 13:
			var a: float = -PI * 0.5 + PI * q / 12.0
			out.append(Vector3(side * (straight * 0.5 + cos(a) * r), y, side * sin(a) * r))
	out.append(out[0])
	return out


## Rails, sleepers and a cinder bed along an oval; gauge between the rails.
static func rails(b: KitMesh.Builder, straight: float, r: float, gauge: float, y: float = 0.0, bed: bool = true) -> void:
	var mid: PackedVector3Array = oval(straight, r)
	var curve := Curve3D.new()
	for p: Vector3 in mid:
		curve.add_point(p)
	var long: float = curve.get_baked_length()
	var n: int = roundi(long / (gauge * 0.75))
	for k: int in n:
		var here: Vector3 = curve.sample_baked(long * k / n)
		var ahead: Vector3 = curve.sample_baked(fposmod(long * k / n + 0.05, long)) - here
		var t := Transform3D(Basis(Vector3.UP, atan2(ahead.x, ahead.z)), here + Vector3(0, y, 0))
		if bed:
			b.box("cinder", Vector3(gauge * 2.3, 0.3, gauge * 0.86), t * at(0, -0.13, 0), 0.03)
		b.box(OLD_PLANK, Vector3(gauge * 1.6, gauge * 0.12, gauge * 0.24), t * at(0, gauge * 0.06, 0), 0.008)
	for s: float in [-0.5, 0.5]:
		b.tube("steel", oval(straight, r + gauge * s, y + gauge * 0.16), gauge * 0.042, 5)


## A little tub on four wheels, nose to -Z, for rails of this gauge.
static func tub(b: KitMesh.Builder, gauge: float, paint: String) -> void:
	var g: float = gauge
	b.box(DARK, Vector3(g * 0.8, g * 0.16, g * 1.9), at(0, g * 0.52, 0), 0.01)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.55, 0.55]:
			b.cyl("steel", g * 0.26, g * 0.1, KitMesh.xf(Vector3((x + 0.05) * g, g * 0.42, z * g), Vector3(0, 0, 90)), 0.008, 14)
	b.add(paint, AnvilHubs.prism(PackedVector2Array([Vector2(-0.42 * g, 0.62 * g), Vector2(0.42 * g, 0.62 * g), Vector2(0.68 * g, 1.35 * g), Vector2(-0.68 * g, 1.35 * g)]), g * 1.7))
	for x: float in [-0.68, 0.68]:
		b.box(DARK, Vector3(g * 0.07, g * 0.09, g * 1.8), at(x * g, g * 1.35, 0), 0.006)
	for z: float in [-0.87, 0.87]:
		b.box(DARK, Vector3(g * 1.4, g * 0.09, g * 0.07), at(0, g * 1.35, z * g), 0.006)


## What lies in a tub, a barge or on a heap: ore, coal, slag glass, bricks, pots, apples, coils.
static func cargo(b: KitMesh.Builder, t: Transform3D, what: String, size: Vector2, n: int = 14) -> void:
	for k: int in n:
		var u: float = fmod(k * 0.618, 1.0) - 0.5
		var v: float = (k + 0.5) / n - 0.5
		var lift: float = (0.25 - u * u) * 0.25 * size.x
		var p := Vector3(u * size.x * 0.82, lift, v * size.y * 0.86)
		var turn := Basis(Vector3.UP, k * 2.1) * Basis(Vector3.RIGHT, k * 1.3)
		var s: float = minf(size.x, size.y)
		match what:
			"bricks":
				b.box([Props.CLAY, Props.CLAY_DARK][k % 2], Vector3(0.2, 0.09, 0.1), t * Transform3D(Basis(Vector3.UP, (k % 3) * 0.2), p + Vector3(0, 0.03, 0)), 0.006)
			"pots":
				if k % 3 == 0:
					pot(b, t * Transform3D(Basis(), p), k, [Props.CLAY, Props.CLAY_DARK][k % 2], 0.7)
			"apples":
				b.add(["paint:#b8392b", "paint:#c9a13a"][k % 2], KitMesh.pebble(k % 4), t * Transform3D(turn.scaled(Vector3.ONE * 0.06), p + Vector3(0, 0.03, 0)))
			"flowers":
				b.add(Props.LEAF[k % 3], KitMesh.pebble(k % 4), t * Transform3D(turn.scaled(Vector3(0.12, 0.09, 0.12)), p + Vector3(0, 0.03, 0)))
				b.add(Props.BLOOM[k % 4], KitMesh.pebble(1), t * Transform3D(turn.scaled(Vector3.ONE * 0.05), p + Vector3(0.03, 0.14, 0)))
			"coils":
				if k % 3 == 0:
					b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0, 1), Vector3(0.12, 0, 1), Vector3(0.12, 0.12, 1), Vector3(0.05, 0.12, 1), Vector3(0.05, 0, 1)]), 14), t * at(p.x, p.y, p.z))
			_:
				var paint: String = {"ore": "paint:#8a4a30", "coal": "paint:#262322", "glass": "paint:#1b1826"}.get(what, "paint:#6b6058")
				b.add(paint, KitMesh.pebble(k % 4), t * Transform3D(turn.scaled(Vector3(0.34, 0.26, 0.3) * s * 0.5), p))


## A pressed bale of scrap with two straps.
static func bale(b: KitMesh.Builder, t: Transform3D, s: float) -> void:
	b.box("rusty", Vector3(s, s * 0.8, s), t * at(0, s * 0.4, 0), 0.03)
	for k: int in 14:
		var p := Vector3(sin(k * 3.7) * 0.46, 0.1 + 0.05 * (k % 13), cos(k * 2.3) * 0.46) * s
		b.box(["paint:#7d8287", "paint:#a8553d", "paint:#48678a", "steel"][k % 4], Vector3(0.3, 0.16, 0.26) * s, t * Transform3D(Basis(Vector3.UP, k * 0.8), p), 0.012)
	for x: float in [-0.25, 0.25]:
		b.box("steel", Vector3(0.045 * s, s * 0.88, s * 1.13), t * at(x * s, s * 0.42, 0), 0.006)


## A row of cloth flags along a sagging line from a to c; n of them hang, the rest is bare line.
static func flags(b: KitMesh.Builder, a: Vector3, c: Vector3, sag: float, n: int, most: int, paints: Array) -> void:
	var line := PackedVector3Array()
	for q: int in 13:
		var f: float = q / 12.0
		line.append(a.lerp(c, f) - Vector3(0, sag * 4.0 * f * (1.0 - f), 0))
	b.tube(DARK, line, 0.01, 4)
	var along: Vector3 = (c - a)
	var yaw: float = atan2(-along.z, along.x)
	for k: int in mini(n, most):
		var f: float = (k + 0.6) / (most + 0.2)
		var p: Vector3 = a.lerp(c, f) - Vector3(0, sag * 4.0 * f * (1.0 - f), 0)
		var slope: float = atan2(-sag * 4.0 * (1.0 - 2.0 * f), Vector2(along.x, along.z).length())
		var t := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, slope), p)
		b.add(str(paints[k % paints.size()]), AnvilHubs.prism(PackedVector2Array([Vector2(-0.15, 0), Vector2(0.15, 0), Vector2(0, -0.36)]), 0.014), t)


## Washing, hung by its top edge: overalls, shirt, apron, towel, sock, blanket.
static func washing(b: KitMesh.Builder, what: String, k: int) -> void:
	var paint: String = CLOTH[k % CLOTH.size()]
	match what:
		"overalls":
			b.box("paint:#48678a", Vector3(0.46, 0.5, 0.05), at(0, -0.42, 0), 0.02)
			for x: float in [-0.13, 0.13]:
				b.box("paint:#48678a", Vector3(0.2, 0.62, 0.05), KitMesh.xf(Vector3(x, -0.94, 0), Vector3(0, 0, x * 26)), 0.02)
				b.box("paint:#3c5674", Vector3(0.06, 0.24, 0.05), at(x, -0.1, 0), 0.01)
				b.cyl(YELLOW, 0.022, 0.02, KitMesh.xf(Vector3(x, -0.21, 0.02), Vector3(90, 0, 0)), 0.004, 8)
			b.box("paint:#3c5674", Vector3(0.22, 0.17, 0.02), at(0, -0.36, 0.03), 0.006)
		"shirt":
			b.box(paint, Vector3(0.44, 0.58, 0.04), at(0, -0.31, 0), 0.02)
			for x: float in [-1.0, 1.0]:
				b.box(paint, Vector3(0.17, 0.4, 0.04), KitMesh.xf(Vector3(x * 0.29, -0.2, 0), Vector3(0, 0, x * 24)), 0.02)
			b.box(CREAM, Vector3(0.03, 0.52, 0.01), at(0, -0.31, 0.022), 0.003)
		"apron":
			b.box("paint:#6b4a33", Vector3(0.5, 0.66, 0.03), at(0, -0.5, 0), 0.02)
			b.box("paint:#6b4a33", Vector3(0.28, 0.24, 0.03), at(0, -0.12, 0), 0.02)
			b.box("paint:#553926", Vector3(0.3, 0.16, 0.02), at(0, -0.5, 0.018), 0.006)
		"towel":
			b.box(CREAM, Vector3(0.5, 0.74, 0.025), at(0, -0.37, 0), 0.01)
			for y: float in [-0.56, -0.64]:
				b.box(paint, Vector3(0.505, 0.045, 0.028), at(0, y, 0), 0.004)
		"sock":
			b.box(paint, Vector3(0.13, 0.34, 0.05), at(0, -0.17, 0), 0.02)
			b.box(paint, Vector3(0.24, 0.12, 0.05), at(0.06, -0.36, 0), 0.03)
			b.box(CREAM, Vector3(0.135, 0.05, 0.053), at(0, -0.05, 0), 0.006)
		_:
			b.box(paint, Vector3(0.95, 0.9, 0.03), at(0, -0.45, 0), 0.01)
			for q: int in 3:
				b.box(CLOTH[(k + q + 1) % CLOTH.size()], Vector3(0.96, 0.09, 0.034), at(0, -0.2 - q * 0.25, 0), 0.004)
	for x: float in [-0.12, 0.12]:
		b.box(PLANK, Vector3(0.025, 0.09, 0.05), at(x if what != "sock" else x * 0.3, 0.0, 0), 0.004)
