extends RefCounted
## What the weather balloons (balloons.gd) are made of. Everything stands on y = 0 of its own node, and
## is built with the kit the bases use.

const SKIN_SHADER := preload("res://planet/planets/rime/jobs/balloons_skin.gdshader")
const RIBBON_SHADER := preload("res://planet/planets/rime/jobs/balloons_ribbon.gdshader")

const SKINS: Dictionary = {  # [skin, band]
	"cream": [Color(0.93, 0.88, 0.77), Color(0.87, 0.4, 0.14)],
	"orange": [Color(0.9, 0.46, 0.17), Color(0.95, 0.9, 0.8)],
	"lamp": [Color(0.95, 0.86, 0.68), Color(0.24, 0.36, 0.48)],
}
const TALL: float = 3.5  # a full balloon, neck to crown
const WIDE: float = 1.45
const NECK_Y: float = 1.05  # of the launch stand's ring
const PALETTE: Dictionary = {"main": "#e8eef2", "accent": "navy"}

static var _made: Dictionary = {}


static func _b(seed_: int, state: String = "restored") -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, PALETTE, state)


static func _m(key: String) -> String:
	return TideProps.m(null, key)


## The teardrop: UV.x round it, UV.y from the neck to the crown.
static func _drop() -> ArrayMesh:
	if _made.has("drop"):
		return _made["drop"]
	const SIDES := 30
	const RINGS := 22
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var prof := PackedVector2Array()
	for j: int in RINGS + 1:
		var t: float = float(j) / RINGS
		# a round crown that runs down into a narrow neck
		var a: float = PI * (1.0 - t)
		var y: float = 0.5 - 0.5 * cos(PI - a)
		var r: float = sin(a) * (1.0 - 0.42 * pow(1.0 - y, 1.6))
		prof.append(Vector2(maxf(r * WIDE, 0.09 if t < 0.5 else 0.0), y * TALL))
	for j: int in RINGS + 1:
		var d: Vector2 = prof[mini(j + 1, RINGS)] - prof[maxi(j - 1, 0)]
		for i: int in SIDES + 1:
			var a: float = TAU * i / SIDES
			v.append(Vector3(cos(a) * prof[j].x, prof[j].y, sin(a) * prof[j].x))
			n.append(Vector3(cos(a) * d.y, -d.x, sin(a) * d.y).normalized())
			uv.append(Vector2(float(i) / SIDES, float(j) / RINGS))
	for j: int in RINGS:
		for i: int in SIDES:
			var q: int = j * (SIDES + 1) + i
			idx.append_array([q, q + 1, q + SIDES + 2, q, q + SIDES + 2, q + SIDES + 1])
	_made["drop"] = _mesh(v, n, uv, idx)
	return _made["drop"]


static func _strip() -> ArrayMesh:
	if _made.has("strip"):
		return _made["strip"]
	const PARTS := 44
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j: int in PARTS + 1:
		for x: int in 2:
			v.append(Vector3(x - 0.5, 0, 0))
			n.append(Vector3.BACK)
			uv.append(Vector2(x, float(j) / PARTS))
	for j: int in PARTS:
		idx.append_array([j * 2, j * 2 + 1, j * 2 + 3, j * 2, j * 2 + 3, j * 2 + 2])
	_made["strip"] = _mesh(v, n, uv, idx)
	return _made["strip"]


static func _mesh(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## A balloon, its neck at the node's origin.
static func skin(kind: String, fill: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Skin"
	mi.mesh = _drop()
	var mat := ShaderMaterial.new()
	mat.shader = SKIN_SHADER
	mat.set_shader_parameter("col", SKINS[kind][0])
	mat.set_shader_parameter("band", SKINS[kind][1])
	mat.set_shader_parameter("fill", fill)
	mat.set_shader_parameter("lamp", 1.0 if kind == "lamp" else 0.0)
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 4.6, 4))
	return mi


static func ribbon(width: float = 0.24, wave: float = 0.5) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Ribbon"
	mi.mesh = _strip()
	var mat := ShaderMaterial.new()
	mat.shader = RIBBON_SHADER
	mat.set_shader_parameter("width", width)
	mat.set_shader_parameter("wave", wave)
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-12, -20, -12), Vector3(24, 24, 24))
	return mi


