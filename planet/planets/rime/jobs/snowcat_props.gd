extends RefCounted
## What stands at Snowcat Depot for its own job (snowcat.gd): the last snowcat with moving tracks, a blade
## that lifts and a comb behind (the body is rime_site.gd's _snowcat, part for part), the wall socket with
## its warming cable, the track's flags and the drifts across it. The cat's front is +z, as there.

const BELT := preload("res://planet/planets/rime/jobs/snowcat_belt.gdshader")
const FLAG := preload("res://planet/planets/rime/jobs/snowcat_flag.gdshader")
const CABLE := preload("res://planet/planets/rime/jobs/snowcat_cable.gdshader")
const PALETTE: Dictionary = {"main": "#e8eef2", "accent": "navy"}
const PAINT: String = "#c8641e"
const POLE_M: float = 3.1
const LAMP_Y: float = 3.18
const HATCH := Vector3(0.0, 2.63, -0.6)   # Lumi stands in it
const SEAT_Y: float = 1.92                # his feet


static func _m(key: String) -> String:
	return TideProps.m(null, key)


static func _builder(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, PALETTE, "repaired")


static func _box(b: KitMesh.Builder, pos: Vector3, size: Vector3, key: String, rot: Vector3 = Vector3.ZERO, bev: float = -1.0) -> void:
	TideProps.box(b, Vector3.ZERO, Basis(), pos, size, key, rot, bev)


static func _pipe(b: KitMesh.Builder, a: Vector3, c: Vector3, r: float, key: String, sides: int = 10) -> void:
	TideProps.pipe(b, Vector3.ZERO, Basis(), a, c, r, key, sides)


static func _node(b: KitMesh.Builder, name_: String, state: String = "repaired", powered: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, state, powered)
	mi.name = name_
	return mi


# --- The cat ----------------------------------------------------------------------------------------

