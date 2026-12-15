extends RefCounted
## The six designs use Lumi's actual paint and lights. Only the job's coloured panels change.
## Keep the original finish (waterline dirt, worn Mk I enamel, Mk IV lacquer) and moving tools.
## Head fittings share one small vertex-coloured mesh per design across every type and tier.

static var _fittings: Dictionary = {}
static var _enamel: StandardMaterial3D

const GRAPHITE := Color("#39343a")
const SHELL := Color("#e5dac4")
const ORANGE := Color("#ff961e")


static func panels(theme: Dictionary) -> Color:
	# Black hazard bands need a dark second colour against Bolt's yellow shell.
	return theme["trim"] if theme.has("stripes") else theme["accent"]


static func paint(mat: Material, colour: Color, theme: Dictionary) -> void:
	if mat is ShaderMaterial:
		var m := mat as ShaderMaterial
		m.set_shader_parameter("paint_color", colour)
		if m.shader == preload("res://art/shaders/hero_paint.gdshader"):
			m.set_shader_parameter("stripes", float(theme.get("stripes", 0.0)))
			m.set_shader_parameter("moss", float(theme.get("moss", 0.0)))
			m.set_shader_parameter("paint_metallic", float(theme.get("metal", 0.0)))
	elif mat is StandardMaterial3D:
		var m := mat as StandardMaterial3D
		m.albedo_color = colour
		m.metallic = maxf(m.metallic, float(theme.get("metal", 0.0)))


static func fit(ears: MeshInstance3D, id: String, width: float, height: float) -> void:
	if not _fittings.has(id):
		_fittings[id] = _make_fitting(id)
	if _enamel == null:
		_enamel = StandardMaterial3D.new()
		_enamel.vertex_color_use_as_albedo = true
		_enamel.vertex_color_is_srgb = true
		_enamel.roughness = 0.34
		_enamel.metallic = 0.18
	# Side cases bolt to the ears. The other mounts follow the helmet crown.
	var at := Vector3.ZERO if id in ["bolt", "patch"] else Vector3.UP * height * 0.5
	# Every role uses the same ear pair in helmet space. Preserve the stock surface count
	# and leave the eye materials and meshes independent.
	var key := "%s/%.3f/%.3f" % [id, width, height]
	if not _fittings.has(key):
		var extra := ProcMesh.part(_fittings[id], ProcMesh.xf(at, Vector3.ZERO, Vector3.ONE * width))
		extra["keep_colors"] = true
		_fittings[key] = ProcMesh.merge([ProcMesh.part(ears.mesh, ears.transform, GRAPHITE), extra])
	ears.name = "ThemeFitting"
	ears.material_override = _enamel
	ears.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ears.mesh = _fittings[key]
	ears.transform = Transform3D.IDENTITY


static func _piece(bag: Array, mesh: Mesh, c: Color, p: Vector3, angles: Vector3 = Vector3.ZERO, size: Vector3 = Vector3.ONE) -> void:
	if mesh is CylinderMesh:
		(mesh as CylinderMesh).rings = 0
	var xf := ProcMesh.xf(p, angles)
	xf.basis *= Basis.from_scale(size)  # flatten a leaf in its local axes before banking it
	bag.append(ProcMesh.part(mesh, xf, c))


