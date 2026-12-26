class_name RobotsAhead
extends RefCounted
## The first robot out of the Bot Bay, the first machine, the first upgrade and the first rain each
## stopped the game while Godot made the pipelines for what had just appeared. Here all of it is drawn
## once in a tiny view a while after the game has started, in about the order it is met: the first clean
## hex and bale, the robots as they are first built, what waits hidden in the scene, machines and
## effects, the robots' upgraded looks.

const AT := Vector3(3000.0, 0.0, 0.0)
const FAR_OFF := Vector3(60000.0, 0.0, 0.0)  # three times as far as the player's camera draws
const SCAN_US: int = 1000  # a frame, looking through the scene
const EFFECT_FRAMES: int = 3  # particles need one to start

static var _done: Dictionary = {}  # key_of() -> true
static var _kinds_of: Dictionary = {}  # material -> its part of the key


## The kinds this planet can build, in the order they arrive.
static func kinds() -> Array[String]:
	var out: Array[String] = []
	for id: Variant in Economy.robot_order:
		if PlanetRobots.allowed_here(str(id)):
			out.append(str(id))
	return out


static func draw(vp: SubViewport) -> void:
	var t0: int = Time.get_ticks_msec()
	var real: SubViewport = _real_view()
	await _hex_finish(real)
	RobotVisual._load_wparts()
	while RobotVisual._mids_read < RobotVisual.MID_PATHS.size():  # what a robot is drawn with from a few steps away
		RobotVisual.load_next_mid()
		await ShaderPreheat._tree().process_frame
	await _stand(vp, real, bale)
	for id: String in kinds():
		await _stand(vp, real, stand.bind(id))
	await _scene(real)
	if not Hub.rocket_built():
		await ShipModel.fetch()
	for make: Callable in machines():
		await _stand(vp, real, make)
	await _effects(real)
	await _portrait_view()
	for tier: int in range(1, Economy.robot_tiers.size()):
		for id: String in kinds():
			await _stand(vp, real, stand.bind(id, tier))
	real.queue_free()
	if DevHooks.has("load-report"):
		print("[ahead] %d kinds of mesh and material in %d ms" % [_done.size(), Time.get_ticks_msec() - t0])


## One thing at a time, and the next only when the workers are done with it. In the hidden view the
## workers make its pipelines while nothing waits for them.
static func _stand(vp: SubViewport, real: SubViewport, make: Callable) -> void:
	await _loads_first()
	var shown: Node3D = make.call()
	shown.position = AT
	vp.add_child(shown)
	for n: Node in [shown] + shown.find_children("*", "", true, false):
		for g: StringName in n.get_groups():
			n.remove_from_group(g)  # nobody may find it
	await ShaderPreheat._tree().process_frame
	await ShaderPreheat._settled()
	await _draw_all(real, shown)
	for n: Node in shown.get_children():
		if n is RobotVisual:
			(n as RobotVisual).show_middle(true)
			await _draw_all(real, n)
	shown.queue_free()


static func _draw_all(real: SubViewport, top: Node) -> void:
	for n: Node in ([top] if top is GeometryInstance3D else []) + top.find_children("*", "GeometryInstance3D", true, false):
		await _draw_real(real, n as GeometryInstance3D)


## Everything of the scene the player is in: rain, lamps, what is built or repaired later.
static func _scene(real: SubViewport) -> void:
	var world: World3D = ShaderPreheat._tree().root.find_world_3d()
	var t: int = Time.get_ticks_usec()
	for n: Variant in ShaderPreheat._tree().root.find_children("*", "GeometryInstance3D", true, false):
		if is_instance_valid(n) and (n as Node).is_inside_tree() and (n as Node3D).get_world_3d() == world:
			await _draw_real(real, n)
		if Time.get_ticks_usec() - t > SCAN_US:
			await ShaderPreheat._tree().process_frame
			t = Time.get_ticks_usec()


## Godot makes each pipeline once more, fitted to the scene's own lights and fog, when a mesh is first
## drawn there. Many in one frame stopped the game for a third of a second, so here a copy of each
## mesh is drawn in a frame of its own, far outside the player's view.
static func _draw_real(real: SubViewport, gi: GeometryInstance3D) -> void:
	var key: String = key_of(gi)
	if key == "" or _done.has(key):
		return
	_done[key] = true
	var copy: GeometryInstance3D = copy_of(gi)
	if copy == null:
		return
	ShaderPreheat._held.append_array(ShaderWarmup._materials_of(copy))  # its pipelines go with its last user
	await _loads_first()
	var box: AABB = copy.get_aabb()
	copy.position = FAR_OFF - box.get_center()
	real.add_child(copy)
	real.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i: int in EFFECT_FRAMES if copy is CPUParticles3D or copy is GPUParticles3D else 1:
		await ShaderPreheat._tree().process_frame
	await ShaderPreheat._next_turn()
	real.render_target_update_mode = SubViewport.UPDATE_DISABLED
	copy.queue_free()


