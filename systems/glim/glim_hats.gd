class_name GlimHats
extends RefCounted
## Collectible headwear. The same sewn or enamelled miniature appears at
## discovery, on the companion in flight and in the Locker's turntable.

const Parts := preload("res://systems/glim/glim_parts.gd")
const Plush := preload("res://systems/glim/glim_plush.gd")
const Clothing := preload("res://systems/glim/glim_clothing.gd")
const Monogram := preload("res://systems/glim/glim_monogram.gd")
const Fabric := preload("res://systems/glim/glim_fabric.gdshader")
const INK := Color("202137")
const GOLD := Color("ffc254")
const CREAM := Color("fff0d3")
const ROSE := Color("ff8e9f")
const BLUE := Color("284c78")

static var _cache: Dictionary = {}
static var _letters: Dictionary = {}
static var _cloth: ShaderMaterial
static var _plush: ShaderMaterial
static var _satin: ShaderMaterial
static var _enamel: StandardMaterial3D


## A loose find is centred on its own pivot. One scene unit is one metre.
static func prop(id: String) -> Node3D:
	var node := Node3D.new()
	node.name = "HatFind"
	var model := fit(node, id)
	if model:
		var bounds := model.transform * model.mesh.get_aabb()
		model.position = -bounds.get_center()
		node.scale = Vector3.ONE * (0.38 / bounds.get_longest_axis_size())
	return node


## The parent is a socket at the crown, with one unit per shell radius.
static func fit(parent: Node3D, id: String, initial := "") -> MeshInstance3D:
	if id.is_empty():
		return null
	var item := Glim.look("hats", id)
	if item.is_empty():
		return null
	var shape := str(item.get("shape", id))
	var key := shape + str(item.get("color", ""))
	var marked := not initial.is_empty()
	# Keep only the latest custom letter per dye, never a mesh for every
	# keystroke. A live bot holds its own mesh while the player experiments.
	if marked:
		key += "*"
	if not _cache.has(key) or (marked and _letters.get(key) != initial):
		var kit := Parts.new()
		match shape:
			"cap", "beanie", "bucket": Clothing.build(kit, shape, Color.html(str(item["color"])), marked)
			"cherry_bucket": _fisher(kit, marked)
			"manta_plush": Plush.manta(kit)
			"windup": _toy(kit)
			"baker": _baker(kit)
			"conductor": _rail(kit)
			"sleepy_fox": Plush.fox(kit)
			_: return null
		if marked:
			Monogram.embroider(kit, shape, initial)
			_letters[key] = initial
		_cache[key] = kit.bake()
	if not _cloth:
		_cloth = ShaderMaterial.new()
		_cloth.shader = Fabric
		_plush = _cloth.duplicate()
		_plush.set_shader_parameter("plush", true)
		_satin = _cloth.duplicate()
		_satin.set_shader_parameter("satin", true)
		_enamel = StandardMaterial3D.new()
		_enamel.vertex_color_use_as_albedo = true
		_enamel.vertex_color_is_srgb = true
		_enamel.albedo_color = Color("dedcd3")
		_enamel.roughness = 0.29
		_enamel.metallic = 0.17
	var material: Material = _cloth
	match shape:
		"manta_plush", "sleepy_fox": material = _plush
		"windup": material = _enamel
		"cap": material = _satin
	var model := Parts.show_mesh(parent, id, _cache[key], material)
	if item.get("backward", false):
		model.rotation = Vector3(0.041, PI - 0.43, 0.131)
	return model


## Short contrasting running stitches following the brim, visible on the back too.
static func _hem(p: Parts, colour: Color, radius: float, y: float, count: int = 24) -> void:
	for i: int in count:
		var a := TAU * float(i) / count
		var u := Vector3(sin(a), 0, -cos(a))
		var dx := Vector3(cos(a), 0, sin(a)) * (1.9 * radius / count)
		p.thread(colour, u * radius + Vector3.UP * y - dx, u * radius + Vector3.UP * y + dx, 0.012, 4)


## Tiny enamel badges and sewn faces share the same pair of catchlights.
static func _eye(p: Parts, at: Vector3, r: float) -> void:
	p.oval(INK, at, Vector3(1, 1.16, 0.6) * r)
	p.oval(CREAM, at + Vector3(0.18, 0.32, -0.57) * r, Vector3.ONE * r * 0.32, Vector3.ZERO, 8)


