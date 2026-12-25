class_name FinishAhead
extends RefCounted
## A planet's film at 100% made ready while the last hexes are cleaned. Its shaders alone (ShaderPreheat.film)
## were not enough on old Macs: Godot makes a pipeline for each kind of mesh in the film's own light, sky and
## view, and all of them in its first frame held Anvil's black for 14 seconds. So the film's own set is built
## once in small hidden views, each view is drawn empty, then one piece of every kind by itself, with a wait for
## the workers after each, then the film from start to end, and the set is put away. What was compiled stays (ShaderPreheat.hold).
##
## A planet takes part with a hook in planet/planets/<id>/hooks.gd: rehearsal(host: Node, ctx: Dictionary) ->
## Node, a node added under host that brings
##   raise_piece() -> bool      builds the next piece of the set, true while there is more
##   views() -> Array           the SubViewports the set is drawn in, all on UPDATE_DISABLED, the camera's last
##   moving() -> Array          those of them that the film draws all along
##   length() -> float, seek(at: float)   the film's seconds

## The film is drawn once every so many of its seconds. A lamp that comes on or a sun that sets in the middle of a
## shot changes what everything it lights needs: with one picture a shot the end of Anvil's film crawled.
const EVERY_S: float = 0.3
const PIECE_S: float = 0.3  # between two pieces of the set: building one can take a frame of its own

static var _on: Node = null
static var at: String = ""  # what is being made now, for tools/film_start.gd


## True once the set was drawn, or when the planet has none to rehearse; false when it was stopped.
static func run(id: String) -> bool:
	if not PlanetHooks.has(id, "rehearsal"):
		return true
	var tree: SceneTree = Engine.get_main_loop()
	var stage: Node = PlanetHooks.run(id, "rehearsal", tree.root, {"planet": id})
	if stage == null:
		return true
	_on = stage
	var piece: int = 0
	var t0: int = Time.get_ticks_msec()
	at = "building the set"
	while stage.call("raise_piece"):
		piece += 1
		at = "building the set, piece %d" % piece
		await tree.create_timer(PIECE_S, true, false, true).timeout
		if not await _go_on(stage):
			return false
	var hidden: Array[GeometryInstance3D] = []
	for vp: SubViewport in stage.call("views"):
		for n: Node in vp.find_children("*", "GeometryInstance3D", true, false):
			if n.get_viewport() == vp:
				RenderingServer.instance_set_visible((n as GeometryInstance3D).get_instance(), false)
				hidden.append(n)
	var pieces: Array[GeometryInstance3D] = []
	var seen: Dictionary = {}
	for i: int in hidden.size():
		if is_instance_valid(hidden[i]) and is_new(hidden[i], seen):
			pieces.append(hidden[i])
		if i % 4 == 3:
			await tree.process_frame
			if not await _go_on(stage):
				return false
	at = "the empty views"
	stage.call("seek", 0.0)
	# The first picture of a view tells the renderer what its shaders need, for everything in the set at once.
	# With a piece in that picture the frame waits for all of it: 6.7 s with Rime's on an old Mac.
	for vp: SubViewport in stage.call("views"):
		await _draw([vp])
		if not await _go_on(stage):
			return false
	for i: int in pieces.size():
		var g: GeometryInstance3D = pieces[i]
		if is_instance_valid(g):
			at = "piece %d, %s, %d materials" % [i, g.name, _kinds_of(g).size()]
			# Drawn wherever the camera looks: the sky's shaders alone are in every shot.
			RenderingServer.instance_set_visible(g.get_instance(), true)
			RenderingServer.instance_set_ignore_culling(g.get_instance(), true)
			# A piece of many materials asks for a pipeline for each, in each view, and for its shadow: not in one frame.
			var shade: bool = g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if shade:
				RenderingServer.instance_geometry_set_cast_shadows_setting(g.get_instance(), RenderingServer.SHADOW_CASTING_SETTING_OFF)
			for vp: SubViewport in stage.call("views"):
				await _draw([vp])
				if not await _go_on(stage):
					return false
			if shade and is_instance_valid(g):
				RenderingServer.instance_geometry_set_cast_shadows_setting(g.get_instance(), g.cast_shadow as RenderingServer.ShadowCastingSetting)
				await _draw(stage.call("views"))
				if not await _go_on(stage):
					return false
	for g: GeometryInstance3D in hidden:
		if is_instance_valid(g):
			RenderingServer.instance_set_ignore_culling(g.get_instance(), false)
			RenderingServer.instance_set_visible(g.get_instance(), g.is_visible_in_tree())
	for i: int in ceili(float(stage.call("length")) / EVERY_S) + 1:
		var second: float = minf(i * EVERY_S, float(stage.call("length")))
		at = "second %.1f" % second
		stage.call("seek", second)
		await _draw(stage.call("moving"))
		if not await _go_on(stage):
			return false
	for g: GeometryInstance3D in hidden:
		if is_instance_valid(g):
			for m: Material in ShaderWarmup._materials_of(g):
				ShaderPreheat.hold(m)
	at = "putting it away"
	stage.queue_free()
	_on = null
	print("[preheat] the film of %s: %d pieces rehearsed in %d ms" % [id, pieces.size(), Time.get_ticks_msec() - t0])
	return true


## The film itself begins, or the world is left.
static func stop() -> void:
	if is_instance_valid(_on):
		_on.queue_free()
	_on = null


## Every view once, then until what that asked for is compiled.
static func _draw(views: Array) -> void:
	for vp: SubViewport in views:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await (Engine.get_main_loop() as SceneTree).process_frame
	await ShaderPreheat._settled()


static func _go_on(stage: Variant) -> bool:
	while BuildBudget.active():  # a load comes first
		await (Engine.get_main_loop() as SceneTree).process_frame
	return is_instance_valid(stage) and not (stage as Node).is_queued_for_deletion()


## Does this piece need anything that those before it did not: another kind of material, or of mesh under it?
static func is_new(g: GeometryInstance3D, seen: Dictionary) -> bool:
	var kinds: PackedStringArray = _kinds_of(g)
	var out: bool = kinds.is_empty()
	for k: String in kinds:
		out = out or not seen.has(k)
		seen[k] = true
	return out


static func _kinds_of(g: GeometryInstance3D) -> PackedStringArray:
	var way: String = "%s %d %d" % [g.get_class(), g.cast_shadow, g.layers]
	var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else null
	if g is MeshInstance3D:
		way += " skin" if (g as MeshInstance3D).skin else ""
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
		var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
		mesh = mm.mesh
		way += " %d %s %s" % [mm.transform_format, mm.use_colors, mm.use_custom_data]
	elif g is CPUParticles3D:
		mesh = (g as CPUParticles3D).mesh
	var shapes: PackedStringArray = []
	for i: int in mesh.get_surface_count() if mesh else 0:
		shapes.append("%d %d" % [(mesh as ArrayMesh).surface_get_format(i), (mesh as ArrayMesh).surface_get_primitive_type(i)] if mesh is ArrayMesh else mesh.get_class())
	if shapes.is_empty():
		shapes.append("")
	var out: PackedStringArray = []
	for m: Material in ShaderWarmup._materials_of(g):
		while m:
			var look: String = str((m as ShaderMaterial).shader.get_rid().get_id()) if m is ShaderMaterial and (m as ShaderMaterial).shader \
				else (JSON.stringify(ShaderPreheat.settings_of(m), "", true) if m is BaseMaterial3D else m.get_class())
			for shape: String in shapes:
				out.append("%s|%s|%s" % [way, shape, look])
			m = m.next_pass
	return out
