extends RefCounted
## [late works] The Palm House: Ochre's home base gets a long glasshouse with a real garden in the desert
## (docs/LATE_WORKS.md). 1 the Glass Hall, 2 the Spring, 3 the Garden.
## 26 m wide, 42 m deep, the door on +Z. The building is palm_house_frame.gd, the water, lamps and gallery
## palm_house_works.gd, the plants palm_house_plants.gd. All parts are built once and shared.

const Frame := preload("res://planet/late/ochre/palm_house_frame.gd")
const Works := preload("res://planet/late/ochre/palm_house_works.gd")
const Plants := preload("res://planet/late/ochre/palm_house_plants.gd")
const Geo := preload("res://planet/late/ochre/palm_house_geo.gd")
const Root := preload("res://planet/late/ochre/palm_house_root.gd")

const FLOOR := 0.7   ## the house's floor over the ground at its middle: the desert under it is uneven

static var _meshes: Dictionary = {}

var root: Node3D
var fresh: Node3D        ## "New": what this stage brings
var stage: int
var low: bool
var rng := RandomNumberGenerator.new()
var mats: Dictionary = {}


static func build(stage_: int, opts: Dictionary) -> Node3D:
	return new()._build(clampi(stage_, 1, 3), opts)


func _build(stage_: int, opts: Dictionary) -> Node3D:
	stage = stage_
	low = bool(opts.get("low", false))
	rng.seed = int(opts.get("seed", 1)) + 100
	root = Node3D.new()
	root.name = "PalmHouse"
	root.set_script(Root)
	root.set("stage", stage)
	fresh = Node3D.new()
	fresh.name = "New"
	root.add_child(fresh)
	_materials()
	_house()
	if stage >= 2:
		_spring()
	if stage >= 3:
		_gallery()
	_lamps()
	_planting()
	root.set_meta("console", Vector3(5.2, 0.0, 23.0))
	root.set_meta("top", Vector3(0, 25.8 + FLOOR, Frame.Z_ROUND) if stage >= 2 else Vector3(0, 18.5 + FLOOR, Frame.Z_FRONT))
	root.set_meta("door", Vector3(0, FLOOR, 14.5))
	root.call("set_night", 0.0)
	return root


