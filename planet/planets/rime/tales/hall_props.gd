extends RefCounted
## [rime-hall] Everything that stands on the ice in "The midwinter hall": the sawn blocks and their marks,
## the camp's things, and the hall itself, course by course. Static functions only; each returns a Node3D
## with its foot at the origin (y = 0 is the ice, +z forward, metres). Meshes and materials are shared.
##   block(kind) mark(kind, filled) stake() rough(size) hole(filled) kerb(half) bell() sign_board()
##   hall(stage) course(stage) set_hall_light(node, k) set_lamp_light(node, i, k) lamp_spots() lamp(lit)
##   table() dress(ice_radius, seed)
## A solid thing has meta "solid": Array of [Transform3D, Vector3 size], boxes in the node's own frame.
## The hall holds no lamps before stage 9: put lamp() on lamp_spots() and light the walls with
## set_lamp_light() as each is lit. hall(9) brings its five lamps itself (children Lamp0..Lamp4).

const ICE_SHADER := preload("res://planet/planets/rime/tales/hall_ice.gdshader")
const MARK_SHADER := preload("res://planet/planets/rime/tales/hall_mark.gdshader")
const STAGES: int = 9
const WARM := Color(1.0, 0.68, 0.36)
const TIMBER := "wood:#8f6a47"
const TIMBER2 := "wood:#664a33"
const ROPE := "paint:#a08a60"
const LIFT: float = 0.02            # marks lie this far above the ice

# The hall's measures.
const BASE_H: float = 0.35           # the footing's top
const COURSE_H: float = 0.55
const WALL_COURSES: int = 4
const WALL_TOP: float = 2.55       # hall_ice.gdshader knows it too
const IN_X: float = 3.2              # the side walls' inner and outer faces
const OUT_X: float = 3.9
const IN_Z: float = 5.8              # the end walls'
const OUT_Z: float = 6.5
const VAULT_C: float = 1.0          # how far past the middle the vault's arcs are struck: a pointed arch
const FRAME_Z: float = 5.6           # the first and last rib; six ribs, five bays
const BAY: float = 2.24
const DOOR := {"cx": 0.0, "hw": 1.3, "sill": 0.0, "spring": 2.0, "rise": 1.65}
const LAMPS: Array[Vector3] = [Vector3(-2.5, 0, 3.36), Vector3(2.5, 0, 3.36), Vector3(-2.5, 0, -1.12), Vector3(2.5, 0, -1.12), Vector3(0, 0, -4.7)]
const FAKED: int = 1 << 9             # the hall's ice: its shader works the lamps out, the real ones leave it be
const LAMP_Y: float = 1.42           # the flame above a lamp's foot

static var _made: Dictionary = {}


# --- Ice, block by block -----------------------------------------------------------------------

## Gathers chamfered blocks of ice into one surface for hall_ice.gdshader.
class IceMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var k := PackedFloat32Array()
	var idx := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	# what the next blocks are like
	var through: float = 0.8
	var clear: float = 0.0
	var snow: float = 0.8
	var carve: float = 0.0
	var of_hall: float = 0.0
	var seed_v: float = 0.5

	func _init(s: int = 1) -> void:
		rng.seed = s

	func like(p_through: float, p_clear: float = 0.0, p_snow: float = 0.8) -> void:
		through = p_through
		clear = p_clear
		snow = p_snow

	func _vert(p: Vector3, nn: Vector3, ch: float, ao: float, u: Vector2, size: Vector2) -> int:
		v.append(p)
		n.append(nn)
		c.append(Color(ch, ao, seed_v, through))
		uv.append(u)
		uv2.append(size)
		k.append_array([clear, snow, carve, of_hall])
		return v.size() - 1

	## A flat face; `out` is roughly outwards. Four corners get edge coordinates, more a middle.
	func face(p: PackedVector3Array, out: Vector3, ch: float = 0.0, ao: PackedFloat32Array = PackedFloat32Array()) -> void:
		var m: int = p.size()
		var nn := Vector3.ZERO
		for i: int in m:
			nn += p[i].cross(p[(i + 1) % m])
		if nn.length_squared() < 1e-12:
			return
		nn = nn.normalized()
		var turned: bool = nn.dot(out) < 0.0
		if turned:
			nn = -nn
		var size := Vector2.ZERO
		if m == 4 and ch < 0.5:
			size = Vector2(maxf(p[0].distance_to(p[1]), p[3].distance_to(p[2])), maxf(p[1].distance_to(p[2]), p[0].distance_to(p[3])))
		const CORNERS: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		var at: int = v.size()
		for i: int in m:
			_vert(p[i], nn, ch, ao[i] if i < ao.size() else 1.0, CORNERS[i] if m == 4 else Vector2(0.5, 0.5), size)
		for i: int in range(1, m - 1):
			idx.append_array([at, at + i, at + i + 1] if turned else [at, at + i + 1, at + i])

	static func inset(p: PackedVector3Array, by: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		var m: int = p.size()
		for i: int in m:
			var a: Vector3 = (p[(i + m - 1) % m] - p[i]).normalized()
			var b: Vector3 = (p[(i + 1) % m] - p[i]).normalized()
			out.append(p[i] + (a + b) * by / maxf(a.cross(b).length(), 0.35))
		return out

	## A block between two outlines of as many corners (convex, the same way round), chamfered round both.
	## sides: which of the faces between them are seen (bit i: corners i, i+1); ends: 1 = a, 2 = b,
	## 4 = only their chamfers, the ends themselves are hidden.
	func loft(a: PackedVector3Array, b: PackedVector3Array, ch: float = 0.03, sides: int = 0xFFFF, ends: int = 3) -> void:
		seed_v = rng.randf()
		var m: int = a.size()
		var mid := Vector3.ZERO
		var short: float = INF
		for i: int in m:
			mid += a[i] + b[i]
			short = minf(short, minf(a[i].distance_to(a[(i + 1) % m]) , b[i].distance_to(b[(i + 1) % m])))
		mid /= m * 2.0
		var fr: Array[PackedVector3Array] = [a, b]
		var ring: Array[PackedVector3Array] = []
		for e: int in 2:
			var p: PackedVector3Array = fr[e]
			var o: PackedVector3Array = fr[1 - e]
			var cut: float = minf(ch, maxf(short, 0.02) * 0.3)
			var r := PackedVector3Array()
			for i: int in m:
				r.append(p[i] + (o[i] - p[i]).normalized() * cut)
			ring.append(r)
			if ends & (1 << e) == 0:
				continue
			var q: PackedVector3Array = inset(p, cut)
			var pm := Vector3.ZERO
			for x: Vector3 in p:
				pm += x / m
			if ends & 4 == 0:
				face(q, pm - mid)
			for i: int in m:
				var j: int = (i + 1) % m
				face(PackedVector3Array([q[i], q[j], r[j], r[i]]), (q[i] + r[j]) * 0.5 - mid, 1.0)
		for i: int in m:
			if sides & (1 << i):
				var j: int = (i + 1) % m
				face(PackedVector3Array([ring[0][i], ring[0][j], ring[1][j], ring[1][i]]), (ring[0][i] + ring[1][j]) * 0.5 - mid)

	## An upright block: size, the middle of its foot; top: how much its head is drawn in.
	func upright(size: Vector3, foot: Vector3, top: float = 1.0, ch: float = 0.03, yaw: float = 0.0, ends: int = 3, sides: int = 0xFFFF) -> void:
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		var bs := Basis(Vector3.UP, yaw)
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			a.append(foot + bs * Vector3(s.x * size.x * 0.5, 0, s.y * size.z * 0.5))
			b.append(foot + bs * Vector3(s.x * size.x * 0.5 * top, size.y, s.y * size.z * 0.5 * top))
		loft(a, b, ch, sides, ends)

	func tris() -> int:
		@warning_ignore("integer_division")
		return idx.size() / 3

	func add(o: IceMesh) -> void:
		var at: int = v.size()
		v.append_array(o.v)
		n.append_array(o.n)
		c.append_array(o.c)
		uv.append_array(o.uv)
		uv2.append_array(o.uv2)
		k.append_array(o.k)
		var j: int = idx.size()
		idx.append_array(o.idx)
		for i: int in range(j, idx.size()):
			idx[i] += at

	func commit() -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_CUSTOM0] = k
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		return m


static func _once(key: String, make: Callable) -> Variant:
	if not _made.has(key):
		_made[key] = make.call()
	return _made[key]


static func _ice_mat() -> ShaderMaterial:
	return _once("mat:ice", func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = ICE_SHADER
		var at := PackedVector3Array()
		for p: Vector3 in LAMPS:
			at.append(p + Vector3(0, LAMP_Y, 0))
		m.set_shader_parameter("lamp_at", at)
		return m)


static func _ice_node(mesh: Mesh, nm: String = "Ice") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = _ice_mat()
	return mi


## The kit's parts as one node with their materials on the mesh. make(b) fills the builder.
static func _kit(key: String, make: Callable, powered: bool = false) -> MeshInstance3D:
	var mesh: ArrayMesh = _once("kit:%s:%s" % [key, powered], func() -> ArrayMesh:
		var b := KitMesh.Builder.new(absi(hash(key)), {"main": "#e8eef2", "accent": "navy"}, "repaired")
		make.call(b)
		var tmp: MeshInstance3D = KitMesh.instance(b, "repaired", powered)
		var m: ArrayMesh = tmp.mesh
		for s: int in m.get_surface_count():
			m.surface_set_material(s, tmp.get_surface_override_material(s))
		tmp.free()
		return m)
	var mi := MeshInstance3D.new()
	mi.name = "Kit"
	mi.mesh = mesh
	return mi


## A picture lying on the ice: hall_mark.gdshader. half: the shape's half size, pad: room round it.
static func _decal(mode: int, half: Vector2, pad: float, opts: Dictionary = {}, nm: String = "Mark") -> MeshInstance3D:
	var mesh: ArrayMesh = _once("decal:%s:%.2f" % [half, pad], func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var e: Vector2 = half + Vector2.ONE * pad
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_normal(Vector3.UP)
			st.set_uv(q * e)
			st.set_uv2(half)
			st.add_vertex(Vector3(q.x * e.x, 0, q.y * e.y))
		return st.commit())
	var mat: ShaderMaterial = _once("mat:%d:%s" % [mode, opts], func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = MARK_SHADER
		m.set_shader_parameter("mode", mode)
		m.render_priority = {4: -3, 6: -2, 5: -2, 1: -1}.get(mode, 0)
		for o: String in opts:
			m.set_shader_parameter(o, opts[o])
		return m)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.position.y = LIFT + 0.002 * mat.render_priority
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The kit's box and cylinder with one plain chamfer: a fifth of the triangles, enough for small things.
static func _bx(b: KitMesh.Builder, key: String, size: Vector3, t: Transform3D, bevel: float = 0.01) -> void:
	b.add(key, _once("bx:%.3v:%.3f" % [size, bevel], func() -> Array:
		var m := IceMesh.new()
		var la: int = size.min_axis_index()  # chamfered round its two broad faces
		var u := Vector3.ZERO
		var v := Vector3.ZERO
		var w := Vector3.ZERO
		u[(la + 1) % 3] = size[(la + 1) % 3] * 0.5
		v[(la + 2) % 3] = size[(la + 2) % 3] * 0.5
		w[la] = size[la] * 0.5
		m.loft(PackedVector3Array([-u - v - w, u - v - w, u + v - w, -u + v - w]), PackedVector3Array([-u - v + w, u - v + w, u + v + w, -u + v + w]), bevel)
		return [m.v, m.n, m.c, m.uv, m.idx]), t)


