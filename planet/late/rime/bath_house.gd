extends RefCounted
## [late works] The Warm House: Rime's home base gets a hot-spring bath house (docs/LATE_WORKS.md).
## 1 the Lower Hall, 2 the Terraces, 3 the Upper House. The plan is bath_house_plan.gd, the building
## bath_house_build.gd, plants, lanterns and the waterfall bath_house_garden.gd. Meshes are built once and shared.
## What Lumi walks on is its own simple mesh, drawn by no camera (layers 0); the rest has no collider.

const Plan := preload("res://planet/late/rime/bath_house_plan.gd")
const Build := preload("res://planet/late/rime/bath_house_build.gd")
const Garden := preload("res://planet/late/rime/bath_house_garden.gd")
const Root := preload("res://planet/late/rime/bath_house_root.gd")
const Ferns := preload("res://planet/late/ochre/palm_house_plants.gd")

const FLOOR := 0.7   ## the hall's floor over the ground at the middle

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
	rng.seed = int(opts.get("seed", 1)) + 300
	root = Node3D.new()
	root.name = "WarmHouse"
	root.set_script(Root)
	root.set("stage", stage)
	fresh = Node3D.new()
	fresh.name = "New"
	root.add_child(fresh)
	for id: String in ["timber", "stone", "snow", "paper", "water", "steam", "lamp"]:
		_shader(id, "res://planet/late/rime/bath_house_%s.gdshader" % id)
	mats["stone"].set_shader_parameter("grain", AssetLib.tex("quarry_wall", "diff"))
	mats["snow"].set_shader_parameter("grain", AssetLib.tex("snow_02", "diff"))
	_shader("leaf", "res://planet/late/ochre/palm_house_leaf.gdshader")
	for step: int in range(1, stage + 1):
		_step(step)
	if stage >= 3:
		_shader("fall", "res://planet/late/rime/bath_house_fall.gdshader")
		_put("Fall", _one("fall", func() -> RefCounted: return Garden.fall(8.8, 1.3, -7.0, Plan.Y3 + 0.085, Plan.Y2 - 0.05, low)), "fall", 3, false).sorting_offset = 0.5
	_lanterns()
	_ice()
	_plants()
	_steam()
	_lights()
	root.set_meta("console", Vector3(2.6, 0.0, 19.6))
	root.set_meta("top", [Vector3(-8.6, 14.6, -3.0), Vector3(-8.6, 14.6, -3.0), Vector3(-4.0, 22.2, -14.0)][stage - 1])
	root.set_meta("door", Vector3(Plan.PORCH_X, FLOOR, 12.0))
	root.call("set_night", 0.0)
	return root


func _shader(id: String, path: String) -> void:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	mats[id] = m
	(root.get("mats") as Array).append(m)


## A building step's meshes: they change with the stage where a later step joins on.
func _step(step: int) -> void:
	var key: String = "step%d:%d:%s" % [step, stage, low]
	if not _meshes.has(key):
		var b: RefCounted = Build.make(step, stage, low)
		var out: Dictionary = {}
		for q: Array in [["timber", b.t], ["stone", b.s], ["snow", b.n], ["paper", b.p], ["water", b.w], ["solid", b.k]]:
			if not q[1].empty():
				out[q[0]] = q[1].mesh(null)
		_meshes[key] = out
	var parts: Dictionary = _meshes[key]
	for id: String in ["timber", "stone", "snow", "paper", "water"]:
		if parts.has(id):
			_put(id.capitalize() + str(step), parts[id], id, step, id in ["timber", "stone", "snow"])
	var mi := MeshInstance3D.new()
	mi.name = "Solid%d" % step
	mi.mesh = parts["solid"]
	mi.layers = 0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = FLOOR
	(fresh if step == stage else root).add_child(mi)


func _one(key: String, make: Callable) -> ArrayMesh:
	key = "%s:%s" % [key, low]
	if not _meshes.has(key):
		var g: Variant = make.call()
		_meshes[key] = g if g is ArrayMesh else g.mesh(null)
	return _meshes[key]


