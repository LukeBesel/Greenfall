extends CleanMark
## 40%, Slag Dunes: the ladle that stood full on the day they left tips and pours. The glass runs into the mould and
## says who worked here. It never goes quite cold: by night it is the warm light of the base.

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const SPOT := Vector2(20.5, -2.0)
const LEAN: float = 24.0              # how far the mould leans up to be read, degrees
const LETTER_M: float = 1.25
const LADLE_AT := Vector3(-3.55, 2.05, 0.35)
const POUR: float = -1.15             # the ladle's tilt while it pours, radians

var _root: Node3D


func stand_point() -> Variant:
	return P.spot(self, SPOT)


func plan() -> void:
	P.clear_ground(self, "mould", P.facing(self, SPOT.x, SPOT.y), Vector2(4.8, 3.0))


func stand() -> void:
	var xf: Transform3D = P.facing(self, SPOT.x, SPOT.y)
	_root = put(model(), xf) as Node3D
	solid(xf.translated_local(Vector3(LADLE_AT.x, 0, LADLE_AT.z)), Vector3(1.9, 2.6, 1.5))
	solid(xf, Vector3(6.0, 0.8, 1.2))
	var light := OmniLight3D.new()
	light.name = "Warm"
	light.light_color = Color(1.0, 0.58, 0.24)
	light.light_energy = 1.1
	light.omni_range = 7.0
	light.position = Vector3(0, 1.3, 1.4)
	_root.add_child(light)
	if P.fresh(self):
		_before()


