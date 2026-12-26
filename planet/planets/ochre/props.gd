class_name OchreProps
extends RefCounted
## [planet-ochre] Procedural meshes for Ochre: field junk (ore tailings, broken drill bits, mining
## crates, bucket teeth, ore sacks), desert plants (date palms, agaves, barrel cacti, aloes), sails,
## and the bucket-wheel excavators. Vertex-coloured, low-poly, built once and cached.

static var _cache: Dictionary = {}


## Collects primitive pieces per material into one mesh each (one draw call per material).
class Batch:
	var sts: Dictionary = {}
	## Modelled pieces that go under the same parent: each is called with it by flush().
	var mounts: Array[Callable] = []

	func st_for(mat: Material) -> SurfaceTool:
		var key: int = mat.get_instance_id()
		if not sts.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(-1)
			sts[key] = [st, mat]
		return sts[key][0]

	func add(mesh: Mesh, xf: Transform3D, mat: Material, col: Color = Color.WHITE) -> void:
		OchreProps.put(st_for(mat), mesh, xf, col)

	func box(pos: Vector3, size: Vector3, mat: Material, basis: Basis = Basis(), col: Color = Color.WHITE) -> void:
		add(OchreProps.kbox(size), Transform3D(basis.orthonormalized(), pos), mat, col)

	func beam(a: Vector3, b: Vector3, thick: float, mat: Material, col: Color = Color.WHITE) -> void:
		var bx: Transform3D = OchreProps.beam_xf(a, b, 1.0)
		add(OchreProps.kbox(Vector3(thick, a.distance_to(b), thick)), Transform3D(bx.basis.orthonormalized(), bx.origin), mat, col)

	func flush(parent: Node3D, shadows: bool = true, vis_end: float = 0.0) -> Array[MeshInstance3D]:
		var out: Array[MeshInstance3D] = []
		for key: int in sts:
			var st: SurfaceTool = sts[key][0]
			st.generate_normals()
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = sts[key][1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if vis_end > 0.0:
				mi.visibility_range_end = vis_end
			parent.add_child(mi)
			out.append(mi)
		sts.clear()
		for mount: Callable in mounts:
			mount.call(parent)
		mounts.clear()
		return out


## A bevelled box of this size (art/kit KitMesh.bevel_box, auto bevel), as a cached ArrayMesh
## so the Batch / SurfaceTool paths get kit edges instead of raw BoxMesh corners.
static func kbox(size: Vector3) -> ArrayMesh:
	var key: String = "kbox:%.3f,%.3f,%.3f" % [size.x, size.y, size.z]
	if not _cache.has(key):
		_cache[key] = _prim_mesh(KitMesh.bevel_box(size, KitMesh.auto_bevel(size)), Vector3.ZERO)
	return _cache[key]


## A bevelled cylinder / tapered drum (axis +Y, centred like ProcMesh.cyl), cached ArrayMesh.
static func kcyl(r_top: float, r_bot: float, height: float, segs: int = 12) -> ArrayMesh:
	var key: String = "kcyl:%.3f,%.3f,%.3f,%d" % [r_top, r_bot, height, segs]
	if not _cache.has(key):
		var prim: Array
		if absf(r_top - r_bot) < 0.001:
			prim = KitMesh.bevel_cylinder(r_top, height, minf(r_top, height) * 0.08, segs)
		else:
			var bv: float = minf(minf(r_top, r_bot) * 0.15, height * 0.08)
			prim = KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(r_bot - bv, 0, 0), Vector3(r_bot, bv, 1), Vector3(r_top, height - bv, 1), Vector3(r_top - bv, height, 1), Vector3(0, height, 0)]), segs)
		_cache[key] = _prim_mesh(prim, Vector3(0, -height * 0.5, 0))
	return _cache[key]


static func _prim_mesh(prim: Array, offset: Vector3) -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	var v: PackedVector3Array = (prim[KitMesh.ARR_V] as PackedVector3Array).duplicate()
	for i: int in v.size():
		v[i] += offset
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = prim[KitMesh.ARR_N]
	arr[Mesh.ARRAY_INDEX] = prim[KitMesh.ARR_I]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func unit_box() -> BoxMesh:
	if not _cache.has("box"):
		var b := BoxMesh.new()
		b.size = Vector3.ONE
		_cache["box"] = b
	return _cache["box"]


