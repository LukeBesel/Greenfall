extends RefCounted
## The things on the frozen lake of "What a lake sounds like" (lake.gd): rack, skates, lantern poles,
## auger holes, the ferrymen's lines, black and white ice, ridges, the channel, and the old ferry landing
## round the shore. Every function gives a node with its foot on y = 0 (the ice), +Z forward, in metres.
## Meshes and materials are made once and shared; only lines, traces, patches and channels have their own.
## What stands in the way carries meta "solid": Array of [Transform3D, Vector3 size], in the node's frame.
## What lies on the ice is drawn over it by render_priority (LAY_*), below everything else see-through.

const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const PATCHES := preload("res://planet/planets/rime/tales/lake_patches.gdshader")
const LINE := preload("res://planet/planets/rime/tales/lake_line.gdshader")
const CHANNEL := preload("res://planet/planets/rime/tales/lake_channel.gdshader")
const HOLE := preload("res://planet/planets/rime/tales/lake_hole.gdshader")
const SLAB := preload("res://planet/planets/rime/tales/lake_slab.gdshader")
const TRACE := preload("res://planet/planets/rime/tales/lake_trace.gdshader")
const CLOTH := preload("res://planet/planets/rime/tales/lake_cloth.gdshader")
const GLOW := preload("res://planet/planets/rime/tales/lake_glow.gdshader")

const LAY_PATCHES: int = -10
const LAY_TRACE: int = -9
const LAY_LINE: int = -8
const LAY_CHANNEL: int = -7
const LAY_POOL: int = -6

const OLD := "wood:#7d6650"     # weathered planks
const DARK := "wood:#54402f"    # posts, tarred timber
const PALE := "wood:#a58b69"    # newer wood
const ROPE := "paint:#8d7a58"
const IRON := "dark_steel"
const LEATHER := "paint:#4a3325"
const RUST_RED := Color(0.5, 0.15, 0.11)
const FADED_BLUE := Color(0.16, 0.27, 0.38)

const SETTLE_S: float = 2.8     # a carved piece: from the first split to the soft glow
const LINE_SIDE: float = 0.55   # room beside a line for its side cracks

static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}


# --- Things that stand -------------------------------------------------------------------------------

static func skate_rack() -> Node3D:
	var n: Node3D = _prop("skate_rack", _build_rack)
	_cloth(n, "rag", Vector3(-1.02, 1.62, 0.02), 0.0)
	_lamp_glow(n, Vector3(1.22, 1.3, 0.24), 0.95, 1.7)
	return _solid(n, [[Transform3D(Basis(), Vector3(0, 0.95, 0)), Vector3(2.4, 1.9, 0.6)]])


## One pair, to hang under Lumi.
static func skates() -> Node3D:
	return _prop("skates", _build_skates)


static func pole(lit: bool) -> Node3D:
	var n: Node3D = _prop("pole_lit" if lit else "pole", _build_pole.bind(lit))
	_cloth(n, "strip", Vector3(-0.03, 1.86, 0.0), PI)
	if lit:
		_lamp_glow(n, Vector3(0.3, 1.72, 0.0), 1.0, 2.1)
	return _solid(n, [[Transform3D(Basis(), Vector3(0, 1.1, 0)), Vector3(0.22, 2.2, 0.22)]])


static func hole(open: bool) -> Node3D:
	var n: Node3D = _prop("hole", _build_hole)
	var eye := MeshInstance3D.new()
	eye.name = "Shaft"
	eye.mesh = _mesh("hole_disc", _disc.bind(0.31, 24, 0.012))
	eye.material_override = _hole_mat(open)
	eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(eye)
	_cloth(n, "pennant", Vector3(-0.47, 0.95, -0.2), 0.5)
	if open:
		_pool(n, Vector3.ZERO, 1.25, Color(0.2, 0.75, 0.95), 0.34)
	return n


static func bench() -> Node3D:
	var n: Node3D = _prop("bench", _build_bench)
	_lamp_glow(n, Vector3(1.12, 1.24, 0.2), 0.95, 2.0)
	return _solid(n, [[Transform3D(Basis(), Vector3(0, 0.3, 0)), Vector3(1.9, 0.7, 0.55)],
		[Transform3D(Basis(), Vector3(1.12, 0.8, -0.1)), Vector3(0.2, 1.7, 0.2)]])


## A heap of blown snow, size metres across, with a few shards in it.
static func heap(size: float) -> Node3D:
	var k: int = clampi(int(roundf(size * 2.0)), 1, 12)
	var n: Node3D = _prop("heap%d" % k, _build_heap.bind(k * 0.5, k))
	n.scale = Vector3.ONE * (size / (k * 0.5))
	var s: float = k * 0.5
	return _solid(n, [[Transform3D(Basis(), Vector3(0, s * 0.11, 0)), Vector3(s * 0.72, s * 0.26, s * 0.62)]])


## Tilted slabs of ice shoved up along the points, at most 0.9 m high.
static func ridge(points: PackedVector2Array) -> Node3D:
	var n := Node3D.new()
	n.name = "Ridge"
	if points.size() < 2:
		return _solid(n, [])
	var solids: Array = []
	var mi := MeshInstance3D.new()
	mi.name = "Slabs"
	mi.mesh = _build_ridge(points, solids)
	n.add_child(mi)
	return _solid(n, solids)


## The old ferry landing round the edge of the ice; nothing nearer the middle than ice_radius - 2.5 m.
## meta "spots": {"boat", "windbreak", "mooring"}: their angles, as atan2(z, x).
static func dress(ice_radius: float, seed: int) -> Node3D:
	var n := Node3D.new()
	n.name = "Landing"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var solids: Array = []
	var a0: float = rng.randf() * TAU
	var spots: Dictionary = {"boat": a0, "mooring": a0 + 6.2 / ice_radius, "windbreak": a0 - rng.randf_range(0.8, 1.1)}
	n.set_meta("ice_radius", ice_radius)
	n.set_meta("spots", spots)
	# The boat lies along the shore, half on the bank, its stem a little to the middle.
	var boat: Node3D = _solid(_prop("boat", _build_boat), [[Transform3D(Basis(), Vector3(0, 0.45, 0)), Vector3(1.5, 0.95, 4.4)]])
	_place(n, solids, boat, a0, ice_radius + 0.15, PI * 0.5 + 0.12, Vector3(0.05, 0.0, 0.07), -0.27)
	var moor: Node3D = _solid(_prop("mooring", _build_mooring), [[Transform3D(Basis(), Vector3(-1.1, 0.5, 0)), Vector3(0.3, 1.1, 0.3)], [Transform3D(Basis(), Vector3(1.1, 0.5, 0.1)), Vector3(0.3, 1.1, 0.3)]])
	_place(n, solids, moor, spots["mooring"], ice_radius - 0.6, 0.0)
	var hut: Node3D = _solid(_prop("windbreak", _build_windbreak), [[Transform3D(Basis(), Vector3(0, 0.95, -0.62)), Vector3(2.6, 2.0, 0.25)],
		[Transform3D(Basis(), Vector3(-1.2, 0.85, 0)), Vector3(0.22, 1.8, 1.4)], [Transform3D(Basis(), Vector3(1.2, 0.85, 0)), Vector3(0.22, 1.8, 1.4)]])
	_lamp_glow(hut, Vector3(0.78, 1.36, 0.3), 0.8, 1.9)
	_pool(hut, Vector3(0.5, 0, 0), 1.0, Color(1.0, 0.56, 0.24), 0.3)
	(hut.get_child(-1) as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.95, 1, 0.9)), Vector3(0.3, 1.05, -0.625))
	_place(n, solids, hut, spots["windbreak"], ice_radius + 1.0, 0.0)
	var taken: Array[float] = [a0, spots["mooring"], spots["windbreak"]]
	var room: Array[float] = [3.4, 2.4, 2.4]
	for k: int in 5:
		var a: float = _free_angle(rng, taken, room, ice_radius, 1.2)
		var m: Node3D = _solid(_prop("marker", _build_marker), [[Transform3D(Basis(), Vector3(0, 1.0, 0)), Vector3(0.16, 2.0, 0.16)]])
		_cloth(m, "flag", Vector3(0.0, 1.82, 0.0), rng.randf_range(-0.6, 0.6))
		_place(n, solids, m, a, ice_radius + rng.randf_range(0.2, 0.9), rng.randf() * TAU, Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06)))
	for k: int in 7:
		var s: float = rng.randf_range(1.2, 2.8)
		var a: float = _free_angle(rng, taken, room, ice_radius, s * 0.6)
		_place(n, solids, heap(s), a, ice_radius - 0.2 + s * 0.25, rng.randf() * TAU)
	for k: int in 6:
		var a: float = _free_angle(rng, taken, room, ice_radius, 1.2)
		var sh: Node3D = _solid(_prop("shards%d" % (k % 3), _build_shards.bind(k % 3)), [[Transform3D(Basis(), Vector3(0, 0.35, 0)), Vector3(1.0, 0.8, 0.8)]])
		_place(n, solids, sh, a, ice_radius - 0.1 + rng.randf() * 0.5, rng.randf() * TAU)
	return _solid(n, solids)


# --- What lies on the ice ------------------------------------------------------------------------------