static func _cy(b: KitMesh.Builder, key: String, r: float, h: float, t: Transform3D, bevel: float = 0.01, sides: int = 8) -> void:
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 0.3), Vector3(r, h - bevel, 0.6), Vector3(r - bevel, h, 1), Vector3(0, h, 0)]), sides), t)


static func _box(at: Vector3, size: Vector3, turn := Basis()) -> Array:
	return [Transform3D(turn, at), size]


static func _things(nm: String, solid: Array = []) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	if not solid.is_empty():
		n.set_meta("solid", solid)
	return n


static func _light(at: Vector3, energy: float, reach: float, nm: String = "Light") -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = nm
	l.position = at
	l.light_color = WARM
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.light_cull_mask = 0xFFFFF & ~FAKED
	return l


# --- The board's pieces ------------------------------------------------------------------------

## A block's half size on the ice; the keystone's far end (-z) is narrower by KEY_TAPER.
const KEY_TAPER: float = 0.36
const BLOCK_H: float = 1.2

static func _half(kind: String) -> Vector2:
	return Vector2(0.85, 2.05) if kind == "long" else Vector2(0.85, 0.85)


## One sawn block, its edges chipped here and there: rings of an outline from the foot to the top.
static func _sawn(kind: String, h: float, sd: int) -> IceMesh:
	var ice := IceMesh.new(sd)
	ice.like(0.6, 0.85 if kind == "key" else 0.25, 0.75)
	ice.seed_v = [0.31, 0.62, 0.17][["block", "long", "key"].find(kind)]
	var half: Vector2 = _half(kind)
	var base := PackedVector2Array()  # the outline, corners cut
	var corner: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var sides: Array[int] = []        # which side a stretch of outline belongs to, -1 a corner
	for s: int in 4:
		var p: Vector2 = corner[s] * half
		var q: Vector2 = corner[(s + 1) % 4] * half
		var d: Vector2 = (q - p).normalized()
		var ln: float = p.distance_to(q)
		var parts: int = maxi(5, roundi(ln / 0.34))
		for i: int in parts + 1:
			base.append(p + d * lerpf(0.05, ln - 0.05, float(i) / parts))
			sides.append(s if i < parts else -1)
	var m: int = base.size()
	var chip := PackedFloat32Array()
	var drop := PackedFloat32Array()
	for i: int in m:
		var deep: float = ice.rng.randf_range(0.02, 0.05)
		if ice.rng.randf() < 0.13:
			deep = ice.rng.randf_range(0.06, 0.11)
		chip.append(deep)
		drop.append(deep * ice.rng.randf_range(0.8, 1.6))
	var put := func(q: Vector2, y: float, inward: float) -> Vector3:
		var s := Vector2(q.x * (1.0 - inward / half.x), q.y * (1.0 - inward / half.y))
		if kind == "key":
			s.x *= 1.0 - KEY_TAPER * (0.5 - 0.5 * s.y / half.y)
		return Vector3(s.x, y, s.y)
	for i: int in m:
		var j: int = (i + 1) % m
		var out2: Vector2 = base[i] + base[j]
		var out := Vector3(out2.x, 0, out2.y)
		var foot: Array = [put.call(base[i], 0.0, 0.03), put.call(base[j], 0.0, 0.03), put.call(base[j], 0.05, 0.0), put.call(base[i], 0.05, 0.0)]
		ice.face(PackedVector3Array(foot), out, 1.0, PackedFloat32Array([0.45, 0.45, 0.6, 0.6]))
		var lo: Array = [foot[3], foot[2], put.call(base[j], h - drop[j], 0.0), put.call(base[i], h - drop[i], 0.0)]
		var at: int = ice.v.size()
		ice.face(PackedVector3Array(lo), out, 0.0, PackedFloat32Array([0.62, 0.62, 1.0, 1.0]))
		var up: Array = [lo[3], lo[2], put.call(base[j], h, chip[j]), put.call(base[i], h, chip[i])]
		ice.face(PackedVector3Array(up), out + Vector3.UP, 0.85)
		# the sides are one face each to the shader: edges only where the block ends
		if sides[i] >= 0:
			var s: int = sides[i]
			var a2: Vector2 = corner[s] * half
			var b2: Vector2 = corner[(s + 1) % 4] * half
			var ln2: float = a2.distance_to(b2)
			for e: int in 4:
				var q2: Vector2 = base[i] if e == 0 or e == 3 else base[j]
				ice.uv[at + e] = Vector2(a2.distance_to(q2) / ln2, ice.v[at + e].y / h)
				ice.uv2[at + e] = Vector2(ln2, h)
		else:
			for e: int in 4:
				ice.uv2[at + e] = Vector2.ZERO
				ice.c[at + e].r = 0.7
	# the top, a fan from its middle
	ice.carve = 1.0 if kind == "key" else 0.0
	var rim := PackedVector3Array()
	for i: int in m:
		rim.append(put.call(base[i], h, chip[i]))
	for i: int in m:
		var j2: int = (i + 1) % m
		var at2: int = ice.v.size()
		ice.face(PackedVector3Array([Vector3(0, h, 0), rim[i], rim[j2]]), Vector3.UP)
		for e: int in 3:
			var w: Vector3 = ice.v[at2 + e]
			ice.uv[at2 + e] = Vector2(0.5 + w.x / half.x * 0.5, 0.5 + w.z / half.y * 0.5)
			ice.uv2[at2 + e] = half * 2.0
	return ice


## A sawn ice block: "block" (one cell), "long" (two cells, along z) or "key" (the keystone).
## Child "Glow": the hint's soft light round its foot, hidden.
static func block(kind: String) -> Node3D:
	var half: Vector2 = _half(kind)
	var n: Node3D = _things("Block", [_box(Vector3(0, BLOCK_H * 0.5, 0), Vector3(half.x * 2.0, BLOCK_H, half.y * 2.0))])
	var mesh: ArrayMesh = _once("block:" + kind, func() -> ArrayMesh: return _sawn(kind, BLOCK_H, 41 + kind.length() * 7).commit())
	n.add_child(_ice_node(mesh))
	var opts: Dictionary = {"taper": KEY_TAPER} if kind == "key" else {}
	n.add_child(_decal(4, half, 0.7, opts, "Shade"))
	var g: Dictionary = {"tint": Color(0.62, 0.88, 1.0)}
	g.merge(opts)
	var glow: MeshInstance3D = _decal(3, half, 0.8, g, "Glow")
	glow.visible = false
	n.add_child(glow)
	return n


## Where a block belongs: its outline in chalk and four iron pins, their heads lit when it lies there.
static func mark(kind: String, filled: bool) -> Node3D:
	var half: Vector2 = _half(kind) + Vector2.ONE * 0.1
	var n: Node3D = _things("BlockMark")
	n.add_child(_decal(0, half, 0.3, {"taper": KEY_TAPER * 0.95} if kind == "key" else {}, "Chalk"))
	n.add_child(_kit("mark:" + kind, func(b: KitMesh.Builder) -> void:
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var w: float = 1.0 - (KEY_TAPER if kind == "key" and s.y < 0.0 else 0.0)
			var p := Vector3(s.x * (half.x * w + 0.09), 0, s.y * (half.y + 0.09))
			_cy(b, "dark_steel", 0.075, 0.03, KitMesh.xf(p), 0.01, 8)
			_cy(b, "rusty", 0.032, 0.26, KitMesh.xf(p), 0.006, 7)
			_cy(b, "trim:warm", 0.05, 0.05, KitMesh.xf(p + Vector3(0, 0.25, 0)), 0.014, 8), filled))
	return n


## An iron stake frozen into the ice, about a metre: it stops a sliding block.
static func stake() -> Node3D:
	var n: Node3D = _things("Stake", [_box(Vector3(0, 0.5, 0), Vector3(0.5, 1.0, 0.5))])
	n.add_child(_kit("stake", func(b: KitMesh.Builder) -> void:
		_cy(b, "dark_steel", 0.15, 0.98, KitMesh.xf(Vector3(0, 0, 0)), 0.035, 12)
		_cy(b, "rusty", 0.185, 0.07, KitMesh.xf(Vector3(0, 0.72, 0)), 0.02, 12)
		_cy(b, "rusty", 0.2, 0.09, KitMesh.xf(Vector3(0, 0.93, 0)), 0.03, 12)
		_cy(b, "dark_steel", 0.3, 0.05, KitMesh.xf(Vector3(0, 0.05, 0)), 0.015, 12)
		for k: int in 6:
			b.add("steel", KitMesh.bolt(0.026, 0.03), KitMesh.xf(Vector3(cos(k * TAU / 6) * 0.24, 0.1, sin(k * TAU / 6) * 0.24)))
		var coil := PackedVector3Array()
		for k: int in 29:
			coil.append(Vector3(cos(k * TAU / 9.0) * 0.175, 0.4 + k * 0.0065, sin(k * TAU / 9.0) * 0.175))
		coil.append(Vector3(0.28, 0.4, 0.12))
		coil.append(Vector3(0.36, 0.12, 0.2))
		b.tube(ROPE, coil, 0.024, 5)
		b.add("snow", _heap(0.46, 0.11, 0.46, 3))))
	n.add_child(_decal(4, Vector2(0.3, 0.3), 0.7, {"strength": 0.8}, "Shade"))
	return n


## Trodden snow and grit frozen to the ice, where a block stops. size: its whole width and depth.
static func rough(size: Vector2) -> Node3D:
	var n: Node3D = _things("Rough")
	n.add_child(_decal(1, size * 0.5, 0.25, {}, "Snow"))
	return n


## A melt hole one cell wide; filled: a block lies in it, frozen in, flush with the ice.
static func hole(filled: bool) -> Node3D:
	var n: Node3D = _things("Hole")
	if not filled:
		n.add_child(_decal(2, Vector2(0.95, 0.95), 0.45, {}, "Water"))
		return n
	n.add_child(_decal(1, Vector2(1.0, 1.0), 0.3, {"strength": 0.9}, "Slush"))
	var mesh: ArrayMesh = _once("holefill", func() -> ArrayMesh:
		var ice := IceMesh.new(12)
		ice.like(0.5, 0.5, 0.3)
		ice.upright(Vector3(1.7, 0.05, 1.7), Vector3(0, -0.012, 0), 0.985, 0.03)
		return ice.commit())
	n.add_child(_ice_node(mesh))
	return n


## Heaped snow: a low dome with an uneven foot, for the kit's "snow".
static func _heap(rx: float, h: float, rz: float, sd: int) -> Array:
	return _once("heap:%.2f,%.2f,%.2f,%d" % [rx, h, rz, sd], func() -> Array:
		var noise := FastNoiseLite.new()
		noise.seed = sd
		noise.frequency = 0.9
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const N := 14
		var ring: Array[PackedVector3Array] = []
		for r: int in 5:
			ring.append(PackedVector3Array())
			var t: float = [0.0, 0.3, 0.6, 0.86, 1.06][r]
			for k: int in N:
				var a: float = TAU * k / N
				var w: float = 1.0 + 0.32 * noise.get_noise_2d(cos(a) * 1.3, sin(a) * 1.3)
				var y: float = h * (cos(minf(t, 1.0) * PI) * 0.5 + 0.5) * (1.0 + 0.35 * noise.get_noise_2d(cos(a) * t * 2.0 + 9.0, sin(a) * t * 2.0))
				ring[r].append(Vector3(cos(a) * rx * t * w, y if r < 4 else -0.03, sin(a) * rz * t * w))
		st.set_smooth_group(0)
		for r: int in 4:
			for k: int in N:
				var j: int = (k + 1) % N
				for p: Vector3 in [ring[r][k], ring[r + 1][k], ring[r + 1][j]] + ([] if r == 0 else [ring[r][k], ring[r + 1][j], ring[r][j]]):
					st.set_color(Color(0, 1, 0.5))
					st.set_uv(Vector2(p.x, p.z))
					st.add_vertex(p)
		st.index()
		st.generate_normals()
		var arr: Array = st.commit_to_arrays()
		return [arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], arr[Mesh.ARRAY_COLOR], arr[Mesh.ARRAY_TEX_UV], arr[Mesh.ARRAY_INDEX]])