func _put(name_: String, m: Mesh, mat: String, new_in: int, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = m
	mi.material_override = mats[mat]
	mi.position.y = FLOOR
	mi.set_meta("no_collide", true)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(fresh if new_in == stage else root).add_child(mi)
	return mi


func _many(name_: String, m: Mesh, mat: String, places: Array[Transform3D], shadow: bool = false, tints: PackedColorArray = PackedColorArray(), custom: PackedColorArray = PackedColorArray()) -> MultiMeshInstance3D:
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
	fresh.add_child(mi) if stage == 1 else root.add_child(mi)
	return mi


# --- Lanterns and light -----------------------------------------------------------------------

func _lanterns() -> void:
	var at: Array[Transform3D] = []
	var posts: Array[Transform3D] = []
	var hang := func(p: Vector3, size: float) -> void: at.append(Transform3D(Basis(Vector3.UP, p.x * 1.7 + p.z).scaled(Vector3.ONE * size), p))
	var stand := func(p: Vector3, turn: float) -> void:
		var x := Transform3D(Basis(Vector3.UP, turn), p)
		posts.append(x)
		at.append(x * KitMesh.xf(Vector3(0.55, 2.3, 0)))
	for x: float in [-7.4, -1.6]:
		hang.call(Vector3(x, 3.45, 15.35), 1.35)
	for x: float in [-11.0, -6.7, -2.3, 2.0]:
		hang.call(Vector3(x, 5.25, 2.0), 1.5)
		hang.call(Vector3(x, 5.25, 5.6), 1.5)
	stand.call(Vector3(-13.6, 0, 13.3), 0.6)
	if stage == 1:
		stand.call(Vector3(4.6, 0, 13.3), 2.4)
	if stage >= 2:
		stand.call(Vector3(6.0, 0, 13.4), -0.7)
		stand.call(Vector3(12.0, 0, 13.3), -2.4)
		stand.call(Vector3(5.7, Plan.Y2, 2.7), -0.4)
		for q: Array in [[8.6, 4.1], [3.9, 4.1], [0.6, 4.7], [-2.3, 4.7]]:
			hang.call(Vector3(Plan.WALK_X, q[1], q[0] - 0.05), 1.0)
		hang.call(Vector3(Plan.WALK_X, 6.0, -4.7), 1.6)
	if stage == 2:
		stand.call(Vector3(5.9, Plan.Y2, -6.2), 0.6)
	if stage >= 3:
		var y: float = Plan.Y3
		stand.call(Vector3(5.2, y, -7.9), 0.9)
		stand.call(Vector3(14.6, y, -19.4), 2.4)
		stand.call(Vector3(-13.4, y, -7.9), -0.5)
		stand.call(Vector3(-13.4, y, -19.7), 0.5)
		for z: float in [-8.0, -11.1]:
			hang.call(Vector3(Plan.WALK_X, 7.1, z - 0.05), 1.0)
		for i: int in 5:  # over the long table
			hang.call(Vector3(-8.4 + i * 2.2, y + 3.2 + 0.35 * (i % 2), -14.0), 1.5)
		# Strings of lanterns: over the high pool, and from the walk to the hall's gable over the second.
		_string(Vector3(5.1, y + 3.1, -10.0), Vector3(12.3, 7.2, -8.0), 5, at)
		_string(Vector3(5.1, y + 3.1, -17.6), Vector3(12.3, 7.2, -11.1), 6, at)
		_string(Vector3(5.3, 6.4, -0.7), Vector3(12.2, 4.9, 0.6), 5, at)
		_string(Vector3(5.3, 5.2, 9.6), Vector3(12.2, 4.3, 8.4), 5, at)
	_many("Lanterns", _one("lan_i", func() -> RefCounted: return Garden.lantern_iron(low)), "timber", at)
	_many("LanternGlass", _one("lan_g", func() -> RefCounted: return Garden.lantern_glass(low)), "lamp", at)
	_many("Posts", _one("post", Garden.post), "timber", posts, true)
	if not _wires.is_empty():
		var g: RefCounted = Build.Geo.timber()
		g.paint = Color(Color("#231d1a"), 1.0)
		for q: PackedVector3Array in _wires:
			for i: int in q.size() - 1:
				g.beam(q[i], q[i + 1], 0.03, 0.03)
		_put("Wires", g.mesh(null), "timber", 3, false)


var _wires: Array[PackedVector3Array] = []


func _string(a: Vector3, b: Vector3, count: int, at: Array[Transform3D]) -> void:
	var line := PackedVector3Array()
	var steps: int = (count + 1) * 2
	for i: int in steps + 1:
		var f: float = float(i) / steps
		var p: Vector3 = a.lerp(b, f) - Vector3(0, 0.7 * 4.0 * f * (1.0 - f), 0)
		line.append(p)
		if i % 2 == 0 and i > 0 and i < steps:
			at.append(Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3.ONE * 0.85), p))
	_wires.append(line)