## A ferrymen's line. UV = (metres along, metres across from the middle).
static func line_mesh(points: PackedVector2Array, width: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Line"
	var len_m: float = length_of(points)
	mi.mesh = _ribbon(points, width + LINE_SIDE, 0.012)
	var m := ShaderMaterial.new()
	m.shader = LINE
	m.render_priority = LAY_LINE
	m.set_shader_parameter("len", maxf(len_m, 0.01))
	m.set_shader_parameter("width", width * 0.5 + LINE_SIDE * 0.5)
	m.set_shader_parameter("seed", float(hash(points) & 0xFF) * 0.37)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("len", len_m)
	return mi


## done: one byte for each piece of equal length, 1 = carved. glow 0..1: the shimmer on the first piece
## not done. The first call shows its state at once; later a new piece splits open over SETTLE_S.
static func set_line(node: MeshInstance3D, done: PackedByteArray, glow: float) -> void:
	var m := node.material_override as ShaderMaterial
	var n: int = done.size()
	var len_m: float = node.get_meta("len", 1.0)
	var first: int = done.find(0)
	m.set_shader_parameter("glow", glow if first >= 0 else 0.0)
	if first >= 0:
		m.set_shader_parameter("hint", Vector2(first, first + 1) * len_m / n)
	if n == 0 or node.get_meta("done", PackedByteArray()) == done:
		return
	var age: PackedFloat32Array = node.get_meta("age", PackedFloat32Array())
	if age.size() != n:  # new: as it stands
		age.resize(n)
		for i: int in n:
			age[i] = 1.0 if done[i] != 0 else -1.0
	for i: int in n:
		if done[i] == 0:
			age[i] = -1.0
		elif age[i] < 0.0:
			age[i] = 0.0 if node.is_inside_tree() else 1.0
	node.set_meta("done", done.duplicate())
	node.set_meta("age", age)
	_line_step(node, 0.0)
	var moving: bool = false
	for a: float in age:
		moving = moving or (a >= 0.0 and a < 1.0)
	var old: Tween = node.get_meta("tween") if node.has_meta("tween") else null
	if old != null and old.is_valid():
		old.kill()
	if moving:
		var tw: Tween = node.create_tween().set_loops(int(SETTLE_S / 0.05) + 2)
		tw.tween_callback(_line_step.bind(node, 0.05 / SETTLE_S)).set_delay(0.05)
		node.set_meta("tween", tw)


static func _line_step(node: MeshInstance3D, by: float) -> void:
	var age: PackedFloat32Array = node.get_meta("age")
	var n: int = age.size()
	var px := PackedByteArray()
	px.resize(n * 2)
	for i: int in n:
		if age[i] >= 0.0:
			age[i] = minf(age[i] + by, 1.0)
			px[i * 2] = int(255.0 * (1.0 - pow(1.0 - clampf(age[i] / 0.22, 0.0, 1.0), 2.0)))
			px[i * 2 + 1] = int(255.0 * pow(1.0 - age[i], 2.0))
	node.set_meta("age", age)
	var img := Image.create_from_data(n, 1, false, Image.FORMAT_RG8, px)
	var tex: ImageTexture = node.get_meta("tex") if node.has_meta("tex") else null
	if tex == null or tex.get_width() != n:
		tex = ImageTexture.create_from_image(img)
		node.set_meta("tex", tex)
		(node.material_override as ShaderMaterial).set_shader_parameter("done", tex)
	else:
		tex.update(img)


## The marks behind Lumi, oldest point first. They fade toward the oldest.
static func trace(points: PackedVector2Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Trace"
	mi.mesh = ArrayMesh.new()
	mi.material_override = _mat("trace", func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = TRACE
		m.render_priority = LAY_TRACE
		return m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_trace(mi, points)
	return mi


static func set_trace(node: MeshInstance3D, points: PackedVector2Array) -> void:
	var am := node.mesh as ArrayMesh
	am.clear_surfaces()
	if points.size() < 2:
		return
	_ribbon(points, 0.42, 0.008, am, true)


## Black and white ice over the sheet: list of [Vector2 centre, float radius, "black" | "white"].
static func patches(list: Array, ice_radius: float) -> MeshInstance3D:
	const N := 160
	const DEEP := 2.0
	var side: float = ice_radius * 2.0 + 1.0
	var step: float = side / N
	var px := PackedByteArray()
	px.resize(N * N * 2)
	var grid_n: int = ceili(side / 2.0)
	var used: Dictionary = {}
	for e: Array in list:
		var c: Vector2 = e[0]
		var r: float = e[1]
		var ch: int = 1 if str(e[2]) == "white" else 0
		var lo: Vector2 = (c - Vector2.ONE * (r + DEEP) + Vector2.ONE * side * 0.5) / step
		var hi: Vector2 = (c + Vector2.ONE * (r + DEEP) + Vector2.ONE * side * 0.5) / step
		for j: int in range(maxi(int(lo.y), 0), mini(int(hi.y) + 1, N)):
			for i: int in range(maxi(int(lo.x), 0), mini(int(hi.x) + 1, N)):
				var q := Vector2((i + 0.5) * step, (j + 0.5) * step) - Vector2.ONE * side * 0.5
				var v: int = int(clampf(0.5 + (r - q.distance_to(c)) / (2.0 * DEEP), 0.0, 1.0) * 255.0)
				var at: int = (j * N + i) * 2 + ch
				if v > px[at]:
					px[at] = v
		for j: int in grid_n:
			for i: int in grid_n:
				var q := Vector2(i + 0.5, j + 0.5) * (side / grid_n) - Vector2.ONE * side * 0.5
				if q.distance_to(c) < r + 2.4:
					used[Vector2i(i, j)] = true
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var g: float = side / grid_n
	var edge: float = ice_radius - 0.35
	for k: Vector2i in used:
		var b: int = v.size()
		for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var q: Vector2 = (Vector2(k + o) * g - Vector2.ONE * side * 0.5).limit_length(edge)
			v.append(Vector3(q.x, 0.004, q.y))
		idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var mi := MeshInstance3D.new()
	mi.name = "Patches"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if v.is_empty():
		return mi
	var nn := PackedVector3Array()
	nn.resize(v.size())
	nn.fill(Vector3.UP)
	mi.mesh = _array_mesh(v, nn, idx)
	var m := ShaderMaterial.new()
	m.shader = PATCHES
	m.render_priority = LAY_PATCHES
	m.set_shader_parameter("mask", ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RG8, px)))
	m.set_shader_parameter("mask_m", side)
	m.set_shader_parameter("mask_deep", DEEP)
	mi.material_override = m
	return mi


## The channel; it starts as a hairline. width: its full width of open water, about.
static func channel(points: PackedVector2Array, width: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Channel"
	mi.mesh = _ribbon(points, width + 2.2, 0.016)
	var m := ShaderMaterial.new()
	m.shader = CHANNEL
	m.render_priority = LAY_CHANNEL
	m.set_shader_parameter("len", length_of(points))
	m.set_shader_parameter("width", width)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("len", length_of(points))
	return mi


## open 0 (a hairline) .. 1 (full width), over the first upto_m metres of its length.
static func set_channel(node: MeshInstance3D, open: float, upto_m: float = INF) -> void:
	var m := node.material_override as ShaderMaterial
	m.set_shader_parameter("open", clampf(open, 0.0, 1.0))
	m.set_shader_parameter("upto", minf(upto_m, 1.0e5))


static func length_of(points: PackedVector2Array) -> float:
	var l: float = 0.0
	for i: int in range(1, points.size()):
		l += points[i - 1].distance_to(points[i])
	return l


# --- Ribbons --------------------------------------------------------------------------------------------

## A ribbon wide metres across along the points: UV = (metres along, metres across), TANGENT along.
static func _ribbon(points: PackedVector2Array, wide: float, y: float, into: ArrayMesh = null, fade: bool = false) -> ArrayMesh:
	var pts := PackedVector2Array()
	var at := PackedFloat32Array()
	var s: float = 0.0
	for i: int in points.size():
		if i > 0:
			var d: float = points[i - 1].distance_to(points[i])
			if d < 0.001:
				continue
			var cuts: int = 1 if fade else maxi(1, ceili(d / 0.4))
			for k: int in range(1, cuts):
				pts.append(points[i - 1].lerp(points[i], float(k) / cuts))
				at.append(s + d * k / cuts)
			s += d
		pts.append(points[i])
		at.append(s)
	var n: int = pts.size()
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var tt := PackedFloat32Array()
	var uv := PackedVector2Array()
	var cc := PackedColorArray()
	var idx := PackedInt32Array()
	for i: int in n:
		# The direction is taken over the ribbon's own width, so a corner bends instead of folding.
		var a: int = i
		var b: int = i
		while a > 0 and at[i] - at[a] < wide * 0.4:
			a -= 1
		while b < n - 1 and at[b] - at[i] < wide * 0.4:
			b += 1
		var dir: Vector2 = (pts[b] - pts[a]).normalized() if b > a else Vector2.RIGHT
		var out := Vector2(-dir.y, dir.x)
		for sd: float in [-0.5, 0.5]:
			var q: Vector2 = pts[i] + out * sd * wide
			v.append(Vector3(q.x, y, q.y))
			nn.append(Vector3.UP)
			tt.append_array([dir.x, 0.0, dir.y, 1.0])
			uv.append(Vector2(at[i], sd * wide))
			var f: float = float(i) / maxi(n - 1, 1)
			cc.append(Color(1, 1, 1, smoothstep(0.0, 0.7, f) if fade else 1.0))
		if i > 0:
			var q0: int = (i - 1) * 2
			idx.append_array([q0, q0 + 2, q0 + 3, q0, q0 + 3, q0 + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TANGENT] = tt
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = cc
	arr[Mesh.ARRAY_INDEX] = idx
	var m: ArrayMesh = into if into != null else ArrayMesh.new()
	if n > 1:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _array_mesh(v: PackedVector3Array, nn: PackedVector3Array, idx: PackedInt32Array) -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _disc(r: float, sides: int, y: float) -> ArrayMesh:
	var v := PackedVector3Array([Vector3(0, y, 0)])
	var idx := PackedInt32Array()
	for k: int in sides:
		var a: float = TAU * k / sides
		v.append(Vector3(cos(a) * r, y, sin(a) * r))
		idx.append_array([0, 1 + k, 1 + (k + 1) % sides])
	var nn := PackedVector3Array()
	nn.resize(v.size())
	nn.fill(Vector3.UP)
	return _array_mesh(v, nn, idx)


# --- Shared pieces ----------------------------------------------------------------------------------------

static func _mesh(key: String, build: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = build.call()
	return _meshes[key]


static func _mat(key: String, build: Callable) -> Material:
	if not _mats.has(key):
		_mats[key] = build.call()
	return _mats[key]


static func _prop(key: String, build: Callable) -> Node3D:
	var n := Node3D.new()
	n.name = key.to_pascal_case()
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = _mesh(key, build)
	n.add_child(mi)
	return n


static func _solid(n: Node3D, boxes: Array) -> Node3D:
	n.set_meta("solid", boxes)
	return n


## A kit builder's parts as one mesh with its materials in it.
static func _bake(b: KitMesh.Builder) -> ArrayMesh:
	var m: ArrayMesh = b.commit()
	for s: int in m.get_surface_count():
		m.surface_set_material(s, _slab_mat() if m.surface_get_name(s) == "slab" else (_snow_mat() if m.surface_get_name(s) == "snow" else KitMat.for_key(m.surface_get_name(s), b.state)))
	return m


static func _b(seed: int, state: String = "repaired") -> KitMesh.Builder:
	return KitMesh.Builder.new(seed, {}, state)


## The bank's snow (ice.gd snow()), laid from all sides: these meshes carry no tangents.
static func _snow_mat() -> Material:
	return _mat("snow", func() -> Material:
		var m: StandardMaterial3D = Ice.snow().duplicate()
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.45
		m.normal_scale = 0.7
		m.albedo_color = Color(0.8, 0.9, 1.0)  # (a small heap in shade takes the giant's tan light: cooler)
		return m)


static func _slab_mat() -> Material:
	return _mat("slab", func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = SLAB
		return m)


static func _hole_mat(open: bool) -> Material:
	return _mat("hole%s" % open, func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = HOLE
		m.set_shader_parameter("radius", 0.31)
		m.set_shader_parameter("thaw", 1.0 if open else 0.0)
		return m)


static func _glow_mat(flat: bool, tint: Color, power: float) -> Material:
	return _mat("glow:%s:%s:%.2f" % [flat, tint.to_html(false), power], func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = GLOW
		m.render_priority = LAY_POOL if flat else 0
		m.set_shader_parameter("flat_on_ice", flat)
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("power", power)
		return m)


static func _card(flat: bool) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	for q: Vector2 in uv:
		var c: Vector2 = q - Vector2(0.5, 0.5)
		v.append(Vector3(c.x, 0, c.y) * 2.0 if flat else Vector3(c.x, -c.y, 0) * 2.0)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if not flat:
		m.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2.0)
	return m


static func _pool(n: Node3D, at: Vector3, r: float, tint: Color, power: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Pool"
	mi.mesh = _mesh("card_flat", _card.bind(true))
	mi.material_override = _glow_mat(true, tint, power)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(at.x, 0.02, at.z)
	mi.scale = Vector3(r, 1.0, r)
	n.add_child(mi)


## A burning lamp: the halo round it and its light on the ice.
static func _lamp_glow(n: Node3D, at: Vector3, halo: float, pool: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Glow"
	mi.mesh = _mesh("card", _card.bind(false))
	mi.material_override = _glow_mat(false, Color(1.0, 0.58, 0.24), 0.62)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	mi.scale = Vector3.ONE * halo * 0.6
	n.add_child(mi)
	_pool(n, at, pool, Color(1.0, 0.56, 0.24), 0.42)


## A piece of cloth: kinds of one mesh each. It hangs from `at`, turned `yaw`.
static func _cloth(n: Node3D, kind: String, at: Vector3, yaw: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Cloth"
	mi.mesh = _mesh("cloth_" + kind, _build_cloth.bind(kind))
	mi.material_override = _mat("cloth", func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = CLOTH
		return m)
	mi.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	n.add_child(mi)


static func _build_cloth(kind: String) -> ArrayMesh:
	# length, width at the tie, width at the end, how far it droops (m), dye
	var d: Array = {"strip": [0.62, 0.09, 0.12, 0.42, RUST_RED], "rag": [0.4, 0.1, 0.13, 0.36, FADED_BLUE], "pennant": [0.3, 0.17, 0.02, 0.05, RUST_RED],
		"flag": [0.46, 0.27, 0.2, 0.12, RUST_RED]}[kind]
	const L := 8
	const W := 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var grid: Array[Vector3] = []
	for i: int in L + 1:
		var t: float = float(i) / L
		for j: int in W + 1:
			var w: float = lerpf(d[1], d[2], t) * (float(j) / W - 0.5)
			var tear: float = 0.05 * sin(j * 5.1 + 1.0) * t * t
			var drop: float = float(d[3]) * pow(t, 0.8)
			var run: float = sqrt(maxf(float(d[0]) * float(d[0]) - float(d[3]) * float(d[3]), 0.01)) * t
			grid.append(Vector3(run + tear, -drop + w - tear, 0.03 * sin(t * 7.0 + j * 0.8) * t))
	for i: int in L:
		for j: int in W:
			for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				st.set_color(d[4])
				st.set_uv(Vector2(float(i + o.x) / L * float(d[0]), float(j + o.y) / W * float(d[1])))
				st.add_vertex(grid[(i + o.x) * (W + 1) + j + o.y])
	st.index()
	st.generate_normals()
	return st.commit()


# --- Building parts -------------------------------------------------------------------------------------------

static var _prims: Dictionary = {}

## A board or beam with broken edges, 44 triangles (the kit's own box has 108).
static func _beam(size: Vector3, cham: float = 0.008) -> Array:
	var key: String = "%s:%.4f" % [size, cham]
	if _prims.has(key):
		return _prims[key]
	var h: Vector3 = size * 0.5
	var c: float = minf(cham, minf(h.x, minf(h.y, h.z)) * 0.6)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var face := func(q: Array, nrm: Vector3, edge: float) -> void:
		var b: int = v.size()
		for p: Vector3 in q:
			v.append(p)
			n.append(nrm)
			col.append(Color(edge, lerpf(0.65, 1.0, (p.y + h.y) / size.y), 0.5))
			uv.append(Vector2(p.x + p.z, p.y))
		for k: int in range(1, q.size() - 1):
			KitMesh._emit_tri(idx, b, b + k, b + k + 1, q[0], q[k], q[k + 1], nrm)
	for ax: int in 3:
		var u: int = (ax + 1) % 3
		var w: int = (ax + 2) % 3
		for sg: float in [-1.0, 1.0]:
			var q: Array = []
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[ax] = h[ax] * sg
				p[u] = (h[u] - c) * k.x
				p[w] = (h[w] - c) * k.y
				q.append(p)
			var nr := Vector3.ZERO
			nr[ax] = sg
			face.call(q, nr, 0.0)
			# the edges that run along ax
			for s2: float in [-1.0, 1.0]:
				var e: Array = []
				for k: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
					var p := Vector3.ZERO
					p[ax] = (h[ax] - c) * k.x
					p[u] = (h[u] - c * (1.0 - k.y)) * sg
					p[w] = (h[w] - c * k.y) * s2
					e.append(p)
				var en := Vector3.ZERO
				en[u] = sg
				en[w] = s2
				face.call(e, en.normalized(), 1.0)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var sg := Vector3(x, y, z)
				face.call([(h - Vector3(0, c, c)) * sg, (h - Vector3(c, 0, c)) * sg, (h - Vector3(c, c, 0)) * sg], sg.normalized(), 1.0)
	_prims[key] = [v, n, col, uv, idx]
	return _prims[key]


static func _box(b: KitMesh.Builder, key: String, size: Vector3, at: Vector3, rot_deg: Vector3 = Vector3.ZERO, cham: float = 0.008) -> void:
	b.add(key, _beam(size, cham), KitMesh.xf(at, rot_deg))


## A thin board: 12 triangles.
static func _slat(b: KitMesh.Builder, key: String, size: Vector3, at: Vector3, rot_deg: Vector3 = Vector3.ZERO, t: Transform3D = Transform3D.IDENTITY) -> void:
	var k: String = "slat:%s" % size
	if not _prims.has(k):
		var h: Vector3 = size * 0.5
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for ax: int in 3:
			for sg: float in [-1.0, 1.0]:
				var nr := Vector3.ZERO
				nr[ax] = sg
				var base: int = v.size()
				for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var p := Vector3.ZERO
					p[ax] = h[ax] * sg
					p[(ax + 1) % 3] = h[(ax + 1) % 3] * q.x
					p[(ax + 2) % 3] = h[(ax + 2) % 3] * q.y
					v.append(p)
					n.append(nr)
					c.append(Color(0.1, lerpf(0.7, 1.0, (p.y + h.y) / size.y), 0.5))
					uv.append(Vector2(p.x + p.z, p.y))
				KitMesh._emit_tri(idx, base, base + 1, base + 2, v[base], v[base + 1], v[base + 2], nr)
				KitMesh._emit_tri(idx, base, base + 2, base + 3, v[base], v[base + 2], v[base + 3], nr)
		_prims[k] = [v, n, c, uv, idx]
	b.add(key, _prims[k], t * KitMesh.xf(at, rot_deg))


## A square stick between two points: 12 triangles.
static func _stick(b: KitMesh.Builder, key: String, a: Vector3, c: Vector3, r: float) -> void:
	var at: Transform3D = KitMesh.look_y(a, c - a)
	at.origin = (a + c) * 0.5
	_slat(b, key, Vector3.ONE, Vector3.ZERO, Vector3.ZERO, at * Transform3D(Basis.from_scale(Vector3(r * 1.8, a.distance_to(c) + r * 0.6, r * 1.8)), Vector3.ZERO))


## A round pole, thinner at the top.
static func _pole(b: KitMesh.Builder, key: String, a: Vector3, c: Vector3, r0: float, r1: float, sides: int = 7) -> void:
	var l: float = a.distance_to(c)
	var p := PackedVector3Array([Vector3(r0 * 0.9, 0, 0), Vector3(r0, 0.02, 0), Vector3(lerpf(r0, r1, 0.5), l * 0.5, 0), Vector3(r1, l - 0.015, 0), Vector3(r1 * 0.7, l, 1), Vector3(0, l, 0.6)])
	b.add(key, KitMesh.lathe(p, sides), KitMesh.look_y(a, c - a))


static func _rope(b: KitMesh.Builder, a: Vector3, c: Vector3, sag: float, r: float = 0.016, key: String = ROPE) -> void:
	var pts := PackedVector3Array()
	for i: int in 9:
		var t: float = i / 8.0
		pts.append(a.lerp(c, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	b.tube(key, pts, r, 5)


## Turns of rope round a post.
static func _coil(b: KitMesh.Builder, at: Vector3, r: float, turns: int, thick: float = 0.017) -> void:
	for k: int in turns:
		var y: float = k * thick * 1.9
		b.add(ROPE, KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 0), Vector3(r + thick * 1.6, thick, 1), Vector3(r, thick * 2.0, 0)]), 9), KitMesh.xf(at + Vector3(0, y, 0), Vector3(3.0 * sin(k * 2.0), k * 20.0, 2.0 * cos(k * 3.0))))


## A ship's lantern: foot at `at`, 0.26 m tall with its ring.
static func _lantern(b: KitMesh.Builder, at: Vector3, lit: bool, s: float = 1.0) -> void:
	var t := Transform3D(Basis.from_scale(Vector3.ONE * s), at)
	b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.068, 0, 1), Vector3(0.072, 0.02, 0.5), Vector3(0.05, 0.035, 0)]), 8), t)
	b.add("trim:warm" if lit else "glass", KitMesh.lathe(PackedVector3Array([Vector3(0.044, 0.03, 0), Vector3(0.054, 0.075, 0), Vector3(0.04, 0.145, 0)]), 8), t)
	b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0.14, 0), Vector3(0.085, 0.145, 1), Vector3(0.045, 0.19, 0.4), Vector3(0.022, 0.2, 0), Vector3(0.022, 0.215, 0), Vector3(0, 0.222, 0)]), 8), t)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		var o := Vector3(cos(a), 0, sin(a)) * 0.064
		_stick(b, IRON, t * (o + Vector3(0, 0.015, 0)), t * (o + Vector3(0, 0.15, 0)), 0.005 * s)
	b.add("snow", KitMesh.lathe(PackedVector3Array([Vector3(0.07, 0.165, 0), Vector3(0.05, 0.196, 0), Vector3(0.0, 0.232, 0)]), 7), t)


