extends WakeAct
## Small green things push up in a loose patch round the landmark's foot over six seconds, each in its
## own time: the planet's own plants when they are very young, moss where moss is what grows, and one
## seedling out of somebody's old boot. They stay.
## opts: "count", "wide" (the patch, metres), "leaf" "#rrggbb" for the seedlings, "boot": false,
## "plants": [species ids of data/plants.json] in place of the planet's own mix.

const STAYS: bool = true
const Ground := preload("res://planet/sites/wake/wake_ground.gd")
const LONG_S: float = 6.4
const KINDS: int = 3            # species of the planet's own a patch has, besides the seedlings
const TRIS: int = 700
const LAY_A_FRAME: int = 14

var _plants: Array[Dictionary] = []   # {mm, i, xf, from, over, wide}
var _spots: Array[Dictionary] = []    # {pos, rnd} still to be planted
var _swarms: Array[Dictionary] = []   # {mesh, share, tall [lo, hi], sink, flat, list}
var _todo: Array[Callable] = []
var _rng := RandomNumberGenerator.new()
var _boot_plant: Node3D
var _soft: float = 0.0


func begin() -> void:
	_plan()


func rest() -> void:
	_plan()
	while not _todo.is_empty():
		(_todo.pop_front() as Callable).call()
	_grow(99.0)


func step(_dt: float) -> void:
	if not _todo.is_empty():  # one kind of plant or a handful of places a frame
		(_todo.pop_front() as Callable).call()
	_grow(t)
	if t > _soft and t < 5.0:  # soil giving way, very softly
		_soft = t + _rng.randf_range(0.5, 1.0)
		if not sound("wake_sprout", foot, _rng.randf_range(0.9, 1.15), -14.0):
			sound("mat_organic", foot, _rng.randf_range(1.3, 1.7), -20.0)


func seconds() -> float:
	return float(opt("seconds", LONG_S))


func done() -> bool:
	if t < seconds() or not _todo.is_empty():
		return false
	_grow(99.0)
	_plants.clear()
	return true


func _plan() -> void:
	_rng.seed = 700 + site
	_swarms.append({"mesh": Callable(self, "_seedling").bind(0), "share": 2.6, "tall": [0.2, 0.38], "sink": 0.02, "flat": false, "list": []})
	_swarms.append({"mesh": Callable(self, "_seedling").bind(1), "share": 1.8, "tall": [0.24, 0.48], "sink": 0.02, "flat": false, "list": []})
	for sp: Dictionary in _species():
		var moss: bool = str(sp["model"]).begins_with("moss")  # that model is single sprigs: a cushion is made here
		_swarms.append({"mesh": Callable(self, "_moss") if moss else Callable(self, "_plant_mesh").bind(str(sp["model"])), "share": 2.4 if moss else 1.5,
			"tall": [0.09, 0.17] if moss else [0.2, 0.46], "sink": 0.015, "flat": moss, "list": []})
	if Ground.colours().has("moss"):
		_swarms.append({"mesh": Callable(self, "_crust"), "share": 2.6, "tall": [0.03, 0.05], "sink": 0.004, "flat": true, "list": []})
	if bool(opt("boot", true)):
		_todo.append(_boot)
	var n: int = int(opt("count", 124))
	for k: int in ceili(float(n) / LAY_A_FRAME):
		_todo.append(_lay.bind(mini(LAY_A_FRAME, n - k * LAY_A_FRAME)))
	for s: Dictionary in _swarms:
		_todo.append(_raise.bind(s))