func _lights() -> void:
	var list: Array = [[Vector3(-4.5, 4.6, 4.0), 15.0, 4.6, 0.75]]
	match stage:
		1: list.append_array([[Vector3(-4.5, 2.8, 17.2), 13.0, 3.0, 0.0], [Vector3(-15.5, 2.6, 4.0), 11.0, 2.0, 0.0], [Vector3(7.0, 2.6, 6.0), 12.0, 2.2, 0.0], [Vector3(-5.0, 2.6, -7.0), 12.0, 1.8, 0.0]])
		2: list.append_array([[Vector3(9.4, 3.4, 9.0), 13.0, 3.0, 0.0], [Vector3(-4.5, 2.8, 17.2), 13.0, 3.0, 0.0], [Vector3(10.0, 5.0, -3.0), 13.0, 3.0, 0.0], [Vector3(-15.5, 2.6, 4.0), 11.0, 2.0, 0.0], [Vector3(-5.0, 2.6, -7.0), 12.0, 1.8, 0.0]])
		_: list.append_array([[Vector3(9.4, 3.6, 7.6), 14.0, 3.0, 0.0], [Vector3(-4.5, 2.8, 17.2), 13.0, 3.0, 0.0], [Vector3(9.6, 5.4, -4.0), 13.0, 3.0, 0.0], [Vector3(8.8, 8.0, -12.5), 14.0, 3.0, 0.0], [Vector3(-4.0, 8.0, -14.0), 14.0, 3.6, 0.75]])
	for i: int in mini(list.size(), 2 if low else 6):
		var l := OmniLight3D.new()
		l.name = "Lamp%d" % i
		l.position = list[i][0] + Vector3(0, FLOOR, 0)
		l.omni_range = list[i][1]
		l.omni_attenuation = 1.1
		l.light_color = Color(1.0, 0.8, 0.57)
		l.set_meta("full", list[i][2])
		l.set_meta("day", list[i][3])
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 260.0
		l.distance_fade_length = 60.0
		root.add_child(l)
		(root.get("lamps") as Array).append(l)


# --- Ice, plants, steam -----------------------------------------------------------------------

func _ice() -> void:
	if low:
		return
	var at: Array[Transform3D] = []
	var row := func(a: Vector3, b: Vector3, per: float) -> void:
		var count: int = int(a.distance_to(b) * per)
		for i: int in count:
			var f: float = (i + rng.randf()) / count
			var l: float = 0.16 + 0.5 * pow(rng.randf(), 2.2) * (0.6 + 0.4 * sin(f * 21.0))
			at.append(Transform3D(Basis.from_scale(Vector3(0.6 + l, l, 0.6 + l)), a.lerp(b, f) + Vector3(0, -0.08, 0)))
	var e: float = Plan.EAVE
	row.call(Vector3(-14.1, e, 13.93), Vector3(-9.2, e, 13.93), 2.6)
	row.call(Vector3(0.2, e, 13.93), Vector3(5.1, e, 13.93), 2.6)
	row.call(Vector3(-14.1, e, -5.93), Vector3(5.1, e, -5.93), 1.6)
	if stage >= 2:
		row.call(Vector3(11.8, 4.15, 8.8), Vector3(11.8, 4.15, 3.4), 2.0)
		row.call(Vector3(11.8, 4.75, 3.2), Vector3(11.8, 4.75, -2.4), 2.0)
	if stage >= 3:
		var c: Vector3 = Plan.UPPER
		row.call(Vector3(c.x - 9.0, c.y + 3.15, c.z + 6.37), Vector3(c.x + 9.0, c.y + 3.15, c.z + 6.37), 1.8)
		row.call(Vector3(c.x + 9.12, c.y + 3.15, c.z + 6.2), Vector3(c.x + 9.12, c.y + 3.15, c.z - 6.2), 1.8)
		row.call(Vector3(c.x - 7.0, c.y + 7.1, c.z + 4.72), Vector3(c.x + 7.0, c.y + 7.1, c.z + 4.72), 1.6)
	_many("Icicles", _one("icicle", Garden.icicle), "snow", at)


