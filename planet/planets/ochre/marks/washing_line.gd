extends CleanMark
## 4%, Spring Terraces: there is water, so the crew did B shift's washing, everything that lay about: overalls,
## socks, a tablecloth, one boot and a spanner. It hangs there for good and moves in the wind.

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const SPOT := Vector2(-8.0, 32.0)
const HALF: float = 5.2
const LINE_Y: float = 2.75
const SAG: float = 0.42
const ORANGE := Color(0.8, 0.3, 0.05)
const BLUE := Color(0.2, 0.36, 0.5)
const CREAM := Color(0.8, 0.73, 0.58)
const TEAL := Color(0.12, 0.45, 0.43)

var _root: Node3D


func stand_point() -> Variant:
	return P.spot(self, SPOT)


func plan() -> void:
	P.clear_ground(self, "line", P.facing(self, SPOT.x, SPOT.y), Vector2(6.2, 3.4))


func stand() -> void:
	var xf: Transform3D = P.facing(self, SPOT.x, SPOT.y)
	_root = put(model(), xf) as Node3D
	for sx: float in [-1.0, 1.0]:
		solid(xf.translated_local(Vector3(sx * HALF, 0, 0)), Vector3(0.25, 3.0, 0.25))
	solid(xf.translated_local(Vector3(-3.4, 0, 1.1)), Vector3(1.1, 0.7, 1.1))
	if P.fresh(self):
		_hang(0.0)