## What seeds itself here (Garden's own rule), the likeliest first, without what must be researched.
func _species() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cfg: Dictionary = Economy.read_json("res://data/plants.json")
	var want: Array = opt("plants", [])
	var f: Object = world.get("field")
	var biome: String = str(f.get("biome")) if f else ""
	var weight: Dictionary = {}
	for sp: Dictionary in cfg.get("species", []):
		if not AssetLib.has_model(str(sp["model"])):
			continue
		if want.is_empty():
			var w: float = float(sp.get("weight", 1.0)) * Frontiers.planet_mult(sp, cfg.get("planets", {}), PlanetCfg.current, biome)
			if w <= 0.0 or sp.has("requires_research") or str(sp["model"]).begins_with("shrub"):
				continue
			weight[sp["id"]] = w * (2.0 if sp.has("biomes") else 1.0)
			out.append(sp)
		elif sp["id"] in want:
			weight[sp["id"]] = 1.0
			out.append(sp)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return weight[a["id"]] > weight[b["id"]])
	return out.slice(0, KINDS) as Array[Dictionary]


# --- Where --------------------------------------------------------------------------------------

## Loose clumps, thicker toward the pad's side where they are seen, never a ring.
func _lay(n: int) -> void:
	var mid: Vector3 = Ground.heart(self)
	var lead: Vector3 = (foot - mid).slide(up)
	var wide: float = float(opt("wide", 5.2)) + lead.length() * 0.5
	for i: int in n:
		for attempt: int in 5:
			var clump: int = _rng.randi() % 9
			var deg: float = 47.0 * clump - 190.0 + 23.0 * sin(clump * 2.3) + float(site) * 31.0
			if _rng.randf() < 0.45:
				deg = _rng.randf_range(-75.0, 75.0)
			var out: float = wide * (0.5 + 0.35 * absf(sin(clump * 1.7 + 0.6)))
			var p: Vector3 = mid + lead * 0.4 + Ground.way(self, deg) * out
			p += Ground.way(self, _rng.randf() * 360.0) * absf(_rng.randfn(0.0, 0.75))
			var f: Dictionary = Ground.floor_at(self, p)
			if f["water"] or absf(((f["pos"] as Vector3) - foot).dot(up)) > 1.2 or not Ground.is_free(self, f["pos"], 0.12, 0.9):
				continue
			_give(f, p.distance_to(mid + lead * 0.4) / wide)
			break


func _give(f: Dictionary, far: float) -> void:
	var sum: float = 0.0
	for s: Dictionary in _swarms:
		sum += float(s["share"])
	var r: float = _rng.randf() * sum
	for s: Dictionary in _swarms:
		r -= float(s["share"])
		if r <= 0.0:
			var kinds: Array = s["tall"]
			(s["list"] as Array).append({"pos": f["pos"], "up": f["up"], "tall": _rng.randf_range(float(kinds[0]), float(kinds[1])) * lerpf(1.15, 0.8, clampf(far, 0.0, 1.0)),
				"yaw": _rng.randf() * TAU, "from": 0.35 + 3.6 * pow(_rng.randf(), 1.25), "over": _rng.randf_range(1.1, 2.2)})
			return


## One kind of plant: its mesh, and a MultiMesh with all of it still in the ground.
func _raise(s: Dictionary) -> void:
	var list: Array = s["list"]
	var mesh: Mesh = (s["mesh"] as Callable).call() if not list.is_empty() else null
	if mesh == null:
		return
	var box: AABB = mesh.get_aabb()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.visibility_range_end = 90.0
	node.custom_aabb = AABB(Vector3(-16, -2, -16), Vector3(32, 5, 32))
	add_child(node)
	var home: Transform3D = global_transform.affine_inverse()
	for i: int in list.size():
		var d: Dictionary = list[i]
		var size: float = float(d["tall"]) / maxf(box.size.y, 0.01)
		var span: float = maxf(box.size.x, box.size.z)
		if not bool(s["flat"]):
			size = minf(size, 0.6 / maxf(span, 0.01))
		else:
			size = clampf(size, 0.18 / maxf(span, 0.01), 0.75 / maxf(span, 0.01))
		var normal: Vector3 = (home.basis * (d["up"] as Vector3)).normalized()
		var lean: Vector3 = (normal + Vector3(sin(float(d["yaw"]) * 3.0), 0, cos(float(d["yaw"]) * 5.0)) * (0.02 if bool(s["flat"]) else 0.1)).normalized()
		var b: Basis = KitMesh.look_y(Vector3.ZERO, lean).basis * Basis(Vector3.UP, float(d["yaw"]))
		var at: Vector3 = home * (d["pos"] as Vector3) - normal * (float(s["sink"]) + box.position.y * size)
		_plants.append({"mm": mm, "i": i, "xf": Transform3D(b.scaled_local(Vector3.ONE * size), at), "from": maxf(float(d["from"]), t), "over": d["over"], "flat": s["flat"]})
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), at))


