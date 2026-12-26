extends RefCounted
## [anvil-finish] What Anvil grows back in its finish film (finish_scene.gd): flowers and grass on the
## slag round the pool and the site's rim, creeper up the cold stacks, trees in the yard, birch
## and pine out on the plain, the wind turbines, and the counting robot's numbered pots: he is never
## seen, but the last pot in his row has no number on it. Plants are the game's own (plants/flora_kit.gd).
## Numbers: finish.json.

const POTS := preload("res://planet/planets/anvil/foundry_job_props.gd")
const VINE: Shader = preload("res://planet/planets/anvil/finish_vine.gdshader")
## Where the row of pots stands: metres down the channel to the first, step to the next, metres from
## the channel's middle.
const POT_ROW := Vector3(26.5, 1.45, -3.3)

var film: AnvilFinish
var vines: ShaderMaterial
var _leaf: ShaderMaterial
var _lamps: Array[MeshInstance3D] = []
var _lamp_full: Array[float] = []
var _pools: Array[OmniLight3D] = []
var _rotors: Array[AnvilRotor] = []
var _rotor_full: Array[float] = []
var _rotor_rest: Array[Basis] = []
var _dry: Array[Node3D] = []
var _bloom: Array[Node3D] = []


func _init(f: AnvilFinish) -> void:
	film = f


## Pot `k` of the row (site metres, on the ground).
func pot_at(k: int) -> Vector3:
	var m: float = POT_ROW.x + POT_ROW.y * k
	var run: Vector3 = (film.line_at(m + 0.5) - film.line_at(m - 0.5)).normalized()
	return film.line_at(m) + Vector3(-run.z, 0.0, run.x) * -POT_ROW.z


func steps() -> Array[Callable]:
	return [_slag_flowers, _trees, _far_woods, _vines, _turbines, _pots, _far_works]


# --- Plants of the kit -------------------------------------------------------------------------

## Plants one kind; `spots` = [[place, scale, metres from the channel at which the green reaches it]].
func _plant(kind: String, spots: Array[Array], petals: Array[Color], shadow: bool = false) -> void:
	var mesh: Mesh = FloraKit.mesh(kind)
	if mesh == null or spots.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true  # the Compatibility renderer reads custom data wrongly without them (town_lawns.gd)
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = spots.size()
	var xf: Array[Transform3D] = []
	var d := PackedFloat32Array()
	for i: int in spots.size():
		var s: float = spots[i][1]
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.15), s)), spots[i][0]))
		d.append(float(spots[i][2]))
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, Color.WHITE)
		var c: Color = petals[rng.randi() % petals.size()]
		mm.set_instance_custom_data(i, Color(c.r, c.g, c.b, rng.randf() * 0.98))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Garden_" + kind
	mi.multimesh = mm
	mi.material_override = _flora()
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.site().add_child(mi)
	film.grow_by_reach(mm, xf, d)


## Points on top of a slag heap (its own mesh, so nothing hangs over it).
static func _on_heap(mesh: ArrayMesh, xf: Transform3D, n: int, rng: RandomNumberGenerator) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var a: Array = mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var tries: int = 0
	while out.size() < n and tries < n * 12:
		tries += 1
		var i: int = rng.randi() % v.size()
		if absf(nn[i].y) < 0.55 or v[i].y < 0.05:
			continue
		out.append(xf * v[i])
	return out


