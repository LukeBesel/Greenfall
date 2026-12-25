extends RefCounted
## What the ice suns are made of (ice_suns.gd): the frame with its five hooks, the bench with the three cake tins,
## the lid with the recipe, the five bright things in the snow, and the suns. All of it is built from the kit
## (art/kit/kit_mesh.gd) and shared by name. y is up. A sun is made lying on its back, as it freezes in its tin;
## HANG stands it up.

const Moment := preload("res://planet/planets/rime/fun/ice_moment.gd")

const WOOD := "wood:#8f6e4a"
const WOOD_DARK := "wood:#6d5138"
const PAPER := "soft#efe7d2"
const INK := "soft#5a5046"

## Red berries, blue buttons, orange peel, green needles, yellow wool. The numbers are saved.
const COLOURS: Array[String] = ["#b3202a", "#2f62b5", "#e8842a", "#3f8a4a", "#e6bf3c"]
enum { ROUND, STAR, FLOWER }

const RAIL_M: float = 2.42   # how high the rail is
const SUN_R: float = 0.36
const RIBBON_M: float = 0.8
const HANG := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
const SIDES: int = 60


static func _made(key: String, make: Callable) -> Mesh:
	return KitMesh.cached("rime_ice_suns:" + key, func() -> Mesh:
		var b := Moment.Bits.new()
		make.call(b)
		return b.mesh()) as Mesh


# --- What stands there ---------------------------------------------------------------------------------

## One trestle of the frame, its feet a little under the snow.
static func post() -> Mesh:
	return _made("post", func(b: Moment.Bits) -> void:
		for s: float in [-1.0, 1.0]:
			b.rod(WOOD, Vector3(0, -0.2, s * 0.56), Vector3(0, RAIL_M + 0.1, s * -0.05), 0.05)
		b.rod(WOOD_DARK, Vector3(0, 0.8, -0.44), Vector3(0, 0.8, 0.44), 0.034)
		for k: int in 3:
			b.cyl("soft#cdbf9f", 0.085, 0.03, Vector3(0, RAIL_M - 0.07 + k * 0.032, 0)))


static func rail(length: float) -> Mesh:
	return _made("rail%.2f" % length, func(b: Moment.Bits) -> void:
		b.rod(WOOD, Vector3(-length * 0.5, 0, 0), Vector3(length * 0.5, 0, 0), 0.045))


static func hook() -> Mesh:
	return _made("hook", func(b: Moment.Bits) -> void:
		b.tube("metal#8b9298", PackedVector3Array([Vector3(0, 0.0, 0), Vector3(0, -0.07, 0), Vector3(0.022, -0.1, 0), Vector3(0.045, -0.085, 0), Vector3(0.047, -0.06, 0)]), 0.008, 6))


static func string_() -> Mesh:
	return _made("string", func(b: Moment.Bits) -> void:
		b.rod("soft#d9cfb8", Vector3(0, -0.09, 0), Vector3(0, -(DROP_M - SUN_R) - 0.02, 0), 0.007, 6))


const DROP_M: float = 0.82  # from the rail down to a sun's middle


static func bench() -> Mesh:
	return _made("bench", func(b: Moment.Bits) -> void:
		for z: float in [-0.275, 0.0, 0.275]:
			b.box(WOOD, Vector3(2.6, 0.05, 0.265), Vector3(0, 0.475, z))
		for x: float in [-1.0, 1.0]:
			b.box(WOOD_DARK, Vector3(0.07, 0.07, 0.74), Vector3(x * 1.08, 0.415, 0))
			for z: float in [-0.29, 0.29]:
				b.box(WOOD_DARK, Vector3(0.075, 0.62, 0.075), Vector3(x * 1.08, 0.12, z)))


## The jug the water came in.
static func jug() -> Mesh:
	return _made("jug", func(b: Moment.Bits) -> void:
		b.turned("gloss#dfe6ea", [Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.17, 0.04), Vector2(0.17, 0.22), Vector2(0.11, 0.36), Vector2(0.115, 0.42), Vector2(0.1, 0.42), Vector2(0.095, 0.36), Vector2(0.0, 0.33)])
		b.tube("gloss#2f4f86", PackedVector3Array([Vector3(0.11, 0.37, 0), Vector3(0.22, 0.36, 0), Vector3(0.26, 0.27, 0), Vector3(0.24, 0.16, 0), Vector3(0.165, 0.12, 0)]), 0.016, 8))