static func body() -> MeshInstance3D:
	var b: KitMesh.Builder = _builder(712)
	var rubber: String = _m("dark_rubber")
	var metal: String = _m("steel_plain")
	var dark: String = _m("dark")
	var paint: String = _m(PAINT)
	var cream: String = _m("cream")
	_box(b, Vector3(0, 1.16, -0.14), Vector3(2.25, 0.68, 3.7), paint, Vector3.ZERO, 0.16)
	_box(b, Vector3(0, 1.98, -0.6), Vector3(2.04, 1.12, 2.02), rubber, Vector3.ZERO, 0.13)
	_box(b, Vector3(0, 2.56, -0.6), Vector3(2.25, 0.14, 2.27), cream, Vector3.ZERO, 0.06)
	_box(b, Vector3(0, 1.36, 1.0), Vector3(2.0, 0.34, 1.3), cream, Vector3.ZERO, 0.1)
	# The hatch's ring on the roof.
	for k: int in 14:
		var a: float = TAU * k / 14.0
		_box(b, HATCH + Vector3(cos(a), 0, sin(a)) * 0.66 + Vector3(0, 0.03, 0), Vector3(0.12, 0.12, 0.32), metal, Vector3(0, -rad_to_deg(a), 0), 0.03)
	_pipe(b, HATCH + Vector3(0, -0.02, 0), HATCH + Vector3(0, 0.012, 0), 0.62, dark, 20)
	for sd: float in [-1.0, 1.0]:
		var x: float = sd * 1.15
		# The belt under the running cleats: a slab between two end wheels.
		_box(b, Vector3(x, 0.48, 0), Vector3(0.7, 0.9, 3.0), rubber, Vector3.ZERO, 0.02)
		for end: float in [-1.5, 1.5]:
			_pipe(b, Vector3(x - 0.35, 0.48, end), Vector3(x + 0.35, 0.48, end), 0.45, rubber, 18)
		_box(b, Vector3(x, 1.06, 0), Vector3(0.9, 0.12, 3.89), paint, Vector3.ZERO, 0.05)
		for k: int in 4:
			var axle := Vector3(sd * 1.5, 0.46, -1.29 + k * 0.86)
			var out := Vector3.RIGHT * sd
			_pipe(b, axle, axle + out * 0.06, 0.34, metal, 14)
			_pipe(b, axle + out * 0.06, axle + out * 0.09, 0.26, rubber, 14)
			_pipe(b, axle + out * 0.09, axle + out * 0.14, 0.13, paint, 8)
		for end: float in [-1.0, 1.0]:
			_box(b, Vector3(sd * 0.45, 2.05, -0.6 + end * 1.018), Vector3(0.84, 0.76, 0.04), "windscreen")
			_box(b, Vector3(sd * 1.03, 2.05, -0.6 + end * 0.44), Vector3(0.045, 0.74, 0.82), "windscreen")
			var pivot := Vector3(sd * 0.23, 1.72, -0.6 + end * 1.06)
			var joint: Vector3 = pivot + Vector3(sd * 0.31, 0.21, 0)
			_pipe(b, pivot, joint, 0.016, rubber, 5)
			_pipe(b, joint - Vector3(sd * 0.26, 0.09, 0), joint + Vector3(sd * 0.26, 0.09, 0), 0.022, rubber, 5)
		_box(b, Vector3(sd * 1.04, 1.52, -0.6), Vector3(0.08, 0.29, 1.76), paint)
		_box(b, Vector3(sd * 1.1, 1.59, -0.99), Vector3(0.06, 0.05, 0.25), rubber)
		_pipe(b, Vector3(sd, 2.28, 0.29), Vector3(sd * 1.36, 2.36, 0.29), 0.033, metal, 6)
		_box(b, Vector3(sd * 1.36, 2.25, 0.29), Vector3(0.17, 0.31, 0.09), rubber)
		_box(b, Vector3(sd * 0.72, 1.24, 1.74), Vector3(0.44, 0.36, 0.13), rubber)
		_pipe(b, Vector3(sd * 0.64, 1.0, 1.47), Vector3(sd * 0.64, 0.62, 2.2), 0.09, metal, 8)
		b.decal("num_01", Vector2(0.62, 0.62), KitMesh.xf(Vector3(sd * 1.128, 1.24, 0.62), Vector3(0, sd * 90.0, 0)))
		# The work lamps on the roof's front edge.
		_box(b, Vector3(sd * 0.62, 2.72, 0.4), Vector3(0.36, 0.2, 0.16), dark, Vector3.ZERO, 0.04)
		# The comb's arms.
		_pipe(b, Vector3(sd * 0.7, 0.95, -1.9), Vector3(sd * 0.7, 0.82, -2.25), 0.07, metal, 8)
	# The exhaust, a grille, a roll of rope and a toolbox behind the cab.
	_pipe(b, Vector3(0.93, 1.5, -1.76), Vector3(0.93, 2.92, -1.76), 0.075, dark, 10)
	_pipe(b, Vector3(0.93, 1.7, -1.76), Vector3(0.93, 2.3, -1.76), 0.11, metal, 10)
	_box(b, Vector3(-0.35, 1.62, -1.8), Vector3(0.9, 0.3, 0.32), _m("red"), Vector3.ZERO, 0.05)
	_box(b, Vector3(0, 1.3, 1.66), Vector3(0.86, 0.3, 0.06), dark, Vector3.ZERO, 0.02)
	for k: int in 5:
		_box(b, Vector3(0, 1.19 + k * 0.055, 1.695), Vector3(0.8, 0.02, 0.03), metal, Vector3.ZERO, 0.0)
	# The battery's box on the shed's side (+x), the starter's housing on the other.
	_box(b, Vector3(1.17, 1.3, -1.45), Vector3(0.18, 0.4, 0.5), dark, Vector3.ZERO, 0.04)
	_box(b, Vector3(-1.17, 1.3, -1.45), Vector3(0.18, 0.4, 0.5), dark, Vector3.ZERO, 0.04)
	_pipe(b, Vector3(-1.26, 1.3, -1.45), Vector3(-1.3, 1.3, -1.45), 0.13, metal, 12)
	return _node(b, "Body")


## Head and tail lamps, lit with the engine.
static func lamps() -> MeshInstance3D:
	var b: KitMesh.Builder = _builder(713)
	for sd: float in [-1.0, 1.0]:
		_pipe(b, Vector3(sd * 0.72, 1.24, 1.8), Vector3(sd * 0.72, 1.24, 1.835), 0.13, "trim:warm", 14)
		_box(b, Vector3(sd * 0.62, 2.72, 0.485), Vector3(0.28, 0.13, 0.02), "trim:warm", Vector3.ZERO, 0.005)
		_box(b, Vector3(sd * 0.85, 1.2, -2.0), Vector3(0.3, 0.12, 0.04), "trim:red", Vector3.ZERO, 0.005)
	return _node(b, "Lamps")