## A low mound of snow round a foot, r metres.
static func _mound(b: KitMesh.Builder, at: Vector3, r: float, h: float, seed: int, stretch: Vector3 = Vector3.ONE) -> void:
	b.add("snow", _dome(seed, 18 if r > 0.55 else 12, 6 if r > 0.55 else 4), Transform3D(Basis(Vector3.UP, seed * 1.3) * Basis.from_scale(Vector3(r, h, r) * stretch), at))


## An uneven dome, radius and height 1, its rim a little under y = 0.
static func _dome(seed: int, sides: int, rings: int) -> Array:
	var key: String = "dome:%d:%d:%d" % [seed, sides, rings]
	if _prims.has(key):
		return _prims[key]
	var nz := FastNoiseLite.new()
	nz.seed = seed
	nz.frequency = 0.9
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var h := func(x: float, z: float) -> float:
		var a: float = atan2(z, x)
		var r: float = sqrt(x * x + z * z) / (0.84 + 0.2 * nz.get_noise_2d(cos(a) * 1.4, sin(a) * 1.4 + 5.0))
		return pow(maxf(1.0 - r * r, 0.0), 1.45) * (1.0 + 0.3 * nz.get_noise_2d(x * 1.3 + 9.0, z * 1.3)) - 0.05 * smoothstep(0.8, 1.1, r)
	for j: int in rings + 1:
		var r: float = pow(float(j) / rings, 0.85) * 1.06
		for k: int in sides:
			var a: float = TAU * (k + 0.5 * (j % 2)) / sides
			var x: float = cos(a) * r
			var z: float = sin(a) * r
			v.append(Vector3(x, h.call(x, z), z))
			n.append(Vector3(h.call(x - 0.06, z) - h.call(x + 0.06, z), 0.12, h.call(x, z - 0.06) - h.call(x, z + 0.06)).normalized())
			c.append(Color(0, 1, 0.5))
			uv.append(Vector2(x, z) * 0.6)
			if j > 0:
				var p: int = (j - 1) * sides
				var q: int = j * sides
				var k2: int = (k + 1) % sides
				var tris: Array = [[p + k, q + k, q + k2], [p + k, q + k2, p + k2]] if j % 2 == 0 else [[p + k, q + k, p + k2], [p + k2, q + k, q + k2]]
				for t: Array in tris:
					if j == 1 and (t[0] == p + k and t[2] == p + k2 or t[1] == p + k2 or t[2] == p + k2):
						if v[t[0]].is_equal_approx(v[mini(t[2], v.size() - 1)]):
							continue
					idx.append_array(t)
	_prims[key] = [v, n, c, uv, idx]
	return _prims[key]