static func beam_xf(a: Vector3, b: Vector3, thick: float) -> Transform3D:
	var d: Vector3 = b - a
	var l: float = d.length()
	var y: Vector3 = d / maxf(l, 0.0001)
	var x: Vector3 = y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Transform3D(Basis(x * thick, y * l, z * thick), (a + b) * 0.5)


## Appends a primitive mesh (flat-shaded: normals are regenerated) with one vertex colour.
static func put(st: SurfaceTool, mesh: Mesh, xf: Transform3D, col: Color) -> void:
	for s: int in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			for i: int in v.size():
				idx.append(i)
		for i: int in idx:
			st.set_color(col)
			st.add_vertex(xf * v[i])


static func _mat_vc(tex_id: String, rough: float, metal: float = 0.0, tex_scale: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metal
	if tex_id != "":
		m.albedo_texture = AssetLib.tex(tex_id, "diff")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * tex_scale
		var n: Texture2D = AssetLib.tex(tex_id, "nor_gl")
		if n:
			m.normal_enabled = true
			m.normal_texture = n
	return m


static func _commit(st: SurfaceTool, mat: Material) -> ArrayMesh:
	st.generate_normals()
	st.index()
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, mat)
	return m


static func _new_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _xf(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	return ProcMesh.xf(pos, rot_deg, scl)


# --- Field junk --------------------------------------------------------------------------------

## id -> mesh (each with its surface material, ready for MultiMesh).
static func junk_meshes() -> Dictionary:
	if _cache.has("junk"):
		return _cache["junk"]
	var out: Dictionary = {}
	out["ochre_tailings"] = _tailings(11)
	out["ochre_tailings_b"] = _tailings(29)
	out["ochre_drill_bit"] = _drill_bit()
	out["ochre_drill_rod"] = _drill_rod()
	out["ochre_crate"] = _crate(false)
	out["ochre_crate_open"] = _crate(true)
	out["ochre_bucket_tooth"] = _tooth()
	out["ochre_ore_sack"] = _sack()
	_cache["junk"] = out
	return out


## A lumpy clump of ore and tailings rubble.
static func _tailings(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var chips := RandomNumberGenerator.new()  # its own dice: the clump keeps its size and lie
	chips.seed = seed_v + 1
	var st := _new_st()
	# Keep the whole clump under the field's 320-triangle lite budget.
	# Strip the sphere UV seam before deforming it. Random offsets on the
	# duplicated seam and pole vertices used to open cracks at large scales.
	var sph := SphereMesh.new()
	sph.radial_segments = 7
	sph.rings = 3
	sph.radius = 1.0
	sph.height = 2.0
	var arr := sph.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var raw: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var idx := PackedInt32Array()
	for i: int in v.size():
		v[i] = v[i].snapped(Vector3.ONE * 0.0001)
	# The UV sphere contains collapsed triangles at both poles.
	for i: int in range(0, raw.size(), 3):
		var a := raw[i]
		var b := raw[i + 1]
		var c := raw[i + 2]
		if v[a] != v[b] and v[b] != v[c] and v[c] != v[a]:
			idx.append_array(PackedInt32Array([a, b, c]))
	var cols: Array[Color] = [Color(0.76, 0.55, 0.39), Color(0.49, 0.45, 0.43), Color(0.6, 0.36, 0.25), Color(0.82, 0.64, 0.48)]
	for k: int in 7:
		var r := rng.randf_range(0.09, 0.17) if k > 0 else 0.245
		var angle := k * TAU / 6.0 + rng.randf_range(-0.2, 0.2)
		var center := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.18, 0.29) if k > 0 else Vector3.ZERO
		var col := cols[(k + seed_v) % cols.size()]
		st.set_smooth_group(-1)
		var faces: PackedVector3Array = _split_faces(chips, 8)
		for i: int in idx:
			var d := _split(v[i], faces)
			var fracture := sin(d.x * 4.1 + k) * cos(d.z * 3.3 + seed_v)
			var q := d * (1.0 + fracture * 0.19)
			q.y = clampf(q.y * 0.81 + 0.34, -0.17, 0.93 + 0.14 * d.x)
			var dust := smoothstep(0.05, 0.88, q.y)
			st.set_color(col.darkened((1.0 - dust) * 0.52 + 0.12 * fracture))
			st.add_vertex(center + q * r)
	return _commit(st, _cached_mat("rock", func() -> Material: return _mat_vc("red_laterite_soil_stones", 0.95, 0.0, 1.6)))


static func _cached_mat(key: String, make: Callable) -> Material:
	var k: String = "mat_" + key
	if not _cache.has(k):
		_cache[k] = make.call()
	return _cache[k]


static func _rust() -> Material:
	return _cached_mat("rust", func() -> Material: return _mat_vc("rusty_metal_02", 0.7, 0.6, 2.5))


## A broken tricone rock bit: threaded shank, a snapped stub of drill pipe and three toothed cones.
static func _drill_bit() -> ArrayMesh:
	var st := _new_st()
	var steel := Color(0.62, 0.58, 0.54)
	var rust := Color(0.66, 0.4, 0.24)
	put(st, kcyl(0.17, 0.2, 0.22, 10), _xf(Vector3(0, 0.33, 0)), steel)
	put(st, kcyl(0.11, 0.13, 0.2, 10), _xf(Vector3(0, 0.54, 0)), rust)
	put(st, kcyl(0.08, 0.09, 0.28, 8), _xf(Vector3(0.0, 0.76, 0.0), Vector3(6, 0, 4)), rust.darkened(0.15))
	for k: int in 3:
		var a: float = TAU * k / 3.0
		var dir := Vector3(cos(a), 0, sin(a))
		var xf := Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, deg_to_rad(-125.0)), dir * 0.11 + Vector3(0, 0.2, 0))
		put(st, kcyl(0.02, 0.12, 0.17, 9), xf, Color(0.42, 0.4, 0.38))
		for r: int in 2:
			put(st, kcyl(0.13 - r * 0.04, 0.13 - r * 0.04, 0.025, 9), xf * _xf(Vector3(0, -0.04 + r * 0.06, 0)), Color(0.55, 0.52, 0.48))
	return _commit(st, _rust())