static func blade() -> MeshInstance3D:
	var b: KitMesh.Builder = _builder(714)
	_box(b, Vector3(0, 0.0, 0.09), Vector3(3.35, 0.94, 0.16), _m("ledger"), Vector3(-20, 0, 0), 0.06)
	_box(b, Vector3(0, -0.43, 0.27), Vector3(3.38, 0.18, 0.14), _m("steel_plain"), Vector3(-20, 0, 0))
	for x: float in [-1.2, -0.4, 0.4, 1.2]:
		_box(b, Vector3(x, 0.02, -0.02), Vector3(0.1, 0.8, 0.12), _m("dark"), Vector3(-20, 0, 0), 0.02)
	return _node(b, "Blade")


## The tiller: a hood, a toothed drum and the comb that lays the ribs.
static func comb() -> MeshInstance3D:
	var b: KitMesh.Builder = _builder(715)
	_box(b, Vector3(0, 0.08, -0.05), Vector3(3.1, 0.34, 0.5), _m("ledger"), Vector3(14, 0, 0), 0.1)
	_pipe(b, Vector3(-1.5, -0.12, -0.05), Vector3(1.5, -0.12, -0.05), 0.16, _m("dark"), 12)
	for k: int in 11:
		_box(b, Vector3(-1.4 + k * 0.28, -0.13, -0.05), Vector3(0.05, 0.38, 0.38), _m("steel_plain"), Vector3(k * 33.0, 0, 0), 0.01)
	_box(b, Vector3(0, -0.16, -0.62), Vector3(3.15, 0.05, 0.75), _m("dark_rubber"), Vector3(-14, 0, 0), 0.02)
	for k: int in 16:
		_box(b, Vector3(-1.44 + k * 0.192, -0.25, -0.96), Vector3(0.07, 0.05, 0.26), _m("dark_rubber"), Vector3(-10, 0, 0), 0.015)
	for sd: float in [-0.7, 0.7]:
		_pipe(b, Vector3(sd, 0.2, 0.1), Vector3(sd, 0.34, 0.42), 0.07, _m("steel_plain"), 8)
	return _node(b, "Comb")


static func lid() -> MeshInstance3D:
	var b: KitMesh.Builder = _builder(716)
	_pipe(b, Vector3(0, 0.02, 0.62), Vector3(0, 0.09, 0.62), 0.6, _m("cream"), 20)
	_pipe(b, Vector3(0, 0.09, 0.62), Vector3(0, 0.13, 0.62), 0.24, _m("steel_plain"), 12)
	return _node(b, "Lid")


static func pull() -> MeshInstance3D:
	var b: KitMesh.Builder = _builder(717)
	_pipe(b, Vector3(0, 0, -0.18), Vector3(0, 0, 0.18), 0.05, _m("red"), 10)
	_pipe(b, Vector3(-0.1, 0, 0), Vector3(0.02, 0, 0), 0.025, _m("dark"), 6)
	return _node(b, "Pull")


## One of the battery's four little lamps.
static func cell_lamp() -> MeshInstance3D:
	var b: KitMesh.Builder = _builder(718)
	_box(b, Vector3.ZERO, Vector3(0.03, 0.06, 0.07), "trim:warm", Vector3.ZERO, 0.005)
	return _node(b, "Cell")


## Cleats all round both belts, moved by the shader.
static func belts() -> MeshInstance3D:
	const N := 26
	var straight: float = 3.0
	var r: float = 0.46
	var length: float = 2.0 * (straight + PI * r)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var half := Vector3(0.41, 0.045, 0.05)
	for side: int in 2:
		for k: int in N:
			for f: int in 5:  # not the face on the belt
				var nrm: Vector3 = [Vector3.UP, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][f]
				var u: Vector3 = Vector3.RIGHT if f in [0, 3, 4] else Vector3.UP
				var w: Vector3 = nrm.cross(u)
				var q: int = v.size()
				for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var p: Vector3 = (nrm + u * c.x + w * c.y) * half
					v.append(p + Vector3((side * 2 - 1) * 1.15, 0.03, 0))
					n.append(nrm)
					uv.append(Vector2(length * k / N, side))
				idx.append_array([q, q + 2, q + 1, q, q + 3, q + 2])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Belts"
	mi.mesh = mesh
	mi.custom_aabb = AABB(Vector3(-1.7, -0.2, -2.2), Vector3(3.4, 1.4, 4.4))
	var mat := ShaderMaterial.new()
	mat.shader = BELT
	mi.material_override = mat
	return mi