func _shader(id: String, path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://planet/late/ochre/palm_house_%s.gdshader" % path)
	mats[id] = m
	(root.get("mats") as Array).append(m)
	return m


func _materials() -> void:
	_shader("glass", "glass")
	_shader("stone", "stone").set_shader_parameter("grain", AssetLib.tex("sand_01", "diff"))
	_shader("leaf", "leaf")
	_shader("lamp", "lamp")
	_shader("iron", "iron")
	_shader("glow", "glow")
	mats["earth"] = AssetLib.pbr_material("farm_soil", 0.55, Color(1.25, 1.1, 0.95), true)


## A mesh of ours, made once for each quality.
func _mesh(key: String, make: Callable, lods: bool = false) -> ArrayMesh:
	key = "%s:%s" % [key, low]
	if not _meshes.has(key):
		var g: RefCounted = make.call()
		_meshes[key] = g.mesh(null, lods)
	return _meshes[key]


func _put(name_: String, m: Mesh, mat: String, new_in: int, solid: bool, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = m
	mi.material_override = mats[mat]
	mi.position.y = FLOOR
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
	mi.position.y = FLOOR
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(fresh if new_in == stage else root).add_child(mi)
	return mi


# --- The building -----------------------------------------------------------------------------

func _house() -> void:
	_put("Stone", _mesh("stone%d" % mini(stage, 2), func() -> RefCounted: return Frame.stone(stage, low)), "stone", 1, true)
	_put("Iron", _mesh("iron", func() -> RefCounted: return Frame.iron_work(low), true), "iron", 1, true)
	var ribs: Array[Transform3D] = []
	var free: Array[Transform3D] = []  # over the cascade: no columns in the water
	for k: int in 31:
		(free if k in [14, 15, 16] else ribs).append(Frame.uf(k))
	_many("RibsFree", _mesh("rib_free", func() -> RefCounted: return Frame.half_rib(low, false)), "iron", free, 1, true)
	_many("Ribs", _mesh("rib", func() -> RefCounted: return Frame.half_rib(low), true), "iron", ribs, 1, true)
	if not low:
		var a: Array[Transform3D] = []
		for k: int in 30:
			a.append(Frame.uf(k + 1.0 / 3.0))
			a.append(Frame.uf(k + 2.0 / 3.0))
		_many("BarsAisle", _mesh("bar_a", Frame.aisle_bar), "iron", a, 1)
	_put("GlassLow", _mesh("glass_low", Frame.glass_low), "glass", 1, true, false)
	_put("GlassHigh", _mesh("glass_high", func() -> RefCounted: return Frame.glass_high(low)), "glass", 1, false, false).sorting_offset = 1.0
	_glow("GlowLow", _mesh("glass_low", Frame.glass_low), 1)
	_glow("GlowHigh", _mesh("glow_high", func() -> RefCounted: return Frame.glass_high(true)), 1)
	if stage == 1:
		_put("Cap", _mesh("cap", func() -> RefCounted: return Frame.cap(low)), "iron", 1, false)
	else:
		_put("Dome", _mesh("dome", func() -> RefCounted: return Frame.dome_iron(low)), "iron", 2, false)
		_put("DomeGlass", _mesh("dome_glass", func() -> RefCounted: return Frame.dome_glass(low)), "glass", 2, false, false).sorting_offset = 1.5
		_glow("GlowDome", _mesh("dome_glass", func() -> RefCounted: return Frame.dome_glass(low)), 2)
	_put("Earth", _mesh("earth%d" % stage, _earth), "earth", 1, false, false)


## The same panes again as a warm backdrop, at night only (palm_house_glow.gdshader).
func _glow(name_: String, m: Mesh, new_in: int) -> void:
	var mi: MeshInstance3D = _put(name_, m, "glow", new_in, false, false)
	mi.sorting_offset = -4.0
	(root.get("night_only") as Array).append(mi)


func _earth() -> RefCounted:
	var g: RefCounted = Geo.new()
	for b: Array in Frame.beds().values():
		Frame.earth(g, b)
	if stage >= 3:
		for b: Array in Works.front_beds():
			Frame.earth(g, b, 0.5, 0.16)
	if stage == 1:
		Frame.earth(g, Frame.middle_bed(), 0.24)
	return g


func _spring() -> void:
	_shader("water", "water")
	mats["flow"] = ShaderMaterial.new()
	(mats["flow"] as ShaderMaterial).shader = load("res://planet/planets/ochre/ochre_flow.gdshader")
	(mats["flow"] as ShaderMaterial).set_shader_parameter("deep", Color(0.05, 0.24, 0.24))
	(mats["flow"] as ShaderMaterial).set_shader_parameter("shallow", Color(0.2, 0.46, 0.44))
	(mats["flow"] as ShaderMaterial).set_shader_parameter("flow", 0.45)
	_put("SpringStone", _mesh("spring", func() -> RefCounted: return Works.spring_stone(low)), "stone", 2, true)
	_put("Pool", _mesh("pool", Works.pool), "water", 2, false, false)
	_put("Running", _mesh("running", func() -> RefCounted: return Works.running(low)), "flow", 2, false, false)
	_put("Benches", _mesh("benches", Works.benches), "iron", 2, true, false)


func _gallery() -> void:
	_put("GalleryStone", _mesh("gallery", func() -> RefCounted: return Works.gallery_stone(low)), "stone", 3, true)
	_put("GalleryIron", _mesh("gallery_iron", func() -> RefCounted: return Works.gallery_iron(low)), "iron", 3, true, false)
	_shader("flutter", "flutter")
	var at: Array[Transform3D] = []
	var data := PackedColorArray()
	for i: int in 14:
		at.append(KitMesh.xf(Vector3(rng.randf_range(-3.5, 3.5), rng.randf_range(1.6, 4.6), rng.randf_range(-11.0, 11.0))))
		data.append(Color(rng.randf(), rng.randf_range(0.8, 2.2), rng.randf(), rng.randf()))
	_many("Butterflies", _mesh("butterfly", Plants.butterfly), "flutter", at, 3, false, PackedColorArray(), data)


func _lamps() -> void:
	const DROP := 2.6
	_many("Pendants", _mesh("pend_i", func() -> RefCounted: return Works.pendant_iron(DROP)), "iron", Works.pendant_places(stage), 1)
	_many("PendantGlass", _mesh("pend_g", func() -> RefCounted: return Works.pendant_glass(DROP)), "lamp", Works.pendant_places(stage), 1)
	if stage >= 2:
		_many("Lamps", _mesh("lamp_i", Works.lamp_iron), "iron", Works.lamp_places(stage), 2)
		_many("LampGlass", _mesh("lamp_g", Works.lamp_glass), "lamp", Works.lamp_places(stage), 2)
	# Light: the nave, the yard before the door, the round end, out over the sand on both sides, and high up (from
	# stage 2 in the lantern dome). Low keeps the first two.
	var list: Array = [[Vector3(0, 6.2, 4.0), 18.0, 5.0], [Vector3(0, 3.0, 18.4), 15.0, 5.0], [Vector3(0, 6.2, -10.0), 18.0, 5.0],
		[Vector3(13.6, 3.0, -2.0), 17.0, 5.0], [Vector3(-13.6, 3.0, -2.0), 17.0, 5.0],
		[Vector3(0, 15.6, Frame.Z_ROUND), 11.0, 3.5] if stage >= 2 else [Vector3(0, 11.5, -2.0), 13.0, 2.5]]
	for i: int in (2 if low else 6):
		var l := OmniLight3D.new()
		l.name = "Lamp%d" % i
		l.position = list[i][0] + Vector3(0, FLOOR, 0)
		l.omni_range = list[i][1]
		l.omni_attenuation = 1.1
		l.light_color = Color(1.0, 0.75, 0.5)
		l.set_meta("full", list[i][2])
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 260.0
		l.distance_fade_length = 60.0
		root.add_child(l)
		(root.get("lamps") as Array).append(l)


# --- The garden -------------------------------------------------------------------------------

var _at: Dictionary = {}     ## plant -> places
var _tint: Dictionary = {}   ## plant -> tints
var _since: Dictionary = {}  ## plant -> the stage it came with


func _plant(kind: String, p: Vector3, size: float, turn: float = -1.0, tint: Color = Color.WHITE, indoors: float = 1.0, tilt: float = 0.0, taller: float = 1.0) -> void:
	if not _at.has(kind):
		_at[kind] = [] as Array[Transform3D]
		_tint[kind] = PackedColorArray()
	var a: float = turn if turn >= 0.0 else rng.randf() * TAU
	(_at[kind] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, rng.randf_range(-tilt, tilt)) * Basis.from_scale(Vector3(size, size * taller * rng.randf_range(0.92, 1.1), size)), p))
	var shade: float = rng.randf_range(0.86, 1.12)
	var t := Color(tint.r * shade, tint.g * shade, tint.b * shade * rng.randf_range(0.9, 1.05), indoors)
	var list: PackedColorArray = _tint[kind]
	list.append(t)
	_tint[kind] = list