## Unauthorised gardens: flowers, fern and grass on the slag itself.
func _slag_flowers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2140
	var kinds: Array[String] = ["grass_a", "grass_b", "flower_lupin", "flower_poppy", "flower_daisy", "fern", "bush_c", "flower_umbel"]
	var weight: Array[int] = [5, 4, 4, 4, 4, 3, 1, 2]
	var bag: Array[int] = []
	for k: int in weight.size():
		for q: int in weight[k]:
			bag.append(k)
	var spots: Array[Array] = []
	for k: int in kinds.size():
		spots.append([] as Array[Array])
	var share: float = 0.5 if film.low else 1.0
	var put := func(at: Vector3, big: float) -> void:
		var k: int = bag[rng.randi() % bag.size()]
		var s: float = rng.randf_range(0.55, 1.0) * big * (0.6 if kinds[k] == "bush_c" else 1.0)
		(spots[k] as Array).append([at + Vector3(0.0, -0.03, 0.0), s, film.line_dist(Vector2(at.x, at.z)) * 0.9 + rng.randf() * 9.0])
	# The nine heaps round the pool (AnvilSites._lava_forge places them so).
	var pool: Vector3 = film.pool_at()
	for k: int in 9:
		var a: float = TAU * k / 9.0
		var xf := Transform3D(Basis(Vector3.UP, a) * Basis.from_scale(Vector3(2.6, 1.2, 2.0)), Vector3(pool.x + cos(a) * 7.6, -0.2, pool.z + sin(a) * 6.2))
		for p: Vector3 in _on_heap(AnvilProps.slag_mesh(120 + k), xf, int(20 * share), rng):
			put.call(p, 0.8)
	# The channel's banks, just outside the slag.
	for k: int in int(170 * share):
		var m: float = rng.randf_range(3.0, 46.0)
		var at: Vector3 = film.line_at(m)
		var run: Vector3 = (film.line_at(m + 0.5) - film.line_at(m - 0.5)).normalized()
		var side: float = (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(2.7, 5.4)
		at += Vector3(-run.z, 0.0, run.x) * side
		if not film.keep_clear(at):
			put.call(at, 0.75)
	var petals: Array[Color] = [Color("#efe6cf"), Color("#f2c14e"), Color("#ef7f5a"), Color("#a79bc4"), Color("#d96a8a")]
	for k: int in kinds.size():
		_plant(kinds[k], spots[k], petals)


## The kit's plants, on a copy of their material, so the evening can dim them (apply).
func _flora() -> ShaderMaterial:
	if _leaf == null:
		_leaf = FloraKit.material().duplicate() as ShaderMaterial
	return _leaf


## Looked-after pots: no chipped paint.
static func _clean(mi: MeshInstance3D) -> void:
	for i: int in mi.mesh.get_surface_count():
		var m: ShaderMaterial = mi.get_active_material(i) as ShaderMaterial
		if m and m.get_shader_parameter("edge_wear") != null:
			m = m.duplicate() as ShaderMaterial
			m.set_shader_parameter("edge_wear", 0.0)
			m.set_shader_parameter("patch_wear", 0.0)
			mi.set_surface_override_material(i, m)


func _trees() -> void:
	var spots: Array[Array] = []
	var g: Dictionary = film.cfg["garden"]
	for k: int in (g["trees"] as Array).size():
		var p: Array = g["trees"][k]
		spots.append([Vector3(p[0], -0.05, p[1]), 1.0 + 0.12 * (k % 3), 6.0 + 4.0 * (k % 4)])
	var none: Array[Color] = [Color.WHITE]
	_plant("tree_birch_1", spots.filter(func(s: Array) -> bool: return int(s[0].x) % 2 == 0) as Array[Array], none, true)
	_plant("tree_blossom_1", spots.filter(func(s: Array) -> bool: return int(s[0].x) % 2 != 0) as Array[Array], [Color(1.0, 0.6, 0.64), Color(1.0, 0.74, 0.72)], true)


## Birch and pine in loose groves out on the plain, clear of the view over the works.
func _far_woods() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 903
	var near: Array[Array] = []
	var birch: Array[Array] = []
	var pine: Array[Array] = []
	var bush: Array[Array] = []
	var groves: int = 24 if film.low else 40
	for g: int in groves:
		var a: float = rng.randf_range(62.0, 430.0)
		var s: float = rng.randf_range(-0.72, 0.72) * a
		var mid: Vector3 = film.ahead(a, s, -0.24)
		if Vector2(mid.x, mid.z).length() < 58.0 or (absf(s) < 22.0 and a < 130.0):
			continue
		for k: int in rng.randi_range(4, 8):
			var at: Vector3 = mid + Vector3(rng.randfn(0.0, 7.0), 0.0, rng.randfn(0.0, 7.0))
			if Vector2(at.x, at.z).length() < 52.0:
				continue
			var row: Array = [at, rng.randf_range(0.8, 1.25), rng.randf_range(25.0, 100.0)]
			if a < 120.0:
				near.append(row)
			elif rng.randf() < 0.65:
				birch.append(row)
			else:
				pine.append(row)
			bush.append([at + Vector3(rng.randf_range(-4, 4), 0.0, rng.randf_range(-4, 4)), rng.randf_range(0.9, 1.7), rng.randf_range(20.0, 90.0)])
	var none: Array[Color] = [Color("#efe6cf")]
	_plant("tree_birch_1", near, none, true)
	_plant("tree_birch_2_lod", birch, none)
	_plant("tree_pine_2_lod", pine, none)
	_plant("bush_b", bush, [Color("#9c5044")])


# --- Creeper -----------------------------------------------------------------------------------

## Five leaves of one spray, flat against the wall (+Z out); vertex red = how near the leaf's tip.
static func _spray_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 5:
		var a: float = -0.5 * PI + TAU * k / 5.0 + 0.3
		var out := Vector3(cos(a), sin(a), 0.0)
		var side := Vector3(-out.y, out.x, 0.0)
		var foot: Vector3 = out * 0.06
		var tip: Vector3 = out * 0.5 + Vector3(0.0, -0.08, 0.16)
		var mid: Vector3 = out * 0.27 + Vector3(0.0, 0.0, 0.13)
		for v: Array in [[foot, 0.0], [mid + side * 0.15, 0.6], [mid, 0.45], [foot, 0.0], [mid, 0.45], [mid - side * 0.15, 0.6],
				[mid, 0.45], [mid + side * 0.15, 0.6], [tip, 1.0], [mid, 0.45], [tip, 1.0], [mid - side * 0.15, 0.6]]:
			st.set_color(Color(v[1], 0.0, 0.0))
			st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()


## Strands that wander up the furnace, its chimney and the nearest stacks.
func _vines() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var xf: Array[Transform3D] = []
	var data: Array[Color] = []
	# Foot, top (m), wall radius at a height, strands, leaf size.
	var walls: Array[Array] = []
	walls.append([AnvilFinish.FURNACE + Vector3(0.0, 0.0, 0.0), 14.2, func(y: float) -> float: return 7.6 if y < 5.0 else lerpf(7.6, 5.2, clampf((y - 5.0) / 8.0, 0.0, 1.0)), 15, 0.62])
	walls.append([AnvilFinish.FURNACE + Vector3(0.0, 16.6, 0.0), 19.0, func(y: float) -> float: return lerpf(1.68, 1.55, y / 19.0), 6, 0.5])
	for k: int in int((film.cfg["stacks"] as Dictionary)["near"]):
		var s: Array = film.air.stacks[k]
		var h: float = float(s[1]) - 4.3
		var r: float = float(s[2])
		walls.append([(s[0] as Vector3) + Vector3(0.0, 3.6, 0.0), h * 0.9, func(y: float) -> float: return lerpf(r, r * 0.8, y / h) + 0.12, 14, 1.25])
	var greens: Array[Color] = [Color(0.16, 0.3, 0.07), Color(0.22, 0.38, 0.09), Color(0.12, 0.25, 0.07), Color(0.42, 0.13, 0.06)]
	for w: Array in walls:
		var n: int = maxi(int(int(w[3]) * (0.6 if film.low else 1.0)), 3)
		var size: float = w[4]
		for q: int in n:
			var a: float = TAU * (q + rng.randf() * 0.7) / n
			var top: float = float(w[1]) * rng.randf_range(0.45, 1.0)
			var y: float = 0.1
			var bend: float = rng.randf_range(-0.2, 0.2)
			var hue: int = 3 if rng.randf() < 0.14 else rng.randi() % 3
			while y < top:
				var rr: float = (w[2] as Callable).call(y)
				bend = clampf(bend + rng.randf_range(-0.12, 0.12), -0.35, 0.35)
				a += bend * size / rr
				# A broad foot, a thin tip.
				var spread: float = lerpf(1.5, 0.35, y / top) * size
				for z: int in (2 if y < top * 0.6 else 1):
					var a2: float = a + rng.randf_range(-spread, spread) / rr
					var out := Vector3(cos(a2), 0.0, sin(a2))
					var at: Vector3 = (w[0] as Vector3) + out * (rr + 0.05) + Vector3(0.0, y + rng.randf_range(-0.3, 0.3) * size, 0.0)
					var face := Basis(Vector3.UP.cross(out).normalized(), Vector3.UP, out)
					xf.append(Transform3D((face * Basis(Vector3.BACK, rng.randf_range(-0.6, 0.6))).scaled_local(Vector3.ONE * size * rng.randf_range(0.8, 1.35)), at))
					var c: Color = greens[hue].lerp(greens[rng.randi() % 3], 0.35)
					data.append(Color(c.r, c.g, c.b, y / float(w[1])))
				y += 0.42 * size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true  # the Compatibility renderer reads custom data wrongly without them (town_lawns.gd)
	mm.use_custom_data = true
	mm.mesh = _spray_mesh()
	mm.instance_count = xf.size()
	for i: int in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, data[i])
	vines = ShaderMaterial.new()
	vines.shader = VINE
	var mi := MultiMeshInstance3D.new()
	mi.name = "Vines"
	mi.multimesh = mm
	mi.material_override = vines
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.site().add_child(mi)