## A snapped length of drill rod with a tool joint.
static func _drill_rod() -> ArrayMesh:
	var st := _new_st()
	put(st, kcyl(0.075, 0.075, 1.6, 10), _xf(Vector3(0, 0.8, 0)), Color(0.6, 0.42, 0.28))
	put(st, kcyl(0.1, 0.1, 0.28, 10), _xf(Vector3(0, 0.14, 0)), Color(0.62, 0.6, 0.56))
	put(st, kcyl(0.05, 0.075, 0.12, 6), _xf(Vector3(0, 1.66, 0), Vector3(8, 0, 0)), Color(0.5, 0.36, 0.26))
	return _commit(st, _rust())


## Ledger transport case. Shared thin panels leave an actual recess when the
## lid swings up. The accent strips sit on the walls, never across the cavity.
static func _crate(open: bool) -> ArrayMesh:
	var st := _new_st()
	st.set_smooth_group(-1)
	var panel := Color(0.5, 0.57, 0.62)
	var iron := Color(0.22, 0.26, 0.29)
	var amber := Color(1.0, 0.61, 0.16)
	var sheet := func(pos: Vector3, size: Vector3, tint: Color, frame: Transform3D = Transform3D.IDENTITY) -> void:
		put(st, unit_box(), frame * _xf(pos, Vector3.ZERO, size), tint)
	sheet.call(Vector3(0, 0.04, 0), Vector3(1, 0.08, 0.66), iron)
	for side: float in [-1.0, 1.0]:
		sheet.call(Vector3(0, 0.345, side * 0.305), Vector3(0.91, 0.53, 0.05), panel)
		sheet.call(Vector3(side * 0.475, 0.345, 0), Vector3(0.05, 0.53, 0.66), panel)
		sheet.call(Vector3(0, 0.41, side * 0.331), Vector3(0.91, 0.072, 0.006), amber)
		sheet.call(Vector3(side * 0.501, 0.41, 0), Vector3(0.006, 0.072, 0.62), amber)
		for edge: float in [-1.0, 1.0]:
			sheet.call(Vector3(side * 0.47, 0.31, edge * 0.30), Vector3(0.085, 0.62, 0.086), iron)
		sheet.call(Vector3(side * 0.506, 0.46, 0), Vector3(0.026, 0.14, 0.28), iron)
		sheet.call(Vector3(side * 0.524, 0.47, 0), Vector3(0.03, 0.034, 0.22), panel)
		sheet.call(Vector3(side * 0.31, 0.61, -0.334), Vector3(0.14, 0.075, 0.07), iron)
		sheet.call(Vector3(side * 0.32, 0.558, 0.35), Vector3(0.075, 0.135, 0.037), iron)
	var lid := _xf(Vector3(0, 0.61, -0.33), Vector3(-107 if open else 0, 0, 0))
	sheet.call(Vector3(0, 0.024, 0.33), Vector3(1.025, 0.05, 0.69), panel, lid)
	for side: float in [-1.0, 1.0]:
		sheet.call(Vector3(side * 0.32, 0.025, 0.33), Vector3(0.08, 0.078, 0.68), iron, lid)
	sheet.call(Vector3(-0.13, 0.26, 0.333), Vector3(0.21, 0.09, 0.009), Color(0.97, 0.95, 0.8))
	return _commit(st, _cached_mat("crate", func() -> Material: return _mat_vc("rusty_metal_02", 0.76, 0.23, 0.68)))