## A place in a bed: `t` along it, `w` from its inner line (0) to its outer (1).
static func _in(b: Array, t: float, w: float) -> Vector3:
	var a0: PackedVector3Array = b[0]
	var a1: PackedVector3Array = b[1]
	var total: float = 0.0
	for i: int in a0.size() - 1:
		total += a0[i].distance_to(a0[i + 1])
	var want: float = clampf(t, 0.0, 1.0) * total
	for i: int in a0.size() - 1:
		var l: float = a0[i].distance_to(a0[i + 1])
		if want <= l or i == a0.size() - 2:
			var f: float = clampf(want / maxf(l, 0.001), 0.0, 1.0)
			return a0[i].lerp(a0[i + 1], f).lerp(a1[i].lerp(a1[i + 1], f), w)
		want -= l
	return a0[0]


## `n` plants over a bed, evenly with some play, between w0 and w1 across it.
func _sow(kind: String, b: Array, n: int, w0: float, w1: float, size: Vector2, tints: Array = [], y: float = 0.42, indoors: float = 1.0) -> void:
	if low:
		n = maxi(1, int(n * 0.55))
	for i: int in n:
		var p: Vector3 = _in(b, (i + rng.randf_range(0.15, 0.85)) / n, clampf(lerpf(w0, w1, fposmod(i * 0.618 + 0.3, 1.0)) + rng.randf_range(-0.04, 0.04), 0.05, 0.95))
		p.y += y
		_plant(kind, p, rng.randf_range(size.x, size.y), -1.0, tints[i % tints.size()] if not tints.is_empty() else Color.WHITE, indoors)


const BLOOMS: Array[Color] = [Color(1.0, 0.45, 0.36), Color(1.0, 0.95, 0.88), Color(1.0, 0.72, 0.25), Color(0.72, 0.5, 0.92), Color(1.0, 0.55, 0.62)]
const GREENS: Array[Color] = [Color(1, 1, 1), Color(0.86, 1.0, 0.9), Color(1.12, 1.05, 0.8), Color(0.78, 0.92, 0.95)]