## A long low bank of packed snow through pts (y = 0), tapered at both ends.
static func _berm(pts: PackedVector2Array, wide: float, h: float, sd: int) -> Array:
	var noise := FastNoiseLite.new()
	noise.seed = sd
	noise.frequency = 0.45
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	const ACROSS: Array[Vector2] = [Vector2(-1, -0.06), Vector2(-0.62, 0.55), Vector2(-0.12, 1.0), Vector2(0.4, 0.78), Vector2(1, -0.06)]
	var rows: Array[PackedVector3Array] = []
	var m: int = pts.size()
	for i: int in m:
		var d: Vector2 = (pts[mini(i + 1, m - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var s := Vector2(-d.y, d.x)
		var taper: float = clampf(minf(i, m - 1 - i) / 1.6, 0.12, 1.0)
		var row := PackedVector3Array()
		for a: Vector2 in ACROSS:
			var w: float = 1.0 + 0.35 * noise.get_noise_3d(pts[i].x, pts[i].y, a.x * 3.0)
			var q: Vector2 = pts[i] + s * a.x * wide * w * lerpf(0.6, 1.0, taper)
			row.append(Vector3(q.x, a.y * h * taper * w, q.y))
		rows.append(row)
	for i: int in m - 1:
		for j: int in ACROSS.size() - 1:
			for p: Vector3 in [rows[i][j], rows[i + 1][j + 1], rows[i + 1][j], rows[i][j], rows[i][j + 1], rows[i + 1][j + 1]]:
				st.set_color(Color(0, 1, 0.5))
				st.set_uv(Vector2(p.x, p.z))
				st.add_vertex(p)
	st.index()
	st.generate_normals()
	var arr: Array = st.commit_to_arrays()
	var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	if nn[m * 2].y < 0.0:  # drawn the other way round: turn it over
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		idx.reverse()
		arr[Mesh.ARRAY_INDEX] = idx
		for i: int in nn.size():
			nn[i] = -nn[i]
		arr[Mesh.ARRAY_NORMAL] = nn
	return [arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], arr[Mesh.ARRAY_COLOR], arr[Mesh.ARRAY_TEX_UV], arr[Mesh.ARRAY_INDEX]]


## A low kerb of packed snow round the board (half: the board's half size), low enough to walk over,
## with a gap of planks in the middle of each side.
static func kerb(half: Vector2) -> Node3D:
	var n: Node3D = _things("Kerb")
	n.add_child(_kit("kerb:%s" % half, func(b: KitMesh.Builder) -> void:
		var e: Vector2 = half + Vector2.ONE * 0.52
		const GAP: float = 0.95
		const R: float = 0.7
		for q: int in 4:  # each quarter runs from one gap round a corner to the next
			var sx: float = [1.0, -1.0, -1.0, 1.0][q]
			var sz: float = [1.0, 1.0, -1.0, -1.0][q]
			var pts := PackedVector2Array()
			var nx: int = maxi(2, roundi((e.x - R - GAP) / 0.8))
			for i: int in nx:
				pts.append(Vector2(sx * lerpf(GAP, e.x - R, float(i) / nx), sz * e.y))
			for i: int in 4:
				var a: float = PI * 0.5 * i / 3.0
				pts.append(Vector2(sx * (e.x - R + sin(a) * R), sz * (e.y - R + cos(a) * R)))
			var nz: int = maxi(2, roundi((e.y - R - GAP) / 0.8))
			for i: int in range(1, nz + 1):
				pts.append(Vector2(sx * e.x, sz * lerpf(e.y - R, GAP, float(i) / nz)))
			b.add("snow", _berm(pts, 0.42, 0.29, 7 + q))
		for s: int in 4:
			var bs := Basis(Vector3.UP, PI * 0.5 * s)
			var far: float = e.y if s % 2 == 0 else e.x
			for k: int in 3:
				var t := Transform3D(bs * Basis(Vector3.UP, b.rng.randf_range(-0.05, 0.05)), bs * Vector3((k - 1) * 0.42 + b.rng.randf_range(-0.03, 0.03), 0.035 + 0.004 * k, far))
				_bx(b, TIMBER if k != 1 else TIMBER2, Vector3(0.36, 0.05, 1.5 + b.rng.randf_range(-0.15, 0.2)), t, 0.012)))
	return n


## The camp bell on its timber frame. Child "Swing" turns about x at the axle: bell, clapper and rope.
static func bell() -> Node3D:
	var n: Node3D = _things("Bell", [_box(Vector3(0, 1.2, 0), Vector3(1.7, 2.4, 0.7))])
	n.add_child(_kit("bellframe", func(b: KitMesh.Builder) -> void:
		for s: float in [-1.0, 1.0]:
			_bx(b, TIMBER2, Vector3(0.17, 0.14, 1.25), KitMesh.xf(Vector3(s * 0.7, 0.07, 0)), 0.02)
			_bx(b, TIMBER, Vector3(0.16, 2.3, 0.16), KitMesh.xf(Vector3(s * 0.7, 1.2, 0)), 0.018)
			for z: float in [-1.0, 1.0]:
				b.rod(TIMBER2, Vector3(s * 0.7, 0.12, z * 0.52), Vector3(s * 0.7, 0.95, z * 0.05), 0.045, 6)
			b.rod(TIMBER2, Vector3(s * 0.66, 1.75, 0), Vector3(s * 0.3, 2.22, 0), 0.04, 6)
			_bx(b, "dark_steel", Vector3(0.2, 0.12, 0.2), KitMesh.xf(Vector3(s * 0.7, 2.02, 0)), 0.012)
			b.add("snow", _heap(0.34, 0.14, 0.5, 5), KitMesh.xf(Vector3(s * 0.72, 0, 0.1)))
		_bx(b, TIMBER, Vector3(1.85, 0.17, 0.2), KitMesh.xf(Vector3(0, 2.36, 0)), 0.02)
		for s: float in [-1.0, 1.0]:  # a little roof of boards over it
			_bx(b, TIMBER2, Vector3(2.0, 0.045, 0.5), KitMesh.xf(Vector3(0, 2.57, s * 0.2), Vector3(s * 32.0, 0, 0)), 0.01)
			_bx(b, "snow", Vector3(1.9, 0.07, 0.46), KitMesh.xf(Vector3(0, 2.63, s * 0.21), Vector3(s * 32.0, 0, 0)), 0.03)))
	var swing := Node3D.new()
	swing.name = "Swing"
	swing.position = Vector3(0, 2.02, 0)
	swing.add_child(_kit("bell", func(b: KitMesh.Builder) -> void:
		b.rod("dark_steel", Vector3(-0.68, 0, 0), Vector3(0.68, 0, 0), 0.028, 8)
		_bx(b, "dark_steel", Vector3(0.2, 0.13, 0.09), KitMesh.xf(Vector3(0, -0.08, 0)), 0.02)
		var p := PackedVector3Array([Vector3(0.255, -0.62, 1), Vector3(0.315, -0.66, 1), Vector3(0.325, -0.63, 1), Vector3(0.265, -0.5, 0.3),
			Vector3(0.225, -0.36, 0), Vector3(0.2, -0.24, 0), Vector3(0.15, -0.16, 0.5), Vector3(0.05, -0.13, 1), Vector3(0, -0.13, 1)])
		b.add("paint:#8c6a34", KitMesh.lathe(p, 18))
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.0, -0.3, 0), Vector3(0.18, -0.3, 0), Vector3(0.255, -0.62, 0)]), 14))
		b.rod("dark_steel", Vector3(0, -0.28, 0), Vector3(0, -0.66, 0), 0.016, 6)
		_cy(b, "dark_steel", 0.05, 0.1, KitMesh.xf(Vector3(0, -0.74, 0)), 0.03, 8)
		_bx(b, TIMBER2, Vector3(0.06, 0.07, 0.46), KitMesh.xf(Vector3(0.45, 0, 0.18)), 0.012)
		b.tube(ROPE, PackedVector3Array([Vector3(0.45, -0.02, 0.38), Vector3(0.455, -0.5, 0.385), Vector3(0.445, -1.0, 0.38), Vector3(0.45, -1.35, 0.38)]), 0.017, 5)
		_cy(b, ROPE, 0.035, 0.1, KitMesh.xf(Vector3(0.45, -1.42, 0.38)), 0.02, 7)))
	n.add_child(swing)
	n.add_child(_decal(4, Vector2(0.75, 0.55), 0.6, {"strength": 0.6}, "Shade"))
	return n


## A board on a post: an arrow that goes round, carved into it. Start again.
static func sign_board() -> Node3D:
	var n: Node3D = _things("SignBoard", [_box(Vector3(0, 0.75, 0), Vector3(1.0, 1.5, 0.3))])
	n.add_child(_kit("sign", func(b: KitMesh.Builder) -> void:
		_bx(b, TIMBER2, Vector3(0.13, 1.5, 0.11), KitMesh.xf(Vector3(0, 0.75, -0.06)), 0.015)
		var lean := KitMesh.xf(Vector3(0, 1.08, 0.03), Vector3(-14, 0, 0))
		for k: int in 3:
			_bx(b, TIMBER, Vector3(0.96 - 0.03 * (k % 2), 0.245, 0.05), lean * KitMesh.xf(Vector3(0.01 * (k - 1), (k - 1) * 0.25, 0)), 0.012)
		for x: float in [-0.36, 0.36]:
			_bx(b, TIMBER2, Vector3(0.08, 0.72, 0.035), lean * KitMesh.xf(Vector3(x, 0, -0.04)), 0.008)
			for y: float in [-0.25, 0.0, 0.25]:
				b.add("steel", KitMesh.bolt(0.014, 0.012), lean * KitMesh.xf(Vector3(x, y, 0.024), Vector3(90, 0, 0)))
		var cut := PackedVector3Array()
		for k: int in 15:
			var a: float = deg_to_rad(lerpf(55.0, -235.0, k / 14.0))
			cut.append(lean * Vector3(cos(a) * 0.22, sin(a) * 0.22, 0.022))
		b.tube("paint:#e9eef0", cut, 0.021, 5)
		var tip: Vector3 = Vector3(cos(deg_to_rad(-235.0)), sin(deg_to_rad(-235.0)), 0) * 0.22 + Vector3(0, 0, 0.022)
		b.tube("paint:#e9eef0", PackedVector3Array([lean * (tip + Vector3(-0.115, -0.005, 0)), lean * (tip + Vector3(0.03, 0.025, 0)), lean * (tip + Vector3(0.015, -0.12, 0))]), 0.021, 5)
		_bx(b, "snow", Vector3(0.94, 0.05, 0.1), lean * KitMesh.xf(Vector3(0, 0.39, 0)), 0.022)
		b.add("snow", _heap(0.42, 0.16, 0.36, 9))))
	n.add_child(_decal(4, Vector2(0.2, 0.15), 0.6, {"strength": 0.6}, "Shade"))
	return n


# --- The hall ----------------------------------------------------------------------------------

