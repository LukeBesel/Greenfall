extends RefCounted
## [late works] The Reef Hall: Tidewell's home base gets a long low hall like an upturned boat, in a shallow basin
## with a pier round it, its walls living reef (docs/LATE_WORKS.md). 1 the hall and the great tank, 2 the reef tunnel
## under a round skylight, 3 the full garden with the jellyfish cylinder.
## 29.5 m wide, 43.2 m deep, the door on +Z. The building is reef_hall_frame.gd, tanks and fittings
## reef_hall_works.gd, everything alive reef_hall_life.gd. Meshes are built once and shared.

const Geo := preload("res://planet/late/tidewell/reef_hall_geo.gd")
const Frame := preload("res://planet/late/tidewell/reef_hall_frame.gd")
const Works := preload("res://planet/late/tidewell/reef_hall_works.gd")
const Life := preload("res://planet/late/tidewell/reef_hall_life.gd")
const Root := preload("res://planet/late/tidewell/reef_hall_root.gd")

const FL := Frame.FL

static var _meshes: Dictionary = {}

var root: Node3D
var fresh: Node3D        ## "New": what this stage brings
var stage: int
var low: bool
var f: Frame
var rng := RandomNumberGenerator.new()
var mats: Dictionary = {}


static func build(stage_: int, opts: Dictionary) -> Node3D:
	return new()._build(clampi(stage_, 1, 3), opts)


func _build(stage_: int, opts: Dictionary) -> Node3D:
	stage = stage_
	low = bool(opts.get("low", false))
	rng.seed = int(opts.get("seed", 1)) + 41
	f = Frame.new(stage >= 2)
	root = Node3D.new()
	root.name = "ReefHall"
	root.set_script(Root)
	root.set("stage", stage)
	fresh = Node3D.new()
	fresh.name = "New"
	root.add_child(fresh)
	_materials()
	_house()
	_tanks()
	_reef()
	_fish()
	_lamps()
	root.set_meta("console", Vector3(4.6, 0.0, 20.4))
	root.set_meta("top", Vector3(0, [11.6, 12.4, 17.6][stage - 1], [15.9, -7.4, 3.75][stage - 1]))
	root.set_meta("door", Vector3(0, FL, 12.0))
	root.call("set_night", 0.0)
	return root


