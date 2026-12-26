extends MeshInstance3D
## Juno points out the next task in short gestures. A clear nearby target
## gets the cyan pointer. Longer walks get a fan of light and three steps.
## The lamp and the end of its beam share one world-space, depth-tested mesh.
## With a strong guide, and for a while after "Show me the way", the trail is longer, steadier and in
## Juno's cyan (_long). Asked for before Juno is up, the steps start at Lumi's feet without a lamp.

const Route := preload("res://systems/glim/glim_route.gd")
const Light := preload("res://art/shaders/glim_projection.gdshader")
const LASER_M := 12.0
const ARRIVAL_M := 2.7
const SHOW_S := 2.65
const REPEAT_S := 6.8
const CHECK_S := 0.22
const LONG_COUNT := 8
const LONG_SHOW_S := 9.0
const LONG_REPEAT_S := 10.5
const QUADS := LONG_COUNT + 2  # the lamp, the cone and a long trail
const LOOK := 20  # bytes a corner's colour and its two UVs take in the mesh

var _director: GlimDirector
var _bot: GlimBot
var _world: Node
var _objectives: Objectives
var _route := Route.new()
# One mesh for good, written over while the light is on. A new one each frame cost 64 to 259 ms now and
# then on an Intel Mac.
var _draw := ArrayMesh.new()
var _spots := PackedVector3Array()
var _looks := PackedByteArray()
var _corner := 0
var _goal: Variant
var _hit: Variant
var _marks: Array[Transform3D] = []
var _anchor := Vector3.ZERO
var _check := 0.0
var _age := 0.0
var _arrived := false
var _turning := false
var _long := false


func setup(director: GlimDirector) -> void:
	_director = director
	_bot = director.bot
	_world = director.world
	name = "GuideLight"
	top_level = true
	process_mode = Node.PROCESS_MODE_ALWAYS  # extinguish immediately in a paused menu
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spots.resize(QUADS * 6)
	_looks.resize(QUADS * 6 * LOOK)
	var blank := []
	blank.resize(Mesh.ARRAY_MAX)
	blank[Mesh.ARRAY_VERTEX] = _spots
	var white := PackedColorArray()
	white.resize(_spots.size())
	blank[Mesh.ARRAY_COLOR] = white
	var flat := PackedVector2Array()
	flat.resize(_spots.size())
	blank[Mesh.ARRAY_TEX_UV] = flat
	blank[Mesh.ARRAY_TEX_UV2] = flat
	_draw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, blank, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	mesh = _draw
	var mat := ShaderMaterial.new()
	mat.shader = Light
	material_override = mat
	visible = false
	director.guide_spoke.connect(func(_line: String) -> void:
		_check = 0.0
		_age = 0.0)
	if _bot:
		_bot.add_child(self)
	else:
		_world.add_child(self)


func _lumi() -> Node3D:
	return _bot.target if _bot else _world.get("patch") as Node3D


func _lamp() -> Vector3:
	return _bot.projection_origin() if _bot else _lumi().global_position


func _show_s() -> float:
	return LONG_SHOW_S if _long else SHOW_S


## The guide's strength is read live, so a change in the settings starts a fresh gesture.
func _match_level() -> void:
	var long := Settings.guide_level == Access.Guide.STRONG or _objectives.way_shown()
	if long == _long:
		return
	_long = long
	_route.count = LONG_COUNT if long else Route.COUNT
	_age = 0.0
	_check = 0.0
	_marks.clear()


func _covered() -> bool:
	if get_tree().paused or Loader.active or (Settings.hud_mode == Settings.HudMode.HIDDEN and not _long):
		return true
	if (Settings.guide_level == Access.Guide.OFF or not _bot) and not _objectives.way_shown():
		return true
	if _bot and (not _bot.target or not _bot.is_visible_in_tree() or _bot.broken or _bot.wake < 1.0):
		return true
	if _director._moment or not _lumi():
		return true
	if (_director.panel and _director.panel.is_open) or (_director.scan and _director.scan.holds_guide()):
		return true
	var hud := _world.get("hud") as CanvasLayer
	# The arrival title holds the objective longer than one whole gesture.
	# Sample the live task when it returns, even if Lumi stepped off at once.
	if hud and (not hud.visible or (hud is HUD and hud.all_held())):
		return true
	var orbit := _world.get("orbit") as SliceOrbit
	if orbit and orbit.cam and (orbit.cam.view != "follow" or orbit.cam.lens_view):
		return true
	return (_world.has_method("any_screen_open") and _world.any_screen_open()) or _objectives.guide_off()


func _release() -> void:
	if visible:
		visible = false
		if _bot:
			_bot.aim_lens(null)


