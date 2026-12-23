extends RefCounted
## [late works] The Hanging Gardens: Anvil's home base turns a disused casting hall into terraced gardens
## (docs/LATE_WORKS.md). 1 the Bare Hall, 2 the Terraces, 3 the Crown.
## 27 m wide, 44 m deep, the gate on +Z. The plan is hanging_gardens_plan.gd, everything solid _frame.gd, the
## plants _plants.gd. Each mesh is made once and shared.

const Geo := preload("res://planet/late/anvil/hanging_gardens_geo.gd")
const Plan := preload("res://planet/late/anvil/hanging_gardens_plan.gd")
const Frame := preload("res://planet/late/anvil/hanging_gardens_frame.gd")
const Plants := preload("res://planet/late/anvil/hanging_gardens_plants.gd")
const Shared := preload("res://planet/late/ochre/palm_house_plants.gd")
const Root := preload("res://planet/late/anvil/hanging_gardens_root.gd")
const HERE := "res://planet/late/anvil/hanging_gardens_%s.gdshader"

static var _meshes: Dictionary = {}

var root: Node3D
var fresh: Node3D        ## "New": what this stage brings
var stage: int
var low: bool
var rng := RandomNumberGenerator.new()
var mats: Dictionary = {}
var lit: Array = []


static func build(stage_: int, opts: Dictionary) -> Node3D:
	return new()._build(clampi(stage_, 1, 3), opts)


func _build(stage_: int, opts: Dictionary) -> Node3D:
	stage = stage_
	low = bool(opts.get("low", false))
	rng.seed = int(opts.get("seed", 1)) + 300
	root = Node3D.new()
	root.name = "HangingGardens"
	root.set_script(Root)
	root.set("stage", stage)
	fresh = Node3D.new()
	fresh.name = "New"
	root.add_child(fresh)
	lit = Plan.lamps(stage)
	_materials()
	_solid("hall%d" % stage, func(f: RefCounted) -> void:
		f.hall(stage)
		_lamp_parts(f, 1), 0)
	if stage == 1:
		_solid("bones", func(f: RefCounted) -> void: f.roof_bones(), 1)
	if stage >= 2:
		_solid("upper%d" % stage, func(f: RefCounted) -> void:
			f.upper(stage)
			_lamp_parts(f, 2), 2)
	if stage >= 3:
		_solid("crown", func(f: RefCounted) -> void:
			f.crown()
			_lamp_parts(f, 3), 3)
		_fan()
	_lights()
	_planting()
	root.set_meta("console", Vector3(6.4, 0.0, 20.6))
	root.set_meta("top", Vector3(0, 17.4, 0) if stage == 1 else (Vector3(0, 16.9, -14.6) if stage == 2 else Plan.FAN + Vector3(0, 4.6, 0)))
	root.set_meta("door", Vector3(0, Plan.F0, 17.6))
	root.call("set_night", 0.0)
	return root


func _lamp_parts(f: RefCounted, since: int) -> void:
	for q: Array in lit:
		if int(q[3]) == since:
			f.lamp(q)