## The weather box: white, louvred, an orange lid, a paper drum behind a little window. Its middle is the
## node's origin.
static func box(lamp: bool = false) -> Node3D:
	var b: KitMesh.Builder = _b(41)
	var o := Vector3.ZERO
	var bs := Basis()
	TideProps.box(b, o, bs, Vector3.ZERO, Vector3(0.5, 0.44, 0.4), _m("#e9eef1"), Vector3.ZERO, 0.03)
	TideProps.box(b, o, bs, Vector3(0, 0.25, 0), Vector3(0.58, 0.07, 0.48), _m("#c9672a"), Vector3.ZERO, 0.02)
	TideProps.box(b, o, bs, Vector3(0, -0.24, 0), Vector3(0.54, 0.05, 0.44), _m("#c9672a"), Vector3.ZERO, 0.02)
	for s: float in [-1.0, 1.0]:
		for k: int in 4:
			TideProps.box(b, o, bs, Vector3(s * 0.255, -0.13 + k * 0.085, 0), Vector3(0.02, 0.03, 0.32), _m("#aab6bf"), Vector3(0, 0, s * 25.0), 0.0)
	TideProps.box(b, o, bs, Vector3(0, 0.03, 0.2), Vector3(0.34, 0.24, 0.02), _m("#33404a"), Vector3.ZERO, 0.01)
	TideProps.pipe(b, o, bs, Vector3(-0.13, 0.03, 0.2), Vector3(0.13, 0.03, 0.2), 0.075, _m("#efe7d2"), 10)
	TideProps.box(b, o, bs, Vector3(0.02, 0.05, 0.277), Vector3(0.2, 0.012, 0.006), _m("red"), Vector3(0, 0, 8.0), 0.0)
	for s: float in [-1.0, 1.0]:  # the sling it hangs in
		b.rod(_m("rope_line"), Vector3(s * 0.26, 0.26, 0), Vector3(0, 0.75, 0), 0.012, 4)
	if lamp:
		TideProps.pipe(b, o, bs, Vector3(0, -0.28, 0), Vector3(0, -0.46, 0), 0.09, _m("lamp_warm"), 10)
		TideProps.pipe(b, o, bs, Vector3(0, -0.46, 0), Vector3(0, -0.5, 0), 0.11, _m("steel"), 10)
	var out := Node3D.new()
	out.name = "Box"
	out.add_child(KitMesh.instance(b))
	return out


## The little parachute, its cords' knot at the node's origin.
static func chute() -> Node3D:
	var out := Node3D.new()
	out.name = "Chute"
	const SIDES := 24
	const RINGS := 6
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for i: int in SIDES:  # a gore at a time, so that its colour ends at the seam
		var shade: Color = SKINS["orange"][0] if (i / 3) % 2 == 0 else SKINS["cream"][0]
		var from: int = v.size()
		for j: int in RINGS + 1:
			for s: int in 2:
				var a: float = TAU * (i + s) / SIDES
				var t: float = float(j) / RINGS * PI * 0.47
				var puff: float = 1.0 + 0.05 * absf(sin(a * 4.0))
				var p := Vector3(cos(a) * sin(t) * puff, cos(t) * 0.72, sin(a) * sin(t) * puff)
				v.append(p * 1.25 + Vector3(0, 1.75, 0))
				n.append(Vector3(p.x, p.y * 1.6, p.z).normalized())
				col.append(shade)
		for j: int in RINGS:
			var q: int = from + j * 2
			idx.append_array([q, q + 1, q + 3, q, q + 3, q + 2])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.75
	mat.backlight_enabled = true
	mat.backlight = Color(0.4, 0.26, 0.14)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	out.add_child(mi)
	var b: KitMesh.Builder = _b(43)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		b.rod(_m("rope_line"), Vector3.ZERO, Vector3(cos(a) * 1.24, 1.84, sin(a) * 1.24), 0.009, 3)
	out.add_child(KitMesh.instance(b))
	return out


