class_name BotKeepsakes
extends RefCounted
## The small found things some robots wear, and the small things robots leave behind for a while: both
## built from the simple parts listed in data/robot_character.json, one mesh and one draw each.
## A thing sits on the family head (PlanetRobots.face), which every robot has at every level, so one set
## of places fits them all; a model can name its own.

const NODE: StringName = &"Keepsake"
## The parts are listed at a real thing's size and worn larger, to be seen from the play camera.
const SIZE: float = 1.65

static var _meshes: Dictionary = {}  # "planet|group|id" -> mesh
static var _paint: StandardMaterial3D


static func mesh_of(group: String, id: String, planet: String) -> ArrayMesh:
	var key: String = "%s|%s|%s" % [planet, group, id]
	if not _meshes.has(key):
		var parts: Array = []
		for p: Dictionary in ((BotCharacterBook.of(planet)[group] as Dictionary)[id] as Dictionary)["parts"]:
			var m: Mesh = _shape(str(p["k"]), p["s"])
			var xf := Transform3D(Basis.from_euler(_v3(p.get("rot", [0, 0, 0])) * (PI / 180.0)) * Basis.from_scale(_v3(p.get("scl", [1, 1, 1]))), _v3(p["at"]))
			parts.append(ProcMesh.part(m, xf, Color(str(p["c"]))))
		_meshes[key] = ProcMesh.merge(parts)
	return _meshes[key]


static func _shape(kind: String, s: Array) -> Mesh:
	match kind:
		"cyl":  # top radius, bottom radius, height, sides
			var c: CylinderMesh = ProcMesh.cyl(s[0], s[1], s[2], int(s[3]))
			c.rings = 0
			return c
		"sphere":  # radius, sides, rings
			return ProcMesh.sphere(s[0], int(s[1]), int(s[2]))
		"torus":  # inner radius, outer radius, rings, sides
			return ProcMesh.torus(s[0], s[1], int(s[2]), int(s[3]))
	return ProcMesh.box(_v3(s))


static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.6
	return _paint


## Puts `id` on a robot's head. Null when it has no family head to wear it on, or wears a design from the
## Locker: that has its own sprout, fin or ears in the same places (robots/worker_theme.gd).
static func wear(v: RobotVisual, id: String, planet: String) -> MeshInstance3D:
	if v == null or v._eye == null or not v.has_meta("face_w") or v.theme_id != "":
		return null
	var book: Dictionary = BotCharacterBook.of(planet)
	var def: Dictionary = (book["keepsakes"] as Dictionary).get(id, {})
	if def.is_empty():
		return null
	var head: Node3D = v._eye.get_parent() as Node3D
	var place: Dictionary = mount(v.type_id, str((def["mounts"] as Array)[0]), book)
	var w: float = float(v.get_meta("face_w"))
	# The places are given on a head 0.8 as high as it is wide; the Haul Bug's is flatter.
	var high: float = (head.get_child(0) as Node3D).scale.y / (w * 0.8)
	var at: Vector3 = _v3(place["at"]) * w
	var m := MeshInstance3D.new()
	m.name = NODE
	m.mesh = mesh_of("keepsakes", id, planet)
	m.material_override = paint()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = BotCharacterBook.by_quality(planet, "keep_seen_m")
	m.transform = Transform3D(Basis.from_euler(_v3(place["rot"]) * (PI / 180.0)) * Basis.from_scale(Vector3.ONE * (SIZE * float(def.get("size", 1.0)))), Vector3(at.x, at.y * high, at.z))
	head.add_child(m)
	return m


static func mount(type_id: String, id: String, book: Dictionary) -> Dictionary:
	var own: Dictionary = ((book["models"] as Dictionary).get(type_id, {}) as Dictionary).get("mounts", {})
	return own.get(id, (book["mounts"] as Dictionary)[id])


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