## The lid with the recipe, leaning.
static func lid() -> Mesh:
	return _made("lid", func(b: Moment.Bits) -> void:
		b.cyl("metal#c2cbd2", 0.31, 0.03, Vector3.ZERO, Vector3(90, 0, 0), 32)
		b.box(PAPER, Vector3(0.36, 0.34, 0.006), Vector3(0, 0, 0.034), Vector3(0, 0, 3), 0.001)
		for k: int in 6:
			b.box(INK, Vector3([0.24, 0.27, 0.2, 0.26, 0.23, 0.12][k], 0.011, 0.004), Vector3(-0.01, 0.12 - k * 0.045, 0.039), Vector3(0, 0, 3), 0.0005))


## A cake tin: its shape is the sun's.
static func tin(shape: int) -> Mesh:
	return KitMesh.cached("rime_ice_suns:tin%d" % shape, func() -> Mesh:
		var steel := Color(0.76, 0.8, 0.83)
		var dark := Color(0.5, 0.54, 0.58)
		var m: ArrayMesh = _poured(shape, SUN_R + 0.012, [[0.0, 0.012, dark], [0.95, 0.012, dark], [1.0, 0.03, steel], [1.02, 0.115, steel], [1.05, 0.12, steel], [1.05, 0.105, steel], [1.03, 0.0, dark], [0.0, 0.0, dark]])
		m.surface_set_material(0, Moment.Bits.look("metal"))
		return m) as Mesh


## A ribbon, streaming to +X.
static func ribbon(c: int) -> Mesh:
	return _made("ribbon%d" % c, func(b: Moment.Bits) -> void:
		b.sheet("soft" + COLOURS[c], 12, 1, func(u: float, v: float) -> Vector3:
			return Vector3(u * RIBBON_M, (v - 0.5) * 0.075 - 0.05 * u * u, 0.045 * sin(u * 9.0) * u)))


# --- The bright things ------------------------------------------------------------------------------------

## As they lie in the snow.
static func thing(c: int) -> Mesh:
	return _made("thing%d" % c, func(b: Moment.Bits) -> void: _put_thing(b, c))


## (Not in the lambda itself: a lambda cannot end inside a match.)
static func _put_thing(b: Moment.Bits, c: int) -> void:
	var key: String = COLOURS[c]
	match c:
		0:  # a cup of red berries
			b.turned("gloss#ece8dc", [Vector2(0.0, 0.0), Vector2(0.12, 0.0), Vector2(0.155, 0.06), Vector2(0.17, 0.15), Vector2(0.155, 0.15), Vector2(0.135, 0.06), Vector2(0.0, 0.04)])
			for k: int in 14:
				var a: float = k * 2.4
				var r: float = 0.128 * sqrt((k + 0.5) / 14.0)
				b.ball("gloss" + key, 0.041, Vector3(cos(a) * r, 0.15 + 0.045 * (1.0 - r / 0.13), sin(a) * r), Vector3.ONE, 12)
		1:  # six blue buttons on their card
			b.box(PAPER, Vector3(0.34, 0.012, 0.26), Vector3(0, 0.05, 0), Vector3(16, 0, 4), 0.004)
			for k: int in 6:
				var at := Vector3(-0.105 + 0.105 * (k % 3), 0.0, -0.06 + 0.12 * floorf(k / 3.0))
				_button(b, "gloss" + key, KitMesh.xf(Vector3(0, 0.058, 0), Vector3(16, 0, 4)) * at, 0.043, Vector3(16, 0, 4))
		2:  # a long curl of orange peel
			var pts := PackedVector3Array()
			for k: int in 34:
				var u: float = k / 33.0
				pts.append(Vector3(cos(u * 15.0) * (0.17 - 0.1 * u), 0.035 + 0.27 * u, sin(u * 15.0) * (0.17 - 0.1 * u)))
			b.tube("soft" + key, pts, 0.03, 8)
		3:  # a fir twig
			_twig(b, "soft" + key, Vector3(-0.27, 0.05, 0.02), Vector3(0.3, 0.12, -0.03), 13, 0.13)
			_twig(b, "soft" + key, Vector3(-0.1, 0.07, 0.01), Vector3(0.12, 0.11, 0.2), 8, 0.1)
		_:  # a ball of yellow wool
			b.ball("soft" + key, 0.135, Vector3(0, 0.12, 0))
			for k: int in 5:
				var ring := PackedVector3Array()
				var turn := Basis.from_euler(Vector3(k * 0.7, k * 1.9, 0.4))
				for i: int in 25:
					ring.append(turn * Vector3(cos(i * TAU / 24.0) * 0.136, 0.02 * (k - 2), sin(i * TAU / 24.0) * 0.136) + Vector3(0, 0.12, 0))
				b.tube("soft" + key, ring, 0.011, 6)
			b.tube("soft" + key, PackedVector3Array([Vector3(0.12, 0.05, 0.05), Vector3(0.2, 0.012, 0.09), Vector3(0.27, 0.012, 0.03), Vector3(0.36, 0.012, 0.08)]), 0.011, 6)