## A worn excavator bucket tooth.
static func _tooth() -> ArrayMesh:
	var st := _new_st()
	var c := CylinderMesh.new()
	c.top_radius = 0.03
	c.bottom_radius = 0.16
	c.height = 0.62
	c.radial_segments = 4
	c.rings = 1
	put(st, c, _xf(Vector3(0, 0.31, 0), Vector3(0, 45, 0), Vector3(1.0, 1.0, 0.55)), Color(0.55, 0.38, 0.26))
	put(st, kbox(Vector3(0.26, 0.1, 0.16)), _xf(Vector3(0, 0.05, 0), Vector3.ZERO), Color(0.45, 0.42, 0.4))
	return _commit(st, _rust())


## Sagging sample bag. The cloth gathers into a tied collar, then folds
## back inwards. The stripe follows the pleats instead of floating in front.
static func _sack() -> ArrayMesh:
	const SIDES := 12
	var st := _new_st()
	var profile := PackedVector2Array([
		Vector2(0.21, 0), Vector2(0.29, 0.05), Vector2(0.31, 0.178),
		Vector2(0.3, 0.19), Vector2(0.28, 0.24), Vector2(0.267, 0.25),
		Vector2(0.152, 0.383), Vector2(0.062, 0.415), Vector2(0.058, 0.45),
		Vector2(0.114, 0.531), Vector2(0.066, 0.525), Vector2(0.02, 0.46)])
	var rings := PackedVector3Array()
	var tints := PackedColorArray()
	for j: int in profile.size():
		var h := profile[j].y
		for i: int in SIDES:
			var a := TAU * i / SIDES
			var crease := cos(5.0 * a + h * 2.5)
			var r := profile[j].x * (1.0 + crease * (0.055 + h * 0.45))
			var y := h + (0.015 * sin(a * 3.0) - 0.022 * cos(a)) * h
			rings.append(Vector3(r * cos(a) + h * h * 0.39, y, r * sin(a) * 0.76))
			var cloth := Color(0.95, 0.82, 0.62)
			if j in [3, 4]:
				cloth = Color(0.68, 0.26, 0.08)
			elif j in [7, 8, 11]:
				cloth = Color(0.17, 0.13, 0.095)
			tints.append(cloth.darkened(0.21 - 0.2 * crease + maxf(0.0, 0.16 - h) * 2.4))
	for j: int in profile.size() - 1:
		for i: int in SIDES:
			var a := j * SIDES + i
			var b := j * SIDES + (i + 1) % SIDES
			for k: int in [a, b, a + SIDES, b, b + SIDES, a + SIDES]:
				st.set_color(tints[k])
				st.add_vertex(rings[k])
	for end: int in [0, rings.size() - SIDES]:
		st.set_smooth_group(-1)
		st.set_color(Color(0.15, 0.1, 0.07))
		for i: int in range(1, SIDES - 1):
			for k: int in ([0, i + 1, i] if end == 0 else [0, i, i + 1]):
				st.add_vertex(rings[end + k])
	return _commit(st, _cached_mat("canvas", func() -> Material: return _mat_vc("dirty_concrete", 0.95, 0.0, 1.82)))