func _planting() -> void:
	var beds: Dictionary = Frame.beds()
	var nave_beds: Array = [beds["a_r"], beds["a_l"], beds["b_r"], beds["b_l"]]
	var lens: PackedInt32Array = [2, 2, 5, 5]
	var wall: Array = beds["wall"]
	if stage == 1:
		for q: int in 4:
			_sow("young", nave_beds[q], lens[q], 0.3, 0.75, Vector2(0.65, 1.1))
			_sow("tuft", nave_beds[q], lens[q] * 14, 0.08, 0.9, Vector2(0.5, 1.0), GREENS)
			_sow("agave", nave_beds[q], lens[q] * 2, 0.12, 0.85, Vector2(0.5, 0.9))
			_sow("bush", nave_beds[q], lens[q] * 3, 0.12, 0.88, Vector2(0.5, 1.0), GREENS)
			_sow("fern", nave_beds[q], lens[q], 0.2, 0.8, Vector2(0.5, 0.8), GREENS)
		_sow("young", Frame.middle_bed(), 4, 0.5, 0.5, Vector2(0.7, 1.0), [], 0.26)
		_sow("tuft", Frame.middle_bed(), 26, 0.1, 0.9, Vector2(0.5, 0.9), GREENS, 0.26)
		_sow("bush", Frame.middle_bed(), 8, 0.15, 0.85, Vector2(0.45, 0.7), GREENS, 0.26)
		_sow("tuft", wall, 110, 0.15, 0.85, Vector2(0.5, 1.0), GREENS)
		_sow("bush", wall, 44, 0.3, 0.7, Vector2(0.5, 0.9), GREENS)
	else:
		var full: bool = stage >= 3
		for q: int in 4:
			var b: Array = nave_beds[q]
			var l: int = lens[q]
			_sow("fern", b, (l + (l >> 1) if full else l * 2), 0.3, 0.9, Vector2(0.8, 1.3), GREENS)
			_sow("bush", b, l * (3 if full else 4), 0.1, 0.92, Vector2(0.8, 1.7), GREENS)
			_sow("flowers", b, (l * 5) / 2 if full else (l * 7) / 2, 0.08, 0.3, Vector2(0.8, 1.2), BLOOMS)
			_sow("flowers", b, l >> 1 if full else l, 0.75, 0.93, Vector2(0.8, 1.1), BLOOMS)
			_sow("tuft", b, l * 3, 0.06, 0.95, Vector2(0.8, 1.3), GREENS)
			_sow("agave", b, maxi(1, l - 2), 0.12, 0.3, Vector2(0.7, 1.0))
			_sow("young", b, maxi(1, l - 2 if not full else l - 4), 0.5, 0.8, Vector2(1.0, 1.4) if not full else Vector2(0.8, 1.2))
			if full:
				_sow("banana", b, maxi(1, l - 3), 0.52, 0.68, Vector2(0.75, 1.0))
		_sow("fern", wall, 4 if full else 6, 0.3, 0.8, Vector2(0.9, 1.4), GREENS)
		_sow("bush", wall, 28 if full else 40, 0.15, 0.85, Vector2(0.9, 1.8), GREENS)
		_sow("flowers", wall, 7, 0.12, 0.3, Vector2(0.8, 1.2), BLOOMS)
		_sow("banana", wall, 8 if full else 7, 0.6, 0.78, Vector2(0.85, 1.2) if full else Vector2(0.6, 0.8))
		_sow("tuft", wall, 24, 0.08, 0.3, Vector2(0.8, 1.2), GREENS)
		_water_plants()
	if stage >= 3:
		_grown()
	var make: Dictionary = {"young": Plants.young.bind(17, low), "tuft": Plants.tuft.bind(low), "agave": Plants.agave.bind(low), "bush": Plants.bush.bind(low), "fern": Plants.fern.bind(low),
		"flowers": Plants.flowers.bind(low), "banana": Plants.banana.bind(low), "reeds": Plants.reeds.bind(low), "lilies": Plants.lilies, "palm": Plants.palm.bind(4, low), "ivy": Plants.ivy.bind(low), "door_vine": Plants.door_vine.bind(low),
		"climber": Plants.climber.bind(low), "basket": Plants.basket.bind(low)}
	for kind: String in _at:
		var tall: bool = kind in ["palm", "banana"]
		_many(kind.to_pascal_case(), _mesh(kind, make[kind]), "leaf", _at[kind], stage if kind in _since and int(_since[kind]) == stage else (1 if stage == 1 else 0), tall, _tint[kind])