## The same, laid in a sun: a pattern no wider than the star's waist.
static func inside(c: int) -> Mesh:
	return _made("inside%d" % c, func(b: Moment.Bits) -> void: _put_inside(b, c))


static func _put_inside(b: Moment.Bits, c: int) -> void:
	var key: String = COLOURS[c]
	match c:
		0:
			b.ball("gloss" + key, 0.036, Vector3.ZERO, Vector3.ONE, 12)
			for k: int in 9:
				var a: float = k * TAU / 9.0
				b.ball("gloss" + key, 0.03, Vector3(cos(a), 0, sin(a)) * 0.135, Vector3.ONE, 12)
		1:
			_button(b, "gloss" + key, Vector3.ZERO, 0.05, Vector3.ZERO)
			for k: int in 5:
				var a: float = k * TAU / 5.0 - PI * 0.5
				_button(b, "gloss" + key, Vector3(cos(a), 0, sin(a)) * 0.125, 0.042, Vector3.ZERO)
		2:
			var pts := PackedVector3Array()
			for k: int in 40:
				var u: float = k / 39.0
				pts.append(Vector3(cos(u * 14.5), 0, sin(u * 14.5)) * (0.02 + 0.145 * u))
			b.tube("soft" + key, pts, 0.017, 6)
		3:
			for k: int in 5:
				var a: float = k * TAU / 5.0 - PI * 0.5
				_twig(b, "soft" + key, Vector3(cos(a), 0, sin(a)) * 0.02, Vector3(cos(a), 0, sin(a)) * 0.165, 5, 0.05)
		_:
			for k: int in 4:
				var ring := PackedVector3Array()
				for i: int in 25:
					var a: float = i * TAU / 24.0
					var r: float = 0.055 + 0.028 * k + 0.012 * sin(a * 3.0 + k * 2.0)
					ring.append(Vector3(cos(a) * r, 0.008 * sin(a * 2.0 + k), sin(a) * r))
				b.tube("soft" + key, ring, 0.011, 6)


static func _button(b: Moment.Bits, key: String, at: Vector3, r: float, deg: Vector3) -> void:
	b.cyl(key, r, 0.014, at, deg, 18)
	var tilt := Basis.from_euler(deg * (PI / 180.0))
	for s: float in [-1.0, 1.0]:
		b.cyl(INK, r * 0.16, 0.017, at + tilt * Vector3(s * r * 0.32, 0.0, 0.0), deg, 8)


static func _twig(b: Moment.Bits, key: String, from: Vector3, to: Vector3, needles: int, long_m: float) -> void:
	b.rod("soft#6d5138", from, to, 0.008, 6)
	var way: Vector3 = (to - from).normalized()
	var side: Vector3 = way.cross(Vector3.UP).normalized()
	for k: int in needles:
		var u: float = (k + 1.0) / (needles + 1.0)
		var p: Vector3 = from.lerp(to, u)
		for s: float in [-1.0, 1.0]:
			b.rod(key, p, p + (side * s + way * 0.75).normalized() * long_m * (1.0 - 0.55 * u) + Vector3(0, long_m * 0.12, 0), 0.0055, 5)