func _shader(id: String, path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	mats[id] = m
	(root.get("mats") as Array).append(m)
	return m


func _materials() -> void:
	var iron := _shader("iron", HERE % "iron")
	iron.set_shader_parameter("plate", AssetLib.tex("metal_plate", "diff"))
	iron.set_shader_parameter("rust", AssetLib.tex("rusty_metal_02", "diff"))
	var brick := _shader("brick", HERE % "brick")
	brick.set_shader_parameter("grain", AssetLib.tex("concrete_wall_008", "diff"))
	_shader("water", HERE % "water")
	_shader("glow", HERE % "glow")
	_shader("spray", HERE % "leaf")
	_shader("leaf", "res://planet/late/ochre/palm_house_leaf.gdshader")
	var earth: ShaderMaterial = KitMat.dirt("repaired").duplicate()
	earth.set_shader_parameter("base_tint", Color(0.5, 0.41, 0.35))
	mats["earth"] = earth
	var spots := PackedVector4Array()
	for q: Array in lit:
		var p: Vector3 = q[0]
		spots.append(Vector4(p.x, p.y, p.z, float(q[1]) * 1.35))
	var n: int = spots.size()
	spots.resize(48)
	for m: ShaderMaterial in [iron, brick]:
		m.set_shader_parameter("lamps", spots)
		m.set_shader_parameter("lamp_n", n)
		m.set_shader_parameter("moss", [0.0, 0.0, 0.3, 1.0][stage])


## A group of solid parts: one mesh per material, made once for each quality.
func _solid(key: String, make: Callable, new_in: int) -> void:
	key = "%s:%s" % [key, low]
	if not _meshes.has(key):
		var f: RefCounted = Frame.new(low)
		make.call(f)
		var set_: Dictionary = {}
		for part: Array in [["iron", f.g], ["brick", f.m], ["earth", f.e], ["water", f.w], ["glow", f.l]]:
			if not part[1].empty():
				set_[part[0]] = part[1].mesh(null)
		_meshes[key] = set_
	for id: String in _meshes[key]:
		var mi := MeshInstance3D.new()
		mi.name = (key.get_slice(":", 0) + "_" + id).to_pascal_case()
		mi.mesh = _meshes[key][id]
		mi.material_override = mats[id]
		if id in ["water", "glow"]:
			mi.set_meta("no_collide", true)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(fresh if new_in == stage else root).add_child(mi)


func _fan() -> void:
	var key: String = "rotor:%s" % low
	if not _meshes.has(key):
		var f: RefCounted = Frame.new(low)
		f.rotor()
		_meshes[key] = f.g.mesh(null)
	var mi := MeshInstance3D.new()
	mi.name = "Fan"
	mi.mesh = _meshes[key]
	# Its own copy of the iron: the lamps are counted in the hall's metres, and the fan turns.
	var m: ShaderMaterial = (mats["iron"] as ShaderMaterial).duplicate()
	m.set_shader_parameter("moss", 0.0)
	var spots := PackedVector4Array()
	spots.resize(48)
	spots[0] = Vector4(0, -1.5, 3.0, 11.0)
	m.set_shader_parameter("lamps", spots)
	m.set_shader_parameter("lamp_n", 1)
	(root.get("mats") as Array).append(m)
	mi.material_override = m
	mi.position = Plan.FAN
	mi.set_meta("no_collide", true)
	fresh.add_child(mi)
	root.set("fan", mi)


## Light for Lumi, the plants and the ground round the hall; the lamps on the iron are counted in its shader.
func _lights() -> void:
	var list: Array = [[Vector3(0, 5.2, 18.5), 19.0, 3.2], [Vector3(0, 3.0, -3.0), 17.0, 3.4]]
	match stage:
		1: list.append_array([[Vector3(-13.6, 4.4, -2.0), 17.0, 2.6], [Vector3(13.6, 4.4, -2.0), 17.0, 2.6], [Vector3(0, 4.6, -23.0), 16.0, 2.6]])
		2: list.append_array([[Vector3(-14.0, 6.0, -3.0), 18.0, 2.8], [Vector3(14.0, 6.0, -3.0), 18.0, 2.8], [Vector3(0, 9.6, 6.5), 15.0, 3.0], [Vector3(0, 5.0, -23.0), 17.0, 2.6]])
		_: list.append_array([[Vector3(-14.0, 6.5, -3.0), 19.0, 2.8], [Vector3(14.0, 6.5, -3.0), 19.0, 2.8], [Vector3(0, 18.2, -9.0), 16.0, 3.4], [Vector3(0, 6.0, -23.5), 19.0, 2.8]])
	for i: int in (2 if low else list.size()):
		var l := OmniLight3D.new()
		l.name = "Lamp%d" % i
		l.position = list[i][0]
		l.omni_range = list[i][1]
		l.omni_attenuation = 1.0
		l.light_color = Color(1.0, 0.76, 0.52)
		l.light_specular = 0.3
		l.set_meta("full", float(list[i][2]) * 2.2)
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 260.0
		l.distance_fade_length = 60.0
		root.add_child(l)
		(root.get("lamps") as Array).append(l)


# --- The garden -------------------------------------------------------------------------------

const GREENS: Array[Color] = [Color(0.72, 0.8, 0.66), Color(0.6, 0.74, 0.62), Color(0.86, 0.86, 0.6), Color(0.66, 0.78, 0.72)]
const RUSTS: Array[Color] = [Color(1.75, 0.5, 0.42), Color(1.5, 0.42, 0.36), Color(1.9, 0.72, 0.4)]
const EMBERS: Array[Color] = [Color(0.95, 0.34, 0.06), Color(0.98, 0.54, 0.1), Color(0.8, 0.2, 0.08), Color(0.98, 0.74, 0.36)]
const CROWNS: Array[Color] = [Color(0.44, 0.66, 0.3), Color(0.86, 0.3, 0.17), Color(0.98, 0.58, 0.2)]

var _at: Dictionary = {}     ## plant -> places; a name with "+" is this stage's own
var _tint: Dictionary = {}


## How much lamplight a plant stands in by night (the leaf shader's own share of the glow).
func _glow_at(p: Vector3) -> float:
	var s: float = 0.0
	for q: Array in lit:
		var k: float = clampf(1.0 - p.distance_to(q[0]) / (float(q[1]) * 1.4), 0.0, 1.0)
		s += k * k
	return clampf(s * 1.3 + 0.05, 0.0, 1.0)


func _plant(kind: String, p: Vector3, size: float, tint: Color = Color.WHITE, turn: float = INF, tall: float = 1.0) -> void:
	if not _at.has(kind):
		_at[kind] = [] as Array[Transform3D]
		_tint[kind] = PackedColorArray()
	var a: float = rng.randf() * TAU if turn == INF else turn
	(_at[kind] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, a) * Basis.from_scale(Vector3(size, size * tall, size)), p))
	var shade: float = rng.randf_range(0.84, 1.14)
	var list: PackedColorArray = _tint[kind]
	list.append(Color(tint.r * shade, tint.g * shade, tint.b * shade, _glow_at(p)))
	_tint[kind] = list