## The launch stand: a low round deck, a padded ring on four legs for the neck, a cleat for the line.
static func stand() -> Node3D:
	var b: KitMesh.Builder = _b(44)
	var o := Vector3.ZERO
	var bs := Basis()
	TideProps.pipe(b, o, bs, Vector3(0, -0.4, 0), Vector3(0, 0.12, 0), 1.5, _m("timber"), 20)
	TideProps.pipe(b, o, bs, Vector3(0, -0.4, 0), Vector3(0, 0.09, 0), 1.58, _m("steel"), 20)
	for k: int in 7:  # the planks' joints
		var x: float = -1.2 + k * 0.4
		var half: float = sqrt(1.5 * 1.5 - x * x) - 0.04
		TideProps.box(b, o, bs, Vector3(x, 0.121, 0), Vector3(0.025, 0.006, half * 2.0), _m("#3b3026"), Vector3.ZERO, 0.0)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		b.rod(_m("#c9672a"), Vector3(cos(a) * 0.95, 0.1, sin(a) * 0.95), Vector3(cos(a) * 0.5, NECK_Y, sin(a) * 0.5), 0.035, 6)
	for k: int in 20:
		var a0: float = TAU * k / 20.0
		var a1: float = TAU * (k + 1) / 20.0
		b.rod(_m("cream"), Vector3(cos(a0) * 0.5, NECK_Y, sin(a0) * 0.5), Vector3(cos(a1) * 0.5, NECK_Y, sin(a1) * 0.5), 0.06, 8)
	# the cleat, on the side of the yard
	TideProps.box(b, o, bs, Vector3(0, 0.3, 1.3), Vector3(0.1, 0.4, 0.1), _m("steel"), Vector3.ZERO, 0.01)
	b.rod(_m("steel"), Vector3(-0.2, 0.5, 1.3), Vector3(0.2, 0.5, 1.3), 0.03, 6)
	for k: int in 3:
		b.rod(_m("#c9672a"), Vector3(-0.09, 0.42 + k * 0.035, 1.24), Vector3(0.09, 0.4 + k * 0.035, 1.36), 0.018, 5)
	var out := Node3D.new()
	out.name = "Stand"
	out.add_child(KitMesh.instance(b))
	var body: StaticBody3D = TideProps.solid_cyl(out, o, bs, Vector3(0, 0, 0), Vector3(0, 1.0, 0), 0.8)
	body.name = "Solid"
	return out


## The gas: a fat cylinder in a cradle with a hand wheel (child "Wheel") and a hose that runs off along -x.
static func gas(hose_to: Vector3) -> Node3D:
	var b: KitMesh.Builder = _b(45)
	var o := Vector3.ZERO
	var bs := Basis()
	TideProps.box(b, o, bs, Vector3(0, 0.05, 0), Vector3(1.0, 0.3, 0.8), _m("concrete"), Vector3.ZERO, 0.04)
	TideProps.pipe(b, o, bs, Vector3(0, 0.2, 0), Vector3(0, 1.35, 0), 0.3, _m("#a8452f"), 16)
	TideProps.pipe(b, o, bs, Vector3(0, 1.35, 0), Vector3(0, 1.5, 0), 0.2, _m("#a8452f"), 16)
	TideProps.pipe(b, o, bs, Vector3(0, 0.95, 0), Vector3(0, 1.1, 0), 0.31, _m("cream"), 16)
	TideProps.pipe(b, o, bs, Vector3(0, 1.5, 0), Vector3(0, 1.72, 0), 0.07, _m("steel"), 8)
	TideProps.pipe(b, o, bs, Vector3(0, 1.62, 0), Vector3(-0.28, 1.62, 0), 0.05, _m("steel"), 8)
	var pts := PackedVector3Array([Vector3(-0.28, 1.62, 0), Vector3(-0.55, 1.4, 0), Vector3(-0.66, 0.6, 0.05), Vector3(-0.8, 0.12, 0.12),
		hose_to.lerp(Vector3(-0.8, 0.12, 0.12), 0.45), hose_to + Vector3(0.45, 0.1, 0), hose_to + Vector3(0.12, 0.5, 0), hose_to + Vector3(0, NECK_Y - 0.1, 0)])
	b.tube(_m("dark_rubber"), pts, 0.045, 7, 0.2)
	var out := Node3D.new()
	out.name = "Gas"
	out.add_child(KitMesh.instance(b))
	var w: KitMesh.Builder = _b(46)
	for k: int in 14:
		var a0: float = TAU * k / 14.0
		var a1: float = TAU * (k + 1) / 14.0
		w.rod(_m("red"), Vector3(cos(a0) * 0.2, 0, sin(a0) * 0.2), Vector3(cos(a1) * 0.2, 0, sin(a1) * 0.2), 0.026, 6)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		w.rod(_m("red"), Vector3.ZERO, Vector3(cos(a) * 0.2, 0, sin(a) * 0.2), 0.018, 5)
	var wheel: MeshInstance3D = KitMesh.instance(w)
	wheel.name = "Wheel"
	wheel.position.y = 1.74
	out.add_child(wheel)
	TideProps.solid_cyl(out, o, bs, Vector3.ZERO, Vector3(0, 1.7, 0), 0.4)
	return out


