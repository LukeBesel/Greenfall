class_name ShaderWarmup
extends Node
## [intro2] Draws every material of a freshly loaded scene once, behind the loading screen, so the
## shaders and pipelines compile there instead of on the first gameplay frames (a hitch, or a
## flat-colour flash where a material isn't ready yet).
## For each viewport (the main one and any SubViewport with its own 3D world) a small rig of tiny
## quads, one per unique spatial material, sits just in front of that viewport's camera for a few
## frames, then is freed. The scene itself also renders underneath the cover meanwhile.

const MAX_MATERIALS: int = 900
const FRAMES: int = 5
## [v6qa] Materials shown a frame: compiling every pipeline in the one frame the rig appeared froze the
## loading screen for that frame (the warm-up frame). In batches the bar and Lumi keep moving; the
## total work is the same and the batches overlap the frames the loader shows anyway.
const BATCH: int = 64
const MAX_WAIT_MS: int = 60000

var _rigs: Array[Node3D] = []
var _frames: int = 0
var _need: int = FRAMES
var _count: int = 0
var _started: bool = false
var _pending: Array[MeshInstance3D] = []  # [v6qa] made, not yet shown
var _held: Viewport  # not drawn in 3D until its pipelines are made
var _waiting: bool = false
var _ask: SubViewport


func start(scene: Node) -> void:
	_started = true
	# Headless runs and screenshot tooling (software Vulkan, slow frames) need just one pass.
	_need = 1 if DisplayServer.get_name() == "headless" or DevHooks.has("shot") else FRAMES
	var batched: bool = _need > 1  # [v6qa] headless and shot runs compile nothing: one pass as before
	var by_vp: Dictionary = {}  # Viewport -> Array[Material]
	var seen: Dictionary = {}
	for n: Node in scene.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = n
		var vp: Viewport = gi.get_viewport()
		if vp == null or (BehindFilm.on and vp == get_viewport()):
			continue
		for m: Material in _materials_of(gi):
			if _count >= MAX_MATERIALS:
				break
			var id: int = m.get_instance_id()
			if seen.has(id) or not _spatial(m):
				continue
			seen[id] = true
			if not by_vp.has(vp):
				by_vp[vp] = []
			(by_vp[vp] as Array).append(m)
			_count += 1
	for vp: Viewport in by_vp:
		var cam: Camera3D = vp.get_camera_3d()
		if cam == null:
			continue
		var rig := Node3D.new()
		rig.name = "ShaderWarmupRig"
		cam.add_child(rig)
		var mats: Array = by_vp[vp]
		var side: int = int(ceil(sqrt(float(mats.size()))))
		var quad := QuadMesh.new()
		quad.size = Vector2(0.004, 0.004)
		for i: int in mats.size():
			var mi := MeshInstance3D.new()
			mi.mesh = quad
			mi.material_override = mats[i]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if batched else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # [v6qa] the shadow (depth) pass's pipelines too
			var gx: float = (float(i % side) / maxf(side - 1, 1) - 0.5) * 0.3
			var gy: float = (float(i / side) / maxf(side - 1, 1) - 0.5) * 0.2
			mi.position = Vector3(gx, gy, -maxf(cam.near * 4.0, 0.5))
			rig.add_child(mi)
			if batched:
				mi.visible = false
				_pending.append(mi)
		_rigs.append(rig)
	if DevHooks.has("record-shaders"):
		var all: Array[Material] = []
		for vp: Viewport in by_vp:
			all.append_array(by_vp[vp])
		if scene.scene_file_path == "res://scenes/main_menu.tscn":
			ShaderPreheat.record_title(all)
			return
		all.append_array(ShaderPreheat.model_materials())
		all.append_array(load("res://tools/material_scan.gd").held(get_tree().root))
		ShaderPreheat.record(all)
		# What the first seconds of play add: flies, litter near Lumi, labels.
		get_tree().create_timer(12.0).timeout.connect(func() -> void: ShaderPreheat.record_tree(scene.get_tree().root, false))
	print("[warmup] %d materials across %d viewports" % [_count, _rigs.size()])
	var main: Viewport = get_viewport()
	if BehindFilm.on:
		main.disable_3d = true  # for good: the film's own stage comes next, and shows the world when it is ready
		return
	if batched and not main.disable_3d:
		_held = main
		main.disable_3d = true