static func _y(course_no: int) -> float:
	return BASE_H + COURSE_H * course_no


## Half the width of an opening at height y (0: closed there): straight to its spring, then a pointed arch.
static func _open(o: Dictionary, y: float) -> float:
	var up: float = y - float(o["spring"])
	if y < float(o["sill"]) - 0.001 or up >= float(o["rise"]) - 0.001:
		return 0.0
	if up <= 0.0:
		return o["hw"]
	var c: float = _struck(o["hw"], o["rise"])
	return maxf(sqrt(maxf((float(o["hw"]) + c) ** 2 - up * up, 0.0)) - c, 0.0)


static func _struck(hw: float, rise: float) -> float:
	return (rise * rise - hw * hw) / (2.0 * hw)


## Half the width of an end wall at height y: the vault's outside with a little to spare.
static func _gable(y: float) -> float:
	if y <= WALL_TOP + 0.001:
		return OUT_X
	var r: float = OUT_X + VAULT_C
	return maxf(sqrt(maxf(r * r - (y - WALL_TOP) ** 2, 0.0)) - VAULT_C, 0.05)


## Courses k0..k1 of a wall. put(u, y, d) places a point: u along the wall, d through it (0 inside, 1 out).
static func _courses(ice: IceMesh, k0: int, k1: int, half: Callable, holes: Array, put: Callable, thick: float, shift: float) -> void:
	const LONG: float = 1.25
	for k: int in range(k0, k1):
		var ya: float = _y(k)
		var yb: float = _y(k + 1)
		var spans: Array[Vector4] = []  # left and right end at the foot, left and right end at the head
		var la: float = -float(half.call(ya))
		var lb: float = -float(half.call(yb))
		for o: Dictionary in holes:
			var ha: float = _open(o, ya + 0.01)
			var hb: float = _open(o, yb - 0.01)
			if ha <= 0.0 and hb <= 0.0:
				continue
			ha += 0.07
			hb = hb + 0.07 if hb > 0.12 else 0.0
			spans.append(Vector4(la, float(o["cx"]) - ha, lb, float(o["cx"]) - hb))
			la = float(o["cx"]) + ha
			lb = float(o["cx"]) + hb
		spans.append(Vector4(la, half.call(ya), lb, half.call(yb)))
		for s: Vector4 in spans:
			var cuts: Array[Vector2] = [Vector2(s.x, s.z)]
			var j: int = floori(minf(s.x, s.z) / LONG) - 1
			while j * LONG < maxf(s.y, s.w) + LONG:
				var u: float = (j + 0.5 * (k % 2) + shift) * LONG + (fposmod(sin(j * 12.9 + k * 78.2) * 437.5, 1.0) - 0.5) * 0.26
				if u > maxf(s.x, s.z) + 0.34 and u < minf(s.y, s.w) - 0.34:
					cuts.append(Vector2(u, u))
				j += 1
			cuts.append(Vector2(s.y, s.w))
			for i: int in cuts.size() - 1:
				var p: Vector2 = cuts[i]
				var q: Vector2 = cuts[i + 1]
				if q.x - p.x < 0.08 and q.y - p.y < 0.08:
					continue
				q.y = maxf(q.y, p.y + 0.06)
				q.x = maxf(q.x, p.x + 0.06)
				var out: float = 1.0 + ice.rng.randf_range(-0.014, 0.016)
				var inn: float = ice.rng.randf_range(-0.014, 0.014)
				var a := PackedVector3Array([put.call(p.x, ya, inn), put.call(q.x, ya, inn), put.call(q.y, yb, inn), put.call(p.y, yb, inn)])
				var b := PackedVector3Array([put.call(p.x, ya, out), put.call(q.x, ya, out), put.call(q.y, yb, out), put.call(p.y, yb, out)])
				ice.loft(a, b, 0.034, 4 | (8 if i == 0 else 0) | (2 if i == cuts.size() - 2 else 0))
	ice.through = thick


## A pointed arch of wedge stones. o0, o1: the ring's inside and outside measured from the opening's edge.
## put(x, y, d) as above.
static func _arch(ice: IceMesh, cx: float, spring: float, hw: float, rise: float, o0: float, o1: float, stones: int, put: Callable, ch: float = 0.03, sides: int = 0xF, from: float = 0.0) -> void:
	var c: float = _struck(hw, rise)
	var at := func(o: float, t: float, s: float) -> Vector2:
		var r: float = hw + c + o
		var a: float = t * acos(clampf(c / r, -1.0, 1.0))
		return Vector2(cx + s * (cos(a) * r - c), spring + sin(a) * r)
	for s: float in [-1.0, 1.0]:
		for i: int in stones:
			var t0: float = lerpf(from, 1.0, float(i) / stones)
			var t1: float = lerpf(from, 1.0, float(i + 1) / stones)
			var q: Array[Vector2] = [at.call(o0, t0, s), at.call(o1, t0, s), at.call(o1, t1, s), at.call(o0, t1, s)]
			var a := PackedVector3Array()
			var b := PackedVector3Array()
			for p: Vector2 in q:
				a.append(put.call(p.x, p.y, 0.0))
				b.append(put.call(p.x, p.y, 1.0))
			ice.loft(a, b, ch, sides)


## The stones round a window or door: jambs, arch and sill, proud of the wall on both faces.
static func _surround(ice: IceMesh, o: Dictionary, wide: float, stones: int, put: Callable, sill: bool = true, jambs: int = 2) -> void:
	var hw: float = o["hw"]
	var cx: float = o["cx"]
	_arch(ice, cx, o["spring"], hw, o["rise"], 0.0, wide, stones, put, 0.026, 8)
	for s: float in [-1.0, 1.0]:
		for i: int in jambs:
			var ya: float = lerpf(o["sill"], o["spring"], float(i) / jambs)
			var yb: float = lerpf(o["sill"], o["spring"], float(i + 1) / jambs)
			var a := PackedVector3Array()
			var b := PackedVector3Array()
			for p: Vector2 in [Vector2(hw, ya), Vector2(hw + wide, ya), Vector2(hw + wide, yb), Vector2(hw, yb)]:
				a.append(put.call(cx + s * p.x, p.y, 0.0))
				b.append(put.call(cx + s * p.x, p.y, 1.0))
			ice.loft(a, b, 0.026)
	if sill:
		var a2 := PackedVector3Array()
		var b2 := PackedVector3Array()
		var y: float = o["sill"]
		for p: Vector2 in [Vector2(-hw - wide - 0.06, y - 0.13), Vector2(hw + wide + 0.06, y - 0.13), Vector2(hw + wide + 0.06, y + 0.01), Vector2(-hw - wide - 0.06, y + 0.01)]:
			a2.append(put.call(cx + p.x, p.y, -0.06))
			b2.append(put.call(cx + p.x, p.y, 1.08))
		ice.loft(a2, b2, 0.026)


## Clear ice in a window: two panes with a slim upright and a bar between them.
static func _pane(ice: IceMesh, o: Dictionary, put: Callable, bars: int = 1) -> void:
	var hw: float = float(o["hw"]) + 0.03
	var spring: float = o["spring"]
	var c: float = _struck(hw, float(o["rise"]) + 0.03)
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	var edge := PackedVector2Array([Vector2(-hw, o["sill"]), Vector2(hw, o["sill"])])
	const N := 4
	for s: float in [1.0, -1.0]:
		for i: int in N + 1:
			var t: float = (float(i) if s > 0.0 else float(N - i)) / N
			if s < 0.0 and i == 0:
				continue
			var ang: float = t * acos(clampf(c / (hw + c), -1.0, 1.0))
			edge.append(Vector2(s * (cos(ang) * (hw + c) - c), spring + sin(ang) * (hw + c)))
	ice.like(1.0, 1.0, 0.0)
	ice.carve = 3.0
	for p: Vector2 in edge:
		a.append(put.call(float(o["cx"]) + p.x, p.y, 0.42))
		b.append(put.call(float(o["cx"]) + p.x, p.y, 0.58))
	ice.loft(a, b, 0.01, 0)
	ice.carve = 0.0
	ice.like(0.45, 0.2, 0.2)
	var bar := func(x0: float, x1: float, y0: float, y1: float) -> void:
		var pa := PackedVector3Array()
		var pb := PackedVector3Array()
		for p: Vector2 in [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]:
			pa.append(put.call(float(o["cx"]) + p.x, p.y, 0.3))
			pb.append(put.call(float(o["cx"]) + p.x, p.y, 0.7))
		ice.loft(pa, pb, 0.0)
	bar.call(-0.035, 0.035, float(o["sill"]), spring + float(o["rise"]) - 0.02)
	for k: int in bars:
		var y: float = lerpf(float(o["sill"]), spring, float(k + 1) / bars)
		bar.call(-hw, -0.036, y - 0.035, y + 0.035)
		bar.call(0.036, hw, y - 0.035, y + 0.035)


static func _side_windows() -> Array:
	var out: Array = []
	for b: int in 5:
		out.append({"cx": (b - 2) * BAY, "hw": 0.42, "sill": _y(1), "spring": _y(2), "rise": COURSE_H * 2.0})
	return out


## Three lights over the door, three tall ones behind the head of the table.
static func _front_lights() -> Array:
	return [{"cx": -0.98, "hw": 0.27, "sill": _y(8), "spring": _y(8) + 0.45, "rise": COURSE_H * 2.0 - 0.45},
		{"cx": 0.0, "hw": 0.3, "sill": _y(8), "spring": _y(9) + 0.35, "rise": COURSE_H * 2.0 - 0.35},
		{"cx": 0.98, "hw": 0.27, "sill": _y(8), "spring": _y(8) + 0.45, "rise": COURSE_H * 2.0 - 0.45}]


static func _back_lights() -> Array:
	return [{"cx": -1.5, "hw": 0.42, "sill": _y(2), "spring": _y(5), "rise": COURSE_H * 2.0},
		{"cx": 0.0, "hw": 0.5, "sill": _y(2), "spring": _y(7), "rise": COURSE_H * 2.0},
		{"cx": 1.5, "hw": 0.42, "sill": _y(2), "spring": _y(5), "rise": COURSE_H * 2.0}]


static func _put_side(s: float, proud: float = 0.0) -> Callable:
	return func(u: float, y: float, d: float) -> Vector3: return Vector3(s * lerpf(IN_X - proud, OUT_X + proud, d), y, u)


static func _put_end(s: float, from: float, to: float) -> Callable:
	return func(u: float, y: float, d: float) -> Vector3: return Vector3(u, y, s * lerpf(from, to, d))


static func _rib_z(i: int) -> float:
	return -FRAME_Z + BAY * i


## A tapering finial: a short shaft and a long point of clear ice.
static func _spire(ice: IceMesh, at: Vector3, w: float, shaft: float, point: float) -> void:
	ice.like(0.5, 0.45, 0.5)
	ice.upright(Vector3(w, shaft, w), at, 1.0, 0.04)
	ice.upright(Vector3(w * 1.28, 0.1, w * 1.28), at + Vector3(0, shaft, 0), 0.92, 0.03)
	ice.like(1.1, 1.0, 0.25)
	ice.upright(Vector3(w * 0.9, point, w * 0.9), at + Vector3(0, shaft + 0.1, 0), 0.12, 0.03, 0.0, 2)


