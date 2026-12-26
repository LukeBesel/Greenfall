class_name HomecomingWindows
extends Node3D
## The Settlers wake (story/homecoming.gd): small warm windows along the Cradle's dark flank, coming on one by
## one, here and there first, then everywhere. They sit on the hull the camera sees: each is found by a line
## from the camera to the plating.

const ROWS: Array[float] = [0.55, 1.35, 2.15, 2.95, 3.75]
const FROM_Z := -21.0
const TO_Z := 4.0
const EVERY := 0.72
const SIZE := Vector3(0.4, 0.24, 0.05)
const DARK := Color(0.012, 0.014, 0.018)
const WARM := Color(1.0, 0.68, 0.34)

var _mm: MultiMesh
var _order: Array[float] = []


static func on(ark: CradleShip, eye: Vector3) -> HomecomingWindows:
	var w := HomecomingWindows.new()
	w.name = "SettlerWindows"
	ark.add_child(w)
	w._build(ark, eye)
	return w


func _build(ark: CradleShip, eye: Vector3) -> void:
	var hull: MeshInstance3D = ark.get_node("Hull")
	var tri: TriangleMesh = hull.mesh.generate_triangle_mesh()
	var from: Vector3 = ark.to_local(eye)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var xfs: Array[Transform3D] = []
	for row: float in ROWS:
		var z: float = FROM_Z
		while z < TO_Z:
			z += EVERY
			if rng.randf() < 0.22:
				continue  # a store, a corridor
			var aim := Vector3(8.0, row, z)
			var hit: Dictionary = tri.intersect_ray(from, (aim - from).normalized())
			if hit.is_empty():
				continue
			var p: Vector3 = hit["position"]
			var n: Vector3 = (hit["normal"] as Vector3).normalized()
			if n.dot(from - p) < 0.0:
				n = -n
			# Only plating that stands up, near where it was looked for: not a deck, not a wing behind.
			if absf(n.y) > 0.93 or p.x < 1.5 or absf(p.y - row) > 2.5:
				continue
			xfs.append(Transform3D(Basis.looking_at(-n, Vector3.UP), p + n * 0.02))
			_order.append(rng.randf())
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = ProcMesh.box(SIZE)
	_mm.instance_count = xfs.size()
	for i: int in xfs.size():
		_mm.set_instance_transform(i, xfs[i])
		_mm.set_instance_color(i, DARK)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func count() -> int:
	return _order.size()


## How bright the window that is `order` (0 first, 1 last) in line is when `k` of the ship is awake. The first
## few come one at a time, the rest close behind each other.
static func level(k: float, order: float) -> float:
	var due: float = sqrt(order) * 0.9
	return smoothstep(0.0, 1.0, clampf((k - due) / 0.08, 0.0, 1.0))


func wake(k: float) -> void:
	for i: int in _order.size():
		var warm: Color = WARM * lerpf(0.75, 1.5, fposmod(_order[i] * 37.0, 1.0))
		_mm.set_instance_color(i, DARK.lerp(warm, level(k, _order[i])))