func _reset() -> void:
	_goal = null
	_hit = null
	_marks.clear()
	_arrived = false
	_turning = false
	_check = 0.0
	_release()


## A target correction or a wobble near the edge of interaction range
## must not trigger multiple arrival gestures.
func _set_goal(point: Vector3, at: Vector3) -> void:
	var dist := at.distance_to(point)
	if _goal == null or point.distance_to(_goal) > 1.5:
		_age = 0.0
		_arrived = dist <= ARRIVAL_M
		_marks.clear()
	elif _arrived and dist > ARRIVAL_M + 1.5:
		_arrived = false
		_age = 0.0
	elif not _arrived and dist <= ARRIVAL_M:
		_arrived = true
		if _bot:
			_bot.celebrate()
	_goal = point


func _sample(at: Vector3) -> void:
	var destination: Variant = _objectives.guide_target()
	if not destination is Vector3 or not destination.is_finite() or destination == Vector3.ZERO:
		_reset()
		return
	_set_goal(destination, at)
	if _arrived or _age >= _show_s():
		return
	_hit = null
	var space := get_world_3d().direct_space_state
	_route.space = space
	# A sideways exit can be behind the camera. Its gesture timer pauses
	# while Lumi turns, but a Haul Bug can reopen the lane meanwhile.
	var redraw := _marks.is_empty() or _anchor.distance_to(at) >= Route.STEP_M or _route.bale_lane_reopened()
	if redraw or at.distance_to(destination) <= LASER_M:
		# Use Lumi's centre line between the terraces and bridge rails.
		# A detour to unload or the old rocket route keeps its own target.
		var bend := _route.terrace_turn(at, destination)
		if _route.terrain and _route.terrain.service_clear_m > 0.0 and at.distance_to(destination) > LASER_M:
			# The same road serves the first walk and a return for the
			# Windpump or its pad. Only follow it for the actual waypoint.
			if _objectives.walk_point(_objectives.current()) == destination:
				bend = _route.road_turn(at, destination)
		if bend != Vector3.ZERO:
			_marks = _route.guide(at, destination, Vector3.ZERO, bend)
			_anchor = at
			return
	if _bot and at.distance_to(destination) <= LASER_M and not _route.bale_in_first_step(at, destination):
		var aim: Vector3 = destination + destination.normalized() * 0.27
		var q := PhysicsRayQueryParameters3D.create(_bot.projection_origin(), aim, PhysLayers.SOLID)
		var hit := space.intersect_ray(q)
		# Light the facing side of the machine, never shine through an
		# unrelated building. Walk round that corner first.
		if hit.is_empty():
			_hit = aim
		elif aim.distance_to(hit.position) <= 1.65:
			# Aim at the working face of a machine. Its floor anchor can
			# line up directly behind Juno's shell in the follow camera.
			var up: Vector3 = destination.normalized()
			if absf(up.dot(hit.normal)) < 0.45:
				q.to = aim + up * 0.61
				var face := space.intersect_ray(q)
				if not face.is_empty() and face.rid == hit.rid and q.to.distance_to(face.position) < 1.65:
					hit = face
			_hit = hit.position + hit.normal * 0.055
	if _hit != null:
		_marks.clear()
	elif redraw:
		# Cast from Juno's side of the path so the first step stays in
		# view past Lumi. A narrow doorway can require the centre line.
		var offset := (_bot.global_position - at).slide(at.normalized()).normalized() * 1.16 if _bot else Vector3.ZERO
		_marks = _route.guide(at, destination, offset)
		_anchor = at


func _process(delta: float) -> void:
	if _objectives == null:
		_objectives = _world.get("objectives") as Objectives
		if _objectives == null:
			return
		_route.setup(_world)
		_objectives.changed.connect(func(_step: int) -> void: _check = 0.0)
		_objectives.completed.connect(func(_step: int) -> void: _reset())
	if not _bot and Glim.is_found():
		queue_free()  # Juno is up: his own lamp has the job
		return
	_match_level()
	if _covered():
		_reset()
		return
	if not _turning:
		_age += delta
	if _age >= (LONG_REPEAT_S if _long else REPEAT_S):
		_age = 0.0
		_check = 0.0
		_marks.clear()
	var at := _lumi().global_position
	_check -= delta
	if _check <= 0.0:
		_sample(at)
		_check = CHECK_S
	if _arrived or _age >= _show_s() or (_hit == null and _marks.is_empty()):
		_turning = false
		_release()
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		_release()
		return
	_project(camera, at)