func _leafy() -> Color:
	return RUSTS[rng.randi() % 3] if rng.randf() < 0.13 else GREENS[rng.randi() % 4]


func _planting() -> void:
	var grown: float = [0.0, 0.72, 0.92, 1.0][stage]
	for b: Array in Plan.beds():
		_bed(b, grown)
	for q: Array in Plan.edges():
		if q[3] and stage >= int(q[5]) and stage <= int(q[6]):
			_edge(q, grown)
	if stage >= 2:
		_in_ladles()
		_at_the_water()
	if stage >= 3:
		_crown()
	var make: Dictionary = {"bush": Plants.shrub.bind(low), "fern": Shared.fern.bind(true), "tuft": Shared.tuft.bind(low), "flowers": Shared.flowers.bind(low), "reeds": Shared.reeds.bind(low), "lilies": Shared.lilies,
		"short": Plants.drape.bind(1.15, 0.04, 3, low), "long": Plants.drape.bind(2.9, 0.05, 5, low), "bloom": Plants.drape.bind(2.3, 0.4, 9, low),
		"spire": Plants.spire.bind(low), "tree": Plants.tree.bind(low), "climber": Plants.climber.bind(low)}
	for kind: String in _at:
		var key: String = "%s:%s" % [kind, low]
		if not _meshes.has(key):
			_meshes[key] = (make[kind] as Callable).call().mesh(null)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _meshes[key]
		var places: Array[Transform3D] = _at[kind]
		mm.instance_count = places.size()
		for i: int in places.size():
			mm.set_instance_transform(i, places[i])
			mm.set_instance_color(i, _tint[kind][i])
		var mi := MultiMeshInstance3D.new()
		mi.name = kind.to_pascal_case()
		mi.multimesh = mm
		mi.material_override = mats["spray" if kind in ["bush", "short", "long", "bloom", "tree", "climber"] else "leaf"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind in ["tree", "long"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(fresh if stage == 1 or kind in ["tree", "climber", "bloom"] or (stage == 2 and kind in ["long", "reeds", "lilies"]) else root).add_child(mi)


func _bed(b: Array, grown: float) -> void:
	var w: float = b[2] - b[0]
	var d: float = b[3] - b[1]
	var area: float = w * d * (0.55 if low else 1.0)
	var y: float = Plan.F0 + 0.4
	var spot := func(i: int, n: int) -> Vector3:
		return Vector3(b[0] + 0.35 + (w - 0.7) * fposmod(i * 0.618 + 0.21, 1.0), y, b[1] + 0.35 + (d - 0.7) * (i % n + rng.randf_range(0.1, 0.9)) / n)
	var n: int = int(area * 0.5)
	for i: int in n:
		_plant("bush", spot.call(i, n), rng.randf_range(1.5, 2.3) * grown, _leafy())
	n = int(area * 0.3)
	for i: int in n:
		_plant("tuft", spot.call(i + 3, n), rng.randf_range(1.0, 1.7) * grown, RUSTS[i % 3] if i % 3 == 0 else GREENS[i % 4])
	n = int(area * 0.2)
	for i: int in n:
		if stage == 1:
			_plant("flowers", spot.call(i + 5, n), rng.randf_range(0.8, 1.1), EMBERS[i % 4])
		else:
			_plant("spire", spot.call(i + 5, n), rng.randf_range(0.9, 1.35) * grown)
	n = int(area * 0.14)
	for i: int in n:
		_plant("fern", spot.call(i + 7, n), rng.randf_range(1.1, 1.7) * grown, GREENS[i % 4])


func _edge(q: Array, grown: float) -> void:
	var a: Vector3 = q[0]
	var b: Vector3 = q[1]
	var out: Vector3 = q[2]
	var long: float = a.distance_to(b)
	var hang: float = float(q[4]) * grown
	var face: float = atan2(out.x, out.z)
	var y := Vector3(0, 0.58, 0)
	var step: float = 2.2 if low else 1.5
	var n: int = maxi(1, roundi(long / step))
	for i: int in n:
		var p: Vector3 = a.lerp(b, (i + 0.5) / n)
		if absf(out.x) > 0.5 and hang > 1.0 and _by_column(p.z, 0.5):
			continue
		var ln: float = hang * rng.randf_range(0.62, 1.12)
		if hang <= 0.5:
			_plant("short", p - out * 0.34 + y, 0.8, GREENS[i % 4], face, 0.35)
		elif stage >= 3 and (i + int(a.y)) % 3 == 0:
			_plant("bloom", p - out * 0.12 + y, 1.0, Color(1, 1, 1), face, ln / 2.3)
		elif ln > 1.7:
			_plant("long", p - out * 0.12 + y, 1.0, _leafy() if i % 4 == 0 else GREENS[i % 4], face, ln / 2.9)
		else:
			_plant("short", p - out * 0.12 + y, 1.0, _leafy() if i % 4 == 0 else GREENS[i % 4], face, ln / 1.15)
	n = maxi(1, roundi(long / (2.4 if low else 1.6)))
	for i: int in n:
		var p: Vector3 = a.lerp(b, (i + rng.randf_range(0.2, 0.8)) / n) - out * rng.randf_range(0.36, 0.62) + y
		match (i * 7 + int(a.y)) % 7:
			0: _plant("flowers", p, rng.randf_range(1.0, 1.5), EMBERS[rng.randi() % 4])
			1: _plant("tuft", p, rng.randf_range(1.2, 1.9), RUSTS[i % 3])
			2 when stage > 1: _plant("spire", p, rng.randf_range(0.7, 1.0))
			_: _plant("bush", p, rng.randf_range(1.1, 1.75) * grown, _leafy())


static func _by_column(z: float, near: float) -> bool:
	for c: float in Plan.COLS:
		if absf(c - z) < near:
			return true
	return false


## A full head of green in each ladle, hanging over its rim all round.
func _in_ladles() -> void:
	for q: Array in Plan.hanging():
		_fill(Vector3(q[0].x, q[1], q[0].z), q[2], true)
	for q: Array in Frame.standing(2):
		_fill(q[0] + Vector3(0, float(q[1]) * 1.45, 0), q[1], false)


func _fill(rim: Vector3, r: float, hangs: bool) -> void:
	var n: int = 3 if low else (6 if r > 1.2 else 4)
	for i: int in n:
		var o: Vector3 = Vector3(sin(TAU * i / n), 0, cos(TAU * i / n))
		var kind: String = "bloom" if stage >= 3 and i % 3 == 0 else ("long" if hangs and i % 2 == 0 else "short")
		var ln: float = {"bloom": 0.8, "long": 0.75, "short": 1.2}[kind] * (r + 0.25) * (1.0 if hangs else 0.6)
		_plant(kind, rim + o * (r * 0.92) + Vector3(0, 0.02, 0), 0.72 * r + 0.16, _leafy() if kind != "bloom" else Color.WHITE, TAU * i / n, ln)
	for i: int in 3:
		_plant("bush", rim + Vector3(sin(i * 2.1), 0, cos(i * 2.1)) * r * 0.38, r * rng.randf_range(1.6, 2.1), _leafy())
	_plant("spire", rim, r * 1.15)


func _at_the_water() -> void:
	for s: float in [-1.0, 1.0]:
		for z: float in [11.4, 13.7]:
			_plant("reeds", Vector3(s * 1.5, Plan.POOL_Y - 0.1, z), rng.randf_range(0.75, 1.0), Color(0.8, 0.85, 0.7))
		_plant("lilies", Vector3(s * 0.8, Plan.POOL_Y + 0.02, 13.0 + s * 0.3), 0.9, Color(0.9, 0.7, 0.55))
		for z: float in [5.2, 2.6, -2.2]:   # wet feet along the channel's trestles
			_plant("fern", Vector3(s * 2.0, Plan.F0, z), rng.randf_range(1.0, 1.5), GREENS[0])


func _crown() -> void:
	for q: Array in Plan.trees():
		var r: float = 1.25 * lerpf(0.75, 1.05, q[1])
		var rim: Vector3 = q[0] + Vector3(0, r, 0)
		_plant("tree", rim - Vector3(0, 0.1, 0), q[1], CROWNS[q[2]])
		for i: int in 4:
			var a: float = TAU * i / 4.0 + 0.4
			_plant("short", rim + Vector3(sin(a), 0, cos(a)) * r * 0.92, 0.95, GREENS[i], a, 0.8)
		for i: int in 3:
			_plant("bush", rim + Vector3(sin(i * 2.1), 0, cos(i * 2.1)) * r * 0.55, 1.2, _leafy())
	for q: Vector3 in [Vector3(-1, 15.0, 0.0), Vector3(1, 15.0, 2.1), Vector3(-1, 8.0, 1.0), Vector3(1, 1.0, 3.0), Vector3(-1, -13.0, 0.3), Vector3(1, -20.0, 1.7), Vector3(-1, -20.0, 4.0)]:
		_plant("climber", Vector3(q.x * Plan.X, Plan.F0, q.y), 1.0, Color(0.95, 1.0, 0.9), PI if q.z > 1.5 else 0.0, 1.45 if q.y > 10.0 else 1.0)
	# Garlands over the gate and the crane's runways.
	for i: int in 11:
		var x: float = lerpf(-8.2, 8.2, i / 10.0)
		_plant("bloom" if i % 3 == 1 else "long", Vector3(x, 13.2, 15.2), 1.05, GREENS[i % 4] if i % 3 != 1 else Color.WHITE, 0.0, lerpf(0.75, 0.3, 1.0 - absf(x) / 8.2) * rng.randf_range(0.8, 1.2))
	for s: float in [-1.0, 1.0]:
		for i: int in 5:
			_plant("long", Vector3(s * 8.75, 11.55, 3.0 + i * 2.6), 1.0, GREENS[i % 4], s * PI * 0.5, rng.randf_range(0.4, 0.75))
	_plant("climber", Vector3(-3.3, Plan.F0, -20.85), 0.85, Color.WHITE, 0.0, 1.9)
	_plant("climber", Vector3(3.3, Plan.F0, -20.85), 0.85, Color.WHITE, PI, 1.6)