# --- Rocks --------------------------------------------------------------------------------------------

## A weathered boulder: a squashed, faceted, noise-pushed sphere (about 1 m; scale per instance).
## Instance colour tints it to the local strata.
static func boulder(seed_v: int) -> ArrayMesh:
	var key: String = "boulder_%d" % seed_v
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.frequency = 1.4
	var st := _new_st()
	st.set_smooth_group(-1)
	var sph := SphereMesh.new()
	sph.radial_segments = 10
	sph.rings = 6
	var arr: Array = sph.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var sq := Vector3(rng.randf_range(0.8, 1.3), rng.randf_range(0.45, 0.8), rng.randf_range(0.7, 1.1))
	var cuts: PackedVector3Array = _split_faces(rng, 9)
	for i: int in idx:
		var d: Vector3 = v[i].normalized()
		var h: float = 1.0 + nz.get_noise_3d(d.x, d.y, d.z) * 0.35
		var p: Vector3 = _split(d * h, cuts) * sq
		p.y = maxf(p.y, -0.15)
		var c := Color(1, 1, 1).darkened(clampf(-d.y, 0.0, 1.0) * 0.35)
		st.set_color(c)
		st.add_vertex(p + Vector3(0, 0.12, 0))
	var m: ArrayMesh = _commit(st, _cached_mat("boulder", func() -> Material:
		var bm: StandardMaterial3D = _mat_vc("quarry_wall", 0.92, 0.0, 0.35)
		return bm))
	_cache[key] = m
	return m


## Rock breaks along flat faces: `n` of them round a unit stone, each as its normal times how far
## out it lies.
static func _split_faces(rng: RandomNumberGenerator, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in n:
		var a: float = TAU * (i + rng.randf_range(-0.35, 0.35)) / n * 2.0
		var y: float = rng.randf_range(-0.15, 0.95)
		out.append(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)) * rng.randf_range(0.6, 0.86))
	return out


## `p` brought back to every split face it sticks out of.
static func _split(p: Vector3, faces: PackedVector3Array) -> Vector3:
	for f: Vector3 in faces:
		var n: Vector3 = f.normalized()
		p -= n * maxf(p.dot(n) - f.length(), 0.0)
	return p


## A heap of broken rock about 0.9 m across at scale 1 (OchreSites scales it 4 to 9 times): slabs and
## blocks of different sizes, the big ones low, half sunk in their own gravel.
static func rubble() -> ArrayMesh:
	if _cache.has("rubble"):
		return _cache["rubble"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var st := _new_st()
	st.set_smooth_group(-1)
	var sph := SphereMesh.new()
	sph.radial_segments = 8
	sph.rings = 4
	var arr: Array = sph.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var cols: Array[Color] = [Color(0.8, 0.56, 0.38), Color(0.66, 0.43, 0.31), Color(0.86, 0.68, 0.5), Color(0.58, 0.42, 0.35)]
	for k: int in 11:
		var big: float = lerpf(0.26, 0.08, sqrt(k / 10.0))
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35)))
		var size := Vector3(rng.randf_range(0.9, 1.4), rng.randf_range(0.55, 0.95), rng.randf_range(0.7, 1.0)) * big
		# Never wider than the clump of tailings it stands in for (0.46 m).
		var at := Vector3.ZERO if k == 0 else Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * rng.randf_range(0.14, 0.46 - size.x)
		var faces: PackedVector3Array = _split_faces(rng, 8)
		for i: int in range(0, idx.size(), 3):
			var tri: Array[Vector3] = []
			for q: int in 3:
				tri.append(turn * (_split(v[idx[i + q]].normalized(), faces) * size) + at + Vector3(0, size.y * 0.35, 0))
			if (tri[1] - tri[0]).cross(tri[2] - tri[0]).length() < 0.000001 or maxf(tri[0].y, maxf(tri[1].y, tri[2].y)) < 0.0:
				continue  # a pole's empty triangle, or all under the sand
			for p: Vector3 in tri:
				st.set_color(cols[k % 4].darkened(0.38 * (1.0 - smoothstep(0.0, size.y * 0.9, p.y))))
				st.add_vertex(p)
	var m: ArrayMesh = _commit(st, boulder(1).surface_get_material(0))
	_cache["rubble"] = m
	return m


