extends CleanMark
## 45%, the depot: the crew read the last job on Sam's board and did it by themselves. Under a sheet by the yard
## stands somebody made of an oil drum, two lamps and spanners. It is Lumi, more or less, with a broom.

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const SPOT := Vector2(-2.0, 23.0)

var _root: Node3D


func stand_point() -> Variant:
	return P.spot(self, SPOT)


func plan() -> void:
	P.clear_ground(self, "statue", P.facing(self, SPOT.x, SPOT.y), Vector2(2.4, 3.6))


func stand() -> void:
	var xf: Transform3D = P.facing(self, SPOT.x, SPOT.y)
	_root = put(model(), xf) as Node3D
	solid(xf, Vector3(1.9, 3.4, 1.7))
	(_root.get_node("Sheet") as Node3D).visible = P.fresh(self)


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


func play() -> void:
	var sheet: Node3D = _root.get_node("Sheet")
	var eyes: StandardMaterial3D = (_root.get_node("Eyes") as MeshInstance3D).material_override
	P.arrive(self, _root.global_transform, Vector2(1.4, 1.4))
	sheet.visible = true
	eyes.emission_energy_multiplier = 0.0
	var t: Tween = _root.create_tween()
	t.tween_interval(1.4)
	t.tween_callback(func() -> void: P.sound("oc_sheet", "whoosh", _root.global_position, 0.8, -8.0))
	t.tween_property(sheet, "position", Vector3(0, 0.0, -1.7), 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(sheet, "scale", Vector3(1.25, 0.05, 1.0), 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(sheet, "rotation:x", -0.12, 1.5)
	t.tween_callback(func() -> void: P.dust(_root.to_global(Vector3(0, 0.2, -1.7)), 0.8))
	t.tween_property(sheet, "scale", Vector3(1.2, 0.01, 0.9), 0.4)
	t.tween_callback(sheet.hide)
	t.tween_interval(0.5)
	t.tween_property(eyes, "emission_energy_multiplier", 1.2, 1.2)
	t.tween_interval(6.0)
	t.tween_callback(func() -> void: chat([{"lumi": tr("My head is not that big.")}, {"juno": tr("It is a very good likeness.")}]))
	await t.finished


static func model() -> Node3D:
	var root := Node3D.new()
	root.add_child(P.kit(101, _body))
	var ring := KitMesh.Builder.new(5, OchreSites.KIT_PALETTE, "repaired")
	for e: Array in [[Vector3(-0.27, 2.47, 0.73), 0.19], [Vector3(0.27, 2.5, 0.73), 0.155]]:  # one lamp off a truck, one off a helmet
		var r: float = e[1]
		ring.add("trim:warm", KitMesh.lathe(PackedVector3Array([Vector3(r * 0.58, 0, 0), Vector3(r, 0, 0), Vector3(r * 0.94, 0.05, 0), Vector3(r * 0.64, 0.05, 0), Vector3(r * 0.58, 0, 0)]), 22), P.at(e[0], Vector3(90, 0, 0)))
	var eyes: MeshInstance3D = KitMesh.instance(ring, "repaired", true)
	eyes.name = "Eyes"
	eyes.material_override = P.lamp(Color(0.45, 0.88, 0.95), 1.2)
	root.add_child(eyes)
	P.letters(root, TranslationServer.translate("THE NEW STARTER"), P.at(Vector3(0, 0.36, 0.905)), 0.25, P.INK, 1.5, true, P.hand())
	P.letters(root, TranslationServer.translate("thank you"), P.at(Vector3(0.0, 0.17, 0.905), Vector3(0, 0, -1.5)), 0.18, P.INK, 1.3, true, P.hand())
	var sheet: MeshInstance3D = P.node(_sheet(), P.plain(Color(0.7, 0.62, 0.47), 1.0))
	(sheet.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	sheet.name = "Sheet"
	sheet.visible = false
	root.add_child(sheet)
	return root


static func _body(b: KitMesh.Builder) -> void:
	# A crate to stand on, with a painted front.
	b.box(P.TIMBER, Vector3(1.9, 0.6, 1.7), P.at(Vector3(0, 0.2, 0)), 0.03)
	b.box("paint:#e9e2d0", Vector3(1.7, 0.44, 0.05), P.at(Vector3(0, 0.27, 0.87)), 0.015)
	# A tyre for a foot, a keg for a body with a hatch, and what looks like a lot of bolts.
	b.add("rubber", KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 0), Vector3(0.42, 0, 0), Vector3(0.5, 0.07, 0), Vector3(0.5, 0.19, 0), Vector3(0.42, 0.26, 0), Vector3(0.24, 0.26, 0), Vector3(0.24, 0, 0)]), 22), P.at(Vector3(0, 0.5, 0)))
	b.add("paint:#d8d2c2", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.34, 0, 0), Vector3(0.48, 0.14, 0), Vector3(0.52, 0.42, 0), Vector3(0.5, 0.72, 0), Vector3(0.36, 0.86, 0), Vector3(0.18, 0.88, 0), Vector3(0.18, 1.0, 0)]), 22), P.at(Vector3(0, 0.76, 0)))
	b.box("paint:#a9a493", Vector3(0.46, 0.42, 0.06), P.at(Vector3(0, 1.2, 0.5), Vector3(-3, 0, 2)), 0.03)
	for k: int in 4:
		b.add("dark_steel", KitMesh.bolt(0.03, 0.03), P.at(Vector3(0.18 * (1 if k % 2 == 0 else -1), 1.2 + 0.16 * (1 if k < 2 else -1), 0.53), Vector3(90, 0, 0)))
	b.cyl("paint:#c79a48", 0.09, 0.03, P.at(Vector3(0, 1.2, 0.53), Vector3(90, 0, 0)), 0.01, 6)
	for sx: float in [-1.0, 1.0]:
		b.box("paint:orange", Vector3(0.06, 0.24, 0.05), P.at(Vector3(sx * 0.32, 1.2, 0.46), Vector3(0, 32 * sx, 0)), 0.02)
	# The head: an oil drum on its side, too big, with its ribs, a rubber mat for a visor.
	var head: Transform3D = P.at(Vector3(0, 2.42, 0), Vector3(0, 0, 3))
	b.add("paint:#d8d2c2", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.86, 0), Vector3(0.52, -0.86, 0), Vector3(0.66, -0.74, 0), Vector3(0.69, -0.7, 0), Vector3(0.73, -0.67, 0), Vector3(0.73, -0.63, 0), Vector3(0.69, -0.6, 0), Vector3(0.69, 0.6, 0), Vector3(0.73, 0.63, 0), Vector3(0.73, 0.67, 0), Vector3(0.69, 0.7, 0), Vector3(0.66, 0.74, 0), Vector3(0.52, 0.86, 0), Vector3(0, 0.86, 0)]), 28), head * P.at(Vector3.ZERO, Vector3(0, 0, 90)))
	b.box("rubber", Vector3(1.16, 0.66, 0.34), head * P.at(Vector3(0, 0.05, 0.57)), 0.14, 3)
	b.box("paint:orange", Vector3(1.2, 0.09, 0.2), head * P.at(Vector3(0, -0.42, 0.5), Vector3(28, 0, 0)), 0.03)
	for sx: float in [-1.0, 1.0]:  # hub caps for ears
		b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.34, 0, 0), Vector3(0.36, 0.05, 0), Vector3(0.22, 0.1, 0), Vector3(0.12, 0.09, 0), Vector3(0.1, 0.14, 0), Vector3(0, 0.15, 0)]), 20), head * P.at(Vector3(sx * 0.86, 0, 0), Vector3(0, 0, -90.0 * sx)))
	# The aerial: a spring and a golf-ball-sized something, in orange.
	for k: int in 7:
		b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.045, 0, 0), Vector3(0.07, 0.012, 0), Vector3(0.045, 0.025, 0)]), 10), head * P.at(Vector3(0.05, 0.7 + k * 0.05, 0), Vector3(0, 0, -k * 1.5)))
	b.add("paint:orange", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0.08, -0.06, 0), Vector3(0.1, 0, 0), Vector3(0.08, 0.06, 0), Vector3(0, 0.1, 0)]), 14), head * P.at(Vector3(0.07, 1.12, 0)))
	# Arms: bent pipe, spanners for hands. One waves, one holds the broom.
	b.tube("dark_steel", PackedVector3Array([Vector3(-0.46, 1.44, 0), Vector3(-0.84, 1.36, 0.06), Vector3(-1.06, 1.9, 0.14)]), 0.055, 8, 0.14)
	b.tube("dark_steel", PackedVector3Array([Vector3(0.46, 1.44, 0), Vector3(0.8, 1.3, 0.05), Vector3(0.92, 1.12, 0.5)]), 0.055, 8, 0.14)
	_spanner(b, P.at(Vector3(-1.06, 1.88, 0.14), Vector3(0, 12, 12)))
	_spanner(b, P.at(Vector3(0.92, 1.12, 0.46), Vector3(80, 0, 0)))
	b.rod("wood:#a57c4c", Vector3(0.96, 0.62, 0.62), Vector3(1.02, 2.3, 0.52), 0.032, 8)
	b.box("paint:#7e2f25", Vector3(0.56, 0.1, 0.12), P.at(Vector3(0.96, 0.6, 0.62)), 0.02)
	for k: int in 9:
		b.rod("wood:#c9a45c", Vector3(0.72 + k * 0.06, 0.58, 0.62), Vector3(0.68 + k * 0.07, 0.34, 0.66), 0.03, 5)