## Up first, then out: a stalk comes through closed and opens.
func _grow(now: float) -> void:
	for p: Dictionary in _plants:
		var k: float = (now - float(p["from"])) / float(p["over"])
		if k <= 0.0 or (k > 1.2 and now < 50.0 and p.has("up")):
			continue
		(p["mm"] as MultiMesh).set_instance_transform(int(p["i"]), _at(p["xf"], k, bool(p["flat"])))
		if k > 1.0:
			p["up"] = true
	if _boot_plant:
		var k: float = (now - 2.1) / 2.6
		_boot_plant.visible = k > 0.0
		_boot_plant.scale = _shape(clampf(k, 0.001, 1.0), false) * 0.36


static func _at(xf: Transform3D, k: float, flat: bool) -> Transform3D:
	return Transform3D(xf.basis.scaled_local(_shape(clampf(k, 0.001, 1.0), flat)), xf.origin)


static func _shape(k: float, flat: bool) -> Vector3:
	var high: float = smoothstep(0.0, 0.75, k) * (1.0 + 0.07 * sin(clampf((k - 0.55) / 0.45, 0.0, 1.0) * PI))
	var broad: float = smoothstep(0.2, 1.0, k)
	return Vector3(high, maxf(broad, 0.001), high) if flat else Vector3(lerpf(0.18, 1.0, broad) * high, high, lerpf(0.18, 1.0, broad) * high)


# --- What ---------------------------------------------------------------------------------------

## One plant of its file's several, passing over crumbs of a plant and those made to hang off a wall.
func _plant_mesh(model: String) -> Mesh:
	var all: Array[Mesh] = PlantParts.variants(model, TRIS)
	var good: Array[Mesh] = []
	var most: float = 0.0
	for m: Mesh in all:
		most = maxf(most, m.get_aabb().size.length())
	for m: Mesh in all:
		if m.get_aabb().size.length() > most * 0.45 and m.get_aabb().position.y > -0.1:
			good.append(m)
	if good.is_empty():
		good = all
	return Garden._vivid(good[(site + model.length()) % good.size()]) if not good.is_empty() else null


## A cushion of moss: soft lumps run together, with a nap of short tips over them.
func _moss() -> Mesh:
	return KitMesh.cached("wake:moss", func() -> Resource:
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(0)
		var low := Color(0.13, 0.19, 0.07)
		var tip := Color(0.42, 0.52, 0.17)
		for k: int in 7:
			var mid := Vector3.ZERO if k == 0 else Vector3(cos(k * 1.05), 0, sin(k * 1.05)) * rng.randf_range(0.2, 0.32)
			var r: float = 0.27 if k == 0 else rng.randf_range(0.13, 0.21)
			var high: float = r * 0.75
			var at: Callable = func(i: int, j: int) -> Vector3:
				var e: float = PI * 0.5 * i / 4.0
				var a: float = TAU * (j % 10) / 10.0
				var lump: float = 1.0 + 0.09 * sin(a * 3.0 + k) * cos(e)
				return mid + Vector3(cos(a) * cos(e) * r * lump, sin(e) * high, sin(a) * cos(e) * r * lump)
			for i: int in 4:
				for j: int in 10:
					for q: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i, j + 1), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)]:
						st.set_color(low.lerp(tip, 0.75 * q.x / 4.0))
						st.add_vertex(at.call(q.x, q.y))
			for n: int in 34:
				var out: Vector3 = Vector3(rng.randfn(), absf(rng.randfn()) + 0.25, rng.randfn()).normalized()
				var root: Vector3 = mid + out * Vector3(r, high, r) * 0.97
				var side: Vector3 = out.cross(Vector3(rng.randfn(), 0.3, rng.randfn())).normalized() * 0.013
				for q: Array in [[root - side, 0.4], [root + side, 0.4], [root + out * rng.randf_range(0.03, 0.055), 1.15]]:
					st.set_color(low.lerp(tip, float(q[1])))
					st.add_vertex(q[0])
		st.generate_normals()
		var mesh: ArrayMesh = st.commit()
		mesh.surface_set_material(0, _green())
		return mesh) as Mesh