static func _fisher(p: Parts, marked: bool) -> void:
	var leaf := Color("318562")
	Clothing.bucket(p, Color("ef6172"), Color("ffca83"))
	# Two cherry charms perched on the crown, a pair of broad leaves and
	# a cream scalloped front patch. Larger than the die-cut daisy badge.
	p.oval(CREAM, Vector3(0, 0.215, -0.703), Vector3(0.31, 0.222, 0.057), Vector3(12, 0, 0), 20)
	for s: float in [-1.0, 1.0]:
		var center := Vector3(s * 0.226, 0.706 - 0.02 * s, -0.127)
		p.oval(Color("cb214a"), center, Vector3(0.234, 0.207, 0.224), Vector3.ZERO, 18)
		p.thread(leaf, center, Vector3(0, 1.063, -0.064), 0.033)
		p.oval(leaf, Vector3(s * 0.139, 1.126 - s * 0.022, -0.065), Vector3(0.179, 0.067, 0.083), Vector3(0, 12, s * 27))
		for eye: float in [-1.0, 1.0]:
			_eye(p, center + Vector3(eye * 0.086, 0.037, -0.209), 0.041)
			p.thread(INK, center + Vector3(0, -0.051, -0.221), center + Vector3(eye * 0.042, -0.026, -0.226), 0.014)
		if marked:
			continue
		p.oval(Color("d53154"), Vector3(s * 0.112, 0.155, -0.774), Vector3(0.11, 0.105, 0.054))
		p.thread(leaf, Vector3(0, 0.366, -0.74), Vector3(0.112 * s, 0.187, -0.789), 0.021)
		p.oval(CREAM, Vector3(s * 0.112 + 0.024, 0.191, -0.819), Vector3.ONE * 0.021, Vector3.ZERO, 8)
	if not marked:
		p.oval(leaf, Vector3(-0.084, 0.371, -0.755), Vector3(0.125, 0.043, 0.029), Vector3(0, 0, -19))


static func _toy(p: Parts) -> void:
	# A wind-up duck with little dangling webbed feet. Offset the key so
	# the oversized head can still turn under it.
	var tangerine := Color("ff7c2c")
	p.ring(BLUE, Vector3(0, -0.045, 0), 0.546, 0.137)
	p.ring(CREAM, Vector3(0, -0.041, 0), 0.675, 0.027)
	p.oval(GOLD, Vector3(0, 0.204, 0.082), Vector3(0.594, 0.31, 0.522), Vector3.ZERO, 18)
	p.oval(Color("ffda68"), Vector3(0, 0.436, -0.267), Vector3(0.489, 0.443, 0.437), Vector3.ZERO, 22)
	p.oval(Color("c64c25"), Vector3(0, 0.315, -0.711), Vector3(0.204, 0.074, 0.154))
	p.oval(tangerine, Vector3(0, 0.372, -0.717), Vector3(0.22, 0.067, 0.169))
	p.disc(BLUE, Vector3(-0.168, 0.446, 0.29), 0.132, 0.155, 0.132)
	p.thread(GOLD, Vector3(-0.166, 0.488, 0.29), Vector3(-0.363, 1.095, 0.29), 0.068, 10)
	for s: float in [-1.0, 1.0]:
		p.oval(tangerine, Vector3(s * 0.524, 0.276, 0.081), Vector3(0.156, 0.205, 0.32), Vector3(-18, 0, 23 * s))
		for j: int in [-1, 0, 1]:
			p.oval(tangerine, Vector3(s * 0.327 + 0.063 * j, -0.016, -0.592), Vector3(0.071, 0.063, 0.166), Vector3(-28, -11 * j, 0))
		_eye(p, Vector3(0.224 * s, 0.485, -0.653), 0.075)
		p.oval(ROSE, Vector3(0.307 * s, 0.367, -0.608), Vector3(0.081, 0.038, 0.032), Vector3(0, -29 * s, 0))
		p.ring(GOLD, Vector3(-0.361 + 0.156 * s, 1.092 + 0.049 * s, 0.29), 0.167, 0.054, Vector3(90, 0, 0), 18)
	p.oval(GOLD, Vector3(0.154, 0.867, -0.17), Vector3(0.074, 0.122, 0.098), Vector3(-23, 0, -22))