## A block of cut stone, 1 x 1 x 1 standing on the ground: worn edges, each corner its own chip.
static func cut_stone(kind: int) -> ArrayMesh:
	var key: String = "cut_stone_%d" % kind
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + kind
	var st := _new_st()
	st.set_smooth_group(-1)
	# Each corner has a point on each of its three faces; the edges and corners between are the wear.
	var pt := func(c: Vector3i, axis: int, wear: PackedFloat32Array) -> Vector3:
		var w: float = wear[c.x + c.y * 2 + c.z * 4]
		var q := Vector3(c) - Vector3(0.5, 0.0, 0.5)
		for a: int in 3:
			if a != axis:
				q[a] += w * (1.0 if c[a] == 0 else -1.0)
		return q
	var wear := PackedFloat32Array()
	for i: int in 8:
		wear.append(rng.randf_range(0.03, 0.055) if rng.randf() < 0.7 else rng.randf_range(0.08, 0.13))
	var face := func(ps: Array, shade: float) -> void:
		var mid := Vector3(0, 0.5, 0)
		for i: int in range(1, ps.size() - 1):
			var tri: Array = [ps[0], ps[i], ps[i + 1]]
			var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0])
			if n.dot((tri[0] + tri[1] + tri[2]) / 3.0 - mid) > 0.0:  # clockwise is the front in Godot
				tri = [ps[0], ps[i + 1], ps[i]]
			for p: Vector3 in tri:
				st.set_color(Color.WHITE.darkened(shade + 0.18 * (1.0 - p.y)))
				st.add_vertex(p)
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var w2: int = (axis + 2) % 3
		for side: int in 2:
			var ring: Array = []
			for uv: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var c := Vector3i.ZERO
				c[axis] = side
				c[u] = uv.x
				c[w2] = uv.y
				ring.append(pt.call(c, axis, wear))
			face.call(ring, 0.0)
			# The edge along `axis` between faces u and w2, at this side of u.
			for other: int in 2:
				var lo := Vector3i.ZERO
				lo[u] = side
				lo[w2] = other
				var hi: Vector3i = lo
				hi[axis] = 1
				face.call([pt.call(lo, u, wear), pt.call(hi, u, wear), pt.call(hi, w2, wear), pt.call(lo, w2, wear)], 0.0)
	for i: int in 8:
		var c := Vector3i(i & 1, (i >> 1) & 1, (i >> 2) & 1)
		face.call([pt.call(c, 0, wear), pt.call(c, 1, wear), pt.call(c, 2, wear)], 0.0)
	var m: ArrayMesh = _commit(st, boulder(1).surface_get_material(0))
	_cache[key] = m
	return m


# --- Plants ------------------------------------------------------------------------------------

static func foliage_mat() -> ShaderMaterial:
	return _cached_mat("foliage", func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = preload("res://planet/planets/ochre/ochre_foliage.gdshader")
		FloraKit.sways(m, "sway", 0.06)
		return m) as ShaderMaterial


