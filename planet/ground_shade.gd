extends RefCounted
## Soft contact shade under the things of a yard or a town on the Low preset, which has neither ambient
## occlusion nor moon shadows: at night tubs, posts, benches and cars stood on nothing. The things are
## read off their colliders (PropColliders), so nothing has to be listed twice. One draw, two triangles
## a thing, nothing to do per frame. Medium and up have the real thing and build none.

const SHADER := preload("res://art/shaders/ground_shade.gdshader")
const FOOT_M: float = 0.16   # a collider that starts higher than this does not stand on the ground
const LARGEST_M: float = 7.0 # wider than this it is a building or a heap: no soft edge to see
static var _mat: ShaderMaterial
static var _quad: PlaneMesh


static func wanted() -> bool:
	return Settings.quality == Settings.Quality.LOW


## A yard's or a town's shade after a settings change: built when Low was picked, gone when it was left.
## `build`: func() -> void, lays it or takes it away.
static func follow(have: Variant, build: Callable) -> void:
	var there: bool = is_instance_valid(have) and not (have as Node).is_queued_for_deletion()
	if there != wanted():
		build.call()


## The shade under every collider of `bodies` that stands on the ground, or null. `y`: height of the
## ground they stand on, in the parent's own metres.
static func under(bodies: Array[Node], y: float) -> MultiMeshInstance3D:
	var spots: Array = []
	for body: Node in bodies:
		for c: Node in body.get_children():
			var cs := c as CollisionShape3D
			if cs != null:
				var spot: Array = _spot(cs, y)
				if not spot.is_empty():
					spots.append(spot)
	if spots.is_empty():
		return null
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_quad = PlaneMesh.new()
		_quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quad
	mm.instance_count = spots.size()
	for i: int in spots.size():
		mm.set_instance_transform(i, spots[i][0])
		mm.set_instance_custom_data(i, spots[i][1])
	var out := MultiMeshInstance3D.new()
	out.name = "GroundShade"
	out.multimesh = mm
	out.material_override = _mat
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.set_meta("no_collide", true)
	return out


static func _spot(cs: CollisionShape3D, y: float) -> Array:
	var half: Vector2
	var tall: float
	var ring: float = 0.0
	if cs.shape is BoxShape3D:
		var size: Vector3 = (cs.shape as BoxShape3D).size
		half = Vector2(size.x, size.z) * 0.5
		tall = size.y
	elif cs.shape is CylinderShape3D:
		half = Vector2.ONE * (cs.shape as CylinderShape3D).radius
		tall = (cs.shape as CylinderShape3D).height
		ring = 1.0
	else:
		return []
	var foot: float = cs.position.y - tall * 0.5
	if cs.basis.y.y < 0.97 or foot > FOOT_M or foot < -0.6 or maxf(half.x, half.y) * 2.0 > LARGEST_M:
		return []
	# A thing's shade reaches about a third of its height, never far.
	var spill: float = clampf(minf(tall, half.x + half.y) * 0.42, 0.12, 0.5)
	var at := Transform3D(Basis(cs.basis.x * (half.x + spill) * 2.0, Vector3.UP, cs.basis.z * (half.y + spill) * 2.0), Vector3(cs.position.x, y, cs.position.z))
	return [at, Color(half.x, half.y, spill, ring)]
