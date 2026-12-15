extends RefCounted
## Loose salvage on a near robot. A full hopper, a partial hopper and an
## empty hopper all come from the same crew record. Nothing here is payable.

# Width, height and length scale of the opening on each machine. Offset
# below its rim to the floor of the hopper, in body space.
const FIT := {
	"scoopie": [Vector3(0.99, 1.15, 1.02), -0.125],
	"multibot": [Vector3(0.92, 0.77, 0.88), -0.125],
	"frost_plow": [Vector3(1.06, 0.78, 0.61), -0.012],
	"sand_sifter": [Vector3(0.76, 0.56, 0.42), -0.008],
	"scrap_cutter": [Vector3(1.93, 1.94, 1.35), -0.301],
	"skimmer": [Vector3(0.82, 0.89, 0.82), 0.0],
	"dredger": [Vector3(1.12, 1.08, 1.06), 0.0],
}
const INTAKE_S := 0.19
const DROP_S := 0.30

static var _layers: Array[ArrayMesh] = []
static var _tops: Dictionary = {}
static var _metal: StandardMaterial3D

var fill := 0.0
var pile: MeshInstance3D
var handful: MeshInstance3D
var _full: ArrayMesh
var _fit: Vector3
var _floor: Vector3
var _age := -1.0
var _fall := -1.0
var _from: Vector3
var _release: Transform3D


func _init(v: RobotVisual) -> void:
	if _layers.is_empty():
		_build_layers()
	var fit: Array = FIT[v.type_id]
	_full = _top_for(v.type_id)
	_fit = fit[0]
	_floor = v.hopper_point + Vector3.UP * float(fit[1])
	pile = _piece(v, "HopperSalvage")
	if v._bucket:
		handful = _piece(v, "BucketSalvage")
		handful.mesh = _layers[1]


static func _piece(v: RobotVisual, label: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = _metal
	node.visibility_range_end = RobotVisual.FAR_M
	node.hide()
	v._body.add_child(node)
	return node


## A bent plate, can, timber, teal bottle and a tyre. Even a full hold uses one draw.
static func _build_layers() -> void:
	var steel := Color("839ba4")
	var rust := Color("ac5038")
	var tin := Color("eddec0")
	var glass := Color("3da08a")
	var parts: Array = []
	for i: int in 3:
		var p := Vector3(-0.038 + i * 0.03, 0.028 + 0.026 * i, -0.027 + 0.03 * i)
		parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.27, 0.039, 0.193)),
			ProcMesh.xf(p, Vector3(5 * i, -21 + i * 19, i * 4 - 5)), [steel, rust, Color("c4945d")][i]))
	_layers.append(ProcMesh.merge(parts))
	var can := ProcMesh.xf(Vector3(-0.085, 0.126, 0.018), Vector3(72, 19, 9))
	parts.append(ProcMesh.part(ProcMesh.cyl(0.061, 0.056, 0.188, 9), can, Color("d8492b")))
	parts.append(ProcMesh.part(ProcMesh.cyl(0.063, 0.062, 0.076, 9), can, tin))
	for s: float in [-1.0, 1.0]:
		parts.append(ProcMesh.part(ProcMesh.cyl(0.064, 0.063, 0.01, 9), can.translated_local(Vector3(0, s * 0.092, 0)), steel))
	parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.117, 0.072, 0.22)),
		ProcMesh.xf(Vector3(0.069, 0.121, -0.017), Vector3(-8, 18, 12)), Color("676150")))
	_layers.append(ProcMesh.merge(parts))
	var bottle := ProcMesh.xf(Vector3(0.074, 0.22, 0.022), Vector3(-32, -17, 24))
	parts.append(ProcMesh.part(ProcMesh.cyl(0.045, 0.057, 0.184, 8), bottle, glass))
	parts.append(ProcMesh.part(ProcMesh.cyl(0.05, 0.054, 0.051, 8), bottle.translated_local(Vector3(0, -0.014, 0)), tin))
	parts.append(ProcMesh.part(ProcMesh.cyl(0.019, 0.036, 0.056, 8), bottle.translated_local(Vector3(0, 0.113, 0)), glass))
	parts.append(ProcMesh.part(ProcMesh.cyl(0.023, 0.021, 0.028, 8), bottle.translated_local(Vector3(0, 0.149, 0)), Color("efaf3d")))
	parts.append(ProcMesh.part(ProcMesh.torus(0.064, 0.118, 12, 6),
		ProcMesh.xf(Vector3(-0.047, 0.224, -0.018), Vector3(69, 24, 11)), Color("393c42")))
	parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.285, 0.031, 0.078)),
		ProcMesh.xf(Vector3(-0.014, 0.189, 0.09), Vector3(35, 4, -18)), Color("dda449")))
	_layers.append(ProcMesh.merge(parts))
	_metal = StandardMaterial3D.new()
	_metal.vertex_color_use_as_albedo = true
	_metal.vertex_color_is_srgb = true
	_metal.metallic = 0.28
	_metal.roughness = 0.48


