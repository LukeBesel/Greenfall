extends MeshInstance3D
## Juno's running light on the surface below his shell. The light belongs
## to the machine, so it also works with guidance off or the HUD hidden.

const SpillShader := preload("res://art/shaders/glim_spill.gdshader")
const MAX_HEIGHT := 3.7
const SURFACE_LIFT := 0.026

var _bot: GlimBot
var _mat := ShaderMaterial.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _field: SphereField


func setup(director: GlimDirector) -> void:
	_bot = director.bot
	_field = director.world.get("field") as SphereField
	name = "EyeSpill"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.65, 2.6)
	_mat.shader = SpillShader
	plane.material = _mat
	mesh = plane
	_ray.collision_mask = PhysLayers.WORLD
	visible = false
	_bot.add_child(self)


static func falloff(height: float) -> float:
	var h := maxf(0.0, height - 1.2)
	return (1.0 - smoothstep(2.2, MAX_HEIGHT, height)) / (1.0 + h * h * 0.85)


func _process(_delta: float) -> void:
	if not _bot.target or not _bot.is_visible_in_tree() or _bot.broken or _bot.wake < 1.0:
		visible = false
		return
	var camera := get_viewport().get_camera_3d()
	var source := _bot._root.global_position
	if not camera or source.distance_squared_to(camera.global_position) > 32.0 * 32.0:
		visible = false
		return
	# Cast from the shell, not the pilot. Their two lights can land on
	# opposite sides of a kerb, and jump at different times.
	var up := _bot.global_basis.y.normalized()
	_ray.from = source
	_ray.to = source - up * MAX_HEIGHT
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(_ray)
	var floor_at: Vector3
	var normal := up
	if not hit.is_empty():
		floor_at = hit.position
		normal = hit.normal
	elif _field and not _field.is_water(_field.hex_at(source)):
		# Some stretches of the sphere use only the analytic floor.
		floor_at = _field.terrain.ground(source.normalized())
	else:
		visible = false
		return
	var height := (source - floor_at).dot(up)
	if normal.dot(up) < 0.72 or height <= 0.0 or height >= MAX_HEIGHT:
		visible = false
		return
	var eye := camera.global_position - floor_at
	var toward := eye.slide(normal)
	var span := toward.length()
	toward = toward.normalized() if span > 0.01 else _bot.global_basis.z.slide(normal).normalized()
	var floor_frame := Basis(normal.cross(toward), normal, toward)
	global_transform = Transform3D(floor_frame, floor_at + normal * SURFACE_LIFT)
	# Shorten the reflected streak when looking down or when the floor
	# drops away in front of the light. A kerb must not project into air.
	var reach := minf(1.25, 0.64 * span * height / (height + maxf(0.1, eye.dot(normal))))
	if reach > 0.35 and not hit.is_empty():
		var end := floor_at + toward * reach
		_ray.from = end + normal * 0.12
		_ray.to = end - normal * 0.09
		if space.intersect_ray(_ray).is_empty():
			reach = 0.24
	var rain := float(_bot.sky.get("rain")) if _bot.sky else 0.0
	_mat.set_shader_parameter("glow", _bot._core_mat.emission)
	_mat.set_shader_parameter("strength", falloff(height))
	_mat.set_shader_parameter("reach", reach)
	_mat.set_shader_parameter("rain", rain)
	visible = true