## A date palm: a gently curved ringed trunk and a crown of drooping, folded fronds.
## COLOR.a is the sway weight (0 at the root). About 300 triangles.
static func palm(seed_v: int) -> ArrayMesh:
	var key: String = "palm_%d" % seed_v
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var st := _new_st()
	var h: float = rng.randf_range(6.5, 9.5)
	var bend: float = rng.randf_range(0.6, 1.6)
	var sides: int = 6
	var segs: int = 8
	var pts: Array[Vector3] = []
	for i: int in segs + 1:
		var t: float = float(i) / segs
		pts.append(Vector3(bend * t * t, h * t, 0.0))
	for i: int in segs:
		var r0: float = lerpf(0.3, 0.17, float(i) / segs)
		var r1: float = lerpf(0.3, 0.17, float(i + 1) / segs)
		for s: int in sides:
			var a0: float = TAU * s / sides
			var a1: float = TAU * (s + 1) / sides
			var c0 := Color(0.5, 0.4, 0.3, float(i) / segs) if i % 2 == 0 else Color(0.6, 0.5, 0.38, float(i) / segs)
			var c1 := Color(c0.r, c0.g, c0.b, float(i + 1) / segs)
			var q: Array[Vector3] = [pts[i] + Vector3(cos(a0), 0, sin(a0)) * r0, pts[i] + Vector3(cos(a1), 0, sin(a1)) * r0,
				pts[i + 1] + Vector3(cos(a1), 0, sin(a1)) * r1, pts[i + 1] + Vector3(cos(a0), 0, sin(a0)) * r1]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(c0 if k < 2 else c1)
				st.add_vertex(q[k])
	var top: Vector3 = pts[segs]
	var n_fr: int = 12
	for f: int in n_fr:
		var az: float = TAU * f / n_fr + rng.randf_range(-0.2, 0.2)
		var el: float = deg_to_rad(rng.randf_range(15.0, 55.0)) if f % 3 != 0 else deg_to_rad(rng.randf_range(55.0, 75.0))
		var dir := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
		var side := Vector3(-sin(az), 0, cos(az))
		var p: Vector3 = top
		var ln: float = rng.randf_range(3.2, 4.4)
		var nseg: int = 6
		var prev_l := Vector3.ZERO
		var prev_c := Vector3.ZERO
		var prev_r := Vector3.ZERO
		var green := Color(0.3, 0.47, 0.18).lerp(Color(0.45, 0.55, 0.22), rng.randf())
		for k: int in nseg + 1:
			var t: float = float(k) / nseg
			var w: float = 0.55 * sin(PI * minf(t * 1.15, 1.0)) + 0.04
			var down := Vector3(0, -1, 0)
			var lft: Vector3 = p + side * w + down * w * 0.35
			var rgt: Vector3 = p - side * w + down * w * 0.35
			if k > 0:
				var ca := Color(green.r, green.g, green.b, 1.0).lerp(Color(0.62, 0.6, 0.3, 1.0), t * 0.5)
				var cb := ca.darkened(0.12)
				for tri: Array in [[prev_l, prev_c, p], [prev_l, p, lft], [prev_c, prev_r, rgt], [prev_c, rgt, p]]:
					for vv: Vector3 in tri:
						st.set_color(ca if vv in [p, lft, rgt] else cb)
						st.add_vertex(vv)
			prev_l = lft
			prev_c = p
			prev_r = rgt
			p += dir * (ln / nseg)
			dir = (dir + Vector3(0, -0.32, 0)).normalized()
	# Date clusters under the crown.
	for k: int in 3:
		var a: float = TAU * k / 3.0 + 0.4
		put(st, ProcMesh.sphere(0.32, 6, 3), _xf(top + Vector3(cos(a) * 0.35, -0.45, sin(a) * 0.35)), Color(0.75, 0.45, 0.15, 0.95))
	var m: ArrayMesh = _commit(st, foliage_mat())
	_cache[key] = m
	return m


## An agave rosette: stiff blue-green pointed leaves with pale edges.
static func agave(seed_v: int) -> ArrayMesh:
	var key: String = "agave_%d" % seed_v
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var st := _new_st()
	var base := Color(0.4, 0.55, 0.46).lerp(Color(0.5, 0.58, 0.36), rng.randf())
	for i: int in 16:
		var az: float = TAU * i * 0.618 + rng.randf_range(-0.1, 0.1)
		var el: float = deg_to_rad(lerpf(70.0, 18.0, float(i) / 16.0))
		var ln: float = rng.randf_range(0.7, 1.15) * lerpf(0.8, 1.15, float(i) / 16.0)
		var d := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
		var sd := Vector3(-sin(az), 0, cos(az))
		var b0: Vector3 = sd * 0.09
		var mid: Vector3 = d * ln * 0.45 + Vector3(0, 0.04, 0)
		var tip: Vector3 = d * ln + Vector3(0, -0.05 * cos(el), 0)
		var ridge: Vector3 = mid + Vector3(0, 0.05, 0)
		var edge := base.lightened(0.25)
		edge.a = 0.2
		var c := Color(base.r, base.g, base.b, 0.2)
		for tri: Array in [[b0, ridge, mid + sd * 0.11], [-b0, mid - sd * 0.11, ridge], [ridge, tip, mid + sd * 0.11], [ridge, mid - sd * 0.11, tip]]:
			for vv: Vector3 in tri:
				st.set_color(edge if vv == tip else c)
				st.add_vertex(vv)
	var m: ArrayMesh = _commit(st, foliage_mat())
	_cache[key] = m
	return m