func _hang(k: float) -> void:
	((_root.get_node("Cloth") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("hung", k)


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


## It is hung up piece by piece, from left to right.
func play() -> void:
	P.arrive(self, _root.global_transform, Vector2(5.0, 1.4))
	_hang(0.0)
	var t: Tween = _root.create_tween()
	t.tween_interval(0.7)
	t.tween_method(_hang, 0.0, 1.0, 5.0)
	for k: int in 4:
		var s: Tween = _root.create_tween()
		s.tween_interval(1.0 + k * 1.15)
		s.tween_callback(func() -> void: P.sound("oc_cloth", "whoosh", _root.to_global(Vector3(-4.0 + k * 2.6, 2, 0)), 1.5, -16.0))
	await t.finished


static func line_y(x: float) -> float:
	return LINE_Y - SAG * (1.0 - pow(x / HALF, 2.0))


## Each piece: x of its middle, then its cuts [x offset, top below the line, width at the top, width at the hem, length, colour].
static func pieces() -> Array:
	return [
		[-4.2, [[0, 0, 0.62, 0.62, 0.95, CREAM]]],
		[-3.2, overalls(ORANGE, 1.0)],
		[-2.15, overalls(ORANGE, 1.12)],
		[-1.35, [[0, 0, 0.17, 0.15, 0.62, Color(0.75, 0.16, 0.1)], [0.05, 0.62, 0.26, 0.24, 0.13, CREAM]]],
		[-0.95, [[0, 0, 0.17, 0.15, 0.62, TEAL], [0.05, 0.62, 0.26, 0.24, 0.13, CREAM]]],
		[0.35, check()],
		[1.85, overalls(BLUE, 1.0)],
		[2.75, overalls(ORANGE, 0.55)],
		[4.25, [[0, 0, 0.7, 0.72, 0.8, Color(0.86, 0.62, 0.08)], [0, 0.3, 0.72, 0.725, 0.09, Color(0.9, 0.9, 0.86)], [0, 0.55, 0.725, 0.73, 0.09, Color(0.9, 0.9, 0.86)]]],
	]


static func overalls(c: Color, s: float) -> Array:
	var trim: Color = c.darkened(0.35)
	return [[-0.2 * s, 0, 0.09 * s, 0.09 * s, 0.24 * s, trim], [0.2 * s, 0, 0.09 * s, 0.09 * s, 0.24 * s, trim],
		[0, 0.2 * s, 0.5 * s, 0.68 * s, 0.5 * s, c], [0, 0.33 * s, 0.26 * s, 0.26 * s, 0.17 * s, trim],
		[-0.18 * s, 0.7 * s, 0.33 * s, 0.31 * s, 0.86 * s, c], [0.18 * s, 0.7 * s, 0.33 * s, 0.31 * s, 0.86 * s, c],
		[-0.18 * s, 1.5 * s, 0.33 * s, 0.33 * s, 0.09 * s, trim], [0.18 * s, 1.5 * s, 0.33 * s, 0.33 * s, 0.09 * s, trim]]


## The canteen's tablecloth.
static func check() -> Array:
	var out: Array = []
	for i: int in 6:
		for j: int in 5:
			var c: Color = CREAM if (i + j) % 2 == 0 else Color(0.72, 0.17, 0.12)
			out.append([(i - 2.5) * 0.27, j * 0.25, 0.27, 0.27, 0.25, c])
	return out


static func model() -> Node3D:
	var root := Node3D.new()
	root.add_child(P.kit(41, _frame))
	var cloth: MeshInstance3D = P.node(_cloth(), P.shader("marks_early_cloth"))
	cloth.name = "Cloth"
	cloth.custom_aabb = AABB(Vector3(-HALF, 0, -1), Vector3(HALF * 2.0, 3, 2))
	root.add_child(cloth)
	return root


static func _frame(b: KitMesh.Builder) -> void:
	for sx: float in [-1.0, 1.0]:
		b.box(P.TIMBER, Vector3(0.16, 3.6, 0.16), P.at(Vector3(sx * HALF, 1.3, 0), Vector3(0, 0, -2.5 * sx)), 0.02)
		b.box(P.TIMBER, Vector3(0.12, 0.12, 1.0), P.at(Vector3(sx * HALF, 2.8, 0)), 0.02)
		b.rod("dark_steel", Vector3(sx * HALF, 2.7, 0), Vector3(sx * (HALF + 1.1), -0.1, 0), 0.018, 5)
	var pts := PackedVector3Array()
	for k: int in 25:
		var x: float = lerpf(-HALF, HALF, k / 24.0)
		pts.append(Vector3(x, line_y(x), 0))
	b.tube("paint:#d8cdb4", pts, 0.014, 5)
	for p: Array in pieces():  # two pegs each
		var half: float = 0.2 if (p[1] as Array).size() > 3 else maxf(float(p[1][0][2]) * 0.4, 0.05)
		if (p[1] as Array).size() > 10:
			half = 0.72
		for sx: float in [-half, half]:
			var x: float = float(p[0]) + sx
			b.box("wood:#c79a62", Vector3(0.035, 0.13, 0.045), P.at(Vector3(x, line_y(x) - 0.02, 0)), 0.006)
	# What a robot also takes for washing: a boot by its lace, and a spanner.
	var bx: float = 3.3
	var by: float = line_y(bx)
	b.rod("paint:#d8cdb4", Vector3(bx, by, 0), Vector3(bx, by - 0.26, 0), 0.008, 4)
	var boot: Transform3D = P.at(Vector3(bx, by - 0.56, 0), Vector3(0, 25, -14)) * Transform3D(Basis.from_scale(Vector3.ONE * 1.35), Vector3.ZERO)
	b.box("paint:#6b4327", Vector3(0.17, 0.32, 0.18), boot * P.at(Vector3(0, 0.1, 0)), 0.05, 2)
	b.box("paint:#6b4327", Vector3(0.34, 0.15, 0.18), boot * P.at(Vector3(0.09, -0.08, 0)), 0.06, 2)
	b.box("rubber", Vector3(0.37, 0.045, 0.2), boot * P.at(Vector3(0.09, -0.17, 0)), 0.015)
	var sp: Transform3D = P.at(Vector3(3.72, line_y(3.72) - 0.06, 0), Vector3(0, 0, 4))
	b.box("steel", Vector3(0.085, 0.74, 0.035), sp * P.at(Vector3(0, -0.45, 0)), 0.01)
	for y: float in [-0.06, -0.86]:
		b.cyl("steel", 0.11, 0.04, sp * P.at(Vector3(0, y, -0.017), Vector3(90, 0, 0)), 0.008, 6)
	b.box("wood:#c79a62", Vector3(0.035, 0.13, 0.05), P.at(Vector3(3.72, line_y(3.72) - 0.02, 0)), 0.006)
	# The tub it was done in, with its board, and the empty basket.
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.44, 0, 0), Vector3(0.54, 0.46, 0), Vector3(0.57, 0.47, 0), Vector3(0.57, 0.5, 0), Vector3(0.52, 0.5, 0), Vector3(0.5, 0.4, 0)]), 22), P.at(Vector3(-3.4, 0, 1.1)))
	b.cyl("paint:#dfe9e6", 0.5, 0.03, P.at(Vector3(-3.4, 0.4, 1.1)), 0.01, 22)
	for k: int in 11:
		var a: float = k * 2.4
		var r: float = 0.07 + 0.05 * (k % 3)
		b.add("paint:#f4f4ee", KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 0), Vector3(r * 0.86, r * 0.5, 0), Vector3(r * 0.5, r * 0.86, 0), Vector3(0, r, 0)]), 8), P.at(Vector3(-3.4 + cos(a) * 0.035 * k, 0.42, 1.1 + sin(a) * 0.035 * k)))
	b.box(P.TIMBER, Vector3(0.42, 0.9, 0.04), P.at(Vector3(-3.2, 0.52, 1.0), Vector3(-22, 20, 0)), 0.01)
	for k: int in 6:
		b.box("steel", Vector3(0.32, 0.03, 0.03), P.at(Vector3(-3.2, 0.52, 1.0), Vector3(-22, 20, 0)) * P.at(Vector3(0, 0.3 - k * 0.09, 0.03)), 0.01)


static func _cloth() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var all: Array = pieces()
	for i: int in all.size():
		var x0: float = all[i][0]
		var top: float = line_y(x0)
		var n: int = 0
		for c: Array in all[i][1]:
			var rows: int = maxi(1, int(ceil(float(c[4]) / 0.12)))
			var cols: int = maxi(1, int(ceil(float(c[3]) / 0.16)))
			var lift: float = 0.004 * (n % 8) if (all[i][1] as Array).size() < 12 else 0.0
			n += 1
			for r: int in rows:
				for q: int in cols:
					for v: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var f: float = float(r + v.y) / rows
						var down: float = float(c[1]) + float(c[4]) * f
						var x: float = x0 + float(c[0]) + (float(q + v.x) / cols - 0.5) * lerpf(c[2], c[3], f)
						st.set_color((c[5] as Color).srgb_to_linear())
						st.set_normal(Vector3.BACK)
						st.set_uv(Vector2(i * 0.37, down))
						st.set_uv2(Vector2(float(i) / all.size(), top))
						st.add_vertex(Vector3(x, line_y(x) - down - 0.02, lift))
	return st.commit()


static func bench(_what: String) -> Array[Node3D]:
	return [model()]