# --- Works that work for Anvil now ---------------------------------------------------------------

func _turbines() -> void:
	var c: Dictionary = film.cfg["turbines"]
	var k: int = 20
	for s: Array in c["list"]:
		AnvilSites.turbine(film.site(), 5, film.ahead(float(s[0]), float(s[1]), -0.3), float(s[2]), k)
		k += 1
	for n: Node in film.site().find_children("TurbineRotor*", "", true, false):
		var r: AnvilRotor = n as AnvilRotor
		if r == null:
			continue
		_rotors.append(r)
		_rotor_full.append(r.speed)
		_rotor_rest.append(r.basis)
		r.set_process(false)  # the film turns them


## The land between the bases, as the player knows it: pipes, rails and cottages out on the plain.
func _far_works() -> void:
	var rows: Array[Array] = [["cottage_row", 118.0, 78.0, 40.0], ["cottage_row", 150.0, 96.0, 10.0], ["cottage_row", 138.0, -106.0, -30.0], ["pipeline", 100.0, -52.0, 62.0], ["pipeline", 111.0, -74.0, 62.0],
		["pump_shed", 122.0, 34.0, 120.0], ["signal_box", 175.0, -58.0, 15.0]]
	for i: int in rows.size():
		var r: Array = rows[i]
		var n: Node3D = AnvilOutskirts.build(film.site(), str(r[0]), i, 1.0, {"far": film.low, "lights": false, "shadows": false})
		if n:
			n.position = film.ahead(float(r[1]), float(r[2]), -0.25)
			n.rotation_degrees.y = float(r[3])
			if str(r[0]) == "cottage_row" and not film.low:  # somebody is home: lamps in the upper windows (three houses, 7 m each; on Low they are plain blocks without windows)
				for h: int in 3:
					for side: float in [-1.75, 1.75]:
						if (h * 2 + int(side > 0.0) + i) % 3 != 0:
							_lamp(n.transform * Vector3((h - 1) * 7.0 + side, 4.4, 4.1), 7.0, 1.0)
							_lamp(n.transform * Vector3((h - 1) * 7.0 + side, 4.4, -4.1), 7.0, 1.0)
	for post: Vector3 in [Vector3(-12.0, 5.4, 2.0), Vector3(4.0, 5.4, -6.0)]:  # the yard's two lamp posts (AnvilSites)
		_lamp(post, 13.0, 1.0)
		var o := OmniLight3D.new()
		o.name = "YardLamp"
		o.light_color = Color(1.0, 0.66, 0.34)
		o.omni_range = 17.0
		o.position = post
		film.site().add_child(o)
		_pools.append(o)