# --- The props' meshes ------------------------------------------------------------------------------------------

## One old skate: a wooden sole, an iron blade that curls up in front, leather straps. Blade foot at y = 0.
static func _skate(b: KitMesh.Builder, t: Transform3D, fine: bool = true) -> void:
	if fine:
		b.add(PALE, _beam(Vector3(0.076, 0.036, 0.37), 0.01), t * KitMesh.xf(Vector3(0, 0.106, -0.03)))
		b.add(PALE, _beam(Vector3(0.052, 0.032, 0.09), 0.01), t * KitMesh.xf(Vector3(0, 0.11, 0.18), Vector3(-9, 0, 0)))
	else:
		_slat(b, PALE, Vector3(0.07, 0.04, 0.42), Vector3(0, 0.106, -0.01), Vector3.ZERO, t)
	# the blade: its outline from the heel to the curl
	var low := PackedVector2Array([Vector2(-0.26, 0.012), Vector2(-0.24, 0.0), Vector2(0.18, 0.0), Vector2(0.26, 0.014), Vector2(0.325, 0.05), Vector2(0.362, 0.115), Vector2(0.345, 0.175), Vector2(0.3, 0.195)])
	var top := PackedVector2Array([Vector2(-0.255, 0.05), Vector2(-0.22, 0.088), Vector2(0.18, 0.09), Vector2(0.24, 0.07), Vector2(0.292, 0.088), Vector2(0.322, 0.125), Vector2(0.316, 0.155), Vector2(0.296, 0.172)])
	if not fine:
		low = PackedVector2Array([low[0], low[2], low[4], low[5], low[7]])
		top = PackedVector2Array([top[0], top[2], top[4], top[5], top[7]])
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	const W := 0.007
	var quad := func(p: Array, nr: Vector3, e: float) -> void:
		var k: int = v.size()
		for q: Vector3 in p:
			v.append(q)
			n.append(nr)
			c.append(Color(e, 1, 0.5))
			uv.append(Vector2(q.z, q.y))
		KitMesh._emit_tri(idx, k, k + 1, k + 2, p[0], p[1], p[2], nr)
		KitMesh._emit_tri(idx, k, k + 2, k + 3, p[0], p[2], p[3], nr)
	for i: int in low.size() - 1:
		for sd: float in [-1.0, 1.0]:
			quad.call([Vector3(sd * W, low[i].y, low[i].x), Vector3(sd * W, low[i + 1].y, low[i + 1].x), Vector3(sd * W, top[i + 1].y, top[i + 1].x), Vector3(sd * W, top[i].y, top[i].x)], Vector3(sd, 0, 0), 0.0)
		for e: Array in [[low, -1.0], [top, 1.0]]:
			var l: PackedVector2Array = e[0]
			var d: Vector2 = (l[i + 1] - l[i]).normalized()
			quad.call([Vector3(-W, l[i].y, l[i].x), Vector3(W, l[i].y, l[i].x), Vector3(W, l[i + 1].y, l[i + 1].x), Vector3(-W, l[i + 1].y, l[i + 1].x)], Vector3(0, d.x, -d.y) * float(e[1]), 1.0)
	b.add("paint:#626d75", [v, n, c, uv, idx], t)  # (bare steel has only the night to mirror)
	for z: float in [-0.14, 0.09]:
		if not fine:
			_slat(b, LEATHER, Vector3(0.082, 0.055, 0.03), Vector3(0, 0.108, z), Vector3.ZERO, t)
		else:
			b.add(LEATHER, _beam(Vector3(0.082, 0.045, 0.028), 0.006), t * KitMesh.xf(Vector3(0, 0.108, z)))