## The mould is empty, the ladle upright and full.
func _before() -> void:
	((_root.get_node("Letters") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("filled", 0.0)
	(_root.get_node("Ladle") as Node3D).rotation.z = 0.0
	(_root.get_node("Warm") as OmniLight3D).light_energy = 0.0


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


func play() -> void:
	var glass: ShaderMaterial = (_root.get_node("Letters") as MeshInstance3D).material_override
	var ladle: Node3D = _root.get_node("Ladle")
	var stream: MeshInstance3D = _root.get_node("Stream")
	var light: OmniLight3D = _root.get_node("Warm")
	var here: Vector3 = _root.to_global(LADLE_AT)
	P.arrive(self, _root.global_transform, Vector2(3.4, 1.2))
	_before()
	P.sound("oc_ladle", "groan", here, 0.8, -8.0)
	var t: Tween = _root.create_tween()
	t.tween_property(ladle, "rotation:z", POUR, 2.6).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		stream.visible = true
		P.sound("oc_pour", "steam", here, 0.7, -10.0))
	t.tween_property(light, "light_energy", 1.1, 5.0)
	t.parallel().tween_method(func(k: float) -> void: glass.set_shader_parameter("filled", k), 0.0, 1.1, 6.5)
	t.tween_callback(stream.hide)
	t.tween_property(ladle, "rotation:z", -0.35, 2.0).set_trans(Tween.TRANS_SINE)
	t.tween_method(func(k: float) -> void: glass.set_shader_parameter("filled", k), 1.1, 1.2, 2.0)
	await t.finished


static func model() -> Node3D:
	var root := Node3D.new()
	var text := TextMesh.new()
	text.text = TranslationServer.translate("B SHIFT")
	text.font = UITheme.face("bold", 4)
	text.font_size = 64
	text.pixel_size = LETTER_M / 46.0
	text.depth = 0.2
	text.curve_step = 1.5
	var w: float = text.get_aabb().size.x
	if w > 5.6:
		text.pixel_size *= 5.6 / w
		w = 5.6
	var tilt: Transform3D = P.at(Vector3(0.42, 0.62, 0.0), Vector3(LEAN - 90.0 + 30.0, 0, 0))
	root.add_child(P.kit(91, func(b: KitMesh.Builder) -> void:
		# The mould: black casting sand in a timber form, leaning up, on two trestles.
		b.box("paint:#2b2523", Vector3(6.1, 1.7, 0.3), tilt * P.at(Vector3(0, 0, -0.17)), 0.04)
		for sy: float in [-1.0, 1.0]:
			b.box(P.TIMBER, Vector3(6.4, 0.14, 0.42), tilt * P.at(Vector3(0, sy * 0.9, -0.12)), 0.02)
		for sx: float in [-1.0, 1.0]:
			b.box(P.TIMBER, Vector3(0.14, 1.9, 0.42), tilt * P.at(Vector3(sx * 3.12, 0, -0.12)), 0.02)
			b.box("dark_steel", Vector3(0.1, 0.1, 1.7), P.at(Vector3(sx * 2.4 + 0.25, 0.12, -0.1)), 0.02)
			b.rod("dark_steel", Vector3(sx * 2.4 + 0.25, 0.1, -0.85), Vector3(sx * 2.4 + 0.25, 1.0, -0.62), 0.05, 6)
		b.box("dark_steel", Vector3(0.9, 0.1, 0.34), P.at(Vector3(-2.75, 1.22, 0.1), Vector3(0, 0, -16)), 0.03)  # the runner from the ladle
		# The ladle's stand.
		for sz: float in [-0.72, 0.72]:
			var c := Vector3(LADLE_AT.x, 0, LADLE_AT.z + sz)
			b.rod("paint:#7e2f25", c + Vector3(-0.55, -0.1, 0), c + Vector3(0, LADLE_AT.y, 0), 0.07, 8)
			b.rod("paint:#7e2f25", c + Vector3(0.55, -0.1, 0), c + Vector3(0, LADLE_AT.y, 0), 0.07, 8)
			b.box("paint:#7e2f25", Vector3(0.9, 0.09, 0.09), P.at(c + Vector3(0, 0.6, 0)), 0.02)
			b.cyl("dark_steel", 0.14, 0.16, P.at(c + Vector3(0, LADLE_AT.y, -0.08), Vector3(90, 0, 0)), 0.02, 14)
		for k: int in 9:  # drips that missed, long cold
			var a: float = k * 2.1
			b.add("paint:#1f4a40", KitMesh.lathe(PackedVector3Array([Vector3(0.1, 0, 0), Vector3(0.07, 0.03, 0), Vector3(0, 0.045, 0)]), 9), P.at(Vector3(-2.5 + cos(a) * 0.09 * k, 0.0, 1.0 + sin(a) * 0.05 * k)))))
	var ladle := P.kit(92, func(b: KitMesh.Builder) -> void:
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.62, 0), Vector3(0.42, -0.62, 0), Vector3(0.5, -0.5, 0), Vector3(0.6, 0.5, 0), Vector3(0.65, 0.5, 0), Vector3(0.65, 0.58, 0), Vector3(0.54, 0.58, 0), Vector3(0.46, -0.3, 0), Vector3(0, -0.34, 0)]), 24))
		for y: float in [-0.25, 0.2]:
			b.add("rusty", KitMesh.lathe(PackedVector3Array([Vector3(0.53 + 0.04 * y, -0.05, 0), Vector3(0.6 + 0.08 * y, -0.05, 0), Vector3(0.6 + 0.08 * y, 0.05, 0), Vector3(0.53 + 0.04 * y, 0.05, 0)]), 24), P.at(Vector3(0, y, 0)))
		b.box("dark_steel", Vector3(0.3, 0.07, 0.26), P.at(Vector3(0.7, 0.52, 0), Vector3(0, 0, 12)), 0.02)  # the lip
		b.rod("dark_steel", Vector3(0, 0, -0.74), Vector3(0, 0, -0.5), 0.07, 8)
		b.rod("dark_steel", Vector3(0, 0, 0.5), Vector3(0, 0, 0.95), 0.07, 8)
		b.add("paint:#d99a1c", KitMesh.lathe(PackedVector3Array([Vector3(0.24, -0.02, 0), Vector3(0.29, 0, 0), Vector3(0.24, 0.02, 0), Vector3(0.21, 0, 0), Vector3(0.24, -0.02, 0)]), 18), P.at(Vector3(0, 0, 0.95), Vector3(90, 0, 0)))
		for k: int in 2:
			b.box("paint:#d99a1c", Vector3(0.48, 0.04, 0.03), P.at(Vector3(0, 0, 0.95), Vector3(0, 0, 90 * k + 20)), 0.01))
	ladle.name = "Ladle"
	ladle.position = LADLE_AT
	ladle.rotation.z = -0.35
	root.add_child(ladle)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 0.02
	disc.radial_segments = 20
	ladle.add_child(P.node(disc, P.lamp(Color(1.0, 0.5, 0.14), 0.9), P.at(Vector3(0, 0.2, 0)), false))
	var glass: ShaderMaterial = P.shader("marks_early_pour")
	glass.set_shader_parameter("x0", -w * 0.5)
	glass.set_shader_parameter("x1", w * 0.5)
	var letters: MeshInstance3D = P.node(text, glass, tilt * P.at(Vector3(0, 0, 0.02)))
	letters.name = "Letters"
	root.add_child(letters)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.06
	rod.bottom_radius = 0.035
	rod.height = 0.75
	rod.radial_segments = 8
	var stream: MeshInstance3D = P.node(rod, P.lamp(Color(1.0, 0.66, 0.26), 2.0), P.at(Vector3(-2.82, 1.5, 0.3)), false)
	stream.name = "Stream"
	stream.visible = false
	root.add_child(stream)
	return root


static func bench(what: String) -> Array[Node3D]:
	var n: Node3D = model()
	if what == "half":
		((n.get_node("Letters") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("filled", 0.55)
		(n.get_node("Ladle") as Node3D).rotation.z = POUR
		(n.get_node("Stream") as Node3D).visible = true
	return [n]