## A warm light that comes on as the evening falls.
func _lamp(at: Vector3, size: float, full: float) -> void:
	var h: MeshInstance3D = film._halo("Lamp%d" % _lamps.size(), size)
	h.position = at
	(h.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.5, 0.18, 0.0)
	_lamps.append(h)
	_lamp_full.append(full)


## The counting robot's row: 212, 213, 214 ... and a last one he did not number.
func _pots() -> void:
	var g: Dictionary = film.cfg["garden"]
	var count: int = int(g["pots"])
	for k: int in count + 1:
		var at: Vector3 = pot_at(k)
		var root := Node3D.new()
		root.name = "Pot%d" % k
		root.position = at + Vector3(0.0, -0.02, 0.0)
		var eye: Vector3 = AnvilFinish.SHOTS[AnvilFinish.shot_named("garden")][3]
		root.rotation.y = atan2(eye.x - at.x, eye.z - at.z) + 0.12 * sin(k * 2.1)
		film.site().add_child(root)
		var i: int = k + 1 if k < count else 6  # the last one is the biggest
		var dry: Node3D = POTS.spot("pots", i, false)
		var bloom: Node3D = POTS.spot("pots", i, true)
		for m: Node in bloom.find_children("*", "MeshInstance3D", true, false):
			_clean(m as MeshInstance3D)
		root.add_child(dry)
		root.add_child(bloom)
		_dry.append(dry)
		_bloom.append(bloom)
		# A clean enamel plate over the pot's own small one, with his number on it.
		var s: float = 0.95 + 0.12 * sin(i * 2.3)
		var plate := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.36, 0.22, 0.035)
		plate.mesh = bm
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color("#efe6cf")
		pm.roughness = 0.35
		plate.material_override = pm
		plate.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-14.0)), Vector3(0.0, 0.345 * s, 0.4 * s + (0.07 if k < count else 0.105)))
		root.add_child(plate)
		if k == count:
			continue
		var tag := Label3D.new()
		tag.name = "Number"
		tag.text = str(int(g["pots_first"]) + k)
		tag.font_size = 96
		tag.pixel_size = 0.0016
		tag.outline_size = 0
		tag.modulate = Color(0.1, 0.085, 0.08)
		tag.shaded = true
		tag.double_sided = false
		tag.position = Vector3(0.0, 0.0, 0.0185)
		tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		plate.add_child(tag)