static func _build_skates() -> ArrayMesh:
	var b := _b(3, "restored")
	for sd: float in [-1.0, 1.0]:
		_skate(b, KitMesh.xf(Vector3(sd * 0.14, 0, 0), Vector3(0, sd * 2.0, 0)))
		# straps drawn up to one bracket under the hull
		for z: float in [-0.14, 0.09]:
			b.rod(LEATHER, Vector3(sd * 0.14, 0.12, z), Vector3(sd * 0.085, 0.27, z * 0.55), 0.011, 5)
		_box(b, IRON, Vector3(0.03, 0.02, 0.2), Vector3(sd * 0.085, 0.275, -0.01), Vector3.ZERO, 0.005)
	_box(b, IRON, Vector3(0.2, 0.02, 0.035), Vector3(0, 0.282, -0.01), Vector3.ZERO, 0.005)
	return _bake(b)


static func _build_rack() -> ArrayMesh:
	var b := _b(11)
	for sd: float in [-1.0, 1.0]:
		_box(b, DARK, Vector3(0.1, 1.95, 0.1), Vector3(sd * 1.05, 0.93, 0), Vector3(0, 3.0 * sd, sd * 0.8), 0.014)
		_box(b, DARK, Vector3(0.09, 0.08, 0.72), Vector3(sd * 1.05, 0.05, 0.02), Vector3(0, sd * 2.0, 0), 0.012)
		_box(b, OLD, Vector3(0.05, 0.62, 0.06), Vector3(sd * 1.05, 0.29, 0.2), Vector3(-42, 0, 0))
		_box(b, OLD, Vector3(0.05, 0.62, 0.06), Vector3(sd * 1.05, 0.29, -0.2), Vector3(42, 0, 0))
		_mound(b, Vector3(sd * 1.05, -0.01, 0), 0.42, 0.11, 5 + int(sd), Vector3(1, 1, 1.25))
	_box(b, OLD, Vector3(2.3, 0.11, 0.045), Vector3(0, 1.28, 0.06), Vector3(0, 0, 0.6))
	_box(b, OLD, Vector3(2.3, 0.1, 0.045), Vector3(0, 0.62, 0.06), Vector3(0, 0, -0.7))
	# two boards for a roof, with snow
	_box(b, OLD, Vector3(2.62, 0.03, 0.27), Vector3(0, 1.93, 0.1), Vector3(24, 0, 0.5))
	_box(b, OLD, Vector3(2.6, 0.03, 0.27), Vector3(0, 1.93, -0.12), Vector3(-26, 0, -0.4))
	b.add("snow", _dome(21, 14, 4), Transform3D(Basis.from_scale(Vector3(1.24, 0.12, 0.2)), Vector3(-0.03, 1.95, -0.01)))
	# four pairs, by their straps from pegs, toes down
	for k: int in 7:
		var up: bool = k < 4
		var x: float = -0.74 + k * 0.47 if up else -0.5 + (k - 4) * 0.52
		var y: float = 1.27 if up else 0.62
		_stick(b, DARK, Vector3(x, y, 0.07), Vector3(x, y + 0.03, 0.21), 0.014)
		if k in [2, 4]:
			continue  # somebody took these
		for sd: float in [-1.0, 1.0]:
			# toes down, seen from the side: the curl of the iron tells what it is
			var turn: float = 90.0 * sd + b.rng.randf_range(-16.0, 16.0)
			var t := KitMesh.xf(Vector3(x + sd * 0.012, y - 0.05 - 0.025 * sd, 0.15 + 0.03 * sd), Vector3(0, turn, 0)) * KitMesh.xf(Vector3(0, -0.36, -0.06), Vector3(90.0 + b.rng.randf_range(-5.0, 5.0), 0, 0))
			_skate(b, t, false)
			_stick(b, LEATHER, Vector3(x, y + 0.02, 0.17), t * Vector3(0, 0.12, -0.2), 0.006)
	# the carved board: a skate, and the line it leaves
	_box(b, PALE, Vector3(0.94, 0.36, 0.035), Vector3(0.02, 1.62, 0.09), Vector3(-4, 0, -1.2), 0.012)
	var cut := func(pts: PackedVector2Array, w: float) -> void:
		var t := KitMesh.xf(Vector3(0.02, 1.62, 0.09), Vector3(-4, 0, -1.2))
		for i: int in pts.size() - 1:
			var p: Vector2 = pts[i]
			var q: Vector2 = pts[i + 1]
			_slat(b, "wood:#2b1c12", Vector3(p.distance_to(q) + w * 0.7, w, 0.006), Vector3.ZERO, Vector3.ZERO, t * KitMesh.xf(Vector3((p.x + q.x) * 0.5, (p.y + q.y) * 0.5, 0.0175), Vector3(0, 0, rad_to_deg((q - p).angle()))))
	cut.call(PackedVector2Array([Vector2(-0.38, -0.055), Vector2(-0.14, -0.055), Vector2(-0.085, -0.03), Vector2(-0.07, 0.015), Vector2(-0.095, 0.035)]), 0.016)
	cut.call(PackedVector2Array([Vector2(-0.36, -0.01), Vector2(-0.14, -0.01)]), 0.028)
	cut.call(PackedVector2Array([Vector2(-0.33, -0.05), Vector2(-0.33, -0.01)]), 0.014)
	cut.call(PackedVector2Array([Vector2(-0.18, -0.05), Vector2(-0.18, -0.01)]), 0.014)
	var wave := PackedVector2Array()
	for i: int in 9:
		wave.append(Vector2(0.03 + i * 0.045, sin(i * 0.9) * 0.05 + 0.01))
	cut.call(wave, 0.014)
	for sd: float in [-1.0, 1.0]:
		b.rod(IRON, Vector3(sd * 0.42, 1.64, 0.1), Vector3(sd * 0.42, 1.64, 0.125), 0.012, 6)
	# the lamp on its arm
	b.rod(IRON, Vector3(1.07, 1.7, 0.03), Vector3(1.22, 1.74, 0.24), 0.011, 5)
	b.rod(IRON, Vector3(1.07, 1.5, 0.03), Vector3(1.17, 1.72, 0.17), 0.008, 4)
	b.rod(IRON, Vector3(1.22, 1.74, 0.24), Vector3(1.22, 1.45, 0.24), 0.005, 4)
	_lantern(b, Vector3(1.22, 1.2, 0.24), true, 1.15)
	return _bake(b)


static func _build_pole(lit: bool) -> ArrayMesh:
	var b := _b(17)
	_pole(b, DARK, Vector3(0, -0.1, 0), Vector3(0.03, 2.2, 0.01), 0.034, 0.024)
	b.tube(IRON, PackedVector3Array([Vector3(0.0, 1.84, 0), Vector3(0.12, 2.06, 0), Vector3(0.24, 2.1, 0), Vector3(0.3, 2.05, 0), Vector3(0.3, 1.99, 0)]), 0.009, 5)
	b.rod(IRON, Vector3(0.3, 2.0, 0), Vector3(0.3, 1.86, 0), 0.004, 3)
	_lantern(b, Vector3(0.3, 1.6, 0), lit, 1.2)
	_coil(b, Vector3(0.024, 1.8, 0.005), 0.026, 4, 0.011)
	_box(b, "snow", Vector3(0.05, 0.03, 0.05), Vector3(0.03, 2.21, 0.01), Vector3.ZERO, 0.014)
	_mound(b, Vector3(0, -0.012, 0), 0.3, 0.12, 8)
	return _bake(b)