static func _stage_ice(stage: int) -> IceMesh:
	return _once("stage:%d" % stage, func() -> IceMesh:
		var ice := IceMesh.new(900 + stage * 13)
		ice.of_hall = 1.0
		match stage:
			1:
				_footings(ice)
			2:
				_walls(ice, 0, 2)
			3:
				_walls(ice, 2, WALL_COURSES)
				for s: float in [-1.0, 1.0]:
					for o: Dictionary in _side_windows():
						ice.like(0.55, 0.35, 0.6)
						_surround(ice, o, 0.17, 3, _put_side(s, 0.06), true, 1)
			4:
				_door(ice)
			5:
				_buttresses(ice)
			6:
				for i: int in 6:
					ice.like(0.42, 0.3, 0.5)
					var z: float = _rib_z(i)
					_arch(ice, 0.0, WALL_TOP, IN_X, _vault_rise(), -0.27, 0.46, 9, _put_end(1.0, z - 0.17, z + 0.17), 0.05, 10)
			7:
				_vault(ice)
				_gables(ice)
			8:
				_finish(ice)
		return ice)


static func _vault_rise() -> float:
	return sqrt((IN_X + VAULT_C) ** 2 - VAULT_C ** 2)


static func _footings(ice: IceMesh) -> void:
	ice.like(0.3, 0.0, 0.9)
	for s: float in [-1.0, 1.0]:
		var zs: Array[float] = [-6.62, -5.0, -3.4, -1.7, 0.1, 1.8, 3.4, 5.0, 6.62]
		for i: int in zs.size() - 1:
			ice.upright(Vector3(0.98, BASE_H + ice.rng.randf_range(-0.015, 0.0), zs[i + 1] - zs[i] - 0.012), Vector3(s * 3.55, 0, (zs[i] + zs[i + 1]) * 0.5), 1.0, 0.045, 0.0, 2)
		for i: int in 6:
			var z: float = _butt_z(i)
			ice.upright(Vector3(0.72, BASE_H - 0.06, 0.84), Vector3(s * 4.38, 0, z), 0.96, 0.045, 0.0, 2)
	for x: float in [-2.44, -0.82, 0.82, 2.44]:  # the back
		ice.upright(Vector3(1.61, BASE_H, 0.98), Vector3(x * 0.93, 0, -6.15), 1.0, 0.045, 0.0, 2)
	for s: float in [-1.0, 1.0]:
		ice.upright(Vector3(1.2, BASE_H, 0.98), Vector3(s * 2.46, 0, 6.15), 1.0, 0.045, 0.0, 2)
		ice.upright(Vector3(0.84, BASE_H - 0.06, 0.62), Vector3(s * 3.3, 0, 6.9), 0.96, 0.045, 0.0, 2)


static func _walls(ice: IceMesh, k0: int, k1: int) -> void:
	for s: float in [-1.0, 1.0]:
		ice.like(0.85, 0.1, 0.8)
		_courses(ice, k0, k1, func(_y2: float) -> float: return IN_Z, _side_windows(), _put_side(s), 0.85, 0.12 * s)
		ice.like(0.85, 0.1, 0.8)
		_courses(ice, k0, k1, _gable, [DOOR] if s > 0.0 else _back_lights(), _put_end(s, IN_Z, OUT_Z), 0.85, 0.31 * s)


## The door's three rings of stones, each standing further out than the one inside it.
static func _door(ice: IceMesh) -> void:
	for r: int in 3:
		var o0: float = [0.0, 0.27, 0.52][r]
		var o1: float = [0.27, 0.52, 0.68][r]
		var put: Callable = _put_end(1.0, [5.72, 6.3, 6.4][r], [6.6, 6.78, 6.94][r])
		ice.like([0.95, 0.6, 0.4][r], [0.6, 0.35, 0.2][r], 0.7)
		_arch(ice, 0.0, DOOR["spring"], DOOR["hw"], DOOR["rise"], o0, o1, [7, 6, 8][r], put, 0.035, 10)
		if r == 2:
			break  # the hood rests on small corbels
		for s: float in [-1.0, 1.0]:
			for i: int in 3:
				var a := PackedVector3Array()
				var b := PackedVector3Array()
				for p: Vector2 in [Vector2(1.3 + o0, i * 0.6667), Vector2(1.3 + o1, i * 0.6667), Vector2(1.3 + o1, (i + 1) * 0.6667), Vector2(1.3 + o0, (i + 1) * 0.6667)]:
					a.append(put.call(s * p.x, p.y, 0.0))
					b.append(put.call(s * p.x, p.y, 1.0))
				ice.loft(a, b, 0.035)
	for s: float in [-1.0, 1.0]:
		ice.like(0.5, 0.3, 0.6)
		ice.upright(Vector3(0.24, 0.24, 0.5), Vector3(s * 1.9, 1.78, 6.62), 1.0, 0.04)


static func _butt_z(i: int) -> float:
	return -6.12 if i == 0 else (6.12 if i == 5 else _rib_z(i))


static func _buttresses(ice: IceMesh) -> void:
	for s: float in [-1.0, 1.0]:
		for i: int in 6:
			var z: float = _butt_z(i)
			var corner: bool = i == 0 or i == 5
			_buttress(ice, Vector3(s * (OUT_X - 0.04), 0, z), Vector3(s, 0, 0), 0.66 if corner else 0.56, 1.05 if corner else 0.62, 1.75 if corner else 1.15)
			_pillar(ice, s, _rib_z(i))
		_buttress(ice, Vector3(s * 3.3, 0, OUT_Z - 0.04), Vector3(0, 0, 1), 0.6, 0.75, 1.3)


## Two steps of stones against the outside of a wall, a sloped shoulder on each, a pinnacle on top.
static func _buttress(ice: IceMesh, at: Vector3, out: Vector3, w: float, shaft: float, point: float) -> void:
	var side: Vector3 = Vector3.UP.cross(out)
	var slab := func(far0: float, far1: float, y0: float, y1: float, wide: float) -> void:
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for p: Vector2 in [Vector2(0, y0), Vector2(far0, y0), Vector2(far1, y1), Vector2(0, y1)]:
			a.append(at + out * p.x + Vector3(0, p.y, 0) - side * wide * 0.5)
			b.append(at + out * p.x + Vector3(0, p.y, 0) + side * wide * 0.5)
		ice.loft(a, b, 0.04, 6)
	ice.like(0.36, 0.1, 1.0)
	slab.call(0.7, 0.69, BASE_H - 0.02, 0.9, w)
	slab.call(0.67, 0.68, 0.9, 1.45, w - 0.02)
	slab.call(0.7, 0.44, 1.45, 1.86, w + 0.03)
	ice.like(0.42, 0.15, 1.0)
	slab.call(0.42, 0.42, 1.86, 2.4, w - 0.1)
	slab.call(0.41, 0.42, 2.4, 2.95, w - 0.11)
	slab.call(0.5, 0.48, 2.95, 3.12, w - 0.02)
	_spire(ice, at + out * 0.22 + Vector3(0, 3.12, 0), 0.34, shaft, point)


## A slim half column against the inside of a wall, up to its rib.
static func _pillar(ice: IceMesh, s: float, z: float) -> void:
	const PLAN: Array[Vector2] = [Vector2(0, -0.25), Vector2(0.2, -0.25), Vector2(0.33, -0.12), Vector2(0.33, 0.12), Vector2(0.2, 0.25), Vector2(0, 0.25)]
	var ys: Array[float] = [0.0, 0.3, 0.42, 1.3, WALL_TOP - 0.34, WALL_TOP]
	var wide: Array[Vector2] = [Vector2(1.4, 1.4), Vector2(1.4, 1.0), Vector2(0.86, 0.86), Vector2(0.86, 0.86), Vector2(0.95, 1.35)]
	for i: int in wide.size():
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for p: Vector2 in PLAN:
			a.append(Vector3(s * (IN_X - p.x * wide[i].x), ys[i], z + p.y * wide[i].x))
			b.append(Vector3(s * (IN_X - p.x * wide[i].y), ys[i + 1], z + p.y * wide[i].y))
		ice.like(0.5, 0.55, 0.3)
		ice.loft(a, b, 0.022, 31, 7 if i > 0 and i < 4 else 3)


static func _vault(ice: IceMesh) -> void:
	const RINGS: int = 7
	var r: float = IN_X + VAULT_C
	var last: float = acos((0.48 + VAULT_C) / r)
	for s: float in [-1.0, 1.0]:
		for bay: int in 5:
			var z0: float = _rib_z(bay) + 0.17
			var z1: float = _rib_z(bay + 1) - 0.17
			for i: int in RINGS + 1:
				var kerb_ring: bool = i == RINGS
				var t0: float = last * (float(i) / RINGS if not kerb_ring else 0.972)
				var t1: float = last * (float(i + 1) / RINGS if not kerb_ring else 1.03)
				var o0: float = 0.0 if not kerb_ring else -0.07
				var o1: float = 0.36 if not kerb_ring else 0.52
				var cuts := PackedFloat32Array([0.0, 0.5, 1.0] if i % 2 == 0 else [0.0, 0.27 if (i + bay * 2) % 4 == 1 else 0.73, 1.0])
				for k: int in cuts.size() - 1:
					var za: float = lerpf(z0, z1, cuts[k])
					var zb: float = lerpf(z0, z1, cuts[k + 1])
					var lift: float = ice.rng.randf_range(-0.012, 0.018)
					var a := PackedVector3Array()
					var b := PackedVector3Array()
					# the inner face is the block's one end, the outer its other: both chamfered
					for q: Vector2 in [Vector2(t0, za), Vector2(t1, za), Vector2(t1, zb), Vector2(t0, zb)]:
						var dir := Vector2(cos(q.x), sin(q.x))
						a.append(Vector3(s * (dir.x * (r + o0) - VAULT_C), WALL_TOP + dir.y * (r + o0), q.y))
						b.append(Vector3(s * (dir.x * (r + o1 + lift) - VAULT_C), WALL_TOP + dir.y * (r + o1 + lift), q.y))
					ice.like(0.95 if not kerb_ring else 0.5, 0.35 if not kerb_ring else 0.3, 0.55)
					ice.loft(a, b, 0.03, 0 if i < RINGS - 1 else 10)


static func _gables(ice: IceMesh) -> void:
	for s: float in [-1.0, 1.0]:
		ice.like(0.95, 0.15, 0.8)
		var lights: Array = _front_lights() if s > 0.0 else _back_lights()
		_courses(ice, WALL_COURSES, 13, _gable, ([DOOR] if s > 0.0 else []) + lights, _put_end(s, IN_Z, OUT_Z), 0.95, 0.31 * s)
		for o: Dictionary in lights:
			ice.like(0.55, 0.35, 0.6)
			_surround(ice, o, 0.13 if s > 0.0 else 0.17, 4, _put_end(s, IN_Z - 0.06, OUT_Z + 0.07), true, 1 if s > 0.0 else 2)
		ice.like(0.4, 0.2, 1.0)  # the coping down both slopes
		_arch(ice, 0.0, WALL_TOP, IN_X, _vault_rise(), 0.54, 0.84, 9, _put_end(s, IN_Z - 0.06, OUT_Z + 0.1), 0.045, 10)


static func _finish(ice: IceMesh) -> void:
	for i: int in 5:  # the floor: slabs of polished ice, a finger above the lake's own
		for j: int in 9:
			ice.like(0.22, 0.95, 0.05)
			ice.upright(Vector3(1.27, 0.05, 1.28), Vector3((i - 2) * 1.28, -0.04, (j - 4) * 1.29), 0.99, 0.018, 0.0, 2, 0)
	for s: float in [-1.0, 1.0]:
		for o: Dictionary in _side_windows():
			_pane(ice, o, _put_side(s))
		for o: Dictionary in (_front_lights() if s > 0.0 else _back_lights()):
			_pane(ice, o, _put_end(s, IN_Z, OUT_Z), 1 if s > 0.0 else 2)
		var top: float = WALL_TOP + sqrt((IN_X + VAULT_C + 0.84) ** 2 - VAULT_C ** 2)
		_spire(ice, Vector3(0, top - 0.12, s * 6.2), 0.36, 0.42, 1.25)
	# the keystone over the door, the star on its face
	ice.like(1.3, 1.0, 0.7)
	ice.carve = 2.0
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	for p: Vector2 in [Vector2(-0.27, 3.5), Vector2(0.27, 3.5), Vector2(0.43, 4.42), Vector2(-0.43, 4.42)]:
		a.append(Vector3(p.x, p.y, 5.7))
		b.append(Vector3(p.x, p.y, 7.04))
	ice.loft(a, b, 0.05)
	ice.carve = 0.0