func apply(t: float) -> void:
	var g: Dictionary = film.cfg["garden"]
	var dusk: Array = (film.cfg["sky"] as Dictionary)["evening"]
	for k: int in _lamps.size():  # one after another, unhurried
		var on: float = lerpf(float(dusk[0]) + 1.6, float(dusk[1]) - 0.8, float((k * 5) % _lamps.size()) / _lamps.size())
		AnvilFinish._halo_set(_lamps[k], _lamp_full[k] * smoothstep(on, on + 0.9, t))
	for o: OmniLight3D in _pools:
		o.light_energy = 2.6 * smoothstep(float(dusk[0]) + 2.0, float(dusk[1]), t)
		o.visible = o.light_energy > 0.01
	if _leaf:
		_leaf.set_shader_parameter("lush", lerpf(0.85, 0.5, smoothstep(float(dusk[0]), float(dusk[1]), t)))
	if vines:
		vines.set_shader_parameter("clock", t)
		vines.set_shader_parameter("climb", smoothstep(float(g["vines"][0]), float(g["vines"][1]), t))
	# The dry stalks are swapped for the watered plants under a cut, before the row is seen close.
	var wet: bool = t >= film.shot_start(AnvilFinish.shot_named("ingot"))
	for k: int in _dry.size():
		_dry[k].visible = not wet
		_bloom[k].visible = wet
	# The angle each rotor has turned since the wind came (its speed eases in over the "wind" seconds).
	var w: Array = (film.cfg["turbines"] as Dictionary)["wind"]
	var span: float = float(w[1]) - float(w[0])
	var u: float = clampf((t - float(w[0])) / span, 0.0, 1.0)
	var turned: float = span * u * u * 0.5 + maxf(t - float(w[1]), 0.0)
	for k: int in _rotors.size():
		_rotors[k].basis = _rotor_rest[k] * Basis(Vector3.FORWARD, turned * _rotor_full[k])