## A side sweep can remain in full view after Lumi turns to take the first
## piece. Keep the center free for Lumi and the bottom third for prompts.
func _side_sweep(camera: Camera3D, first: Vector3) -> bool:
	if _hit == null or not _objectives or not _objectives.is_local_sweep(_goal):
		return false
	var frame := camera.get_viewport().get_visible_rect()
	var point := (camera.unproject_position(first) - frame.position) / frame.size
	return absf(point.x - 0.5) > 0.2 and point.y < 2.0 / 3.0


func _project(camera: Camera3D, at: Vector3) -> void:
	# Retire arrows as Lumi passes them. The cone must not point at
	# his heels, even if he boosts a whole step between route checks.
	while not _marks.is_empty() and (_marks[0].origin - at).dot(-_marks[0].basis.z) < 1.05:
		_marks.pop_front()
	if _hit == null and _marks.is_empty():
		_turning = false
		_release()
		return
	var first: Vector3 = _hit if _hit != null else _marks[0].origin
	# The edge marker already indicates a turn. Don't point a bright
	# cone back through Lumi and the interaction prompt. Test the actual
	# first step (a route round a corner can start away from its goal).
	var ahead := (-camera.global_basis.z).slide(at.normalized())
	if not camera.is_position_in_frustum(first) or (ahead.dot(first - at) < 0.0 and not _side_sweep(camera, first)):
		_turning = true
		_release()
		return
	if _turning:
		# Give the player the full gesture once the route comes into view.
		_age = 0.0
		_turning = false
	if _bot:
		_bot.aim_lens(first)
	visible = true
	global_position = _lamp()
	var alpha := smoothstep(0.0, 0.28, _age) * (1.0 - smoothstep(_show_s() - 0.44, _show_s(), _age))
	var still := Settings.reduced_motion
	_corner = 0
	var side := (first - global_position).cross(camera.global_position - global_position).normalized()
	if side.is_zero_approx():
		side = camera.global_basis.x
	var lamp_up := camera.global_basis.y * 0.135
	var lamp_side := camera.global_basis.x * 0.135
	if _bot:
		_quad(global_position - lamp_up, global_position + lamp_up, lamp_side, lamp_side, 4, alpha, 1.0 if _hit == null and not _long else 0.0)
	if _hit != null:
		var glint := -1.0 if still else fmod(_age * 0.92, 1.28)
		_quad(global_position, first, side * 0.078, side * 0.13, 0, alpha, glint)
		var up := camera.global_basis.y * 0.28
		var edge := camera.global_basis.x * 0.28
		_quad(first - up, first + up, edge, edge, 3, alpha, glint)
	else:
		if _bot:
			_quad(global_position, first, side * 0.027, side * 0.54, 1, alpha, -1.0 if still else _age)
		for i: int in _marks.size():
			var step := _marks[i]
			var half := -step.basis.z * 0.59
			var edge := step.basis.x * 0.56
			var pulse := 0.9 if still or _long else 0.84 + 0.16 * cos(_age * 4.3 - i * 1.16)
			# Light the ground in order out from the lamp. Follow the same
			# clock as the cone even when a low frame rate skips a step.
			if not still:
				var start := 0.18 + 0.12 * i
				pulse *= smoothstep(start, start + 0.14, _age)
			var strength := alpha * pulse * smoothstep(0.45, 1.75, step.origin.distance_to(at))
			_quad(step.origin - half, step.origin + half, edge, edge, 2, strength)
	_write()


func _quad(a: Vector3, b: Vector3, left: Vector3, right: Vector3, kind: int, alpha: float, phase: float = 0.0) -> void:
	if _corner >= _spots.size():
		return
	# A cone is a trapezoid. Its lateral distance and width each interpolate
	# linearly. Their ratio does not, so divide them per pixel in the shader.
	var start_width := left.length() / right.length()
	for uv: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
		var width := start_width if uv.y == 0.0 else 1.0
		var at := _corner * LOOK
		_looks.encode_u32(at, Color(uv.y, 0.0 if _long else 1.0, 1.0, alpha).to_abgr32())  # green: amber 1, Juno's cyan 0
		_looks.encode_float(at + 4, uv.x * width)
		_looks.encode_float(at + 8, width)
		_looks.encode_float(at + 12, kind)
		_looks.encode_float(at + 16, phase)
		var corner := a + left * uv.x if uv.y == 0.0 else b + right * uv.x
		_spots[_corner] = corner - global_position
		_corner += 1


## The corners not in use all lie on the last one, where they cover nothing.
func _write() -> void:
	var box := AABB(_spots[0], Vector3.ZERO)
	for i: int in _corner:
		box = box.expand(_spots[i])
	for i: int in range(_corner, _spots.size()):
		_spots[i] = _spots[_corner - 1]
	custom_aabb = box
	_draw.surface_update_vertex_region(0, 0, _spots.to_byte_array())
	_draw.surface_update_attribute_region(0, 0, _looks)