## A seedling, 1 m tall as built: a stalk with a bend, two round first leaves, and on the older kind
## a pair of true ones above them.
func _seedling(older: int) -> Mesh:
	var g: Dictionary = Ground.colours()
	var leaf: Color = Ground.colour(opt("leaf", null), Color(0.3, 0.5, 0.16))
	if older == 1 and g.has("scrub") and not opts.has("leaf"):
		leaf = Ground.colour(g["scrub"], leaf)
	return KitMesh.cached("wake:seedling:%d:%s" % [older, leaf.to_html()], _seedling_mesh.bind(older, leaf)) as Mesh


static func _seedling_mesh(older: int, leaf: Color) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var stem: Color = leaf.lerp(Color(0.5, 0.42, 0.26), 0.4).darkened(0.12)
	var high: float = 0.62 if older == 1 else 0.84
	var a: Array = KitMesh.sweep(PackedVector3Array([Vector3(0, -0.12, 0), Vector3(0.05, 0.16, 0.01), Vector3(0.045, 0.4, 0.02), Vector3(0, high, 0)]), 0.021, 6)
	_put(st, a, stem)
	if older == 1:
		_put(st, KitMesh.sweep(PackedVector3Array([Vector3(0, high, 0), Vector3(-0.02, 0.76, 0.01), Vector3(0.01, 0.9, 0)]), 0.016, 5), stem)
		for k: int in 2:
			_leaf(st, Vector3(0.01, 0.89, 0), PI * k + 1.3, 0.46, 0.13, 0.45, leaf.lightened(0.12))
	for k: int in 2:
		_leaf(st, Vector3(0, high, 0), PI * k - 0.2, 0.36, 0.17, 0.2, leaf)
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, _green())
	return mesh


static func _put(st: SurfaceTool, a: Array, c: Color) -> void:
	var v: PackedVector3Array = a[0]
	for i: int in (a[4] as PackedInt32Array):
		st.set_color(c)
		st.add_vertex(v[i])


## A leaf from `at`, long out along yaw, half across, rising then bowing over, folded on its rib.
static func _leaf(st: SurfaceTool, at: Vector3, yaw: float, long: float, half: float, rise: float, c: Color) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var rows: int = 6
	var grid: Array[PackedVector3Array] = []
	for i: int in rows + 1:
		var u: float = float(i) / rows
		var w: float = half * sin(PI * pow(u, 0.8)) * 1.05 + 0.012
		var y: float = rise * long * 2.0 * u * (1.0 - 0.62 * u)
		grid.append(PackedVector3Array([at + turn * Vector3(-w, y + w * 0.34, -long * u), at + turn * Vector3(0, y, -long * u), at + turn * Vector3(w, y + w * 0.34, -long * u)]))
	for i: int in rows:
		for k: int in 2:
			var shade: float = 0.72 + 0.4 * float(i) / rows
			for q: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i, k + 1), Vector2i(i, k + 1), Vector2i(i + 1, k), Vector2i(i + 1, k + 1)]:
				var f: Color = c * (shade * (0.86 if q.y == 1 else 1.0))
				f.a = 1.0
				st.set_color(f)
				st.add_vertex(grid[q.x][q.y])