## The table the boxes wait on, three places side by side (shelf(k)).
static func table() -> Node3D:
	var b: KitMesh.Builder = _b(47)
	var o := Vector3.ZERO
	var bs := Basis()
	for x: float in [-1.05, 1.05]:
		for z: float in [-0.26, 0.26]:
			TideProps.box(b, o, bs, Vector3(x, 0.32, z), Vector3(0.09, 1.0, 0.09), _m("timber2"), Vector3.ZERO, 0.01)
	TideProps.box(b, o, bs, Vector3(0, 0.84, 0), Vector3(2.4, 0.08, 0.76), _m("timber"), Vector3.ZERO, 0.02)
	TideProps.box(b, o, bs, Vector3(0, 0.36, 0), Vector3(2.1, 0.05, 0.5), _m("timber2"), Vector3.ZERO, 0.01)
	TideProps.box(b, o, bs, Vector3(0, 1.05, -0.36), Vector3(2.4, 0.36, 0.05), _m("#3d5a73"), Vector3.ZERO, 0.02)
	for k: int in 3:  # coils of ribbon and a tin below
		var c := Vector3(-0.7 + k * 0.42, 0.39, 0)
		TideProps.pipe(b, c, bs, Vector3.ZERO, Vector3(0, 0.12, 0), 0.16, _m("#c9672a" if k % 2 == 0 else "cream"), 12)
		TideProps.pipe(b, c, bs, Vector3(0, 0.11, 0), Vector3(0, 0.13, 0), 0.06, _m("#33404a"), 8)
	TideProps.box(b, o, bs, Vector3(0.65, 0.5, 0), Vector3(0.44, 0.24, 0.3), _m("#3d5a73"), Vector3(0, 12, 0), 0.02)
	var out := Node3D.new()
	out.name = "Table"
	out.add_child(KitMesh.instance(b))
	TideProps.solid_box(out, o, bs, Vector3(0, 0.6, 0), Vector3(2.4, 1.2, 0.76))
	return out


static func shelf(k: int) -> Vector3:
	return Vector3(-0.78 + k * 0.78, 1.145, 0.02)


## A thin pole with three streamers at the top (children "Streamer0".."2").
static func streamers() -> Node3D:
	var b: KitMesh.Builder = _b(48)
	var o := Vector3.ZERO
	TideProps.pipe(b, o, Basis(), Vector3(0, -0.4, 0), Vector3(0, 0.16, 0), 0.2, _m("concrete"), 10)
	TideProps.pipe(b, o, Basis(), Vector3(0, 0, 0), Vector3(0, 3.7, 0), 0.05, _m("cream"), 8)
	TideProps.pipe(b, o, Basis(), Vector3(0, 3.7, 0), Vector3(0, 3.8, 0), 0.08, _m("#c9672a"), 8)
	var out := Node3D.new()
	out.name = "Streamers"
	out.add_child(KitMesh.instance(b))
	for k: int in 3:
		var r: MeshInstance3D = ribbon(0.16, 0.16)
		r.name = "Streamer%d" % k
		r.position.y = 3.6 - k * 0.26
		out.add_child(r)
	TideProps.solid_cyl(out, o, Basis(), Vector3.ZERO, Vector3(0, 3.6, 0), 0.12)
	return out