## The rim of an auger hole: slush thrown out and frozen, a marker wand.
static func _build_hole() -> ArrayMesh:
	var b := _b(23)
	const N := 26
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var nz := FastNoiseLite.new()
	nz.seed = 4
	nz.frequency = 1.0
	var rows: Array = [[0.285, -0.03], [0.292, 0.035], [0.33, 0.07], [0.42, 0.05], [0.56, -0.012]]
	for k: int in N:
		var a: float = TAU * k / N
		var f: float = nz.get_noise_2d(cos(a) * 0.8, sin(a) * 0.8)
		var g: float = nz.get_noise_2d(cos(a) * 5.0 + 9.0, sin(a) * 5.0)
		for r: int in rows.size():
			var rr: float = float(rows[r][0]) * (1.0 + (0.32 * f + 0.05 * g) * (r - 1) * 0.3 * float(r > 1)) + 0.004 * g
			var y: float = float(rows[r][1]) * (1.0 + 0.9 * f + 0.3 * g * float(r in [1, 2])) if rows[r][1] > 0.0 else float(rows[r][1])
			v.append(Vector3(cos(a) * rr, y, sin(a) * rr))
			c.append(Color(0, 1, 0.5))
			uv.append(Vector2(cos(a), sin(a)) * rr * 1.2)
	n.resize(v.size())
	n.fill(Vector3.ZERO)
	var w: int = rows.size()
	for k: int in N:
		for r: int in w - 1:
			var p: int = k * w + r
			var q: int = (k + 1) % N * w + r
			for t: Array in [[p, p + 1, q + 1], [p, q + 1, q]]:
				var fn: Vector3 = (v[t[2]] - v[t[0]]).cross(v[t[1]] - v[t[0]])
				for i: int in t:
					n[i] += fn
				idx.append_array(t)
	if n[1].y < 0.0 and n[2].y < 0.0:
		for i: int in range(0, idx.size(), 3):
			var s: int = idx[i + 1]
			idx[i + 1] = idx[i + 2]
			idx[i + 2] = s
		for i: int in n.size():
			n[i] = -n[i]
	for i: int in n.size():
		n[i] = n[i].normalized()
	b.add("snow", [v, n, c, uv, idx])
	for k: int in 9:  # lumps the auger brought up
		var a: float = k * 2.4 + 0.3
		var r: float = 0.42 + 0.05 * (k % 4)
		b.add("slab" if k % 3 == 0 else "snow", _beam(Vector3(0.07, 0.05, 0.06) * (0.6 + 0.12 * (k % 5)), 0.016), KitMesh.xf(Vector3(cos(a) * r, 0.03, sin(a) * r), Vector3(k * 31, k * 57, k * 13)))
	_pole(b, PALE, Vector3(-0.47, -0.04, -0.2), Vector3(-0.49, 1.02, -0.2), 0.013, 0.009, 5)
	_mound(b, Vector3(-0.47, -0.01, -0.2), 0.13, 0.07, 9)
	return _bake(b)


static func _build_bench() -> ArrayMesh:
	var b := _b(31)
	for sd: float in [-1.0, 1.0]:
		_box(b, DARK, Vector3(0.11, 0.4, 0.4), Vector3(sd * 0.68, 0.19, 0), Vector3(0, sd * 3, sd * 2), 0.014)
	for k: int in 3:
		_box(b, OLD, Vector3(1.86 + 0.05 * (k % 2), 0.045, 0.135), Vector3(0.015 * k, 0.415, -0.148 + k * 0.148), Vector3(0.6 * (k - 1), 0.4 * (k - 1), 0.4), 0.009)
	b.add("snow", _dome(33, 12, 4), Transform3D(Basis.from_scale(Vector3(0.36, 0.07, 0.19)), Vector3(-0.58, 0.435, -0.03)))
	_mound(b, Vector3(-0.7, -0.01, -0.08), 0.5, 0.15, 12)
	_mound(b, Vector3(0.75, -0.01, -0.1), 0.4, 0.12, 14)
	# the flask, its cup beside it
	var t := KitMesh.xf(Vector3(0.12, 0.438, 0.02))
	b.add("paint:#3d5a4a", KitMesh.lathe(PackedVector3Array([Vector3(0.0, 0, 0), Vector3(0.048, 0, 1), Vector3(0.05, 0.02, 0.4), Vector3(0.05, 0.2, 0.3), Vector3(0.036, 0.235, 0.6)]), 12), t)
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.051, 0.03, 0), Vector3(0.0535, 0.034, 1), Vector3(0.0535, 0.05, 1), Vector3(0.051, 0.054, 0)]), 12), t)
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.036, 0.232, 0), Vector3(0.034, 0.25, 1), Vector3(0.026, 0.275, 1), Vector3(0, 0.28, 0)]), 10), t)
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.0, 0.004, 0), Vector3(0.028, 0.004, 0), Vector3(0.036, 0.065, 1), Vector3(0.033, 0.065, 1), Vector3(0.026, 0.012, 0), Vector3(0, 0.012, 0)]), 10), KitMesh.xf(Vector3(0.27, 0.438, 0.09)))
	# a folded blanket
	_box(b, "paint:#5b352c", Vector3(0.4, 0.042, 0.29), Vector3(0.62, 0.457, 0), Vector3(0, 4, 0), 0.018)
	_box(b, "paint:#5b352c", Vector3(0.37, 0.036, 0.27), Vector3(0.625, 0.492, -0.005), Vector3(0, 1, 1.5), 0.016)
	_slat(b, "paint:#8f7f66", Vector3(0.05, 0.004, 0.272), Vector3(0.74, 0.512, -0.005), Vector3(0, 1, 1.5))
	# the lantern on its crook
	_pole(b, DARK, Vector3(1.12, -0.1, -0.12), Vector3(1.1, 1.72, -0.14), 0.036, 0.027)
	b.tube(IRON, PackedVector3Array([Vector3(1.1, 1.56, -0.13), Vector3(1.11, 1.76, -0.02), Vector3(1.12, 1.8, 0.1), Vector3(1.12, 1.74, 0.19), Vector3(1.12, 1.66, 0.2)]), 0.01, 5)
	b.rod(IRON, Vector3(1.12, 1.68, 0.2), Vector3(1.12, 1.4, 0.2), 0.0045, 3)
	_lantern(b, Vector3(1.12, 1.13, 0.2), true, 1.25)
	_mound(b, Vector3(1.12, -0.01, -0.12), 0.28, 0.12, 15)
	return _bake(b)


static func _build_heap(size: float, seed: int) -> ArrayMesh:
	var b := _b(40 + seed)
	b.add("snow", _dome(seed + 50, 18, 6), Transform3D(Basis.from_scale(Vector3(0.5, 0.25, 0.44) * size), Vector3(0, -0.015, 0)))
	b.add("snow", _dome(seed + 70, 12, 4), Transform3D(Basis.from_scale(Vector3(0.3, 0.17, 0.26) * size), Vector3(0.3 * size, -0.015, 0.16 * size)))
	b.add("snow", _dome(seed + 90, 12, 4), Transform3D(Basis.from_scale(Vector3(0.34, 0.15, 0.24) * size), Vector3(-0.32 * size, -0.015, 0.1 * size)))
	for k: int in 4:
		var a: float = seed * 2.1 + k * 1.7
		var s: float = size * b.rng.randf_range(0.14, 0.26)
		b.add("slab", _slab(seed * 7 + k, 0.2), Transform3D(Basis.from_euler(Vector3(b.rng.randf_range(0.5, 1.2), a, b.rng.randf_range(-0.4, 0.4))) * Basis.from_scale(Vector3(s, s * 0.8, s)), Vector3(cos(a) * size * 0.32, s * 0.22, sin(a) * size * 0.28)), b.rng.randf())
	return _bake(b)