## What a stage adds in iron, timber and snow.
static func _stage_kit(stage: int) -> MeshInstance3D:
	match stage:
		0:
			return _kit("hall0", func(b: KitMesh.Builder) -> void:
				for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					_pole(b, Vector3(s.x * 5.7, 0, s.y * 7.7), atan2(-s.x, -s.y)))
		8:
			return _kit("hall8", func(b: KitMesh.Builder) -> void:
				for s: float in [-1.0, 1.0]:  # snow blown against the foot of the walls
					for i: int in 5:
						var z: float = (i - 2) * BAY
						b.add("snow", _berm(PackedVector2Array([Vector2(s * 4.2, z - 0.84), Vector2(s * 4.22, z - 0.4), Vector2(s * 4.2, z), Vector2(s * 4.22, z + 0.4), Vector2(s * 4.2, z + 0.84)]), 0.42, 0.42, 60 + i))
					b.add("snow", _heap(0.8, 0.4, 0.5, 71), KitMesh.xf(Vector3(s * 2.55, 0, 6.85)))
					b.add("snow", _heap(0.62, 0.34, 0.62, 72), KitMesh.xf(Vector3(s * 4.7, 0, 6.5)))
					b.add("snow", _heap(0.62, 0.38, 0.62, 73), KitMesh.xf(Vector3(s * 4.6, 0, -6.6)))
				b.add("snow", _berm(PackedVector2Array([Vector2(-3.6, -6.8), Vector2(-2.4, -6.84), Vector2(-1.2, -6.8), Vector2(0, -6.86), Vector2(1.2, -6.8), Vector2(2.4, -6.84), Vector2(3.6, -6.8)]), 0.46, 0.45, 80)))
	return null


## A lamp pole of the drill camp, its lantern on an arm (a dark one: lamp() is the hall's own).
static func _pole(b: KitMesh.Builder, at: Vector3, yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	_cy(b, TIMBER2, 0.07, 3.0, t, 0.012, 8)
	_bx(b, TIMBER2, Vector3(0.07, 0.07, 0.72), t * KitMesh.xf(Vector3(0, 2.86, 0.26)), 0.01)
	b.rod(TIMBER2, t * Vector3(0, 2.45, 0), t * Vector3(0, 2.83, 0.38), 0.024, 5)
	_lantern(b, t * KitMesh.xf(Vector3(0, 2.3, 0.54)), 0.1, 0)
	_bx(b, "snow", Vector3(0.16, 0.06, 0.16), t * KitMesh.xf(Vector3(0, 3.02, 0)), 0.025)


## A storm lantern hanging from `drop` above its cap; t: the middle of its foot.
static func _lantern(b: KitMesh.Builder, t: Transform3D, drop: float, cage: int = 4) -> void:
	_cy(b, "dark_steel", 0.115, 0.05, t, 0.015, 10)
	_cy(b, "trim:warm", 0.078, 0.23, t * KitMesh.xf(Vector3(0, 0.05, 0)), 0.03, 10)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.125, 0.27, 1), Vector3(0.13, 0.3, 1), Vector3(0.075, 0.37, 0.4), Vector3(0.045, 0.38, 1), Vector3(0.045, 0.43, 1), Vector3(0, 0.44, 1)]), 10), t)
	for k: int in cage:
		var a: float = TAU * k / 4.0 + 0.4
		b.rod("dark_steel", t * Vector3(cos(a) * 0.1, 0.04, sin(a) * 0.1), t * Vector3(cos(a) * 0.1, 0.29, sin(a) * 0.1), 0.007, 4)
	b.rod("dark_steel", t * Vector3(0, 0.43, 0), t * Vector3(0, 0.44 + drop, 0), 0.008, 4)


## The boxes that stop Lumi and the camera, per stage. The door is free, the vault three leaning slabs a side.
static func _stage_solid(stage: int) -> Array:
	var out: Array = []
	var wall := func(y0: float, y1: float) -> void:
		var h: float = y1 - y0
		var y: float = (y0 + y1) * 0.5
		for s: float in [-1.0, 1.0]:
			out.append(_box(Vector3(s * 3.55, y, 0), Vector3(0.8, h, 13.0)))
			out.append(_box(Vector3(s * 2.62, y, 6.18), Vector3(2.56, h, 0.8)))
		out.append(_box(Vector3(0, y, -6.15), Vector3(7.8, h, 0.8)))
	match stage:
		0:
			for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				out.append(_box(Vector3(s.x * 5.7, 1.5, s.y * 7.7), Vector3(0.3, 3.0, 0.3)))
		1:
			wall.call(0.0, BASE_H)
		2:
			wall.call(BASE_H, _y(2))
		3:
			wall.call(_y(2), WALL_TOP)
		5:
			for s: float in [-1.0, 1.0]:
				for i: int in 6:
					out.append(_box(Vector3(s * 4.25, 1.6, _butt_z(i)), Vector3(0.75, 3.2, 0.66)))
					out.append(_box(Vector3(s * 3.02, 1.55, _rib_z(i)), Vector3(0.4, 3.1, 0.6)))
				out.append(_box(Vector3(s * 3.3, 1.6, 6.85), Vector3(0.62, 3.2, 0.75)))
		7:
			var r: float = IN_X + VAULT_C + 0.18
			var last: float = acos((0.48 + VAULT_C) / r)
			for s: float in [-1.0, 1.0]:
				for i: int in 3:
					var a: float = last * (i + 0.5) / 3.0
					out.append(_box(Vector3(s * (cos(a) * r - VAULT_C), WALL_TOP + sin(a) * r, 0), Vector3(0.36, r * last / 3.0 + 0.06, 11.6), Basis(Vector3.BACK, s * a)))
				out.append(_box(Vector3(0, 5.9, s * 6.15), Vector3(4.6, 3.4, 0.7)))
				for t: float in [-1.0, 1.0]:
					out.append(_box(Vector3(t * 2.8, 3.6, s * 6.15), Vector3(1.6, 2.2, 0.7)))
			# The back wall has no door: without this the camera of someone who stood behind it hung in the gap.
			out.append(_box(Vector3(0, 3.4, -6.15), Vector3(4.0, 1.7, 0.7)))
	return out


## Only what this stage adds to the one before.
static func course(stage: int) -> Node3D:
	return _hall("HallCourse", stage, stage)


## The hall as it stands at a stage: 0 staked out, 1 footings, 2 and 3 walls, 4 the door, 5 buttresses
## and pillars, 6 ribs, 7 vault and gables, 8 windows and keystone, 9 lit.
static func hall(stage: int) -> Node3D:
	return _hall("Hall", 0, clampi(stage, 0, STAGES))


static func _hall(nm: String, from: int, to: int) -> Node3D:
	var solid: Array = []
	for s: int in range(from, to + 1):
		solid.append_array(_stage_solid(s))
	var n: Node3D = _things(nm, solid)
	var mesh: Variant = _once("hall:%d:%d" % [from, to], func() -> Variant:
		var all := IceMesh.new()
		for s: int in range(maxi(from, 1), mini(to, 8) + 1):
			all.add(_stage_ice(s))
		if from == 0 and to >= 7:  # roofed: the room inside grows dim
			for i: int in range(3, all.k.size(), 4):
				all.k[i] = 2.0
		return all.commit() if not all.idx.is_empty() else null)
	if mesh != null:
		var ice: MeshInstance3D = _ice_node(mesh as Mesh)
		ice.layers = FAKED
		n.add_child(ice)
	for s: int in [0, 8]:
		if s >= from and s <= to:
			var kit: MeshInstance3D = _stage_kit(s)
			kit.name = "Kit%d" % s
			n.add_child(kit)
	if from == 0:
		if to == 0:
			n.add_child(_decal(5, Vector2(3.55, 6.15), 1.2, {}, "Trench"))
			n.add_child(_kit("hallpegs", _pegs))
		else:
			n.add_child(_decal(4, Vector2(4.2, 6.7), 1.0, {"strength": 0.75}, "Shade"))
	if to >= 8:
		var spill: MeshInstance3D = _decal(6, Vector2(4.3, 6.9), 3.7, {"tint": Color(1.0, 0.55, 0.24), "strength": 0.8}, "Spill")
		spill.set_instance_shader_parameter("lamp_k", 0.0)
		n.add_child(spill)
		var door: OmniLight3D = _light(Vector3(0, 1.7, 7.6), 0.0, 7.0, "DoorLight")
		n.add_child(door)
	if to == STAGES:
		for i: int in LAMPS.size():
			var l: Node3D = lamp(true)
			l.name = "Lamp%d" % i
			l.position = LAMPS[i]
			l.rotation.y = _lamp_yaw(i)
			n.add_child(l)
			solid.append(_box(LAMPS[i] + Vector3(0, 0.8, 0), Vector3(0.36, 1.6, 0.36)))
		n.set_meta("solid", solid)
		set_hall_light(n, 1.0)
	return n


## Pegs and a cord along the footing trench, before the first stone.
static func _pegs(b: KitMesh.Builder) -> void:
	var c: Array[Vector3] = [Vector3(-4.35, 0, -6.95), Vector3(4.35, 0, -6.95), Vector3(4.35, 0, 6.95), Vector3(-4.35, 0, 6.95)]
	for i: int in 4:
		var p: Vector3 = c[i]
		var q: Vector3 = c[(i + 1) % 4]
		var pts := PackedVector3Array()
		for k: int in 9:
			var t: float = k / 8.0
			pts.append(p.lerp(q, t) + Vector3(0, 0.5 - 0.14 * sin(t * PI), 0))
		b.tube(ROPE, pts, 0.014, 4)
		b.rod(TIMBER, p + Vector3(0, -0.05, 0), p + Vector3(0.03, 0.72, 0.02), 0.035, 6)
		b.add("snow", _heap(0.24, 0.1, 0.24, 30 + i), KitMesh.xf(p))
		var m: Vector3 = p.lerp(q, 0.5)
		b.rod(TIMBER, m + Vector3(0, -0.05, 0), m + Vector3(0, 0.55, 0), 0.03, 6)
	for i: int in 3:
		b.add("snow", _heap(0.75, 0.42, 0.55, 40 + i), KitMesh.xf(Vector3(-5.2, 0, -3.5 + i * 3.1), Vector3(0, i * 50, 0)))