## Each specialist gathers a different kind of scrap above the common
## layers. Use one shared mesh per tool, including on the return journey.
static func _top_for(kind: String) -> ArrayMesh:
	if kind == "dredger":
		kind = "skimmer"
	if _tops.has(kind):
		return _tops[kind]
	var parts: Array = [{"mesh": _layers[1], "keep_colors": true}]
	var brass := Color("ca823b")
	var steel := Color("52636c")
	var oxide := Color("be5932")
	match kind:
		"scrap_cutter":
			# A stripped transmission gear and a pair of bent pipes.
			var gear := ProcMesh.xf(Vector3(-0.031, 0.251, -0.02), Vector3(65, 10, 0))
			parts.append(ProcMesh.part(ProcMesh.torus(0.057, 0.107, 18, 6), gear, brass))
			for i: int in 10:
				var a := TAU * i / 10.0
				var tooth := gear * Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * 0.108)
				parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.041, 0.046, 0.05)), tooth, oxide))
			for s: float in [-1.0, 1.0]:
				var pipe := ProcMesh.xf(Vector3(0.12 * s, 0.233, 0.049), Vector3(31, 0, 16 * s))
				parts.append(ProcMesh.part(ProcMesh.cyl(0.033, 0.033, 0.212, 8), pipe, steel))
				parts.append(ProcMesh.part(ProcMesh.cyl(0.039, 0.039, 0.044, 8), pipe.translated_local(Vector3.UP * 0.083), brass))
		"sand_sifter":
			# Coiled copper wire and dusty slats of an old screen.
			for i: int in 3:
				parts.append(ProcMesh.part(ProcMesh.torus(0.082, 0.115, 14, 5),
					ProcMesh.xf(Vector3(0.047, 0.218, -0.074 + 0.034 * i), Vector3(66, 6, 0)), brass))
				parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.048, 0.24, 0.047)),
					ProcMesh.xf(Vector3(-0.117 + 0.047 * i, 0.228, 0.053), Vector3(5, 12, 21 - i * 6)), Color("917766")))
		"frost_plow":
			# A frost-covered blue drum beside ice-crusted sheet metal.
			var tub := ProcMesh.xf(Vector3(-0.057, 0.232, -0.019), Vector3(-9, 18, 64))
			parts.append(ProcMesh.part(ProcMesh.cyl(0.092, 0.091, 0.195, 10), tub, Color("4386ab")))
			for s: float in [-1.0, 1.0]:
				parts.append(ProcMesh.part(ProcMesh.cyl(0.099, 0.099, 0.025, 10),
					tub.translated_local(Vector3.UP * 0.09 * s), Color("cbebef")))
				parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.055, 0.204, 0.176)),
					ProcMesh.xf(Vector3(0.095 + s * 0.018, 0.218, 0.03), Vector3(16 * s, 4, -19)), Color("b4c8cc")))
		"skimmer":
			# Two rusty mooring links tangled in a striped fishing float.
			for s: float in [-1.0, 1.0]:
				var link := ProcMesh.xf(Vector3(-0.062 * s, 0.211, -0.029), Vector3(73, 21 * s, 0))
				parts.append(ProcMesh.part(ProcMesh.torus(0.053, 0.09, 12, 6), link, brass if s < 0.0 else steel))
			var buoy := ProcMesh.xf(Vector3(0.027, 0.271, 0.042), Vector3(9, 14, -32))
			parts.append(ProcMesh.part(ProcMesh.capsule(0.069, 0.194), buoy, Color("ef7734")))
			parts.append(ProcMesh.part(ProcMesh.cyl(0.072, 0.072, 0.056, 10), buoy, Color("fff1cb")))
		_:
			return _layers[2]
	_tops[kind] = ProcMesh.merge(parts)
	return _tops[kind]