## A broken plate of ice, about 1 m across and `thick` metres, middle at the origin. COLOR.r = its edges.
static func _slab(seed: int, thick: float) -> Array:
	var key: String = "slab:%d:%.2f" % [seed % 9, thick]
	if _prims.has(key):
		return _prims[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + seed % 9
	var n: int = 5 + seed % 3
	var top := PackedVector3Array()
	var rim := PackedVector3Array()
	var low := PackedVector3Array()
	for k: int in n:
		var a: float = TAU * (k + rng.randf_range(-0.27, 0.27)) / n
		var r: float = rng.randf_range(0.38, 0.6)
		var h: float = thick * 0.5
		top.append(Vector3(cos(a) * (r - 0.035), h * rng.randf_range(0.92, 1.0), sin(a) * (r - 0.035)))
		rim.append(Vector3(cos(a) * r, h - 0.03 - rng.randf() * 0.02, sin(a) * r))
		low.append(Vector3(cos(a) * r * rng.randf_range(0.84, 1.06), -h, sin(a) * r * rng.randf_range(0.84, 1.06)))
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var tri := func(a: Vector3, b: Vector3, c: Vector3, out: Vector3, e: Vector3) -> void:
		var nr: Vector3 = (b - a).cross(c - a).normalized()
		if nr.dot(out) < 0.0:
			nr = -nr
		var i: int = v.size()
		v.append_array([a, b, c])
		nn.append_array([nr, nr, nr])
		for w: float in [e.x, e.y, e.z]:
			cc.append(Color(w, 1.0, 0.5))
			uv.append(Vector2.ZERO)
		KitMesh._emit_tri(idx, i, i + 1, i + 2, a, b, c, nr)
	for k: int in n:
		var j: int = (k + 1) % n
		var out: Vector3 = (rim[k] + rim[j]) * Vector3(1, 0, 1)
		tri.call(Vector3(0, thick * 0.5, 0), top[k], top[j], Vector3.UP, Vector3(0, 0.45, 0.45))
		tri.call(top[k], rim[k], rim[j], out + Vector3.UP, Vector3(1, 1, 1))
		tri.call(top[k], rim[j], top[j], out + Vector3.UP, Vector3(1, 1, 1))
		tri.call(rim[k], low[k], low[j], out, Vector3(0.8, 0.35, 0.35))
		tri.call(rim[k], low[j], rim[j], out, Vector3(0.8, 0.35, 0.8))
		tri.call(Vector3(0, -thick * 0.5, 0), low[k], low[j], Vector3.DOWN, Vector3(0, 0.4, 0.4))
	_prims[key] = [v, nn, cc, uv, idx]
	return _prims[key]


static func _build_ridge(points: PackedVector2Array, solids: Array) -> ArrayMesh:
	var b := _b(hash(points) & 0xFFFF)
	var len_m: float = length_of(points)
	var at := func(s: float) -> Transform3D:
		var i: int = 1
		while i < points.size() - 1 and s > points[i - 1].distance_to(points[i]):
			s -= points[i - 1].distance_to(points[i])
			i += 1
		var d: Vector2 = (points[i] - points[i - 1]).normalized()
		var p: Vector2 = points[i - 1] + d * s
		return Transform3D(Basis(Vector3(d.y, 0, -d.x), Vector3.UP, Vector3(d.x, 0, d.y)), Vector3(p.x, 0, p.y))
	var n: int = maxi(2, int(len_m / 0.62))
	var step: float = len_m / n
	for k: int in n:
		var f: Transform3D = at.call((k + b.rng.randf_range(0.3, 0.7)) * step)
		var ends: float = minf(1.0, 0.62 + 0.38 * minf(k, n - 1 - k))
		var side: float = 1.0 if (k * 7 + 3) % 5 < 3 else -1.0
		# One big plate stood on end, a second leaning on it, rubble at the foot.
		var tilt: float = deg_to_rad(b.rng.randf_range(38.0, 68.0)) * side
		var sz: float = b.rng.randf_range(0.95, 1.3) * ends
		var h: float = minf(0.86, 0.5 * sz * sin(absf(tilt)) * 1.35) * b.rng.randf_range(0.8, 1.0)
		var bs := Basis(Vector3.UP, b.rng.randf_range(-0.45, 0.45)) * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, b.rng.randf_range(-0.2, 0.2)) * Basis(Vector3.UP, b.rng.randf() * TAU)
		b.add("slab", _slab(b.rng.randi() % 9, 0.17), f * Transform3D(bs * Basis.from_scale(Vector3(sz, 1.0, sz)), Vector3(side * 0.08, h - 0.5 * sz * sin(absf(tilt)) * 0.98, 0)), b.rng.randf(), 0.0)
		if k % 2 == 0:
			var s2: float = sz * b.rng.randf_range(0.55, 0.75)
			var t2: float = -tilt * b.rng.randf_range(0.35, 0.7)
			b.add("slab", _slab(b.rng.randi() % 9, 0.14), f * Transform3D(Basis(Vector3.UP, b.rng.randf_range(-0.8, 0.8)) * Basis(Vector3.BACK, t2) * Basis.from_scale(Vector3(s2, 1.0, s2)), Vector3(-side * 0.3, 0.1 + 0.2 * s2, 0.2)), b.rng.randf(), 0.0)
		var s3: float = b.rng.randf_range(0.2, 0.36)
		b.add("slab", _slab(b.rng.randi() % 9, 0.3), f * Transform3D(Basis.from_euler(Vector3(b.rng.randf_range(-0.5, 0.5), b.rng.randf() * TAU, b.rng.randf_range(-0.5, 0.5))) * Basis.from_scale(Vector3(s3, s3 * 1.3, s3)), Vector3(b.rng.randf_range(0.4, 0.75) * (1.0 if b.rng.randf() < 0.5 else -1.0), s3 * 0.1, 0)), b.rng.randf(), 0.0)
		if k % 2 == 1 or n < 4:
			var ds: float = b.rng.randf_range(0.55, 0.85)
			b.add("snow", _dome(60 + k % 4, 12, 4), f * Transform3D(Basis.from_scale(Vector3(ds, b.rng.randf_range(0.16, 0.28), ds * 1.35)), Vector3(b.rng.randf_range(-0.25, 0.25), -0.012, 0)))
	var boxes: int = maxi(1, ceili(len_m / 1.2))
	for k: int in boxes:
		var f: Transform3D = at.call((k + 0.5) * len_m / boxes)
		solids.append([Transform3D(f.basis, f.origin + Vector3(0, 0.4, 0)), Vector3(0.95, 0.9, len_m / boxes + 0.25)])
	return _bake(b)


static func _build_shards(v: int) -> ArrayMesh:
	var b := _b(80 + v)
	for k: int in 7:
		var a: float = k * 2.3 + v
		var r: float = 0.12 + 0.1 * k
		var s: float = lerpf(1.0, 0.35, k / 6.0)
		b.add("slab", _slab(k + v * 3, 0.16), Transform3D(Basis.from_euler(Vector3(b.rng.randf_range(0.5, 1.25), a, b.rng.randf_range(-0.3, 0.3))) * Basis.from_scale(Vector3(s * 0.75, 1.0, s)), Vector3(cos(a) * r, s * 0.2, sin(a) * r)), b.rng.randf(), 0.0)
	_mound(b, Vector3(0, -0.012, 0), 0.85, 0.22, 30 + v, Vector3(1.2, 1, 0.9))
	return _bake(b)


static func _build_marker() -> ArrayMesh:
	var b := _b(91)
	_pole(b, DARK, Vector3(0, -0.5, 0), Vector3(0, 2.05, 0), 0.038, 0.026)
	b.add("paint:#a33a26", KitMesh.lathe(PackedVector3Array([Vector3(0.033, 0, 1), Vector3(0.035, 0.01, 0), Vector3(0.033, 0.2, 0), Vector3(0.031, 0.21, 1)]), 7), KitMesh.xf(Vector3(0, 1.36, 0)))
	_mound(b, Vector3(0, -0.02, 0), 0.34, 0.15, 17)
	return _bake(b)


static func _build_mooring() -> ArrayMesh:
	var b := _b(95)
	for sd: float in [-1.0, 1.0]:
		var x: float = sd * 1.1
		_pole(b, DARK, Vector3(x, -0.6, 0.05 * sd), Vector3(x + 0.05 * sd, 1.02, 0.05 * sd), 0.115, 0.1, 10)
		b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.106, 0, 1), Vector3(0.112, 0.01, 0.5), Vector3(0.11, 0.05, 0.5), Vector3(0.104, 0.06, 1)]), 10), KitMesh.xf(Vector3(x + 0.045 * sd, 0.9, 0.05 * sd)))
		_coil(b, Vector3(x + 0.03 * sd, 0.55, 0.05 * sd), 0.1, 5)
		b.add("snow", _dome(41, 12, 4), Transform3D(Basis.from_scale(Vector3(0.115, 0.07, 0.115)), Vector3(x + 0.05 * sd, 1.015, 0.05 * sd)))
		_mound(b, Vector3(x, -0.012, 0), 0.42, 0.17, 43 + int(sd))
	_rope(b, Vector3(-1.02, 0.62, 0), Vector3(1.02, 0.6, 0.05), 0.36, 0.019)
	# a coil let fall on the ice
	for k: int in 4:
		b.add(ROPE, KitMesh.lathe(PackedVector3Array([Vector3(0.17, 0.0, 0), Vector3(0.188, 0.018, 1), Vector3(0.206, 0.0, 0)]), 14), KitMesh.xf(Vector3(0.5 + 0.02 * (k % 2), k * 0.024, 0.42 + 0.015 * (k % 3)), Vector3(2.0 * (k % 3), 0, 0)))
	return _bake(b)


static func _build_windbreak() -> ArrayMesh:
	var b := _b(101)
	for sx: float in [-1.0, 1.0]:
		_box(b, DARK, Vector3(0.1, 2.3, 0.1), Vector3(sx * 1.2, 0.8, 0.58), Vector3.ZERO, 0.014)
		_box(b, DARK, Vector3(0.1, 2.05, 0.1), Vector3(sx * 1.2, 0.68, -0.62), Vector3.ZERO, 0.014)
		_box(b, DARK, Vector3(0.07, 0.09, 1.3), Vector3(sx * 1.2, 1.86, -0.02), Vector3(-11, 0, 0))
		for k: int in 7:  # side boards, one gone
			if sx > 0.0 and k == 5:
				continue
			_slat(b, OLD, Vector3(0.024, 0.2, 1.3), Vector3(sx * 1.235, 0.16 + k * 0.232, -0.02), Vector3(b.rng.randf_range(-1.6, 1.6), 0, 0))
	_box(b, DARK, Vector3(2.5, 0.1, 0.08), Vector3(0, 1.93, 0.58))
	for k: int in 12:
		_slat(b, OLD if k % 4 else PALE, Vector3(0.19, 1.75 + 0.08 * (k * 5 % 3), 0.024), Vector3(-1.12 + k * 0.204, 0.85, -0.655), Vector3(0, 0, b.rng.randf_range(-1.3, 1.3)))
	for k: int in 6:  # the roof: boards along it, one slipped
		var z: float = -0.72 + k * 0.265
		_slat(b, OLD, Vector3(2.78, 0.026, 0.28), Vector3(0.12 if k == 4 else 0.0, 1.8 + (z + 0.7) * 0.194 + 0.012 * (k % 2), z), Vector3(-11, 2.5 if k == 4 else 0.0, 0))
	b.add("snow", _dome(111, 16, 5), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-11.0)) * Basis.from_scale(Vector3(1.32, 0.2, 0.62)), Vector3(-0.08, 1.91, -0.12)))
	# inside: a seat, a crate, a net on a peg
	_box(b, OLD, Vector3(2.2, 0.05, 0.36), Vector3(0, 0.46, -0.42), Vector3.ZERO, 0.01)
	for sx: float in [-0.8, 0.8]:
		_box(b, DARK, Vector3(0.08, 0.5, 0.3), Vector3(sx, 0.21, -0.42))
	_box(b, PALE, Vector3(0.5, 0.34, 0.38), Vector3(-0.72, 0.17, 0.16), Vector3(0, 18, 0), 0.012)
	for k: int in 2:
		_slat(b, DARK, Vector3(0.52, 0.05, 0.4), Vector3(-0.72, 0.09 + k * 0.17, 0.16), Vector3(0, 18, 0))
	_rope(b, Vector3(-0.9, 1.45, -0.6), Vector3(0.1, 1.4, -0.6), 0.22, 0.012)
	b.rod(IRON, Vector3(0.78, 1.93, 0.52), Vector3(0.78, 1.5, 0.3), 0.005, 3)
	_lantern(b, Vector3(0.78, 1.24, 0.3), true, 1.2)
	_mound(b, Vector3(-1.45, -0.02, -0.2), 0.8, 0.5, 51, Vector3(0.75, 1, 1.3))
	_mound(b, Vector3(0.3, -0.02, -1.35), 1.5, 0.5, 52, Vector3(1, 1, 0.45))
	_mound(b, Vector3(1.45, -0.02, 0.0), 0.6, 0.32, 53, Vector3(0.7, 1, 1.4))
	return _bake(b)