static func _ice_parts(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c: Node in node.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override == _ice_mat():
			out.append(c)
	return out


## How far the hall's walls glow, 0..1: all five lamps alike.
static func set_hall_light(node: Node3D, k: float) -> void:
	for i: int in LAMPS.size():
		set_lamp_light(node, i, k)


## The same for one lamp: the walls near lamp_spots()[i] glow by k.
static func set_lamp_light(node: Node3D, i: int, k: float) -> void:
	var on: PackedFloat32Array = node.get_meta("lamps", PackedFloat32Array([0, 0, 0, 0, 0]))
	on[i] = clampf(k, 0.0, 1.0)
	node.set_meta("lamps", on)
	var sum: float = (on[0] + on[1] + on[2] + on[3] + on[4]) / 5.0
	for mi: MeshInstance3D in _ice_parts(node):
		mi.set_instance_shader_parameter("lamps_a", Vector4(on[0], on[1], on[2], on[3]))
		mi.set_instance_shader_parameter("lamp_e", on[4])
	var spill := node.get_node_or_null("Spill") as MeshInstance3D
	if spill != null:
		spill.set_instance_shader_parameter("lamp_k", sum)
	var door := node.get_node_or_null("DoorLight") as OmniLight3D
	if door != null:
		door.light_energy = 1.1 * sum
		door.visible = sum > 0.01


## Where the hall's five lamps stand (hall-local, on the floor).
static func lamp_spots() -> Array[Vector3]:
	return LAMPS.duplicate()


## Turned so that the lantern hangs towards the middle of the hall.
static func _lamp_yaw(i: int) -> float:
	return 0.0 if i == 4 else (PI * 0.5 if LAMPS[i].x < 0.0 else -PI * 0.5)


## A storm lantern on an iron crook in a foot of ice, 1.9 m. Lit: child "Light" shines.
static func lamp(lit: bool) -> Node3D:
	var n: Node3D = _things("Lamp", [_box(Vector3(0, 0.8, 0), Vector3(0.36, 1.6, 0.36))])
	n.add_child(_kit("lamp", func(b: KitMesh.Builder) -> void:
		var hook := PackedVector3Array([Vector3(0, 0.1, -0.12), Vector3(0, 1.7, -0.12)])
		for k: int in 7:
			var a: float = PI - PI * 1.12 * k / 6.0
			hook.append(Vector3(0, 1.75 + sin(a) * 0.13, 0.0 + cos(a) * 0.12))
		b.tube("dark_steel", hook, 0.02, 6)
		_cy(b, "dark_steel", 0.045, 0.06, KitMesh.xf(Vector3(0, 0.24, -0.12)), 0.012, 8)
		_lantern(b, KitMesh.xf(Vector3(0, LAMP_Y - 0.16, 0.1)), 0.07), lit))
	var foot: ArrayMesh = _once("lampfoot", func() -> ArrayMesh:
		var ice := IceMesh.new(5)
		ice.of_hall = 1.0
		ice.like(0.6, 0.5, 0.6)
		ice.upright(Vector3(0.44, 0.24, 0.44), Vector3(0, 0, -0.06), 0.82, 0.03)
		return ice.commit())
	n.add_child(_ice_node(foot, "Foot"))
	n.add_child(_decal(4, Vector2(0.2, 0.2), 0.6, {"strength": 0.5}, "Shade"))
	if lit:
		n.add_child(_light(Vector3(0, LAMP_Y, 0.12), 1.3, 6.5))
	return n


# --- The supper --------------------------------------------------------------------------------

## The long table, along z, its head at -z with the guest book: 5.2 m, benches both sides.
static func table() -> Node3D:
	var n: Node3D = _things("Table", [_box(Vector3(0, 0.36, 0), Vector3(1.0, 0.75, 5.2)), _box(Vector3(-0.92, 0.2, 0.1), Vector3(0.36, 0.42, 4.6)), _box(Vector3(0.92, 0.2, 0.1), Vector3(0.36, 0.42, 4.6))])
	n.add_child(_kit("table", func(b: KitMesh.Builder) -> void:
		const TOP: float = 0.72
		for k: int in 4:
			_bx(b, TIMBER if k % 2 == 0 else "wood:#83603f", Vector3(0.235, 0.05, 5.2 - 0.05 * (k % 3)), KitMesh.xf(Vector3((k - 1.5) * 0.242, TOP - 0.025, 0.01 * k)), 0.01)
		for z: float in [-2.1, 0.0, 2.1]:
			_bx(b, TIMBER2, Vector3(0.9, 0.06, 0.12), KitMesh.xf(Vector3(0, TOP - 0.08, z)), 0.01)
			for s: float in [-1.0, 1.0]:
				b.rod(TIMBER2, Vector3(s * 0.42, 0, z), Vector3(-s * 0.24, TOP - 0.06, z), 0.04, 6)
		_bx(b, TIMBER2, Vector3(0.07, 0.09, 4.2), KitMesh.xf(Vector3(0, 0.4, 0)), 0.01)
		for s: float in [-1.0, 1.0]:
			_bx(b, TIMBER, Vector3(0.34, 0.05, 4.6), KitMesh.xf(Vector3(s * 0.92, 0.4, 0.1)), 0.012)
			for z: float in [-1.8, 0.1, 2.0]:
				_bx(b, TIMBER2, Vector3(0.28, 0.38, 0.07), KitMesh.xf(Vector3(s * 0.92, 0.19, z)), 0.01)
			_bx(b, "paint:#7d3b30" if s < 0.0 else "paint:#35506b", Vector3(0.38, 0.022, 0.95), KitMesh.xf(Vector3(s * 0.92, 0.434, 0.9 * s)), 0.01)  # a folded blanket
			for k: int in 4:
				var p := Vector3(s * 0.29, TOP, -1.35 + k * 1.05 + b.rng.randf_range(-0.05, 0.05))
				b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.08, 0, 1), Vector3(0.135, 0.022, 1), Vector3(0.13, 0.026, 1), Vector3(0.082, 0.008, 0), Vector3(0, 0.008, 0)]), 14), KitMesh.xf(p))
				var q: Vector3 = p + Vector3(-s * 0.06, 0, 0.23)
				var col: String = ["paint:#e4e6e2", "paint:#4d6f86", "paint:#a8502f", "paint:#d8cfae"][(k + (1 if s > 0.0 else 0)) % 4]
				_cy(b, col, 0.042, 0.09, KitMesh.xf(q), 0.008, 10)
				_cy(b, "paint:#2a1710", 0.034, 0.004, KitMesh.xf(q + Vector3(0, 0.0885, 0)), 0.001, 8)
				b.tube(col, PackedVector3Array([q + Vector3(0.04, 0.072, 0), q + Vector3(0.072, 0.06, 0), q + Vector3(0.072, 0.034, 0), q + Vector3(0.04, 0.022, 0)]), 0.007, 4)
		# the kettle on a slate
		_bx(b, "paint:slate", Vector3(0.32, 0.018, 0.3), KitMesh.xf(Vector3(0, TOP + 0.009, 0.72)), 0.004)
		var kt := KitMesh.xf(Vector3(0, TOP + 0.018, 0.72), Vector3(0, 35, 0))
		b.add("paint:#37414a", KitMesh.lathe(PackedVector3Array([Vector3(0.1, 0, 1), Vector3(0.135, 0.03, 0.4), Vector3(0.135, 0.09, 0), Vector3(0.1, 0.16, 0.2), Vector3(0.055, 0.185, 1), Vector3(0.05, 0.2, 1), Vector3(0.018, 0.205, 0), Vector3(0.018, 0.23, 1), Vector3(0, 0.232, 1)]), 16), kt)
		b.rod("paint:#37414a", kt * Vector3(0.11, 0.07, 0), kt * Vector3(0.21, 0.17, 0), 0.018, 6)
		var arch := PackedVector3Array()
		for k: int in 8:
			arch.append(kt * Vector3(cos(PI * k / 7.0) * 0.105, 0.15 + sin(PI * k / 7.0) * 0.14, 0))
		b.tube("dark_steel", arch, 0.009, 5)
		# bread on a board
		_bx(b, TIMBER2, Vector3(0.24, 0.02, 0.4), KitMesh.xf(Vector3(0.02, TOP + 0.01, -0.35), Vector3(0, 12, 0)), 0.006)
		b.add("paint:#96602c", _heap(0.09, 0.12, 0.15, 90), KitMesh.xf(Vector3(0.02, TOP + 0.015, -0.33), Vector3(0, 12, 0)))
		# the seedling in its tin
		var sp := Vector3(0.04, TOP, 1.75)
		_cy(b, "paint:#b4553a", 0.085, 0.14, KitMesh.xf(sp), 0.012, 12)
		_cy(b, "dirt", 0.074, 0.012, KitMesh.xf(sp + Vector3(0, 0.134, 0)), 0.003, 10)
		b.tube("paint:#5d8a3c", PackedVector3Array([sp + Vector3(0, 0.13, 0), sp + Vector3(0.006, 0.2, 0), sp + Vector3(0, 0.29, 0.006)]), 0.007, 5)
		for k: int in 5:
			var leaf := Transform3D(Basis(Vector3.UP, k * 2.3) * Basis(Vector3.RIGHT, -0.6 + 0.12 * k) * Basis.from_scale(Vector3(0.032, 0.007, 0.062)), sp + Vector3(0, 0.19 + k * 0.026, 0))
			leaf.origin += leaf.basis.z.normalized() * 0.055
			b.add("paint:#6fa24a", KitMesh.bevel_cylinder(1.0, 1.0, 0.4, 8), leaf)
		# the guest book, open at the head, a pencil on it
		var bk := KitMesh.xf(Vector3(0, TOP, -2.25), Vector3(0, 180, 0))
		_bx(b, "paint:#5b2f28", Vector3(0.46, 0.014, 0.32), bk * KitMesh.xf(Vector3(0, 0.007, 0)), 0.004)
		for s: float in [-1.0, 1.0]:
			_bx(b, "paint:#e6dcc2", Vector3(0.205, 0.022, 0.285), bk * KitMesh.xf(Vector3(s * 0.106, 0.026, 0), Vector3(0, 0, s * 4.0)), 0.006)
			for k: int in 5:
				_bx(b, "paint:#6d675c", Vector3(0.15 - 0.03 * ((k * 3) % 3), 0.002, 0.006), bk * KitMesh.xf(Vector3(s * 0.106, 0.038, -0.09 + k * 0.04), Vector3(0, 0, s * 4.0)), 0.0008)
		b.rod("paint:#c08a2e", bk * Vector3(0.05, 0.046, 0.09), bk * Vector3(0.17, 0.05, 0.05), 0.005, 5)))
	n.add_child(_decal(4, Vector2(0.95, 2.4), 0.5, {"strength": 0.55}, "Shade"))
	return n


# --- Round the edge of the ice -----------------------------------------------------------------

## The ice crew's things round the edge of the sheet, never nearer its middle than ice_radius - 2.5.
static func dress(ice_radius: float, seed: int) -> Node3D:
	var solid: Array = []
	var stones := IceMesh.new(seed)
	var n: Node3D = _things("IceCrew")
	var key: String = "dress:%.2f:%d" % [ice_radius, seed]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var plan: Array = []
	var kinds: Array[String] = ["sledge", "flag", "saws", "heap", "stack", "flag", "hoist", "rope", "heap", "flag", "sledge", "heap", "stack", "flag", "saws", "rope", "heap", "flag"]
	var turn: float = rng.randf() * TAU
	for i: int in kinds.size():
		var a: float = turn + TAU * (i + rng.randf_range(-0.22, 0.22)) / kinds.size()
		var r: float = ice_radius - (0.35 if kinds[i] in ["flag", "heap"] else 1.2)
		# +z looks at the middle of the ice, x runs along its edge
		plan.append([kinds[i], Transform3D(Basis(Vector3.UP, atan2(-cos(a), -sin(a)) + rng.randf_range(-0.12, 0.12)), Vector3(cos(a) * r, 0, sin(a) * r)), rng.randi() % 1000])
	for p: Array in plan:
		_crew_ice(stones, p[0], p[1], p[2])
		for s: Array in _crew_solid(p[0]):
			solid.append([(p[1] as Transform3D) * (s[0] as Transform3D), s[1]])
		if p[0] in ["sledge", "stack", "hoist"]:
			var shade: MeshInstance3D = _decal(4, Vector2(1.2, 0.5), 0.6, {"strength": 0.6}, "Shade")
			shade.transform = (p[1] as Transform3D) * shade.transform
			n.add_child(shade)
	n.add_child(_kit(key, func(b: KitMesh.Builder) -> void:
		for p: Array in plan:
			_crew_kit(b, p[0], p[1], p[2])))
	n.add_child(_ice_node(_once("ice:" + key, func() -> ArrayMesh: return stones.commit()) as Mesh))
	n.set_meta("solid", solid)
	return n