## A cushion of snow on the cat: [middle, size] of each.
const SNOW_ON_LID: Array = [[Vector3(-0.55, 1.5, 0.95), Vector3(0.75, 0.55, 0.75)], [Vector3(0.5, 1.5, 1.2), Vector3(0.7, 0.42, 0.6)], [Vector3(0.1, 1.5, 0.75), Vector3(0.85, 0.62, 0.65)]]
const SNOW_ON_ROOF: Array = [[Vector3(0.0, 2.6, -0.6), Vector3(1.25, 0.42, 1.25)], [Vector3(-1.2, 1.1, 0.5), Vector3(0.4, 0.2, 1.6)], [Vector3(1.2, 1.1, 0.9), Vector3(0.4, 0.18, 1.2)],
	[Vector3(-0.3, 1.7, -1.8), Vector3(0.7, 0.3, 0.3)], [Vector3(0.0, 0.5, 2.55), Vector3(1.6, 0.55, 0.55)], [Vector3(0.6, 0.0, -2.7), Vector3(1.4, 0.5, 0.7)]]


## A soft heap of snow: half a ball of `size`, a little uneven, its edge drawn in under it.
static func cushion(size: Vector3, seed_: int) -> MeshInstance3D:
	const RINGS := 7
	const SIDES := 20
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in RINGS + 1:
		var a: float = PI * 0.5 * i / RINGS
		for j: int in SIDES:
			var t: float = TAU * j / SIDES
			var wave: float = 1.0 + 0.09 * sin(t * 2.0 + seed_) * sin(a) + 0.06 * sin(t * 5.0 + seed_ * 2.3) * sin(a)
			st.set_uv(Vector2(cos(t), sin(t)) * sin(a) * maxf(size.x, size.z) * 0.5)
			st.add_vertex(Vector3(cos(t) * sin(a) * size.x * wave, (pow(cos(a), 0.8) * wave - 0.04) * size.y, sin(t) * sin(a) * size.z * wave))
	for i: int in RINGS:
		for j: int in SIDES:
			var p: int = i * SIDES + j
			var q: int = i * SIDES + (j + 1) % SIDES
			for k: int in [p, q + SIDES, q, p, p + SIDES, q + SIDES]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = KitMat.for_key("snow", "repaired", true)
	return mi


# --- What stands about -------------------------------------------------------------------------------

## The warm socket on the shed's post; its plug hangs at plug_at.
const PLUG_AT := Vector3(0, 1.05, 0.34)

static func socket() -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(720)
	_box(b, Vector3(0, 1.35, 0.1), Vector3(0.62, 0.86, 0.22), _m("ledger"), Vector3.ZERO, 0.05)
	_box(b, Vector3(0, 1.82, 0.16), Vector3(0.76, 0.06, 0.4), _m("steel_plain"), Vector3(12, 0, 0), 0.02)
	_box(b, Vector3(0, 1.5, 0.22), Vector3(0.4, 0.3, 0.03), _m("dark"), Vector3.ZERO, 0.02)
	_pipe(b, Vector3(0, 1.16, 0.2), Vector3(0, 1.16, 0.28), 0.12, _m("dark_rubber"), 12)
	for k: int in 5:  # the rest of the cable, coiled on its hook
		_pipe(b, Vector3(0.45, 0.92 - k * 0.012, 0.1 + k * 0.035), Vector3(0.45, 0.92 - k * 0.012, 0.13 + k * 0.035), 0.28 - k * 0.015, _m("#803018"), 18)
	_pipe(b, Vector3(0.45, 0.92, 0.0), Vector3(0.45, 0.92, 0.34), 0.13, _m("steel_plain"), 12)
	root.add_child(_node(b, "Box"))
	var g: KitMesh.Builder = _builder(721)
	_box(g, Vector3(0, 1.5, 0.24), Vector3(0.24, 0.07, 0.02), "trim:warm", Vector3.ZERO, 0.004)
	root.add_child(_node(g, "Glow"))
	return root


static func plug() -> MeshInstance3D:
	var b: KitMesh.Builder = _builder(722)
	_pipe(b, Vector3(0, 0, -0.12), Vector3(0, 0, 0.1), 0.07, _m("dark_rubber"), 10)
	_pipe(b, Vector3(0, 0, 0.1), Vector3(0, 0, 0.18), 0.05, _m("steel_plain"), 8)
	return _node(b, "Plug")