const BLOOMS: Array[Color] = [Color(0.95, 0.42, 0.5), Color(1.0, 0.93, 0.9), Color(0.98, 0.62, 0.66), Color(1.0, 0.8, 0.42)]


func _plants() -> void:
	if stage == 1:
		return
	var moss: Array[Transform3D] = []
	var moss_t := PackedColorArray()
	var shrubs: Array[Transform3D] = []
	var leaf_t := PackedColorArray()
	var bloom_t := PackedColorArray()
	var ferns: Array[Transform3D] = []
	var fern_t := PackedColorArray()
	var full: bool = stage >= 3
	# Moss in the warm ring round every pool, thicker once the water runs.
	for id: String in (["t1", "t2", "t3"] if full else ["t1", "t2"]):
		var count: int = (34 if full else 12) if not low else (16 if full else 7)
		for i: int in count:
			var a: float = TAU * (i + rng.randf_range(0.1, 0.9)) / count
			var out: float = rng.randf_range(0.5, 1.15) if i % 3 else rng.randf_range(0.25, 0.6)
			var p: Vector3 = Plan.at(id, a, out, 0.0)
			var b: Array = Plan.POOLS[id][2]
			if p.x < float(b[0]) + 0.35 or p.x > float(b[2]) - 0.3 or p.z < float(b[1]) + 0.4 or p.z > float(b[3]) - 0.4:
				continue
			if id == "t1" and p.z > 12.6 and absf(p.x - 9.0) < 2.2:
				continue
			var size: float = rng.randf_range(0.6, 1.5)
			moss.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(size, size * rng.randf_range(0.7, 1.2), size * rng.randf_range(0.7, 1.0))), p))
			var s: float = rng.randf_range(0.8, 1.15)
			moss_t.append(Color(s * rng.randf_range(0.9, 1.1), s * 0.95, s * 0.9, 0.3))
	var shrub_at: Array = []
	if full:
		shrub_at = [Vector3(5.8, 0, 7.9), Vector3(5.75, 0, 10.6), Vector3(12.3, 0, 6.9), Vector3(12.5, 0, 9.9), Vector3(12.6, 0, 11.3), Vector3(7.9, 0, 4.4), Vector3(10.3, 0, 4.35), Vector3(14.6, 0, 12.7), Vector3(13.4, 0, 12.9),
			Vector3(5.75, 1.8, -1.7), Vector3(5.7, 1.8, -4.3), Vector3(7.4, 1.8, 2.4), Vector3(9.0, 1.8, 2.5), Vector3(10.6, 1.8, 2.3), Vector3(11.9, 1.8, -1.6),
			Vector3(5.0, 4.6, -19.4), Vector3(8.4, 4.6, -19.6), Vector3(10.6, 4.6, -19.5), Vector3(12.9, 4.6, -19.3), Vector3(14.6, 4.6, -17.4), Vector3(14.7, 4.6, -15.4), Vector3(5.2, 4.6, -14.9), Vector3(6.6, 4.6, -8.0), Vector3(11.0, 4.6, -7.95),
			Vector3(-6.6, 4.6, -8.1), Vector3(-9.0, 4.6, -8.1), Vector3(-1.4, 4.6, -8.1), Vector3(1.0, 4.6, -8.1), Vector3(-13.3, 4.6, -11.0), Vector3(-13.3, 4.6, -16.0), Vector3(4.6, 0, 12.6), Vector3(-13.6, 0, 11.4)]
	else:
		shrub_at = [Vector3(5.8, 0, 7.9), Vector3(12.5, 0, 10.6), Vector3(10.3, 0, 4.35), Vector3(7.8, 1.8, 2.4), Vector3(10.6, 1.8, 2.4)]
	for i: int in shrub_at.size():
		if low and i % 2:
			continue
		var size: float = rng.randf_range(0.85, 1.35) if full else rng.randf_range(0.6, 0.8)
		shrubs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(size, size * rng.randf_range(0.9, 1.1), size)), (shrub_at[i] as Vector3) + Vector3(0, -0.06, 0)))
		var s: float = rng.randf_range(0.85, 1.2)
		leaf_t.append(Color(s, s, s, 0.35))
		var b: Color = BLOOMS[i % 3 if i % 7 else 3]
		bloom_t.append(Color(b.r, b.g, b.b, 0.6))
	if full:
		for p: Vector3 in [Vector3(6.6, 0.1, 5.4), Vector3(11.1, 0, 5.1), Vector3(5.9, 1.8, -5.0), Vector3(6.9, 1.8, -6.5), Vector3(10.9, 1.8, -6.5), Vector3(11.9, 1.8, -5.1), Vector3(5.6, 4.6, -16.0), Vector3(7.6, 4.6, -18.3), Vector3(10.4, 4.6, -18.4), Vector3(12.0, 4.6, -16.4), Vector3(12.0, 0, 4.6), Vector3(5.7, 0, 5.2)]:
			var size: float = rng.randf_range(0.8, 1.2)
			ferns.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), p))
			fern_t.append(Color(0.85, 0.95, 0.85, 0.4))
	_many("Moss", _one("moss", func() -> RefCounted: return Garden.moss(low)), "leaf", moss, false, moss_t)
	_many("Shrubs", _one("shrub", func() -> RefCounted: return Garden.shrub(low)), "leaf", shrubs, true, leaf_t)
	_many("Blossom", _one("blossom", func() -> RefCounted: return Garden.blossom(low)), "leaf", shrubs, false, bloom_t)
	_many("Ferns", _one("fern", func() -> RefCounted: return Ferns.fern(low)), "leaf", ferns, false, fern_t)