## A ribbed barrel cactus, flowering on top.
static func barrel_cactus() -> ArrayMesh:
	if _cache.has("barrel"):
		return _cache["barrel"]
	var st := _new_st()
	var ribs: int = 14
	var rings: int = 6
	for j: int in rings:
		for i: int in ribs * 2:
			var a0: float = TAU * i / (ribs * 2)
			var a1: float = TAU * (i + 1) / (ribs * 2)
			var q: Array[Vector3] = []
			for pr: Array in [[a0, j], [a1, j], [a1, j + 1], [a0, j + 1]]:
				var e: float = PI * 0.5 * (1.0 - float(pr[1]) / rings)
				var r: float = (0.42 + (0.05 if int(round(float(pr[0]) / (TAU / (ribs * 2)))) % 2 == 0 else 0.0)) * cos(e * 0.92 - 0.1)
				q.append(Vector3(cos(pr[0]) * r, 0.62 * (1.0 - cos(PI * float(pr[1]) / rings)) * 0.85, sin(pr[0]) * r))
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(Color(0.3, 0.46, 0.24, 0.0).lerp(Color(0.42, 0.52, 0.26, 0.0), float(j) / rings))
				st.add_vertex(q[k])
	for k: int in 6:
		var a: float = TAU * k / 6.0
		put(st, ProcMesh.sphere(0.07, 6, 3), _xf(Vector3(cos(a) * 0.15, 1.02, sin(a) * 0.15)), Color(0.95, 0.55, 0.2, 0.0))
	var m: ArrayMesh = _commit(st, foliage_mat())
	_cache["barrel"] = m
	return m


## An aloe: a rosette of thick fleshy leaves and a tall stalk of orange-red flowers.
static func aloe(seed_v: int) -> ArrayMesh:
	var key: String = "aloe_%d" % seed_v
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 3
	var st := _new_st()
	for i: int in 11:
		var az: float = TAU * i * 0.618
		var el: float = deg_to_rad(rng.randf_range(25.0, 60.0))
		var ln: float = rng.randf_range(0.5, 0.75)
		var d := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
		var sd := Vector3(-sin(az), 0, cos(az))
		var c := Color(0.42, 0.52, 0.3, 0.15)
		for tri: Array in [[sd * 0.06, d * ln, -sd * 0.06], [sd * 0.06, Vector3(0, 0.05, 0) + d * ln * 0.4, d * ln], [-sd * 0.06, d * ln, Vector3(0, 0.05, 0) + d * ln * 0.4]]:
			for vv: Vector3 in tri:
				st.set_color(c)
				st.add_vertex(vv)
	put(st, kcyl(0.015, 0.025, 1.1, 5), _xf(Vector3(0, 0.55, 0)), Color(0.45, 0.42, 0.25, 0.4))
	put(st, kcyl(0.02, 0.08, 0.38, 6), _xf(Vector3(0, 1.25, 0)), Color(0.95, 0.38, 0.16, 0.8))
	var m: ArrayMesh = _commit(st, foliage_mat())
	_cache[key] = m
	return m


# --- Sails ---------------------------------------------------------------------------------------

## A tensioned sail between corners (3 or 4 world points relative to `origin`), sagging in the
## middle; UV 0..1 across it for the sail shader.
static func sail_mesh(corners: Array[Vector3], sag: float) -> ArrayMesh:
	var st := _new_st()
	var n: int = 6
	var quad: bool = corners.size() >= 4
	var c0: Vector3 = corners[0]
	var c1: Vector3 = corners[1]
	var c2: Vector3 = corners[2]
	var c3: Vector3 = corners[3] if quad else corners[2]
	var grid: Array = []
	for j: int in n + 1:
		var row: Array = []
		for i: int in n + 1:
			var u: float = float(i) / n
			var v: float = float(j) / n
			var p: Vector3 = c0.lerp(c1, u).lerp(c3.lerp(c2, u), v)
			p.y -= sag * sin(PI * u) * sin(PI * v)
			row.append([p, Vector2(u, v)])
		grid.append(row)
	for j: int in n:
		for i: int in n:
			for k: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var e: Array = grid[j + k[1]][i + k[0]]
				st.set_uv(e[1])
				st.add_vertex(e[0])
	st.generate_normals()
	return st.commit()