func sync(v: RobotVisual, amount: float, source: Variant) -> void:
	fill = clampf(amount, 0.0, 1.0)
	if fill <= 0.0 or not handful or not source is Vector3 or Settings.reduced_motion or v._is_far or not v.is_inside_tree():
		_settle(v)
		return
	# Several small pickups during one sweep come out in one shovelful.
	if _age >= 0.0:
		return
	# A second bite during the return stroke would throw junk through
	# the cab. Likewise, a failed approach can credit a distant piece
	# beyond a wall. Keep both in the bin without a second flying load.
	if v._cycle > 0.38 or v.global_position.distance_squared_to(source) > 8.0:
		_settle(v)
		return
	_from = source
	_age = 0.0
	_fall = -1.0
	handful.visible = true
	handful.global_position = _from


func lifting() -> bool:
	return _age >= 0.0 and _fall < 0.0


func _settle(v: RobotVisual) -> void:
	if _age >= 0.0:
		v.beam_to(null)
		handful.hide()
		_age = -1.0
	pile.visible = fill > 0.0
	if not pile.visible:
		return
	var level := 0 if fill < 0.23 else (1 if fill < 0.57 else 2)
	pile.mesh = _full if level == 2 else _layers[level]
	pile.position = _floor
	# Fill the recess first, then heap the last pieces above the lip.
	var h := lerpf(0.082, 0.374, fill) / pile.mesh.get_aabb().size.y
	var span := lerpf(0.69, 1.0, smoothstep(0.0, 0.52, fill))
	pile.scale = _fit * Vector3(span, h, span)


func step(v: RobotVisual, delta: float) -> void:
	if _age < 0.0:
		return
	if Settings.reduced_motion or v._is_far:
		_settle(v)
		return
	_age += delta
	var lift := v._arm.transform * v._bucket.transform
	var cup := lift.translated_local(Vector3(0, -0.122, -0.119)).scaled_local(Vector3(1.29, 1.1, 0.96))
	if _age < INTAKE_S:
		var t := smoothstep(0.0, INTAKE_S, _age)
		handful.transform = cup
		handful.position = v._body.to_local(_from).lerp(cup.origin, t) + Vector3.UP * (0.57 * t * (1.0 - t))
		if v.hover or v.look == "modern":
			v.beam_to(handful.global_position)
		return
	if _fall < 0.0:
		v.beam_to(null)
		handful.transform = cup
		# Follow the actual bucket until its lip starts to tip over the cab.
		if v._cycle < 0.635 and _age < RobotVisual.SCOOP_S * 0.72:
			return
		_release = cup
		_fall = 0.0
	_fall += delta
	if _fall >= DROP_S:
		_settle(v)
		return
	var u := _fall / DROP_S
	var target := _floor + Vector3.UP * (0.174 * fill)
	var pos := _release.origin.lerp(target, u)
	pos.y += 4.9 * _fall * (DROP_S - _fall)
	handful.transform = Transform3D(Basis(Vector3.RIGHT, 1.65 * u) * _release.basis * (1.0 - 0.65 * u), pos)