static func _baker(p: Parts) -> void:
	var icing := Color("eee2d3")
	var coral := Color("d8524b")
	p.disc(CREAM, Vector3(0, 0.096, 0), 0.707, 0.652, 0.442)
	p.oval(icing, Vector3(0, 0.529, 0), Vector3(0.692, 0.383, 0.694), Vector3.ZERO, 20)
	for i: int in 7:
		var a := i * TAU / 7.0
		p.oval(icing.lerp(CREAM, 0.29 * (i % 2)), Vector3(sin(a) * 0.493, 0.513 + 0.093 * sin(a * 3), -cos(a) * 0.493),
			Vector3(0.336, 0.371, 0.331), Vector3(0, 0, -18 * sin(a)), 16)
	p.disc(coral, Vector3(0, -0.006, 0), 0.692, 0.675, 0.189)
	_hem(p, CREAM, 0.69, 0.041, 24)
	p.ring(Color("ac3b48"), Vector3(0, -0.084, 0), 0.667, 0.031)
	# An enormous toasted bun pin with a smiling face, ears and three scores.
	var crust := Color("cd7235")
	for s: float in [-1.0, 1.0]:
		p.oval(crust, Vector3(0.294 * s, 0.415, -0.824), Vector3.ONE * 0.12)
		p.oval(ROSE, Vector3(0.294 * s, 0.415, -0.88), Vector3.ONE * 0.074)
	p.oval(crust, Vector3(0, 0.172, -0.783), Vector3(0.413, 0.278, 0.143), Vector3.ZERO, 18)
	p.oval(Color("f5ae56"), Vector3(0, 0.196, -0.818), Vector3(0.386, 0.264, 0.176), Vector3.ZERO, 20)
	for i: int in [-1, 0, 1]:
		p.oval(CREAM, Vector3(i * 0.119, 0.357 - absi(i) * 0.014, -0.947), Vector3(0.021, 0.061, 0.014), Vector3(20, 0, 16), 8)
	for s: float in [-1.0, 1.0]:
		_eye(p, Vector3(0.163 * s, 0.195, -0.982), 0.049)
		p.thread(INK, Vector3(0, 0.09, -0.983), Vector3(s * 0.065, 0.134, -0.991), 0.017)


static func _rail(p: Parts) -> void:
	# Brass winged badge with a little locomotive wheel and a rolled peak.
	p.disc(INK, Vector3(0, -0.027, 0), 0.79, 0.759, 0.308, Vector3.ZERO, 36)
	p.disc(BLUE, Vector3(0, 0.247, 0), 0.892, 0.763, 0.327, Vector3(-5, 0, 0), 36)
	p.oval(Color("3a629b"), Vector3(0, 0.398, -0.012), Vector3(0.894, 0.212, 0.891), Vector3(-5, 0, 0), 28)
	p.ring(Color("1e3458"), Vector3(0, 0.395, -0.014), 0.884, 0.031, Vector3(-5, 0, 0), 32)
	Clothing.peak(p, INK, GOLD, 0.93)
	p.ring(GOLD, Vector3(0, -0.011, 0), 0.779, 0.041, Vector3.ZERO, 32)
	p.ring(Color("bd4548"), Vector3(0, 0.071, 0), 0.781, 0.033, Vector3.ZERO, 32)
	p.oval(INK, Vector3(0, 0.224, -0.836), Vector3(0.203, 0.198, 0.048), Vector3.ZERO, 16)
	p.ring(GOLD, Vector3(0, 0.224, -0.879), 0.166, 0.033, Vector3(90, 0, 0), 20)
	p.oval(GOLD, Vector3(0, 0.224, -0.89), Vector3.ONE * 0.065)
	for i: int in 3:
		var u := Vector3(0.147 * sin(i * PI / 3.0), 0.147 * cos(i * PI / 3.0), 0)
		var at := Vector3(0, 0.224, -0.887)
		p.thread(GOLD, at - u, at + u, 0.016)
	for s: float in [-1.0, 1.0]:
		p.oval(GOLD, Vector3(s * 0.771, 0.028, -0.105), Vector3(0.067, 0.103, 0.092))
		for i: int in 3:
			p.thread(GOLD, Vector3(s * 0.126, 0.138 + i * 0.081, -0.847),
				Vector3(s * (0.312 + i * 0.101), 0.144 + i * 0.117, -0.732 + 0.023 * i), 0.028)