static var _leaf_mat: StandardMaterial3D


static func _green() -> StandardMaterial3D:
	if _leaf_mat == null:
		_leaf_mat = StandardMaterial3D.new()
		_leaf_mat.vertex_color_use_as_albedo = true
		_leaf_mat.vertex_color_is_srgb = true
		_leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_leaf_mat.roughness = 0.75
		_leaf_mat.metallic_specular = 0.3
		_leaf_mat.backlight_enabled = true
		_leaf_mat.backlight = Color(0.12, 0.17, 0.04)
	return _leaf_mat


## Lichen: a few crusts together, thin on the ground.
func _crust() -> Mesh:
	var c: Color = Ground.colour(Ground.colours().get("moss"), Color(0.4, 0.46, 0.28))
	return KitMesh.cached("wake:crust:%s" % c.to_html(), func() -> Resource:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(0)
		for k: int in 7:
			var a: float = k * 2.4
			var r: float = 0.0 if k == 0 else 0.2 + 0.035 * k
			var s: float = 0.2 - 0.017 * k
			var n: int = 13
			var mid := Vector3(cos(a) * r, 0, sin(a) * r)
			for i: int in n:
				var rim: Array[Vector3] = []
				for e: int in 2:
					var b: float = TAU * float((i + e) % n) / n
					rim.append(mid + Vector3(cos(b), 0, sin(b)) * s * (1.0 + 0.2 * sin(b * 3.0 + k) + 0.11 * sin(b * 7.0 + k * 2.0)))
				var lift: Array[Vector3] = [rim[0].lerp(mid, 0.18) + Vector3.UP * 0.055, rim[1].lerp(mid, 0.18) + Vector3.UP * 0.055]
				var tint: Color = c.lerp(Color(0.72, 0.72, 0.6), 0.12 * (k % 4))
				for q: Array in [[rim[0], 0.55], [lift[0], 1.15], [rim[1], 0.55], [rim[1], 0.55], [lift[0], 1.15], [lift[1], 1.15],
						[lift[0], 1.15], [mid + Vector3.UP * 0.03, 0.8], [lift[1], 1.15]]:
					var f: Color = tint * float(q[1])
					f.a = 1.0
					st.set_color(f)
					st.add_vertex(q[0])
		st.generate_normals()
		var mesh: ArrayMesh = st.commit()
		mesh.surface_set_material(0, _green())
		return mesh) as Mesh


# --- The boot -----------------------------------------------------------------------------------

func _boot() -> void:
	var mid: Vector3 = Ground.heart(self)
	var spot: Dictionary = {}
	var lead: float = (foot - mid).slide(up).length()
	for out: float in [4.6, 5.4, 3.8, 6.2, 7.2]:
		for deg: float in [-27.0, 30.0, -44.0, 47.0, -62.0, 64.0]:
			var f: Dictionary = Ground.floor_at(self, mid + Ground.way(self, deg) * maxf(out, lead * 0.9))
			if f["water"] or absf(((f["pos"] as Vector3) - foot).dot(up)) > 1.0 or not Ground.is_free(self, f["pos"], 0.4, 1.0):
				continue
			if (f["pos"] as Vector3).distance_to(lumi.global_position) > 1.5:
				spot = f
				break
		if not spot.is_empty():
			break
	if spot.is_empty():
		return
	var root := Node3D.new()
	add_child(root)
	root.global_transform = facing(spot["pos"], pad())
	root.rotate_object_local(Vector3.UP, deg_to_rad(62.0))
	root.rotate_object_local(Vector3.BACK, deg_to_rad(4.0))
	root.scale = Vector3.ONE * float(opt("boot_size", 1.45))
	root.add_child(_boot_model())
	_boot_plant = Node3D.new()
	_boot_plant.position = Vector3(0.005, 0.385, 0.012)
	_boot_plant.visible = false
	root.add_child(_boot_plant)
	var green := MeshInstance3D.new()
	green.mesh = _seedling(1)
	_boot_plant.add_child(green)
	var small := MeshInstance3D.new()
	small.mesh = _seedling(0)
	small.transform = Transform3D(Basis(Vector3.UP, 1.1).scaled(Vector3.ONE * 0.62), Vector3(-0.1, 0, 0.08))
	_boot_plant.add_child(small)


