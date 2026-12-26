extends CleanMark
## 35%, Sun-Glass Flats: the window the glass cutters made of their broken colours stands up in the light: two suns
## over the stepped pit, and the pool at the bottom. The suns throw it on the ground, twice, and the two pictures
## wander with them all day.

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const SPOT := Vector2(-9.0, 30.0)
const W: float = 3.6
const H: float = 3.4
const FOOT: float = 0.35
const NX: int = 13
const NY: int = 12

var _root: Node3D
var _suns: Array[DirectionalLight3D] = []
var _show: float = 1.0


func stand_point() -> Variant:
	return P.spot(self, SPOT)


func plan() -> void:
	P.clear_ground(self, "window", P.facing(self, SPOT.x, SPOT.y), Vector2(4.4, 4.8))


func stand() -> void:
	var xf: Transform3D = P.facing(self, SPOT.x, SPOT.y)
	_root = put(model(), xf) as Node3D
	solid(xf, Vector3(W + 0.3, H + FOOT, 0.3))
	_suns.clear()
	var sky: SkyDirector = world.get("sky_director") as SkyDirector if world != null else null
	if sky != null:
		for l: DirectionalLight3D in [sky.sun, sky.companion]:
			if is_instance_valid(l):
				_suns.append(l)
	_show = 1.0
	if P.fresh(self):
		_before()
	_throw()