static func _crew_solid(kind: String) -> Array:
	match kind:
		"sledge":
			return [_box(Vector3(0, 0.5, 0), Vector3(2.7, 1.0, 1.1))]
		"stack":
			return [_box(Vector3(0, 0.45, 0), Vector3(2.1, 0.9, 0.9))]
		"hoist":
			return [_box(Vector3(0, 1.2, 0), Vector3(1.5, 2.4, 1.3))]
		"saws":
			return [_box(Vector3(0, 0.6, -0.1), Vector3(1.7, 1.2, 0.5))]
	return []


static func _crew_ice(ice: IceMesh, kind: String, t: Transform3D, sd: int) -> void:
	ice.like(0.6, 0.3, 0.9)
	var put := func(size: Vector3, at: Vector3, yaw: float) -> void:
		var m := IceMesh.new(sd + int(at.x * 100.0))
		m.like(0.6, 0.3, 0.9)
		m.upright(size, at, 0.985, 0.045, yaw)
		for i: int in m.v.size():
			m.v[i] = t * m.v[i]
			m.n[i] = t.basis * m.n[i]
		ice.add(m)
	match kind:
		"sledge":
			put.call(Vector3(0.82, 0.55, 0.74), Vector3(-0.62, 0.4, 0.0), 0.06)
			put.call(Vector3(0.86, 0.5, 0.7), Vector3(0.36, 0.4, 0.02), -0.05)
			if sd % 2 == 0:
				put.call(Vector3(0.7, 0.46, 0.62), Vector3(-0.2, 0.95, 0.0), 0.3)
		"stack":
			put.call(Vector3(0.95, 0.5, 0.72), Vector3(-0.52, 0, 0), 0.05)
			put.call(Vector3(0.9, 0.5, 0.75), Vector3(0.5, 0, 0.02), -0.08)
			put.call(Vector3(0.88, 0.46, 0.68), Vector3(-0.1, 0.5, -0.02), 0.12)
			put.call(Vector3(0.5, 0.3, 0.42), Vector3(1.25, 0, 0.3), 0.7)
		"hoist":
			put.call(Vector3(0.62, 0.48, 0.55), Vector3(0, 0.62, 0), 0.3)


static func _crew_kit(b: KitMesh.Builder, kind: String, t: Transform3D, sd: int) -> void:
	var x := func(p: Vector3, r: Vector3 = Vector3.ZERO) -> Transform3D: return t * KitMesh.xf(p, r)
	match kind:
		"flag":
			b.rod("paint:orange", t * Vector3(0, -0.2, 0), t * Vector3(0.05, 2.3, 0), 0.03, 6)
			_bx(b, "paint:white", Vector3(0.075, 0.2, 0.075), x.call(Vector3(0.035, 1.55, 0)), 0.02)
			_bx(b, "paint:red", Vector3(0.42, 0.26, 0.014), x.call(Vector3(0.27, 2.12, 0.01), Vector3(0, 14, -5)), 0.004)
			b.add("snow", _heap(0.36, 0.15, 0.36, sd % 5), t)
		"heap":
			b.add("snow", _heap(1.25, 0.6, 0.85, sd % 7), x.call(Vector3(0, 0, -0.3)))
			b.add("snow", _heap(0.7, 0.34, 0.6, sd % 5), x.call(Vector3(1.0, 0, 0.0)))
			if sd % 2 == 0:  # a shovel left in it
				b.rod(TIMBER, t * Vector3(-0.1, 0.42, -0.1), t * Vector3(-0.34, 1.35, 0.1), 0.019, 6)
				_bx(b, "steel", Vector3(0.26, 0.36, 0.02), x.call(Vector3(-0.04, 0.4, -0.13), Vector3(12, 0, 14)), 0.006)
				_bx(b, TIMBER, Vector3(0.18, 0.035, 0.035), x.call(Vector3(-0.345, 1.37, 0.1)), 0.008)
		"sledge":
			for s: float in [-1.0, 1.0]:
				_bx(b, "steel", Vector3(2.3, 0.05, 0.07), x.call(Vector3(-0.08, 0.03, s * 0.4)), 0.012)
				b.rod("steel", t * Vector3(1.05, 0.04, s * 0.4), t * Vector3(1.36, 0.3, s * 0.4), 0.026, 6)
				for px: float in [-0.95, 0.0, 0.9]:
					_bx(b, TIMBER2, Vector3(0.09, 0.27, 0.07), x.call(Vector3(px, 0.18, s * 0.4)), 0.01)
			b.rod("steel", t * Vector3(1.36, 0.3, -0.42), t * Vector3(1.36, 0.3, 0.42), 0.024, 6)
			for k: int in 4:
				_bx(b, TIMBER if k % 2 == 0 else TIMBER2, Vector3(2.35, 0.05, 0.215), x.call(Vector3(-0.04, 0.345 + 0.003 * k, (k - 1.5) * 0.228)), 0.008)
			for px: float in [-0.62, 0.36]:
				b.tube(ROPE, PackedVector3Array([t * Vector3(px, 0.36, -0.46), t * Vector3(px, 0.94, -0.4), t * Vector3(px, 0.955, 0.4), t * Vector3(px, 0.36, 0.46)]), 0.014, 4)
			b.tube(ROPE, PackedVector3Array([t * Vector3(1.36, 0.3, 0.1), t * Vector3(1.6, 0.05, 0.2), t * Vector3(1.95, 0.02, 0.05), t * Vector3(2.15, 0.02, 0.3)]), 0.016, 4)
		"stack":
			for px: float in [-0.7, 0.7]:
				_bx(b, TIMBER2, Vector3(0.1, 0.05, 0.95), x.call(Vector3(px, 0.02, 0)), 0.01)
			_tongs(b, x.call(Vector3(0.62, 0.52, 0.05), Vector3(90, 0, 25)))
		"saws":
			for s: float in [-1.0, 1.0]:
				b.rod(TIMBER2, t * Vector3(s * 0.8, 0, -0.34), t * Vector3(s * 0.8, 1.12, -0.05), 0.04, 6)
				b.rod(TIMBER2, t * Vector3(s * 0.8, 0, 0.22), t * Vector3(s * 0.8, 1.12, -0.09), 0.04, 6)
			b.rod(TIMBER, t * Vector3(-0.98, 1.06, -0.07), t * Vector3(0.98, 1.06, -0.07), 0.042, 6)
			for k: int in 3:  # long pit saws leaning on the rail
				var st: Transform3D = x.call(Vector3(-0.5 + k * 0.42, 0.72, 0.13), Vector3(-15, 0, -4 + 4 * k))
				_bx(b, "steel", Vector3(0.15, 1.3, 0.008), st, 0.002)
				for h: int in 11:
					_bx(b, "steel", Vector3(0.05, 0.05, 0.007), st * KitMesh.xf(Vector3(0.078, -0.58 + h * 0.11, 0), Vector3(0, 0, 45)), 0.001)
				b.rod(TIMBER, st * Vector3(-0.19, 0.7, 0), st * Vector3(0.19, 0.7, 0), 0.022, 6)
				b.rod("steel", st * Vector3(0, 0.62, 0), st * Vector3(0, 0.7, 0), 0.015, 5)
			_tongs(b, x.call(Vector3(0.7, 0.98, 0.0), Vector3(0, 0, 0)))
		"rope":
			var coil := PackedVector3Array()
			for k: int in 56:
				var a: float = k * TAU / 14.0
				var r: float = 0.32 - 0.02 * ((k / 14) % 2)
				coil.append(t * Vector3(cos(a) * r, 0.03 + k * 0.0034, sin(a) * r))
			for k: int in 4:
				coil.append(t * Vector3(0.3 + k * 0.24, 0.12 - 0.032 * k, 0.12 * sin(k * 1.7)))
			b.tube(ROPE, coil, 0.028, 5)
			KitProps.crate(b, x.call(Vector3(-0.85, 0, -0.1), Vector3(0, 20, 0)), Vector3(0.72, 0.42, 0.5), TIMBER)
			_tongs(b, x.call(Vector3(-0.8, 0.45, -0.1), Vector3(90, 0, 60)))
		"hoist":
			var top := Vector3(0, 2.75, 0)
			for k: int in 3:
				var a: float = TAU * k / 3.0 + PI / 6.0
				var foot := Vector3(cos(a) * 0.95, 0, sin(a) * 0.85)
				b.rod(TIMBER if k > 0 else TIMBER2, t * foot, t * (top + (top - foot) * 0.08), 0.055, 7)
				b.add("snow", _heap(0.22, 0.1, 0.22, k), x.call(foot))
			_cy(b, "dark_steel", 0.1, 0.1, x.call(top - Vector3(0, 0.12, 0)), 0.02, 8)
			_cy(b, "dark_steel", 0.09, 0.07, x.call(top + Vector3(-0.035, -0.34, 0), Vector3(0, 0, -90)), 0.015, 10)
			b.rod("dark_steel", t * (top - Vector3(0, 0.12, 0)), t * (top - Vector3(0, 0.3, 0)), 0.014, 5)
			for k: int in 13:  # the chain: links turned about, one after the other
				_bx(b, "steel", Vector3(0.052, 0.085, 0.016), x.call(Vector3(0, 2.3 - k * 0.066, 0), Vector3(0, 90 * (k % 2), 0)), 0.005)
			_tongs(b, x.call(Vector3(0, 1.42, 0), Vector3(0, -20, 0)), 1.35)


## Ice tongs hanging from their ring, points down; t: the ring.
static func _tongs(b: KitMesh.Builder, t: Transform3D, k: float = 1.0) -> void:
	for s: float in [-1.0, 1.0]:
		b.tube("dark_steel", PackedVector3Array([t * (Vector3(s * 0.02, 0, 0) * k), t * (Vector3(-s * 0.05, -0.12, 0.006 * s) * k), t * (Vector3(s * 0.0, -0.2, 0.006 * s) * k),
			t * (Vector3(s * 0.19, -0.3, 0) * k), t * (Vector3(s * 0.235, -0.43, 0) * k), t * (Vector3(s * 0.17, -0.52, 0) * k)]), 0.013 * k, 5)
	_cy(b, "steel", 0.022 * k, 0.04 * k, t * KitMesh.xf(Vector3(0, -0.2 * k, -0.02 * k), Vector3(90, 0, 0)), 0.004, 7)


## Triangles in a thing, its children too (for the preview's budget list).
static func triangles(n: Node) -> int:
	var sum: int = 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var m: Mesh = (n as MeshInstance3D).mesh
		for s: int in m.get_surface_count():
			var arr: Array = m.surface_get_arrays(s)
			var idx: Variant = arr[Mesh.ARRAY_INDEX]
			@warning_ignore("integer_division")
			sum += ((idx as PackedInt32Array).size() if idx != null and not (idx as PackedInt32Array).is_empty() else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	for c: Node in n.get_children():
		sum += triangles(c)
	return sum