func _water_plants() -> void:
	_since["reeds"] = 2
	_since["lilies"] = 2
	for side: float in [-1.0, 1.0]:
		for z: float in [7.7, 0.9, -1.2, -4.6, -7.6]:
			_plant("reeds", Vector3(side * 1.35, -0.2, z), rng.randf_range(0.8, 1.1))
		for z: float in [3.6 + side * 0.4, 0.2, -2.6 - side, -4.4]:
			_plant("lilies", Vector3(side * rng.randf_range(0.5, 0.95), -0.055, z), rng.randf_range(0.7, 1.0), -1.0, BLOOMS[4].lerp(Color.WHITE, 0.6))
	for i: int in 4:  # wet feet beside the cascade
		for side: float in [-1.0, 1.0]:
			_plant("fern", Vector3(side * (Works.step_half(i) + 0.75), 0.0, Works.step_z(i) + 0.9), rng.randf_range(0.8, 1.2), -1.0, GREENS[i])


func _grown() -> void:
	for kind: String in ["palm", "climber", "basket", "door_vine", "ivy"]:
		_since[kind] = 3
	# Tall palms in two rows, leaning together over the water, and two beside the cascade.
	var i: int = 0
	for p: Vector2 in [Vector2(4.6, 7.4), Vector2(4.6, 4.7), Vector2(4.6, 0.5), Vector2(4.6, -3.4), Vector2(4.6, -11.1)]:
		for side: float in [-1.0, 1.0]:
			var at := Vector3(side * p.x, 0.4 if p.y > -10.0 else 0.35, p.y + side * 0.35)
			var to: Vector3 = Vector3(side * -0.4, 0, at.z + rng.randf_range(-1.6, 1.6) if p.y > -10.0 else -7.0) - at
			_plant("palm", at, [1.12, 0.94, 1.06, 1.2, 1.22][i], fposmod(atan2(-to.z, to.x), TAU), Color.WHITE, 1.0, 0.0, 1.16 if p.y > -10.0 else 1.0)
		i += 1
	for k: int in [0, 2, 4, 6, 7, 10, 12, 18, 20, 23, 24, 26, 28, 30]:
		var f: Transform3D = Frame.uf(k)
		_plant("climber", f.origin, 1.0, (0.0 if k <= 8 else (PI if k >= 22 else (k - 8.0) / 14.0 * PI)))
	for k: float in [0.5, 1.5, 3.5, 4.5, 5.5, 7.5, 10.5, 19.5, 22.5, 24.5, 25.5, 26.5, 28.5, 29.5]:
		_plant("basket", Frame.at(k, Frame.R_NAVE - 0.05, Frame.EAVES - 0.2), rng.randf_range(1.0, 1.35))
	# Outside: green up the walls and over the ribs, and four palms before the front, leaning away from it.
	for k: float in [1.0, 4.0, 7.0, 10.0, 13.5, 16.5, 20.0, 23.0, 26.0, 29.0]:
		_plant("ivy", Frame.uf(k).origin, 1.0, fposmod(Frame.uf(k).basis.get_euler().y, TAU), Color.WHITE, 0.2)
	for side: float in [-1.0, 1.0]:
		var away: float = 0.0 if side > 0.0 else PI
		_plant("palm", Vector3(side * 10.4, Works.FRONT_Y + 0.5, 16.6), 1.12, fposmod(away - side * 0.5, TAU), Color.WHITE, 0.2, 0.0, 1.16)
		_plant("palm", Vector3(side * 7.6, Works.FRONT_Y + 0.5, 17.9), 0.86, fposmod(away - side * 1.0, TAU), Color.WHITE, 0.2)
	_plant("door_vine", Vector3.ZERO, 1.0, 0.0, Color.WHITE, 0.3)
	# Before the door.
	for b: Array in Works.front_beds():
		const Y := 0.52
		_sow("bush", b, 14, 0.04, 0.97, Vector2(1.0, 2.0), GREENS, Y, 0.25)
		_sow("agave", b, 5, 0.3, 0.85, Vector2(1.0, 1.6), [], Y, 0.25)
		_sow("flowers", b, 8, 0.6, 0.95, Vector2(0.9, 1.3), BLOOMS, Y, 0.25)
		_sow("tuft", b, 18, 0.05, 0.97, Vector2(0.9, 1.6), GREENS, Y, 0.25)
		_sow("young", b, 2, 0.25, 0.45, Vector2(1.1, 1.5), [], Y, 0.25)
		_sow("fern", b, 2, 0.1, 0.6, Vector2(1.0, 1.4), GREENS, Y, 0.25)
