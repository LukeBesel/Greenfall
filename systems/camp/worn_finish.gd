extends RefCounted
## One finish for the crash site's machinery: the escape pod (story/escape_pod.gd), the repair cart
## (MachineArt.pod_service) and the workbench (YardArt.dress_bench). It swaps the Kit's flat paint,
## plate and pad materials for the pod's worn enamel, bare metal and canvas (art/shaders/pod_paint,
## pod_cloth; photographed Poly Haven metals already in the project). Meshes, glow and power stay the
## Kit's. Call dress() again after YardArt.set_wear or set_powered: they put the Kit's own back.

const PAINT := preload("res://art/shaders/pod_paint.gdshader")
const CLOTH := preload("res://art/shaders/pod_cloth.gdshader")
const BARE := {"steel": Color(0.47, 0.47, 0.46), "dark_steel": Color(0.24, 0.24, 0.24)}

static var _cache: Dictionary = {}


## Enamel over metal. heat: 0 cleaned up, 1 just fallen through the sky.
static func paint(color: Color, rough: float = 0.45, heat: float = 0.0, height: float = -1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAINT
	m.set_shader_parameter("wear_alb", AssetLib.tex("rusty_painted_metal", "diff"))
	m.set_shader_parameter("metal_alb", AssetLib.tex("rusty_metal_02", "diff"))
	m.set_shader_parameter("paint_color", color)
	m.set_shader_parameter("upper_color", color)
	m.set_shader_parameter("roughness", rough)
	m.set_shader_parameter("heat", heat)
	m.set_shader_parameter("height_override", height)
	return m


## Unpainted metal gone dull, rusting in patches.
static func metal(color: Color, heat: float = 0.0, height: float = 1.6) -> ShaderMaterial:
	var m := paint(color, 0.42, heat, height)
	m.set_shader_parameter("bare", 1.0)
	return m


## Dresses every Kit mesh under `root` (its paint, steel and pad surfaces).
static func dress(root: Node, heat: float = 0.3) -> void:
	if root is MeshInstance3D and root.has_meta("kit_state"):
		var mi := root as MeshInstance3D
		var am := mi.mesh as ArrayMesh
		for s: int in am.get_surface_count():
			var m: Material = _for_key(am.surface_get_name(s), heat)
			if m:
				mi.set_surface_override_material(s, m)
	for c: Node in root.get_children():
		dress(c, heat)


static func _for_key(key: String, heat: float) -> Material:
	var id: String = "%s:%.2f" % [key, heat]
	if _cache.has(id):
		return _cache[id]
	var m: ShaderMaterial = null
	if key == "paint":
		m = paint(Color.WHITE, 0.48, heat)
		m.set_shader_parameter("kit_vertex", true)
	elif BARE.has(key):
		m = metal(BARE[key], heat)
	elif key.begins_with("pad:"):
		m = ShaderMaterial.new()
		m.shader = CLOTH
		m.set_shader_parameter("cloth_color", Color.html(key.get_slice(":", 1)))
	else:
		return null
	_cache[id] = m
	return m
