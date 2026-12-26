extends Node3D
## The dotted way a throw will take, with a mark where it comes down (planet/games/). Cream; green when it
## would go where it should.

const Thrown := preload("res://planet/games/thrown.gd")
const DOTS: int = 26
const EVERY_S: float = 0.075
const LONGEST_S: float = 4.0
const CREAM := Color(1.0, 0.96, 0.84)
const GOOD := Color(0.42, 1.0, 0.62)

var hit: bool = false            # `good` said yes somewhere on the way
var ends_at := Vector3.INF
var _dots: MultiMeshInstance3D
var _mark: MeshInstance3D
var _mats: Array[StandardMaterial3D] = []
var _run: float = 0.0


func _ready() -> void:
	top_level = true
	_dots = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var ball := SphereMesh.new()
	ball.radius = 0.075
	ball.height = 0.15
	ball.radial_segments = 10
	ball.rings = 5
	mm.mesh = ball
	mm.instance_count = DOTS
	_dots.multimesh = mm
	_dots.custom_aabb = AABB(-Vector3.ONE * 5000.0, Vector3.ONE * 10000.0)
	_mark = MeshInstance3D.new()
	var disc := TorusMesh.new()
	disc.inner_radius = 0.42
	disc.outer_radius = 0.55
	disc.rings = 28
	disc.ring_segments = 6
	_mark.mesh = disc
	for m: GeometryInstance3D in [_dots, _mark]:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(CREAM, 0.85)
		mat.disable_receive_shadows = true
		mat.render_priority = 18  # after the water, which is see-through too
		m.material_override = mat
		_mats.append(mat)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.set_meta("no_collide", true)
		add_child(m)
	visible = false


## `good`: (from, to) -> bool, whether the piece would be caught on this bit of its way.
func lay(at: Vector3, speed: Vector3, mask: int, except: Array[RID], good: Callable, delta: float) -> void:
	visible = true
	_run = fmod(_run + delta * 0.6, EVERY_S)  # the dots run on slowly along the way
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var p: Vector3 = at
	var v: Vector3 = speed
	var t: float = 0.0
	var shown: int = 0
	var due: float = _run + 0.05
	var up: Vector3 = at.normalized()
	hit = false
	ends_at = Vector3.INF
	var dt: float = 1.0 / 40.0
	while t < LONGEST_S:
		var next: Array[Vector3] = Thrown.fly(p, v, dt)
		var to: Vector3 = next[0]
		if t + dt > due and shown < DOTS:
			var k: float = lerpf(1.0, 0.45, float(shown) / DOTS)
			_dots.multimesh.set_instance_transform(shown, Transform3D(Basis().scaled(Vector3.ONE * k), p.lerp(to, (due - t) / dt)))
			shown += 1
			due += EVERY_S * lerpf(1.0, 1.9, clampf(t / 2.0, 0.0, 1.0))
		if good.is_valid() and good.call(p, to):
			hit = true
			ends_at = to
			break
		var q := PhysicsRayQueryParameters3D.create(p, to, mask, except)
		var met: Dictionary = space.intersect_ray(q)
		if not met.is_empty():
			ends_at = met["position"]
			up = met["normal"]
			break
		p = to
		v = next[1]
		t += dt
	_dots.multimesh.visible_instance_count = shown
	_mark.visible = ends_at != Vector3.INF
	if _mark.visible:
		if up.length() < 0.5 or hit:
			up = ends_at.normalized()
		var side: Vector3 = up.cross(speed).normalized()
		_mark.global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3(1, 0.3, 1)), ends_at + up * 0.06)
	for m: StandardMaterial3D in _mats:
		m.albedo_color = Color(GOOD if hit else CREAM, 0.85)


func clear() -> void:
	visible = false
	hit = false