const HOOK_Y: float = 2.95  # where a ribbon catches on a snow pole


## An old snow pole: dark, so that a ribbon shows on it, a crossbar with a little vane, snow blown up round its foot.
static func pole(k: int) -> Node3D:
	var b: KitMesh.Builder = _b(49 + k)
	var o := Vector3.ZERO
	var lean := Basis()
	for i: int in 7:
		TideProps.pipe(b, o, lean, Vector3(0, -0.5 if i == 0 else i * 0.55, 0), Vector3(0, i * 0.55 + 0.55, 0), 0.085, _m("#2b4256" if i in [2, 5, 6] else "#6d5a45"), 10)
	TideProps.box(b, o, lean, Vector3(0, 3.0, 0), Vector3(1.0, 0.07, 0.07), _m("steel"), Vector3.ZERO, 0.01)
	for s: float in [-1.0, 1.0]:
		b.rod(_m("steel"), Vector3(s * 0.48, 3.0, 0), Vector3(s * 0.52, 3.2, 0), 0.02, 5)
	b.rod(_m("steel"), Vector3(0, 3.85, 0), Vector3(0, 4.2, 0), 0.02, 5)
	TideProps.box(b, o, Basis(Vector3.UP, 0.6 + k), Vector3(-0.2, 4.15, 0), Vector3(0.4, 0.2, 0.015), _m("#c9672a"), Vector3.ZERO, 0.0)
	b.rod(_m("steel"), Vector3(0, 4.15, 0), Basis(Vector3.UP, 0.6 + k) * Vector3(0.4, 0, 0) + Vector3(0, 4.15, 0), 0.014, 4)
	TideProps.pipe(b, o, lean, Vector3(0, -0.4, 0), Vector3(0, 0.1, 0), 0.28, _m("concrete"), 10)
	var out := Node3D.new()
	out.name = "SnowPole%d" % k
	out.add_child(KitMesh.instance(b))
	TideProps.solid_cyl(out, o, Basis(), Vector3.ZERO, Vector3(0, 3.6, 0), 0.2)
	return out


## A bench to look out from: two sawn logs and a plank with a back, a lantern on a post beside it. Faces +z.
static func bench() -> Node3D:
	var b: KitMesh.Builder = _b(52)
	var o := Vector3.ZERO
	var bs := Basis()
	for x: float in [-0.7, 0.7]:
		TideProps.box(b, o, bs, Vector3(x, 0.1, 0), Vector3(0.16, 0.7, 0.5), _m("timber2"), Vector3.ZERO, 0.02)
		TideProps.box(b, o, bs, Vector3(x, 0.72, -0.24), Vector3(0.1, 0.62, 0.08), _m("timber2"), Vector3(-10, 0, 0), 0.01)
	for z: float in [-0.13, 0.13]:
		TideProps.box(b, o, bs, Vector3(0, 0.48, z), Vector3(1.9, 0.07, 0.24), _m("timber"), Vector3.ZERO, 0.02)
	TideProps.box(b, o, bs, Vector3(0, 0.88, -0.27), Vector3(1.9, 0.2, 0.06), _m("timber"), Vector3(-10, 0, 0), 0.02)
	TideProps.pipe(b, o, bs, Vector3(1.35, -0.3, -0.1), Vector3(1.35, 1.3, -0.1), 0.045, _m("steel"), 8)
	TideProps.box(b, o, bs, Vector3(1.35, 1.33, -0.1), Vector3(0.24, 0.05, 0.24), _m("steel"), Vector3.ZERO, 0.01)
	TideProps.pipe(b, o, bs, Vector3(1.35, 1.36, -0.1), Vector3(1.35, 1.58, -0.1), 0.08, _m("lamp_warm"), 10)
	TideProps.box(b, o, bs, Vector3(1.35, 1.61, -0.1), Vector3(0.24, 0.05, 0.24), _m("steel"), Vector3.ZERO, 0.01)
	var out := Node3D.new()
	out.name = "Bench"
	out.add_child(KitMesh.instance(b))
	TideProps.solid_box(out, o, bs, Vector3(0, 0.5, -0.05), Vector3(1.9, 1.0, 0.55))
	return out