## Toe toward -z. Slices from the welt up: a foot's outline that draws back over the instep into a shaft.
static func _boot_model() -> Node3D:
	var root := Node3D.new()
	var hide := MeshInstance3D.new()
	hide.mesh = KitMesh.cached("wake:boot:hide", func() -> Resource:
		var rings: Array[PackedVector3Array] = []
		var tints: Array[Color] = []
		# y, toe reach, heel reach, half width, and how dark
		for q: Array in [[0.03, 0.215, 0.105, 0.078, 0.6], [0.045, 0.232, 0.114, 0.086, 0.8], [0.075, 0.236, 0.116, 0.087, 1.15], [0.105, 0.222, 0.112, 0.083, 1.2], [0.13, 0.19, 0.108, 0.077, 1.0],
				[0.15, 0.15, 0.104, 0.071, 0.78], [0.175, 0.118, 0.1, 0.067, 0.95], [0.2, 0.099, 0.097, 0.066, 0.72], [0.225, 0.093, 0.096, 0.068, 1.0], [0.25, 0.088, 0.098, 0.07, 0.75], [0.29, 0.092, 0.1, 0.075, 1.0],
				[0.34, 0.096, 0.103, 0.08, 1.05], [0.4, 0.101, 0.106, 0.084, 1.1], [0.422, 0.106, 0.11, 0.089, 1.25], [0.434, 0.103, 0.107, 0.086, 1.2], [0.43, 0.093, 0.097, 0.077, 0.6], [0.36, 0.088, 0.093, 0.072, 0.3]]:
			var ring := PackedVector3Array()
			for k: int in 28:
				var a: float = TAU * k / 28.0
				var ahead: float = -cos(a)
				var reach: float = float(q[1]) if ahead < 0.0 else float(q[2])
				var narrow: float = 1.0 - 0.16 * exp(-pow((ahead - 0.1) * 3.0, 2.0)) * (1.0 - smoothstep(0.05, 0.16, float(q[0])))
				var dent: float = 0.006 * sin(a * 3.0 + float(q[0]) * 38.0) * smoothstep(0.1, 0.25, float(q[0]))
				ring.append(Vector3(sin(a) * (float(q[3]) + dent) * narrow, float(q[0]) + (0.014 * sin(a * 2.0 + 0.8) if float(q[0]) > 0.35 else 0.0), ahead * reach))
			rings.append(ring)
			var c: Color = Color(0.27, 0.175, 0.115) * float(q[4])
			c.a = 1.0
			tints.append(c)
		var mesh: ArrayMesh = Ground.loft(rings, tints)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.72
		m.metallic_specular = 0.35
		mesh.surface_set_material(0, m)
		return mesh) as Mesh
	root.add_child(hide)
	var bits := MeshInstance3D.new()
	bits.mesh = KitMesh.cached("wake:boot:bits", func() -> Resource:
		var b := KitMesh.Builder.new(341, {}, "repaired")
		# The sole: a welt all round, a heel block, stitches gone at the toe.
		for q: Array in [[0.0, 0.03, 1.02, "rubber"], [0.028, 0.012, 1.07, "wood:#8a7350"]]:
			var outline := PackedVector3Array()
			for k: int in 29:
				var a: float = TAU * k / 28.0
				var ahead: float = -cos(a)
				var narrow: float = 1.0 - 0.16 * exp(-pow((ahead - 0.1) * 3.0, 2.0))
				outline.append(Vector3(sin(a) * 0.086 * narrow, 0, ahead * (0.23 if ahead < 0.0 else 0.114)) * float(q[2]))
			var st: Array = _slab(outline, float(q[0]), float(q[1]))
			b.add(str(q[3]), st, Transform3D.IDENTITY)
		b.box("rubber", Vector3(0.15, 0.035, 0.1), KitMesh.xf(Vector3(0, 0.0, 0.066)), 0.012, 2)
		# Laces, half of them where they belong.
		for k: int in 4:
			var y: float = 0.185 + 0.052 * k
			var z: float = -[0.112, 0.099, 0.095, 0.1][k] - 0.006
			for s: float in [-1.0, 1.0]:
				b.add("dark_steel", KitMesh.bolt(0.0075, 0.006), KitMesh.xf(Vector3(s * 0.032, y, z + 0.008), Vector3(-90, 0, 0)))
			if k < 3:
				b.tube("paint:#c9b78e", PackedVector3Array([Vector3(-0.032, y, z), Vector3(0, y + 0.022, z - 0.01), Vector3(0.032, y + 0.05, z + 0.006)]), 0.005, 5)
				b.tube("paint:#c9b78e", PackedVector3Array([Vector3(0.032, y, z), Vector3(0, y + 0.026, z - 0.014), Vector3(-0.032, y + 0.05, z + 0.006)]), 0.005, 5)
		b.tube("paint:#c9b78e", PackedVector3Array([Vector3(0.032, 0.34, -0.106), Vector3(0.062, 0.3, -0.125), Vector3(0.082, 0.19, -0.115), Vector3(0.1, 0.08, -0.12), Vector3(0.125, 0.012, -0.15), Vector3(0.15, 0.008, -0.2)]), 0.005, 5)
		# The pull tab, and the soil that found its way in.
		b.tube("wood:#8a7350", PackedVector3Array([Vector3(0, 0.38, 0.11), Vector3(0, 0.455, 0.122), Vector3(0, 0.462, 0.104), Vector3(0, 0.4, 0.098)]), 0.009, 6)
		b.add("dirt", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.33, 0), Vector3(0.078, 0.35, 0), Vector3(0.07, 0.376, 0), Vector3(0.03, 0.392, 0), Vector3(0, 0.395, 0)]), 16), Transform3D(Basis.from_scale(Vector3(0.98, 1, 1.16)), Vector3(0, 0, 0.002)))
		for k: int in 6:
			b.add("dirt", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.9).scaled(Vector3.ONE * (0.03 + 0.012 * (k % 3))), Vector3(cos(k * 1.05) * 0.15, 0.0, sin(k * 1.05) * 0.2)))
		return b.commit(null, true)) as Mesh
	KitMat.apply(bits, "repaired", true)
	root.add_child(bits)
	return root


## A flat plate with this outline (closed), y0 to y0 + high, as kit arrays.
static func _slab(o: PackedVector3Array, y0: float, high: float) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i: int in o.size() - 1:
		var a: Vector3 = o[i] + Vector3.UP * y0
		var b: Vector3 = o[i + 1] + Vector3.UP * y0
		var side: Vector3 = (b - a).cross(Vector3.UP).normalized()
		if side.dot(a) < 0.0:
			side = -side
		var lift := Vector3.UP * high
		for face: Array in [[[a, b, b + lift, a + lift], side], [[a + lift, b + lift, lift + Vector3.UP * y0], Vector3.UP], [[a, b, Vector3.UP * y0], Vector3.DOWN]]:
			var pts: Array = face[0]
			var base: int = v.size()
			for p: Vector3 in pts:
				v.append(p)
				n.append(face[1])
				c.append(Color(0.2, 1.0, 0.5, 1.0))
				uv.append(Vector2(p.x, p.z))
			for k: int in range(1, pts.size() - 1):
				KitMesh._emit_tri(idx, base, base + k, base + k + 1, pts[0], pts[k], pts[k + 1], face[1])
	return [v, n, c, uv, idx]