static func cable() -> MeshInstance3D:
	const N := 18
	const SIDES := 6
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for i: int in N + 1:
		for j: int in SIDES:
			var a: float = TAU * j / SIDES
			n.append(Vector3(cos(a), sin(a), 0))
			v.append(Vector3(cos(a) * 0.035, sin(a) * 0.035, float(i) / N))
			if i < N:
				var p: int = i * SIDES + j
				var q: int = i * SIDES + (j + 1) % SIDES
				idx.append_array([p, q + SIDES, q, p, p + SIDES, q + SIDES])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Cable"
	mi.mesh = mesh
	mi.custom_aabb = AABB(Vector3.ONE * -14.0, Vector3.ONE * 28.0)
	var mat := ShaderMaterial.new()
	mat.shader = CABLE
	mi.material_override = mat
	return mi


static var _pole: ArrayMesh
static var _pole_lamp: ArrayMesh
static var _cloth: ArrayMesh


## One pole of a pair, standing on its foot: "Pole", "Flag" and "Lamp".
static func flag(side: int) -> Node3D:
	if _pole == null:
		var b: KitMesh.Builder = _builder(730)
		_pipe(b, Vector3(0, -0.5, 0), Vector3(0, POLE_M, 0), 0.065, _m("timber"), 8)
		for y: float in [0.8, 1.3]:
			_pipe(b, Vector3(0, y, 0), Vector3(0, y + 0.2, 0), 0.078, _m("orange"), 8)
		_pipe(b, Vector3(0, POLE_M - 0.02, 0), Vector3(0, POLE_M + 0.06, 0), 0.1, _m("dark"), 8)
		_pole = b.commit()
		var g: KitMesh.Builder = _builder(731)
		_pipe(g, Vector3(0, LAMP_Y - 0.02, 0), Vector3(0, LAMP_Y + 0.17, 0), 0.09, "trim:warm", 10)
		_pole_lamp = g.commit()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j: int in 2:
			for i: int in 9:
				st.set_uv(Vector2(i / 8.0, j))
				st.add_vertex(Vector3(i / 8.0, POLE_M - 0.12 - j * 0.8 + (0.3 if j == 1 else -0.08) * i / 8.0, 0))
		for i: int in 8:
			for k: int in [i, i + 1, i + 10, i, i + 10, i + 9]:
				st.add_index(k)
		st.generate_normals()
		_cloth = st.commit()
	var root := Node3D.new()
	for part: Array in [["Pole", _pole], ["Lamp", _pole_lamp], ["Flag", _cloth]]:
		var mi := MeshInstance3D.new()
		mi.name = part[0]
		mi.mesh = part[1]
		mi.visibility_range_end = 190.0
		root.add_child(mi)
		if part[0] != "Flag":
			KitMat.apply(mi, "repaired", part[0] == "Pole")
	var cloth: MeshInstance3D = root.get_node("Flag")
	var mat: ShaderMaterial = _cloth_mat(side)
	cloth.material_override = mat
	cloth.custom_aabb = AABB(Vector3(-0.3, 1.0, -0.5), Vector3(1.9, 2.3, 1.0))
	return root


static var _cloths: Array[ShaderMaterial] = []

static func _cloth_mat(side: int) -> ShaderMaterial:
	if _cloths.is_empty():
		for c: Color in [Color("#b8561c"), Color("#c9d2d6")]:
			var m := ShaderMaterial.new()
			m.shader = FLAG
			m.set_shader_parameter("cloth", c)
			_cloths.append(m)
	return _cloths[side % 2]


## A tongue of blown snow across the track, x across it and z along: "Snow", flattened as it is pushed.
static func drift(seed_: int, wide: float, high: float) -> Node3D:
	var root := Node3D.new()
	var mid: MeshInstance3D = cushion(Vector3(wide * 0.5, high, 2.1), seed_)
	root.add_child(mid)
	for sd: float in [-1.0, 1.0]:
		var by: MeshInstance3D = cushion(Vector3(wide * 0.3, high * 0.62, 1.6), seed_ + 3 + int(sd))
		by.position = Vector3(sd * wide * 0.36, 0, sd * 0.7)
		root.add_child(by)
	return root