static func _loads_first() -> void:
	while BuildBudget.active():
		await ShaderPreheat._tree().process_frame


## What decides on a pipeline: the shaders, the kind of vertices, one mesh or many, and the shadow.
## "" for what is not copied: skinned bodies are drawn from the start, or are in the "layouts" list.
static func key_of(gi: GeometryInstance3D) -> String:
	var mesh: Mesh = null
	if gi is MeshInstance3D:
		var mi := gi as MeshInstance3D
		if mi.skin or mi.get_blend_shape_count() > 0:
			return ""
		mesh = mi.mesh
	elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
		mesh = (gi as MultiMeshInstance3D).multimesh.mesh
	elif gi is CPUParticles3D:
		mesh = (gi as CPUParticles3D).mesh
	elif gi is GPUParticles3D:
		mesh = (gi as GPUParticles3D).draw_pass_1
	elif not (gi is Label3D or gi is SpriteBase3D):
		return ""
	if mesh == null and not (gi is Label3D or gi is SpriteBase3D):
		return ""
	var key := PackedStringArray([gi.get_class(), str(gi.cast_shadow)])
	if gi is MultiMeshInstance3D:
		var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
		key.append("%s %s" % [mm.use_colors, mm.use_custom_data])
	for i: int in mesh.get_surface_count() if mesh else 0:
		key.append("%x" % (mesh as ArrayMesh).surface_get_format(i) if mesh is ArrayMesh else mesh.get_class())
	if gi is Label3D or gi is SpriteBase3D:
		key.append(JSON.stringify(ShaderPreheat.settings_of(ShaderWarmup._flat_material(gi)), "", true))
	else:
		for m: Material in ShaderWarmup._materials_of(gi):
			if not _kinds_of.has(m.get_instance_id()):
				_kinds_of[m.get_instance_id()] = _kind_of(m)
			key.append(_kinds_of[m.get_instance_id()])
	return " ".join(key)


static func _kind_of(m: Material) -> String:
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		return str(sh.get_instance_id()) if sh else "none"
	return JSON.stringify(ShaderPreheat.settings_of(m), "", true) if m is BaseMaterial3D else m.get_class()


## The same mesh with the same materials, without what hangs under it or drives it.
static func copy_of(gi: GeometryInstance3D) -> GeometryInstance3D:
	var out: GeometryInstance3D
	if gi is MeshInstance3D:
		var from := gi as MeshInstance3D
		var mi := MeshInstance3D.new()
		mi.mesh = from.mesh
		# A mesh emptied to be built again keeps its old count for a moment.
		for i: int in mini(from.get_surface_override_material_count(), mi.get_surface_override_material_count()):
			mi.set_surface_override_material(i, from.get_surface_override_material(i))
		out = mi
	elif gi is MultiMeshInstance3D:
		var from: MultiMesh = (gi as MultiMeshInstance3D).multimesh
		var one := MultiMesh.new()
		one.transform_format = from.transform_format
		one.use_colors = from.use_colors
		one.use_custom_data = from.use_custom_data
		one.mesh = from.mesh
		one.instance_count = 1
		if one.transform_format == MultiMesh.TRANSFORM_3D:
			one.set_instance_transform(0, Transform3D.IDENTITY)
		else:
			one.set_instance_transform_2d(0, Transform2D.IDENTITY)
		out = MultiMeshInstance3D.new()
		(out as MultiMeshInstance3D).multimesh = one
	else:
		out = gi.duplicate(0)
		if out == null:
			return null
		for c: Node in out.get_children():
			out.remove_child(c)
			c.free()
		out.transform = Transform3D.IDENTITY
		out.visible = true
		out.visibility_range_begin = 0.0
		out.visibility_range_end = 0.0
		if out is Label3D and (out as Label3D).text == "":
			(out as Label3D).text = "0"
		elif out is CPUParticles3D or out is GPUParticles3D:
			out.set("one_shot", false)
			out.set("local_coords", true)
			out.set("emitting", true)
	out.material_override = gi.material_override
	out.material_overlay = gi.material_overlay
	out.cast_shadow = gi.cast_shadow
	out.layers = 1
	out.extra_cull_margin = 100.0
	return out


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
	cam.position = FAR_OFF + Vector3(0.0, 0.0, 4.0)
	real.add_child(cam)
	root.add_child(real)
	cam.current = true
	return real