# --- The suns -------------------------------------------------------------------------------------------------

## How far a shape reaches in a direction, 0..1. A star has a point and a flower a petal at the top when it hangs.
static func reach(shape: int, a: float) -> float:
	var t: float = absf(fposmod((a + PI * 0.5) / (TAU / 5.0) + 0.5, 1.0) - 0.5) * 2.0  # 0 on a point, 1 between two
	match shape:
		STAR:
			return lerpf(1.0, 0.54, pow(t, 0.8))
		FLOWER:
			return 0.66 + 0.34 * sqrt(maxf(1.0 - t * t, 0.0))
	return 1.0


## Something poured into a tin: rings of [how wide, how high, colour], from the middle of its top round to the
## middle of its underside. It lies flat, its top looks up.
static func _poured(shape: int, r: float, rings: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for j: int in rings.size() - 1:
		for k: int in SIDES:
			var tris: Array[Vector2i] = []
			if float(rings[j + 1][0]) > 0.0:
				tris.append_array([Vector2i(j, k), Vector2i(j + 1, k), Vector2i(j + 1, k + 1)])
			if float(rings[j][0]) > 0.0:
				tris.append_array([Vector2i(j, k), Vector2i(j + 1, k + 1), Vector2i(j, k + 1)])
			for q: Vector2i in tris:
				var a: float = TAU * (q.y % SIDES) / SIDES
				var w: float = float(rings[q.x][0]) * reach(shape, a) * r
				st.set_color(rings[q.x][2])
				st.add_vertex(Vector3(cos(a) * w, float(rings[q.x][1]), sin(a) * w))
	st.index()
	st.generate_normals()
	return st.commit()


## The ice of a sun, clear in the middle and deeper toward its edge.
static func ice(shape: int) -> Mesh:
	return KitMesh.cached("rime_ice_suns:ice%d" % shape, func() -> Mesh:
		var h: float = 0.05
		var rings: Array = []
		for half: Array in [[0.0, 1.0, 0.3], [0.5, 1.05, 0.36], [0.84, 0.95, 0.55], [0.96, 0.6, 0.8]]:
			rings.append([half[0], h * float(half[1]), Color(1, 1, 1, half[2])])
		var under: Array = rings.map(func(top: Array) -> Array: return [top[0], -float(top[1]), top[2]])
		under.reverse()
		rings.append([1.0, 0.0, Color(1, 1, 1, 0.92)])
		return _poured(shape, SUN_R, rings + under)) as Mesh


## A sun's own look: its light (emission) is set as the night comes.
static func ice_look(c: int) -> StandardMaterial3D:
	var col := Color.html(COLOURS[c])
	var m := StandardMaterial3D.new()
	m.resource_name = "rime_ice_sun"
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col.lerp(Color(0.86, 0.95, 1.0), 0.38)
	m.roughness = 0.08
	m.metallic_specular = 0.7
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.0
	return m


## The coloured light a sun lets through, lying on the snow in the sun's own shape.
static func spill(shape: int) -> Mesh:
	return KitMesh.cached("rime_ice_suns:spill%d" % shape, func() -> Mesh:
		return _poured(shape, SUN_R * 1.25, [[0.0, 0.0, Color(1, 1, 1, 0.75)], [0.6, 0.0, Color(1, 1, 1, 0.8)], [0.82, 0.0, Color(1, 1, 1, 0.95)], [1.0, 0.0, Color(1, 1, 1, 0.0)]])) as Mesh


static func spill_look(c: int) -> StandardMaterial3D:
	var col := Color.html(COLOURS[c])
	var m := StandardMaterial3D.new()
	m.resource_name = "rime_ice_sun_spill"
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(col.lerp(Color.WHITE, 0.12), 0.0)
	m.roughness = 0.9
	m.metallic_specular = 0.2
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.0
	return m