func _steam() -> void:
	var at: Array[Transform3D] = []
	var data := PackedColorArray()
	var puff := func(p: Vector3, wide: float, high: float, strength: float, plume: float = 0.0) -> void:
		at.append(Transform3D(Basis.from_scale(Vector3(wide, high, 1)), p))
		data.append(Color(rng.randf(), strength, plume, 0))
	puff.call(Vector3(-9.1, 13.7, -3.0), 3.4, 9.5, 1.2, 1.0)
	puff.call(Vector3(-8.1, 13.7, -3.0), 3.0, 8.0, 1.0, 1.0)
	for p: Vector3 in [Vector3(-7.4, -0.05, 2.6), Vector3(-1.8, -0.05, 4.6), Vector3(-4.6, -0.05, 5.4)]:
		puff.call(p, 4.8, 2.8, 0.42)
	if stage >= 2:
		for p: Vector3 in [Vector3(8.2, -0.05, 7.4), Vector3(9.6, -0.05, 10.2), Vector3(8.0, 1.75, -4.6), Vector3(9.4, 1.75, -1.6)]:
			puff.call(p, 4.6, 3.1, 0.6)
	if stage >= 3:
		for p: Vector3 in [Vector3(8.0, 4.55, -15.2), Vector3(9.4, 4.55, -10.8)]:
			puff.call(p, 4.8, 3.2, 0.6)
		puff.call(Vector3(8.8, 1.75, -5.9), 4.2, 2.4, 0.5)
	var mi: MultiMeshInstance3D = _many("Steam", _one("steam", Garden.steam), "steam", at, false, PackedColorArray(), data)
	mi.sorting_offset = 4.0
	mi.extra_cull_margin = 4.0