func _before() -> void:
	((_root.get_node("Glass") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("woken", 0.0)
	_show = 0.0


## The dust runs off from the foot up, colour by colour; then the picture comes up on the ground.
func play() -> void:
	var glass: ShaderMaterial = (_root.get_node("Glass") as MeshInstance3D).material_override
	P.arrive(self, _root.global_transform, Vector2(2.2, 1.0))
	_before()
	_throw()
	var t: Tween = _root.create_tween()
	t.tween_interval(0.6)
	t.tween_callback(func() -> void: P.sound("oc_glass_wake", "chime", _root.global_position, 0.7, -10.0))
	t.tween_method(func(k: float) -> void: glass.set_shader_parameter("woken", k), 0.0, 1.0, 3.2)
	t.tween_method(func(k: float) -> void:
		_show = k
		_throw(), 0.0, 1.0, 2.5)
	await t.finished


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()
	if _root != null and _show >= 1.0:
		_throw()


func _throw() -> void:
	for i: int in 2:
		var l: DirectionalLight3D = _suns[i] if i < _suns.size() else null
		var way: Vector3 = _root.global_basis.inverse() * l.global_basis.z if is_instance_valid(l) and l.visible else Vector3.DOWN
		set_light(_root, i, way, _show)
	var glass: ShaderMaterial = (_root.get_node("Glass") as MeshInstance3D).material_override
	var day: float = 0.0
	if not _suns.is_empty() and is_instance_valid(_suns[0]):
		day = clampf((_root.global_basis.inverse() * _suns[0].global_basis.z).y * 3.0, 0.0, 1.0)
	glass.set_shader_parameter("glow", lerpf(0.15, 0.85, day))


static func set_light(root: Node3D, i: int, sun: Vector3, show: float) -> void:
	var n: MeshInstance3D = root.get_node("Light%d" % i)
	n.visible = sun.y > 0.1 and show > 0.0
	var m: ShaderMaterial = n.material_override
	m.set_shader_parameter("sun", sun)
	m.set_shader_parameter("strength", show * smoothstep(0.1, 0.35, sun.y) * smoothstep(0.03, 0.25, absf(sun.z)) * (0.62 if i == 0 else 0.34))


const SUNS: Array = [[Vector2(1.2, 2.5), 0.56], [Vector2(2.6, 2.05), 0.36]]  # middle and size, metres from the corner


## What a point of the picture (0..1 across and up) shows: 0, 1 a sun, 2 the sky, 3 to 5 the pit's steps, 6 grass, 7 water.
static func part(p: Vector2) -> int:
	for i: int in 2:
		if (p * Vector2(W, H)).distance_to(SUNS[i][0]) < float(SUNS[i][1]):
			return i
	var side: float = absf(p.x - 0.5) * NX   # panes from the middle
	var row: int = int(p.y * NY)
	if row >= 1 + int(side):  # each step of the pit is a pane wide and a pane high
		return 2
	return (7 if side < 1.5 else 6) if row == 0 and side < 2.5 else 3 + row % 3


static func colour(kind: int, p: Vector2) -> Color:
	match kind:
		0: return Color(1.0, 0.74, 0.14)
		1: return Color(1.0, 0.4, 0.1)
		2: return Color(1.0, 0.66, 0.4).lerp(Color(0.16, 0.52, 0.86), clampf((p.y - 0.15) / 0.7, 0.0, 1.0))
		6: return Color(0.4, 0.74, 0.2)
		7: return Color(0.08, 0.78, 0.72)
	return [Color(0.9, 0.27, 0.12), Color(0.97, 0.55, 0.14), Color(0.62, 0.15, 0.3)][kind - 3]


static func _panes(leads: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4207
	var at_: Array = []
	for j: int in NY + 1:
		var row: Array[Vector2] = []
		for i: int in NX + 1:
			var p := Vector2(float(i) / NX, float(j) / NY)
			if i > 0 and i < NX and j > 0 and j < NY:
				p += Vector2(rng.randf_range(-0.14, 0.14) / NX, rng.randf_range(-0.14, 0.14) / NY)
				for s: Array in SUNS:  # corners near a sun's edge move onto it, so the suns are round
					var d: Vector2 = p * Vector2(W, H) - (s[0] as Vector2)
					if absf(d.length() - float(s[1])) < 0.17:
						p = ((s[0] as Vector2) + d.normalized() * float(s[1])) / Vector2(W, H)
			row.append(p)
		at_.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	var tri := func(pts: Array[Vector2], c: Color, z: float) -> void:
		for p: Vector2 in pts:
			st.set_color(c)
			st.set_uv(p)
			st.add_vertex(Vector3((p.x - 0.5) * W, FOOT + p.y * H, z))
	for j: int in NY:
		for i: int in NX:
			var a: Vector2 = at_[j][i]
			var b: Vector2 = at_[j][i + 1]
			var c: Vector2 = at_[j + 1][i + 1]
			var d: Vector2 = at_[j + 1][i]
			# Cut the way in which the two halves differ, if they do in one of the two.
			var halves: Array = [[a, b, c], [a, c, d], [a, c]]
			var other: Array = [[a, b, d], [b, c, d], [b, d]]
			if _split(halves) == _split(other) and (i + j) % 2 == 0 or not _split(halves) and _split(other):
				halves = other
			var shade: float = rng.randf_range(-0.14, 0.14)
			for k: int in 2:
				var h: Array = halves[k]
				var mid: Vector2 = (h[0] + h[1] + h[2]) / 3.0
				var col: Color = colour(part(mid), mid)
				col = (col.lightened(shade) if shade > 0.0 else col.darkened(-shade)).srgb_to_linear()
				col.a = 0.5
				tri.call([h[0], h[2], h[1]] as Array[Vector2], col, 0.0)
			if leads:
				var edges: Array = [[a, b], [a, d]]
				if _split(halves):
					edges.append(halves[2])
				for e: Array in edges:
					var u: Vector2 = Vector2((e[1].x - e[0].x) * W, (e[1].y - e[0].y) * H).normalized().orthogonal() * 0.016
					var s := Vector2(u.x / W, u.y / H)
					for z: float in [-0.012, 0.012]:
						tri.call([e[0] + s, e[1] + s, e[1] - s] as Array[Vector2], Color(0, 0, 0, 1), z)
						tri.call([e[0] + s, e[1] - s, e[0] - s] as Array[Vector2], Color(0, 0, 0, 1), z)
	return st.commit()


static func _split(halves: Array) -> bool:
	return part((halves[0][0] + halves[0][1] + halves[0][2]) / 3.0) != part((halves[1][0] + halves[1][1] + halves[1][2]) / 3.0)


static func model() -> Node3D:
	var root := Node3D.new()
	root.add_child(P.kit(81, func(b: KitMesh.Builder) -> void:
		for sx: float in [-1.0, 1.0]:
			b.box("paint:#2f7f7c", Vector3(0.16, H + 0.5, 0.18), P.at(Vector3(sx * (W * 0.5 + 0.07), FOOT + H * 0.5 - 0.12, 0)), 0.02)
			b.box("concrete", Vector3(0.6, 0.4, 1.7), P.at(Vector3(sx * (W * 0.5 + 0.07), 0.02, 0)), 0.05)
			for sz: float in [-1.0, 1.0]:
				b.rod("paint:#2f7f7c", Vector3(sx * (W * 0.5 + 0.07), 1.5, 0), Vector3(sx * (W * 0.5 + 0.07), 0.2, sz * 0.7), 0.04, 6)
		for y: float in [FOOT - 0.06, FOOT + H + 0.06]:
			b.box("paint:#2f7f7c", Vector3(W + 0.3, 0.14, 0.18), P.at(Vector3(0, y, 0)), 0.02)
		for sx: float in [-1.0, 1.0]:
			b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.05, -0.015, 0), Vector3(0.09, -0.015, 0), Vector3(0.09, 0.015, 0), Vector3(0.05, 0.015, 0), Vector3(0.05, -0.015, 0)]), 12), P.at(Vector3(sx * W * 0.35, FOOT + H + 0.22, 0), Vector3(90, 0, 0)))))
	var glass: MeshInstance3D = P.node(_panes(true), P.shader("marks_early_window"), Transform3D.IDENTITY, false)
	glass.name = "Glass"
	root.add_child(glass)
	var flat: ArrayMesh = _panes(false)
	for i: int in 2:
		var l: MeshInstance3D = P.node(flat, P.shader("marks_early_light"), Transform3D.IDENTITY, false)
		l.name = "Light%d" % i
		l.custom_aabb = AABB(Vector3(-34, -1, -34), Vector3(68, 5, 68))
		l.visible = false
		root.add_child(l)
	return root


static func bench(_what: String) -> Array[Node3D]:
	var n: Node3D = model()
	set_light(n, 0, Vector3(-0.45, 0.67, -0.6).normalized(), 1.0)
	set_light(n, 1, Vector3(-0.8, 0.6, -0.4).normalized(), 1.0)
	return [n]