## Local units are head widths. Leave the centre of the visor clear and route around the
## working whip and feelers, which sit behind the crown.
static func _make_fitting(id: String) -> ArrayMesh:
	var bits: Array = []
	match id:
		"aurora":
			# The low, swept orange radio fin, with a black rubber foot and ceramic inset.
			_piece(bits, ProcMesh.cyl(0.064, 0.1, 0.075, 10), GRAPHITE, Vector3(-0.11, -0.015, 0))
			_piece(bits, ProcMesh.box(Vector3(0.078, 0.134, 0.075)), GRAPHITE, Vector3(-0.136, 0.07, 0.018), Vector3(16, 0, 22))
			_piece(bits, ProcMesh.rounded_box(Vector3(0.33, 0.072, 0.154), 0.025, 1), ORANGE, Vector3(-0.19, 0.14, 0.032), Vector3(-8, 9, -5))
			_piece(bits, ProcMesh.box(Vector3(0.059, 0.008, 0.088)), SHELL, Vector3(-0.28, 0.187, 0.04), Vector3(-8, 9, -5))
		"bolt":
			# Cast ear guards, black backing plates and exposed hexagonal axle caps.
			for s: float in [-1.0, 1.0]:
				var axis := Vector3(0, 0, 90)
				_piece(bits, ProcMesh.rounded_box(Vector3(0.092, 0.34, 0.36), 0.044, 1), Color("#edaa1c"), Vector3(s * 0.51, -0.018, 0.02))
				_piece(bits, ProcMesh.cyl(0.133, 0.133, 0.025, 8), GRAPHITE, Vector3(s * 0.56, -0.018, 0.02), axis)
				_piece(bits, ProcMesh.cyl(0.081, 0.081, 0.035, 6), ORANGE, Vector3(s * 0.578, -0.018, 0.02), axis)
				_piece(bits, ProcMesh.cyl(0.04, 0.04, 0.01, 6), GRAPHITE, Vector3(s * 0.599, -0.018, 0.02), axis)
		"sprout":
			# A rubber grommet holds a real two-leaf shoot with a pale midrib.
			_piece(bits, ProcMesh.cyl(0.059, 0.09, 0.07, 9), GRAPHITE, Vector3(-0.089, -0.01, -0.065))
			_piece(bits, ProcMesh.cyl(0.016, 0.021, 0.169, 6), Color("#797833"), Vector3(-0.104, 0.091, -0.066), Vector3(0, 0, 11))
			for s: float in [-1.0, 1.0]:
				var p := Vector3(-0.122 + 0.124 * s, 0.185 + 0.041 * s, -0.066)
				var rot := Vector3(-14, 0, 14 + s * 19)
				_piece(bits, ProcMesh.sphere(0.5, 8, 3), Color("#bcd54b") if s > 0 else Color("#84ad30"), p, rot, Vector3(0.32, 0.063, 0.164))
				_piece(bits, ProcMesh.box(Vector3(0.202, 0.012, 0.012)), Color("#ddec7a"), p + Vector3(0, 0.025, -0.012), rot)
		"pixel":
			# Two swept red tabs with white tips, like the folded ears on Pixel.
			for s: float in [-1.0, 1.0]:
				var bank := Vector3(-18, s * 12, s * 14)
				_piece(bits, ProcMesh.box(Vector3(0.118, 0.125, 0.115)), GRAPHITE, Vector3(s * 0.222, -0.033, -0.054), bank)
				_piece(bits, ProcMesh.rounded_box(Vector3(0.296, 0.097, 0.211), 0.042, 1), Color("#dc322f"), Vector3(s * 0.286, 0.047, -0.065), bank)
				_piece(bits, ProcMesh.box(Vector3(0.047, 0.011, 0.124)), SHELL, Vector3(s * 0.344, 0.117, -0.08), bank)
		"nova":
			# Paired radar ears with violet inset panels.
			for s: float in [-1.0, 1.0]:
				var tilt := Vector3(-8, s * 9, -s * 26)
				var ear := PrismMesh.new()
				ear.size = Vector3(0.28, 0.321, 0.129)
				var inset := PrismMesh.new()
				inset.size = Vector3(0.167, 0.2, 0.02)
				_piece(bits, ear, GRAPHITE, Vector3(s * 0.316, 0.044, -0.027), tilt)
				_piece(bits, inset, Color("#cb83ff"), Vector3(s * 0.324, 0.045, -0.091), tilt)
		"patch":
			# A field kit on a steel bracket with a raised enamel cross on two faces.
			_piece(bits, ProcMesh.box(Vector3(0.109, 0.252, 0.214)), GRAPHITE, Vector3(-0.514, -0.016, 0.019))
			_piece(bits, ProcMesh.rounded_box(Vector3(0.183, 0.328, 0.311), 0.048, 1), ORANGE, Vector3(-0.595, -0.03, 0.019))
			_piece(bits, ProcMesh.box(Vector3(0.177, 0.023, 0.32)), GRAPHITE, Vector3(-0.595, 0.065, 0.019))
			_piece(bits, ProcMesh.box(Vector3(0.079, 0.046, 0.169)), GRAPHITE, Vector3(-0.595, 0.147, 0.019))
			for turn: float in [0.0, 90.0]:
				_piece(bits, ProcMesh.box(Vector3(0.018, 0.151, 0.047)), SHELL, Vector3(-0.686, -0.052, 0.019), Vector3(turn, 0, 0))
				_piece(bits, ProcMesh.box(Vector3(0.034, 0.109, 0.016)), SHELL, Vector3(-0.595, -0.052, -0.138), Vector3(0, 0, turn))
	return ProcMesh.merge(bits)