static func _spanner(b: KitMesh.Builder, t: Transform3D) -> void:
	b.box("steel", Vector3(0.07, 0.24, 0.035), t * P.at(Vector3(0, 0.1, 0)), 0.01)
	for sx: float in [-1.0, 1.0]:
		b.box("steel", Vector3(0.055, 0.17, 0.04), t * P.at(Vector3(sx * 0.075, 0.3, 0), Vector3(0, 0, -14.0 * sx)), 0.012)


## The sheet it stands under until Lumi comes: a cloth over a big round head.
static func _sheet() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var prof: Array[Vector2] = [Vector2(0, 3.7), Vector2(0.12, 3.62), Vector2(0.62, 3.2), Vector2(1.06, 2.7), Vector2(1.24, 2.2), Vector2(1.3, 1.3), Vector2(1.36, 0.6), Vector2(1.46, 0.02)]
	var n: int = 40
	var pt := func(i: int, j: int) -> Vector3:
		var a: float = TAU * i / n
		var fold: float = 1.0 + 0.07 * sin(a * 9.0) * float(j) / prof.size() + 0.04 * sin(a * 5.0 + 1.0)
		return Vector3(cos(a) * prof[j].x * fold * 1.12, prof[j].y, sin(a) * prof[j].x * fold)
	for i: int in n:
		for j: int in prof.size() - 1:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				st.add_vertex(pt.call(i + q.x, j + q.y))
	st.generate_normals()
	return st.commit()


static func bench(what: String) -> Array[Node3D]:
	var n: Node3D = model()
	(n.get_node("Sheet") as Node3D).visible = what == "sheet"
	return [n]