## A robot with its lamp, as SphereCrew sets it out, but nobody's: it never moves.
static func stand(id: String, tier: int = 0) -> Node3D:
	var root := Node3D.new()
	root.process_mode = Node.PROCESS_MODE_DISABLED
	var body := RobotVisual.new()
	root.add_child(body)
	body.build(id, str(Economy.robot_tiers[tier].get("look", "salvage")))
	var badge := BotBadge.new()
	root.add_child(badge)
	badge.setup(SphereRobotKinds.role_of(id, ""), 1.2, tier, id)
	badge.set_state(CrewTalk.IDLE)
	return root


## What is made only when it is bought or repaired, each as the game makes it.
static func machines() -> Array[Callable]:
	var out: Array[Callable] = [reveal_parts]
	for e: Array in [["conveyor", Conveyor], ["auto_baler", AutoBaler], ["recycler", Recycler]]:
		if not Stations.built_in_state(e[0]):
			out.append(func() -> Node3D: return _idle(e[1].new()))
	out.append(func() -> Node3D: return _idle(FabricatorModel.new()))
	if SkyDirector.current_planet_id() == "verdance":
		out.append(bridge)
	if not Hub.rocket_built():
		out.append(rocket)
	return out


static func _idle(n: Node3D) -> Node3D:
	n.process_mode = Node.PROCESS_MODE_DISABLED
	return n


## The meshes of MachineReveal, which makes a sound as soon as it stands (test_robots_ahead.gd compares).
static func reveal_parts() -> Node3D:
	var root := Node3D.new()
	var pillar := {"blend_mode": BaseMaterial3D.BLEND_MODE_ADD, "cull_mode": BaseMaterial3D.CULL_DISABLED,
		"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA}
	for kind: Dictionary in [pillar, {"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED}]:
		var mi := MeshInstance3D.new()
		mi.mesh = ProcMesh.cyl(0.06, 0.06, 0.3, 10)
		mi.material_override = ShaderPreheat._start(kind)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


## The Wend Bridge as it stands once repaired.
static func bridge() -> Node3D:
	var b := BellfordBridge.new()
	b.repair_anchor = Node3D.new()
	b.add_child(b.repair_anchor)
	b.control_bay = Rect2(0.0, 0.0, 1.0, 1.0)
	b.ready.connect(func() -> void: b.set_fixed(true, false))
	return b


## The rocket as it first stands on the launch pad (HubHop.park). Nothing of it is in the world before.
static func rocket() -> Node3D:
	var styled: bool = GameState.flags.has("ship_style")
	var s := ShipModel.new()
	s.ground_lights = false
	s.refit(ShipTiers.look())
	if not styled:  # asking ShipStyle for the colours makes the record: not in the save of a game without a rocket
		GameState.flags.erase("ship_style")
	return _idle(s)


## A pressed bale (JunkCube), as a mesh only.
static func bale() -> Node3D:
	var root := MeshInstance3D.new()
	root.mesh = JunkCube.bale_mesh()
	root.material_override = JunkCube.pressed_material({}, 0.0)
	var straps := MeshInstance3D.new()
	straps.mesh = JunkCube.strap_mesh()
	straps.material_override = JunkCube.strap_material()
	root.add_child(straps)
	return root


## The light round a hex that has just been finished, on the first hex, for the tiny view's camera.
static func _hex_finish(real: SubViewport) -> void:
	var orbit: Variant = ShaderPreheat._tree().current_scene.get("orbit") if ShaderPreheat._tree().current_scene else null
	var globe: OrbitPlanet = orbit.globe if orbit is Object else null
	if globe == null:
		return
	var host := Node3D.new()
	real.add_child(host)
	preload("res://art/hex_finish.gd").play(host, globe.grid, globe.surface, 0, FAR_OFF)
	for n: Node in host.get_children():
		await _draw_real(real, n as GeometryInstance3D)
	host.queue_free()


## Effects that are made anew each time: they play once, out of sight. Their materials go with them,
## so copies are drawn, which are held.
static func _effects(real: SubViewport) -> void:
	await _loads_first()
	var before: Array[Node] = Vfx._root.get_children()
	Vfx.ring(FAR_OFF, 1.0, Color.WHITE)
	Vfx.pillar(FAR_OFF, Color.WHITE, 2.0)
	Vfx.sweep(FAR_OFF, 2.0, 1.0, Color.WHITE, true)
	for n: Variant in Vfx._root.get_children():
		if is_instance_valid(n) and n not in before and n is GeometryInstance3D:
			await _draw_real(real, n as GeometryInstance3D)


## The picture on the unlock card has glow and a clear background, which the game view may not: an
## empty one is drawn once, so the first card does not wait for them.
static func _portrait_view() -> void:
	await _loads_first()
	var card := DesignPreview.new(Vector2i(32, 32))
	card.position = Vector2(-1000.0, -1000.0)
	card._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	ShaderPreheat._tree().root.add_child(card)
	for i: int in 2:
		await ShaderPreheat._tree().process_frame
	await ShaderPreheat._next_turn()
	card.queue_free()