## The engine asks for the pipelines of a new scene when it first draws that world, and the picture
## then stands still until the workers have made each one it shows (20-29 s on an older Mac). So a tiny
## view that shows nothing asks for them first, and the real picture waits for the workers here, while
## the loading screen goes on.
func _wait_for_pipelines() -> void:
	_waiting = true
	PhysicsServer3D.set_active(false)  # its step uses the same workers: the frame would wait for them all
	_ask = SubViewport.new()
	_ask.size = Vector2i(64, 64)
	_ask.world_3d = _held.find_world_3d()
	_ask.msaa_3d = _held.msaa_3d  # another setting here would build every pipeline twice
	_ask.use_taa = _held.use_taa
	_ask.screen_space_aa = _held.screen_space_aa
	var cam := Camera3D.new()
	cam.cull_mask = 0
	_ask.add_child(cam)
	add_child(_ask)
	var main: Camera3D = _held.get_camera_3d()
	if main:
		cam.global_transform = main.global_transform
	var t0: int = Time.get_ticks_msec()
	_ask.render_target_update_mode = SubViewport.UPDATE_ONCE  # once: a second picture would wait for its shadows
	for i: int in 2:  # a frame to ask, one to hand the work out
		await get_tree().process_frame
	while Time.get_ticks_msec() - t0 < MAX_WAIT_MS:
		var t1: int = Time.get_ticks_msec()
		await ShaderPreheat._settled()
		if Time.get_ticks_msec() - t1 < ShaderPreheat.SETTLE_MS:  # else it gave up: some are still busy
			break
	if DevHooks.has("load-report"):
		print("[warmup] waited %d ms for pipelines" % (Time.get_ticks_msec() - t0))
	_release()
	_waiting = false


func _release() -> void:
	if _waiting:
		PhysicsServer3D.set_active(not get_tree().paused)
	if is_instance_valid(_ask):
		_ask.queue_free()
	_ask = null
	if is_instance_valid(_held):
		_held.disable_3d = false
	_held = null


static func _spatial(m: Material) -> bool:
	if m is BaseMaterial3D:
		return true
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		return sh != null and sh.get_mode() == Shader.MODE_SPATIAL
	return false


static func _materials_of(gi: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	if gi.material_override:
		out.append(gi.material_override)
	if gi.material_overlay:
		out.append(gi.material_overlay)
	if gi is Label3D or gi is SpriteBase3D:
		out.append(_flat_material(gi))
	var mesh: Mesh = null
	if gi is MeshInstance3D:
		var mi: MeshInstance3D = gi
		mesh = mi.mesh
		if mesh:
			for i: int in mesh.get_surface_count():
				var o: Material = mi.get_surface_override_material(i)
				if o:
					out.append(o)
	elif gi is MultiMeshInstance3D:
		var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
		mesh = mm.mesh if mm else null
	elif gi is CPUParticles3D:
		mesh = (gi as CPUParticles3D).mesh
	if mesh and gi.material_override == null:
		for i: int in mesh.get_surface_count():
			var sm: Material = mesh.surface_get_material(i)
			if sm:
				out.append(sm)
	return out


## The material Godot makes inside a 3D label or sprite (StandardMaterial3D::get_material_for_2d):
## one with the same settings shares its shader.
static func _flat_material(n: GeometryInstance3D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if n.get("shaded") else BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,
		BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH][int(n.get("alpha_cut"))]
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if n.get("double_sided") else BaseMaterial3D.CULL_BACK
	m.vertex_color_is_srgb = true
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = n.get("no_depth_test")
	m.fixed_size = n.get("fixed_size")
	m.alpha_antialiasing_mode = n.get("alpha_antialiasing_mode")
	m.texture_filter = n.get("texture_filter")
	if n is Label3D:
		var font: Font = (n as Label3D).font
		m.albedo_texture_msdf = font is FontFile and (font as FontFile).multichannel_signed_distance_field
	if int(n.get("billboard")) != BaseMaterial3D.BILLBOARD_DISABLED:
		m.billboard_keep_scale = true
		m.billboard_mode = n.get("billboard")
	return m


func _process(_delta: float) -> void:
	if not _started or _waiting:
		return
	if not _pending.is_empty():  # [v6qa] the next batch; the frame count starts once all are shown
		for k: int in mini(BATCH, _pending.size()):
			var mi: MeshInstance3D = _pending.pop_back()
			if is_instance_valid(mi):
				mi.visible = true
		return
	if _held:
		_wait_for_pipelines()
		return
	_frames += 1
	if _frames >= _need:
		for r: Node3D in _rigs:
			if is_instance_valid(r):
				r.queue_free()
		_rigs.clear()


func progress() -> float:
	var batches: int = ceili(float(_count) / BATCH) if _need > 1 else 0
	var left: int = ceili(float(_pending.size()) / BATCH)
	return clampf(float(batches - left + _frames) / float(batches + _need), 0.0, 1.0)


func finished() -> bool:
	return _started and _frames >= _need


func _exit_tree() -> void:
	_release()
	for r: Node3D in _rigs:
		if is_instance_valid(r):
			r.queue_free()