func _materials() -> void:
	for id: String in ["solid", "glass", "aqua", "basin", "reef", "fish", "jelly", "lamp"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://planet/late/tidewell/reef_hall_%s.gdshader" % id)
		mats[id] = m
		(root.get("mats") as Array).append(m)
	for id: String in ["solid", "glass"]:   # where the skylight and the cylinder go through the roof
		(mats[id] as ShaderMaterial).set_shader_parameter("hole_a", Vector3(Works.SKY.x, Works.SKY.z, Works.SKY_R + 0.2 if stage >= 2 else 0.0))
		(mats[id] as ShaderMaterial).set_shader_parameter("hole_b", Vector3(Works.JEL.x, Works.JEL.z, Works.JEL_R + 0.3 if stage >= 3 else 0.0))
	(mats["glass"] as ShaderMaterial).render_priority = 2
	(mats["aqua"] as ShaderMaterial).render_priority = 1
	(mats["basin"] as ShaderMaterial).set_shader_parameter("lit", [0.55, 0.75, 1.0][stage - 1])


func _mesh(key: String, make: Callable) -> ArrayMesh:
	key = "%s:%s" % [key, low]
	if not _meshes.has(key):
		var g := Geo.new()
		make.call(g)
		_meshes[key] = g.mesh()
	return _meshes[key]


func _put(name_: String, m: Mesh, mat: String, new_in: int, solid: bool, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = m
	mi.material_override = mats[mat]
	if not solid:
		mi.set_meta("no_collide", true)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(fresh if new_in == stage else root).add_child(mi)
	return mi


func _many(name_: String, m: Mesh, mat: String, places: Array[Transform3D], new_in: int, shadow: bool = false, tints: PackedColorArray = PackedColorArray(), custom: PackedColorArray = PackedColorArray()) -> MultiMeshInstance3D:
	if places.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not tints.is_empty()
	mm.use_custom_data = not custom.is_empty()
	mm.mesh = m
	mm.instance_count = places.size()
	for i: int in places.size():
		mm.set_instance_transform(i, places[i])
		if mm.use_colors:
			mm.set_instance_color(i, tints[i])
		if mm.use_custom_data:
			mm.set_instance_custom_data(i, custom[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = name_
	mi.multimesh = mm
	mi.material_override = mats[mat]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(fresh if new_in == stage else root).add_child(mi)
	return mi


# --- The building -----------------------------------------------------------------------------

func _house() -> void:
	var aft_new: int = 1 if stage == 1 else 2
	_put("Fore", _mesh("fore", func(g: Geo) -> void:
		f.timbers(g, true, low)
		f.planks(g, true)
		f.foot(g, true)
		f.front_porch(g)
		f.front_timbers(g, 2.15, 3.55)), "solid", 1, true)
	_put("Aft", _mesh("aft%s" % f.long, func(g: Geo) -> void:
		f.timbers(g, false, low)
		f.planks(g, false)
		f.foot(g, false)
		f.stern(g)), "solid", aft_new, true)
	_put("Pier", _mesh("pier%s" % f.long, func(g: Geo) -> void:
		f.floor_slab(g, true)
		f.floor_slab(g, false)
		f.deck(g)
		f.ramp(g)
		f.basin(g)
		f.rail(g, Frame.edge_places(2.3, 0.2))), "solid", 1, true)
	_put("GlassFore", _mesh("glass_fore", func(g: Geo) -> void: f.glass(g, true)), "glass", 1, true, false)
	_put("GlassAft", _mesh("glass_aft%s" % f.long, func(g: Geo) -> void: f.glass(g, false)), "glass", aft_new, true, false)
	_put("GlassFront", _mesh("glass_front", func(g: Geo) -> void: f.front_glass(g, 2.15, 3.55)), "glass", 1, true, false)
	_put("Basin", _mesh("basin%d" % stage, func(g: Geo) -> void:
		f.basin_water(g)
		if stage < 3:
			_pools(func(at: Vector3, r: Vector2, _i: float) -> void: Works.pool_water(g, at, r))), "basin", 1, false, false)
	_put("Seats", _mesh("seats%d" % stage, _seats), "solid", 1 if stage == 1 else 0, true)
	var posts: Array[Transform3D] = Frame.edge_places(2.3, 0.2)
	_many("Posts", _mesh("post", Works.post), "solid", _raised(posts, FL), 1, true)
	var piles: Array[Transform3D] = Frame.edge_places(4.7, -0.32)
	_many("Piles", _mesh("pile", Works.pile), "solid", _raised(piles, 0.0), 1, true)
	_many("Stilts", _mesh("stilt", Works.stilt), "solid", _raised(Frame.edge_places(4.4, 0.75), 0.0), 1)
	var lamps: Array[Transform3D] = []
	for i: int in piles.size():
		if i % 3 == 1:
			lamps.append(piles[i] * Transform3D(Basis(), Vector3(0, -FL, 0)))
	# The crook leans in over the deck.
	for i: int in lamps.size():
		var o: Vector3 = lamps[i].origin
		var inn: Vector3 = (Vector3(0, 0, clampf(o.z, -14, 10)) - Vector3(o.x, 0, o.z)).normalized()
		lamps[i].basis = Basis(Vector3.UP, atan2(inn.z, -inn.x))
	_many("PierLamps", _mesh("pier_lamp", Works.pier_lamp), "solid", lamps, 1)
	_many("PierLight", _mesh("pier_light", Works.pier_lamp_glass), "lamp", lamps, 1)


static func _raised(list: Array[Transform3D], y: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for t: Transform3D in list:
		out.append(Transform3D(t.basis, Vector3(t.origin.x, y, t.origin.z)))
	return out


## Touch pools: along the hall until the wall tanks take their place, and out on the open pier behind stage 1.
func _pools(what: Callable) -> void:
	for p: Vector3 in Works.POOLS:
		what.call(p, Vector2(1.0, 1.55), 1.0)
	if stage == 1:
		what.call(Vector3(0, 0, -15.0), Vector2(2.6, 2.6), 0.0)


func _seats(g: Geo) -> void:
	if stage < 3:
		_pools(func(at: Vector3, r: Vector2, indoors: float) -> void: Works.pool(g, at, r, indoors))
	for side: float in [-1.0, 1.0]:
		Works.bench(g, Vector3(side * 8.6, FL, 14.2) if stage < 3 else Vector3(side * 8.9, FL, 13.1), PI * 0.5 + side * 0.25)
		if stage == 1:
			Works.bench(g, Vector3(side * 4.3, FL, -15.0), PI * 0.5)
			Works.bench(g, Vector3(side * 2.4, FL, 3.6), PI * 0.5)
		elif stage == 2:
			Works.bench(g, Vector3(side * 2.6, FL, 4.4), PI * 0.5)
		if stage >= 2:
			Works.bench(g, Vector3(side * 3.6, FL, -15.9), PI * 0.5 + side * 0.35, 2.0)


# --- Water and what is in it --------------------------------------------------------------------

func _tanks() -> void:
	var tunnel: bool = stage >= 2
	var since: int = 1 if stage == 1 else 2
	_put("TankFrame", _mesh("tank_frame%s" % tunnel, func(g: Geo) -> void: Works.tank_frame(g, f, tunnel)), "solid", since, true)
	_put("TankWater", _mesh("tank_water%s" % tunnel, func(g: Geo) -> void: Works.tank_water(g, f, tunnel)), "aqua", since, true, false)
	if stage >= 2:
		_put("TunnelGlass", _mesh("tunnel", Works.tunnel_glass), "aqua", 2, true, false)
		_put("Skylight", _mesh("skylight", Works.skylight), "solid", 2, true)
		_put("SkylightGlass", _mesh("skylight_glass", Works.skylight_glass), "glass", 2, true, false)
	if stage >= 3:
		_put("GardenFrame", _mesh("garden", func(g: Geo) -> void:
			Works.wall_frame(g, f)
			Works.cylinder(g)
			Works.columns(g)), "solid", 3, true)
		_put("WallWater", _mesh("wall_water", func(g: Geo) -> void: Works.wall_water(g, f)), "aqua", 3, true, false)
		_put("Cylinder", _mesh("cylinder", Works.cylinder_glass), "aqua", 3, true, false)
		_put("Columns", _mesh("columns", Works.columns_glass), "aqua", 3, true, false)


var _at: Dictionary = {}
var _tint: Dictionary = {}

const WARM: Array[Color] = [Color("ff8a6b"), Color("ff6f91"), Color("ffb35c"), Color("f7d9b0"), Color("c98bea"), Color("8ee0c0"), Color("f2f0e0"), Color("e8576a")]
const GREEN: Array[Color] = [Color("5fae5a"), Color("8cbf4a"), Color("3f9a78"), Color("b5b54a")]


func _grow(kind: String, p: Vector3, size: float, tint: Color, up: Vector3 = Vector3.UP, turn: float = -1.0) -> void:
	if not _at.has(kind):
		_at[kind] = [] as Array[Transform3D]
		_tint[kind] = PackedColorArray()
	var a: float = turn if turn >= 0.0 else rng.randf() * TAU
	var b := Basis(Vector3.UP, a)
	if up != Vector3.UP:
		b = Basis(Quaternion(Vector3.UP, up.normalized())) * b
	(_at[kind] as Array[Transform3D]).append(Transform3D(b * Basis.from_scale(Vector3(size, size * rng.randf_range(0.88, 1.15), size)), p))
	var s: float = rng.randf_range(0.85, 1.1)
	var list: PackedColorArray = _tint[kind]
	list.append(Color(tint.r * s, tint.g * s, tint.b * s))
	_tint[kind] = list


func _any(list: Array[Color]) -> Color:
	return list[rng.randi() % list.size()]


## Corals over one bed: many small ones in front, big ones on the ledges behind.
func _sow(kind: int, side: float, count: int, nz: FastNoiseLite) -> void:
	if low:
		count = count / 2
	for i: int in count:
		var u: float = (i + rng.randf()) / count
		var w: float = fposmod(i * 0.618 + rng.randf() * 0.12, 1.0) * 0.93 + 0.03
		var p: Vector3 = Life.bed(f, kind, side, u, w, nz) - Vector3(0, 0.05, 0)
		var roof: float = FL + (Works.DEPTH if kind < 2 else Works.WALL_TOP) - 0.5
		var big: float = lerpf(0.75, 1.35, w) * (1.0 if kind < 2 else 0.8)
		var r: float = rng.randf()
		if r < 0.19:
			_grow("stag", p, minf(rng.randf_range(0.7, 1.15) * big, roof - p.y), _any(WARM))
		elif r < 0.42:
			_grow("brain", p, rng.randf_range(0.6, 1.3) * big, _any(WARM))
		elif r < 0.54:
			_grow("table", p, rng.randf_range(0.7, 1.2) * big, _any(WARM))
		elif r < 0.66:
			var face: float = (rng.randf_range(-0.5, 0.5) if kind != 0 else rng.randf_range(-0.4, 0.4)) + (PI * 0.5 if kind != 0 else 0.0)
			_grow("fan", p, minf(rng.randf_range(0.9, 1.4) * big, (roof - p.y) * 0.9), _any(WARM), Vector3.UP, fposmod(face, TAU))
		elif r < 0.76:
			_grow("sponge", p, minf(rng.randf_range(0.7, 1.2) * big, roof - p.y), _any(WARM))
		elif r < 0.86:
			_grow("anemone", p, rng.randf_range(0.8, 1.3) * big, _any(WARM))
		else:
			_grow("grass", p, rng.randf_range(0.7, 1.2) * big, _any(GREEN))


func _reef() -> void:
	var nz: FastNoiseLite = Life._noise()
	_put("Rock", _mesh("rock%d" % stage, func(g: Geo) -> void: Life.rock(g, f, stage, low)), "reef", stage, false, false)
	if stage == 1:
		_sow(0, 1.0, 120, nz)
		for i: int in 9:
			var p: Vector3 = Life.bed(f, 0, 1.0, [0.06, 0.13, 0.2, 0.3, 0.72, 0.8, 0.87, 0.94, 0.97][i], 0.35 + 0.1 * (i % 3), nz)
			_grow("kelp", p, clampf((FL + 4.6 - p.y) / 3.0, 0.5, 1.4), _any(GREEN))
	else:
		for side: float in [-1.0, 1.0]:
			_sow(1, side, 58 if stage == 3 else 78, nz)
			for i: int in 8:
				var p: Vector3 = Life.bed(f, 1, side, (i + 0.4) / 8.0, 0.5 + 0.12 * (i % 3), nz)
				_grow("kelp", p, clampf((FL + 4.5 - p.y) / 3.0, 0.5, 1.4), _any(GREEN))
	if stage >= 3:
		for side: float in [-1.0, 1.0]:
			_sow(2, side, 42, nz)
			for i: int in 5:
				var p: Vector3 = Life.bed(f, 2, side, (i + 0.5) / 5.0, 0.55, nz)
				_grow("kelp", p, clampf((FL + 3.7 - p.y) / 3.0, 0.4, 1.2), _any(GREEN))
	# Coral all the way up the towers.
	for t: Array in Life.pillars(stage):
		var h: float = t[1]
		var n: int = int(h * (6.0 if stage == 3 and t[2] > 0.75 else 9.0) * (0.5 if low else 1.0))
		for i: int in n:
			var y: float = h * (i + 0.5) / n
			var a: float = i * 2.4
			var at: Vector3 = t[0]
			var r: float = Life._pillar_r(t[2], y, h, a, at, nz)
			var out := Vector3(cos(a), 0.55 + y / h, sin(a))
			var kind: String = ["stag", "brain", "fan", "sponge", "table", "anemone", "stag", "brain"][i % 8]
			var s: float = rng.randf_range(0.45, 0.72) * (0.85 if t[2] < 0.75 else 1.0)
			_grow(kind, at + Vector3(cos(a) * r * 0.9, y, sin(a) * r * 0.9), s, _any(WARM), out)
	# Sea grass in the basin's shallows and in the touch pools.
	var n_edge: int = 24 if low else 44
	for i: int in n_edge:
		var line: PackedVector3Array = Frame.basin_line(-rng.randf_range(0.75, 1.3), 0.02, n_edge)
		if absf(line[i].x) > 3.2 or line[i].z < 0.0:
			_grow("grass", line[i], rng.randf_range(0.7, 1.15), _any(GREEN))
	if stage < 3:
		_pools(func(at: Vector3, r: Vector2, _i: float) -> void:
			for i: int in (6 if low else 12):
				var a: float = i * 2.4
				var q: float = 0.72 * sqrt((i + 0.5) / 12.0)
				var p: Vector3 = at + Vector3(cos(a) * r.x * q, FL + 0.42, sin(a) * r.y * q)
				var kind: String = ["grass", "stag", "anemone", "brain", "grass", "sponge"][i % 6]
				_grow(kind, p, rng.randf_range(0.45, 0.7) * r.x / 1.1, _any(GREEN if kind == "grass" else WARM)))
	var make: Dictionary = {"brain": Life.brain, "stag": Life.stag, "table": Life.table, "fan": Life.fan, "sponge": Life.sponge, "anemone": Life.anemone, "grass": Life.grass, "kelp": Life.kelp}
	for kind: String in _at:
		_many(kind.to_pascal_case(), _mesh(kind, (make[kind] as Callable).bind(low)), "reef", _at[kind], stage, false, _tint[kind])


## Shoals: [middle, radius x, radius z, how many, length, colour, kind, speed]. Each fish swims an oval of its own near
## its neighbours'; the shader does the swimming.
func _fish() -> void:
	const SILVER := Color("cfe6ea")
	const YELLOW := Color("ffd23f")
	const BLUE := Color("3f7bff")
	const ORANGE := Color("ff7a2f")
	const PINK := Color("ff8fb0")
	var shoals: Array = []
	if stage == 1:
		shoals = [[Vector3(0, 3.6, -4.1), 5.2, 1.3, 46, 0.3, SILVER, 0, 0.11], [Vector3(-1.0, 2.5, -3.0), 4.6, 0.7, 24, 0.34, YELLOW, 1, -0.09], [Vector3(1.0, 4.5, -4.6), 3.8, 1.3, 26, 0.26, BLUE, 0, 0.13], [Vector3(0.5, 1.9, -2.6), 4.8, 0.5, 14, 0.3, ORANGE, 1, 0.08]]
	else:
		shoals = [[Vector3(0, 5.0, -6.6), 3.0, 4.2, 46, 0.3, SILVER, 0, 0.12]]
		for s: float in [-1.0, 1.0]:
			shoals.append([Vector3(s * 3.3, 3.3, -6.8), 0.75, 4.6, 26, 0.34, YELLOW if s > 0.0 else PINK, 1, 0.1 * s])
			shoals.append([Vector3(s * 3.7, 4.4, -6.2), 0.9, 4.0, 24, 0.26, BLUE, 0, -0.13 * s])
			shoals.append([Vector3(s * 2.75, 2.2, -5.0), 0.35, 3.2, 10, 0.3, ORANGE, 1, 0.07 * s])
	if stage >= 3:
		for s: float in [-1.0, 1.0]:
			shoals.append([Vector3(s * 7.1, 3.9, 4.2), 0.4, 3.2, 22, 0.24, BLUE if s < 0.0 else SILVER, 0, 0.12 * s])
			shoals.append([Vector3(s * 6.95, 2.8, 4.2), 0.3, 3.1, 14, 0.28, ORANGE if s < 0.0 else YELLOW, 1, -0.09 * s])
			shoals.append([Vector3(s * 5.6, 3.4, 14.0), 0.74, 0.74, 12, 0.2, YELLOW, 0, 0.25 * s])
	for k: int in 2:
		_shoal_kind(k, shoals)
	if stage >= 3:
		_jellies()


func _shoal_kind(k: int, shoals: Array) -> void:
	var at: Array[Transform3D] = []
	var tint := PackedColorArray()
	var data := PackedColorArray()
	for s: Array in shoals:
		if s[6] != k:
			continue
		var n: int = int(s[3]) / 2 if low else int(s[3])
		var base: float = rng.randf() * TAU
		var arc: float = clampf(n * float(s[4]) * 0.45 / maxf(s[1], s[2]), 0.6, 3.6)
		for i: int in n:
			var u: float = rng.randf_range(-0.5, 0.5) + rng.randf_range(-0.5, 0.5)
			var near: float = 1.0 - 0.28 * rng.randf()
			at.append(Transform3D(Basis(), (s[0] as Vector3) + Vector3(0, rng.randf_range(-0.32, 0.32), 0)))
			var c: Color = s[5]
			var g: float = rng.randf_range(0.85, 1.1)
			tint.append(Color(c.r * g, c.g * g, c.b * g, float(s[4]) * rng.randf_range(0.95, 1.4)))
			data.append(Color(float(s[1]) * near, float(s[2]) * near, base + u * arc, s[7]))
	var mi: MultiMeshInstance3D = _many(["Slim", "Round"][k] + "Fish", _mesh("fish%d" % k, Life.fish.bind([0.72, 1.35][k], low)), "fish", at, stage, false, tint, data)
	mi.custom_aabb = AABB(Vector3(-9, 0, -14), Vector3(18, 7, 30))


func _jellies() -> void:
	var ja: Array[Transform3D] = []
	var jd := PackedColorArray()
	var jt := PackedColorArray()
	var n: int = 9 if low else 16
	for i: int in n:
		ja.append(Transform3D(Basis(Vector3.UP, i * 2.4), Works.JEL + Vector3(0, lerpf(3.4, 15.0, (i + 0.5) / n), 0)))
		jd.append(Color(rng.randf() * TAU, rng.randf_range(0.35, 0.95), rng.randf_range(0.5, 1.0), rng.randf()))
		jt.append([Color("ffb9d2"), Color("bfe9ff"), Color("ffe0b8"), Color("d9c4ff")][i % 4])
	var mi: MultiMeshInstance3D = _many("Jellyfish", _mesh("jelly", Life.jelly.bind(low)), "jelly", ja, 3, false, jt, jd)
	mi.custom_aabb = AABB(Vector3(-2, 0, 1.5), Vector3(4, 18, 4.4))


# --- Light ----------------------------------------------------------------------------------------

func _lamps() -> void:
	var at: Array[Transform3D] = []
	for q: float in ([3.2, 7.0] if stage < 3 else [8.0]):
		at.append(Transform3D(Basis(), Vector3(0, FL + f.high(q) - 0.3, q + f.lean(q) * f.high(q))))
	if stage >= 2:
		at.append(Transform3D(Basis(), Vector3(0, FL + f.high(-15.8) - 0.3, -16.4)))
	_many("Pendants", _mesh("pendant", Works.pendant), "solid", at, 1)
	_many("PendantGlass", _mesh("pendant_glass", Works.pendant_glass), "lamp", at, 1)
	const AQUA := Color(0.36, 0.86, 0.86)
	const WARMTH := Color(1.0, 0.8, 0.58)
	var list: Array = [[Vector3(0, 5.6, 5.2), 15.0, 3.4, WARMTH], [Vector3(0, 5.0, -4.2), 14.0, 5.0, AQUA], [Vector3(0, 4.4, 14.8), 14.0, 3.4, WARMTH]]
	if stage == 1:
		list.append([Vector3(0, 3.4, -15.0), 11.0, 2.2, WARMTH])
	else:
		list.append([Vector3(0, 5.3, -10.6), 13.0, 3.6, AQUA])
		list.append([Vector3(0, 3.6, -17.0), 9.0, 2.0, WARMTH])
	if stage >= 3:
		list[0] = [Vector3(0, 5.4, 7.4), 15.0, 5.0, WARMTH.lerp(AQUA, 0.25)]
		list.append([Vector3(0, 12.4, 3.75), 16.0, 5.0, AQUA])
	for i: int in (2 if low else list.size()):
		var l := OmniLight3D.new()
		l.name = "Lamp%d" % i
		l.position = list[i][0]
		l.omni_range = list[i][1]
		l.omni_attenuation = 1.1
		l.light_color = list[i][3]
		l.set_meta("full", list[i][2])
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 260.0
		l.distance_fade_length = 60.0
		root.add_child(l)
		(root.get("lamps") as Array).append(l)