## A small ferry boat on iron runners, frozen in: clinker planks, ribs, two thwarts, oars. Bow at +Z.
static func _build_boat() -> ArrayMesh:
	var b := _b(121)
	const SEC := 9
	const STR := 5
	var pt := func(i: int, j: int) -> Vector3:  # section i (stern to stem), strake edge j (keel to gunwale)
		var u: float = float(i) / SEC
		var t: float = float(j) / STR
		var full: float = 1.0 - pow(maxf(u - 0.42, 0.0) / 0.58, 2.3)
		full *= 1.0 - 0.3 * pow(maxf(0.42 - u, 0.0) / 0.42, 2.0)
		var half: float = 0.69 * full * pow(sin(minf(t * 1.12 + 0.02, 1.0) * PI * 0.5), 0.72) + 0.012
		var sheer: float = 0.13 * pow(absf(u - 0.4) / 0.6, 2.0) * (1.6 if u > 0.4 else 0.6)
		var keel: float = 0.2 * pow(maxf(u - 0.7, 0.0) / 0.3, 2.0)
		return Vector3(half, lerpf(0.24 + keel, 0.74 + sheer, t), lerpf(-1.95, 2.0, u) + 0.2 * t * pow(u, 6.0))
	for sd: float in [-1.0, 1.0]:
		for inner: int in 2:
			for j: int in (STR if inner == 0 else 2):
				var v := PackedVector3Array()
				var n := PackedVector3Array()
				var c := PackedColorArray()
				var uv := PackedVector2Array()
				var idx := PackedInt32Array()
				for i: int in SEC + 1:
					var p0: Vector3 = pt.call(i, j if inner == 0 else j * 2)
					var p1: Vector3 = pt.call(i, j + 1 if inner == 0 else [2, STR][j])
					var side: Vector3 = Vector3(p1.y - p0.y, -(p1.x - p0.x), 0.0).normalized()
					if inner == 1:  # smooth inside
						side = -side
						p0 += side * 0.022
						p1 += side * 0.022
					else:  # each plank laps over the one below it
						p0 += side * 0.02
						p1 += side * 0.004
					for q: Vector3 in [p0, p1]:
						v.append(q * Vector3(sd, 1, 1))
						n.append(side * Vector3(sd, 1, 1))
						c.append(Color(1.0 if (q == p0) == (inner == 0) else 0.0, 0.55 if inner == 1 else (0.6 if q == p1 else 1.0), 0.5))
						uv.append(Vector2(q.z, q.y))
					if i > 0:
						var a: int = i * 2 - 2
						for t: Array in [[a, a + 1, a + 3], [a, a + 3, a + 2]]:
							KitMesh._emit_tri(idx, t[0], t[1], t[2], v[t[0]], v[t[1]], v[t[2]], n[a])
				b.add("paint:#3f5866" if j == STR - 1 and inner == 0 else OLD, [v, n, c, uv, idx], Transform3D.IDENTITY, 0.2 + 0.13 * j + 0.05 * sd)
		# gunwale
		for i: int in SEC:
			var p: Vector3 = pt.call(i, STR)
			var q: Vector3 = pt.call(i + 1, STR)
			_stick(b, DARK, p * Vector3(sd, 1, 1), q * Vector3(sd, 1, 1), 0.03)
		# runners
		_box(b, DARK, Vector3(0.07, 0.12, 3.3), Vector3(sd * 0.42, 0.09, -0.15), Vector3.ZERO, 0.014)
		_slat(b, IRON, Vector3(0.05, 0.03, 3.36), Vector3(sd * 0.42, 0.018, -0.15))
		_box(b, DARK, Vector3(0.07, 0.1, 0.5), Vector3(sd * 0.42, 0.18, 1.68), Vector3(-32, 0, 0), 0.014)
		for z: float in [-1.2, -0.1, 1.0]:
			_slat(b, DARK, Vector3(0.06, 0.28, 0.07), Vector3(sd * 0.42, 0.24, z), Vector3(0, 0, sd * 6.0))
	# stern board, stem, keel
	_box(b, OLD, Vector3(0.94, 0.42, 0.04), Vector3(0, 0.58, -1.94), Vector3(-4, 0, 0))
	_slat(b, OLD, Vector3(0.5, 0.2, 0.04), Vector3(0, 0.34, -1.93), Vector3(-4, 0, 0))
	_box(b, DARK, Vector3(0.07, 0.75, 0.1), Vector3(0, 0.72, 2.1), Vector3(14, 0, 0), 0.016)
	_slat(b, DARK, Vector3(0.06, 0.1, 3.5), Vector3(0, 0.22, -0.2))
	for i: int in [2, 4, 6]:  # ribs
		for sd: float in [-1.0, 1.0]:
			for j: int in range(1, STR):
				var p: Vector3 = pt.call(i, j)
				var q: Vector3 = pt.call(i, j + 1)
				_stick(b, DARK, (p - Vector3(0.035, 0, 0)) * Vector3(sd, 1, 1), (q - Vector3(0.035, 0, 0)) * Vector3(sd, 1, 1), 0.02)
	_box(b, PALE, Vector3(1.24, 0.035, 0.24), Vector3(0, 0.62, -0.75))
	_box(b, PALE, Vector3(1.18, 0.035, 0.22), Vector3(0, 0.62, 0.55))
	for sd: float in [-1.0, 1.0]:  # oars laid in her
		_pole(b, PALE, Vector3(sd * 0.2, 0.67, -1.6), Vector3(sd * 0.3, 0.72, 1.15), 0.021, 0.019, 5)
		_slat(b, PALE, Vector3(0.12, 0.014, 0.52), Vector3(sd * 0.31, 0.725, 1.35), Vector3(-1, 3, sd * 8))
	# snow in her and against her
	b.add("snow", _dome(131, 14, 5), Transform3D(Basis.from_scale(Vector3(0.62, 0.3, 1.0)), Vector3(0, 0.4, -1.05)))
	b.add("snow", _dome(133, 12, 4), Transform3D(Basis.from_scale(Vector3(0.45, 0.22, 0.8)), Vector3(0, 0.42, 1.0)))
	b.add("snow", _dome(135, 14, 5), Transform3D(Basis.from_scale(Vector3(0.75, 0.4, 1.9)), Vector3(-0.75, -0.02, -0.5)))
	b.add("snow", _dome(137, 12, 4), Transform3D(Basis.from_scale(Vector3(0.5, 0.2, 1.2)), Vector3(0.6, -0.02, 0.4)))
	b.add("slab", _slab(4, 0.16), Transform3D(Basis.from_euler(Vector3(0.5, 0.3, 0.4)), Vector3(0.75, 0.05, 1.35)), 0.4, 0.0)
	b.add("slab", _slab(6, 0.14), Transform3D(Basis.from_euler(Vector3(-0.4, 1.3, -0.5)) * Basis.from_scale(Vector3.ONE * 0.7), Vector3(-0.35, 0.05, 2.15)), 0.7, 0.0)
	return _bake(b)


# --- The shore ----------------------------------------------------------------------------------------------------

## How high the snow bank stands r metres from the middle of an ice (ice.gd _make_bank(), without its noise).
static func _bank_y(r: float, ice_radius: float) -> float:
	return 0.32 * smoothstep(-0.3, 1.5, r - ice_radius) - 0.09 * smoothstep(1.5, 2.4, r - ice_radius)


static func _free_angle(rng: RandomNumberGenerator, taken: Array[float], room: Array[float], ice_radius: float, half: float) -> float:
	var a: float = 0.0
	for turn: int in 24:
		a = rng.randf() * TAU
		var ok: bool = true
		for i: int in taken.size():
			ok = ok and absf(angle_difference(a, taken[i])) * ice_radius > room[i] + half
		if ok:
			break
	taken.append(a)
	room.append(half)
	return a


## Puts a thing on the shore at angle a, facing the middle (turned by yaw), and adds its boxes to solids.
static func _place(n: Node3D, solids: Array, what: Node3D, a: float, r: float, yaw: float, tilt: Vector3 = Vector3.ZERO, sink: float = 0.0) -> void:
	var out := Vector3(cos(a), 0, sin(a))
	var face := Basis(Vector3.UP, atan2(-out.x, -out.z) + yaw) * Basis.from_euler(tilt)
	what.transform = Transform3D(face * Basis.from_scale(what.scale), out * r + Vector3(0, _bank_y(r, n.get_meta("ice_radius")) + sink, 0))
	n.add_child(what)
	for s: Array in what.get_meta("solid", []):
		var t: Transform3D = what.transform * (s[0] as Transform3D)
		solids.append([Transform3D(t.basis.orthonormalized(), t.origin), (s[1] as Vector3) * what.scale.x])
