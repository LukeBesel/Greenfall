class_name RobotsAhead
extends RefCounted
## The first robot of a kind out of the Bot Bay stopped the game while its materials' pipelines were
## made. Here one of each kind stands in ShaderPreheat's hidden view for a moment, a while after the
## game has started: Godot then makes its pipelines on the worker threads, for its real meshes.

const AT := Vector3(3000.0, 0.0, 0.0)
const FAR_OFF := Vector3(60000.0, 0.0, 0.0)  # three times as far as the player's camera draws


## The kinds this planet can build, in the order they arrive.
static func kinds() -> Array[String]:
	var out: Array[String] = []
	for id: Variant in Economy.robot_order:
		if PlanetRobots.allowed_here(str(id)):
			out.append(str(id))
	return out


## One kind at a time, and the next only when the workers are done with it.
static func draw(vp: SubViewport) -> void:
	var real: SubViewport = _real_view()
	for id: String in kinds():
		while BuildBudget.active():  # a load comes first
			await ShaderPreheat._tree().process_frame
		var shown := stand(id)
		shown.position = AT
		vp.add_child(shown)
		await ShaderPreheat._tree().process_frame
		await ShaderPreheat._settled()
		vp.remove_child(shown)
		await _draw_real(real, shown)
		shown.queue_free()
	real.queue_free()


## Godot makes each pipeline once more, fitted to the scene's own lights and fog, when a mesh is first
## drawn there. All of a robot's in one frame stopped the game for a third of a second, so here its
## meshes appear one after the other, far outside the player's view.
static func _draw_real(real: SubViewport, shown: Node3D) -> void:
	var parts: Array[Node] = shown.find_children("*", "GeometryInstance3D", true, false)
	for n: Node in shown.find_children("*", "Node3D", true, false):
		(n as Node3D).visible = n not in parts
	shown.position = FAR_OFF
	real.add_child(shown)
	real.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for n: Node in parts:
		_show(n, shown)
		for m: Material in ShaderWarmup._materials_of(n as GeometryInstance3D):
			ShaderPreheat._held.append(m)  # its pipelines go with its last user
		await ShaderPreheat._tree().process_frame
		await ShaderPreheat._next_turn()
	await ShaderPreheat._settled()
	real.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Meshes hang under meshes: one shows only when those above it do.
static func _show(n: Node, top: Node3D) -> void:
	while n != top:
		(n as Node3D).visible = true
		n = n.get_parent()


## A second tiny view of the world the player is in.
static func _real_view() -> SubViewport:
	var root: Window = ShaderPreheat._tree().root
	var real := SubViewport.new()
	real.name = "RobotsAhead"
	real.size = Vector2i(64, 64)
	real.world_3d = root.find_world_3d()
	real.render_target_update_mode = SubViewport.UPDATE_DISABLED
	real.msaa_3d = root.msaa_3d
	real.screen_space_aa = root.screen_space_aa
	real.scaling_3d_mode = root.scaling_3d_mode
	real.scaling_3d_scale = root.scaling_3d_scale
	var cam := Camera3D.new()
	cam.cull_mask = 1
	cam.far = 30.0
	cam.position = FAR_OFF + Vector3(0.0, 0.6, 4.0)
	real.add_child(cam)
	root.add_child(real)
	cam.current = true
	return real


## A robot with its lamp, as SphereCrew sets it out, but nobody's: it never moves.
static func stand(id: String) -> Node3D:
	var root := Node3D.new()
	root.process_mode = Node.PROCESS_MODE_DISABLED
	var body := RobotVisual.new()
	root.add_child(body)
	body.build(id, "salvage")
	var badge := BotBadge.new()
	root.add_child(badge)
	badge.setup(SphereRobotKinds.role_of(id, ""), 1.2)
	badge.set_state(CrewTalk.IDLE)
	return root
