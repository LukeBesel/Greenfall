extends SceneTree
## Tries to make the graphics chip hang the way the game did (Godot issue 122671), only much more
## often: Godot's own Forward+ scene shader with hundreds of lamps and decals, thin see-through
## streaks and overlapping puddles, all moving. tools/gpu_lamp_probe.gd counts wrong answers in a small
## copy of the loops; this one runs the real shader. Needs no game. In a folder of its own:
##
##   mkdir stress && touch stress/project.godot && cp gpu_scene_stress.gd stress/
##   Godot --path stress --rendering-driver vulkan --rendering-method forward_plus --resolution 1920x1080 \
##     -s res://gpu_scene_stress.gd -- --seconds=600
##
## A hang ends in Godot's "device lost" lines; the last [stress] line says which phase it was in and how
## fast it ran. Without one the last line is STRESS RESULT finished. --phase=NAME stays in one phase.
## The load follows the frame rate (about 25 a second), so a frame is never slow enough to hit the
## system's time limit by itself.
##
## --general draws everything with Godot's general shaders ("ubershaders"), for as long as it runs. The
## game uses them only until the special version of a shader is built, so the first time a place is seen.
## They leave out back faces with "discard" instead of the chip's own culling, so on every surface some
## pixels are dead while the lamp and decal loops still run. --two-sided takes that discard away again:
## a hang with --general that is gone with --general --two-sided points at it.
##
## --fresh gives the 600 boxes a shader nobody has built before, up to four times a second (a quarter of the time goes to building): each is drawn with
## its general version first and switches to the special one, as in a place that is seen for the first
## time. Its text is new in every run, so no cache on the computer has it.

const PHASES: Array[String] = ["puddles", "streaks_lit", "streaks_unlit", "boxes", "all"]
const PHASE_S: float = 20.0
const FRAME_S: float = 0.04
const HALL := Vector3(40.0, 12.0, 40.0)
const LAMPS: int = 480  # Godot takes 512 of a kind at most
const DECALS: int = 400
const MAX_STREAKS: int = 600000
const MAX_PUDDLES: int = 6000
const BOXES: int = 600
const MAX_BLOCKS: int = 40000  # more boxes, half of them see-through

var _seconds: float = 600.0
var _only: String = ""
var _general: bool = false
var _two_sided: bool = false
var _fresh: bool = false
var _fresh_n: int = 0
var _fresh_t: float = 0.0  # when the next one comes
var _run: int = 0  # differs in every run
var _blockers: PackedInt64Array = []
var _probe: int = -1
var _let_go: bool = false
var _t: float = 0.0  # real seconds; Godot cuts the length of a slow frame
var _last_us: int = 0
var _said: float = 0.0
var _frames: int = 0
var _load: float = 0.1  # share of the streaks, puddles and blocks that is drawn
var _slowest: float = 0.0
var _phase: String = ""
var _cam: Camera3D
var _movers: Array[Node3D] = []
var _homes: PackedVector3Array = []
var _lit: MultiMeshInstance3D
var _unlit: MultiMeshInstance3D
var _puddles: MultiMeshInstance3D
var _boxes: Node3D
var _blocks: MultiMeshInstance3D
var _glass: MultiMeshInstance3D
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seconds="):
			_seconds = a.get_slice("=", 1).to_float()
		elif a.begins_with("--phase="):
			_only = a.get_slice("=", 1)
		elif a == "--general":
			_general = true
		elif a == "--two-sided":
			_two_sided = true
		elif a == "--fresh":
			_fresh = true
	if RenderingServer.get_current_rendering_method() != "forward_plus" or (_only != "" and _only not in PHASES):
		print("STRESS RESULT invalid: needs --rendering-method forward_plus, and a phase of %s" % [PHASES])
		quit(1)
		return
	_rng.seed = 7
	_run = int(Time.get_unix_time_from_system()) % 1000000
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.scaling_3d_scale = 0.67  # as the game on Low
	if _general:
		_hold_special_shaders()
	_build()
	print("[stress] %s, %s, %s shaders%s, %d lamps, %d decals, %d s" % [Engine.get_version_info()["string"], RenderingServer.get_video_adapter_name(), "general" if _general else "usual", (", two-sided" if _two_sided else "") + (", fresh ones all the time" if _fresh else ""), LAMPS, DECALS, int(_seconds)])


## The special versions are built by the engine's low-priority tasks. With every place for those taken,
## none is ever built. The general ones have high priority and go on.
func _hold_special_shaders() -> void:
	for i: int in OS.get_processor_count() * 2:
		_blockers.append(WorkerThreadPool.add_task(_block, false))
	_probe = WorkerThreadPool.add_task(func() -> void: pass, false)


func _block() -> void:
	while not _let_go:
		OS.delay_msec(20)


## Before the scene is freed: Godot waits for the builds it has asked for.
func _end() -> bool:
	_let_go = true
	for id: int in _blockers:
		WorkerThreadPool.wait_for_task_completion(id)
	if _probe >= 0:
		WorkerThreadPool.wait_for_task_completion(_probe)
	return true


func _spot() -> Vector3:
	return Vector3(_rng.randf_range(-1, 1) * HALL.x, _rng.randf() * HALL.y, _rng.randf_range(-1, 1) * HALL.z)


func _build() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.12, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.3, 0.35)
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	_cam = Camera3D.new()
	_cam.far = 400.0
	root.add_child(_cam)
	for i: int in LAMPS:
		var l: Light3D
		if i % 3 == 0:
			var s := SpotLight3D.new()
			s.spot_range = _rng.randf_range(4, 14)
			l = s
		else:
			var o := OmniLight3D.new()
			o.omni_range = _rng.randf_range(2, 9)
			l = o
		l.light_color = Color.from_hsv(_rng.randf(), 0.5, 1.0)
		_mover(l)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.9, 0.5, 0.2, 0.5))
	var tex := ImageTexture.create_from_image(img)
	for i: int in DECALS:
		var d := Decal.new()
		d.texture_albedo = tex
		d.size = Vector3(_rng.randf_range(2, 8), HALL.y, _rng.randf_range(2, 8))
		_mover(d)
	for i: int in 6:
		var p := ReflectionProbe.new()
		p.size = Vector3(25, 20, 25)
		p.position = Vector3((i % 3 - 1) * 25.0, 5.0, (i / 3 - 0.5) * 40.0)
		root.add_child(p)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALL.x, HALL.z) * 2.4
	floor_mesh.mesh = plane
	floor_mesh.material_override = _material(false, true, 0.4)
	root.add_child(floor_mesh)
	_boxes = Node3D.new()
	root.add_child(_boxes)
	var box := BoxMesh.new()
	var mats: Array[Material] = []
	for i: int in 8:
		mats.append(_material(i % 4 == 3, true, 0.1 + i * 0.1))
	for i: int in BOXES:
		var b := MeshInstance3D.new()
		b.mesh = box
		b.material_override = mats[i % 8]
		b.position = _spot()
		b.rotation = Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU
		b.scale = Vector3(_rng.randf_range(0.05, 2.0), _rng.randf_range(0.05, 2.0), _rng.randf_range(0.05, 2.0))
		_boxes.add_child(b)
	_blocks = _many(box, _material(false, true, 0.3), MAX_BLOCKS / 2, false, 1.2)
	_glass = _many(box, _material(true, true, 0.1), MAX_BLOCKS / 2, false, 1.2)
	var streak := QuadMesh.new()
	streak.size = Vector2(0.038, 0.6)
	_lit = _many(streak, _material(true, true, 0.3, true), MAX_STREAKS, false)
	_unlit = _many(streak, _material(true, false, 0.3, true), MAX_STREAKS, false)
	var disc := CylinderMesh.new()
	disc.height = 0.015
	disc.radial_segments = 20
	_puddles = _many(disc, _material(true, true, 0.04), MAX_PUDDLES, true)


func _mover(n: Node3D) -> void:
	root.add_child(n)
	_movers.append(n)
	_homes.append(_spot())


func _material(clear: bool, lit: bool, rough: float, board: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.6, 0.8, 0.45 if clear else 1.0)
	m.roughness = rough
	m.metallic = 0.6
	if clear:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if not lit:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if _two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if board:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return m


## One box in eight gets a new shader: solid, see-through, with holes, or unlit, some of them moving.
func _new_shader() -> void:
	var kind: int = _fresh_n % 5
	var modes: String = ["cull_back", "cull_back, blend_mix", "cull_back", "unshaded", "cull_disabled, blend_add"][kind]
	var last: String = ["", "ALPHA = 0.5;", "ALPHA = fract(UV.x * 5.0); ALPHA_SCISSOR_THRESHOLD = 0.4;", "", "ALPHA = 0.3;"][kind]
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode %s;
void vertex() { VERTEX += NORMAL * sin(TIME * 3.0 + VERTEX.y) * 0.0%d; }
void fragment() {
	ALBEDO = vec3(0.5, UV) + vec3(%d.0, %d.0, 0.0) * 1e-9;
	ROUGHNESS = 0.%d;
	METALLIC = 0.5;
	%s
}
""" % [modes, _fresh_n % 9 + 1, _run, _fresh_n, _fresh_n % 9, last]
	var m := ShaderMaterial.new()
	m.shader = shader
	for i: int in range(_fresh_n % 8, BOXES, 8):
		(_boxes.get_child(i) as MeshInstance3D).material_override = m
	_fresh_n += 1


func _many(mesh: Mesh, mat: Material, count: int, flat: bool, size: float = 0.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i: int in count:
		var at := _spot()
		var b := Basis.IDENTITY
		if flat:
			at.y = 0.05 + (i % 400) * 0.012
			b = Basis.from_scale(Vector3(_rng.randf_range(1, 5), 1, _rng.randf_range(1, 5)))
		elif size > 0.0:
			b = Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU) * Basis.from_scale(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * size)
		mm.set_instance_transform(i, Transform3D(b, at))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


func _process(_delta: float) -> bool:
	if _cam == null:
		return true
	var now: int = Time.get_ticks_usec()
	var delta: float = (now - _last_us) / 1e6 if _last_us > 0 else FRAME_S
	_last_us = now
	_t += delta
	_frames += 1
	_slowest = maxf(_slowest, delta)
	var phase: String = _only if _only != "" else PHASES[int(_t / PHASE_S) % PHASES.size()]
	if phase != _phase:
		_phase = phase
		_load = 0.1
		print("[stress] %d s: phase %s" % [int(_t), phase])
	_load = clampf(_load * (1.03 if delta < FRAME_S else 0.9), 0.002, 1.0)
	var all: bool = phase == "all"
	_lit.visible = all or phase == "streaks_lit"
	_unlit.visible = all or phase == "streaks_unlit"
	_puddles.visible = all or phase == "puddles"
	_boxes.visible = all or phase == "boxes" or _fresh
	_blocks.visible = all or phase == "boxes"
	_glass.visible = _blocks.visible
	_fresh_t = maxf(_fresh_t, _t + delta * 3.0) if delta > 0.1 else _fresh_t
	if _fresh and _t >= _fresh_t:
		_fresh_t = _t + 0.25
		_new_shader()
	_lit.multimesh.visible_instance_count = int(MAX_STREAKS * _load)
	_unlit.multimesh.visible_instance_count = int(MAX_STREAKS * _load)
	_puddles.multimesh.visible_instance_count = maxi(1, int(MAX_PUDDLES * _load))
	_blocks.multimesh.visible_instance_count = int(MAX_BLOCKS / 2 * _load)
	_glass.multimesh.visible_instance_count = int(MAX_BLOCKS / 2 * _load)
	# Lamps come and go in waves: a screen cell with none beside one with many.
	for i: int in _movers.size():
		var n: Node3D = _movers[i]
		n.position = _homes[i] + Vector3(sin(_t * 0.7 + i), sin(_t * 1.1 + i * 2.0) * 0.5, cos(_t * 0.6 + i * 1.7)) * 4.0
		n.visible = sin(_t * 1.3 + i * 0.37) > -0.6
	_cam.position = Vector3(sin(_t * 0.23) * 26.0, 3.5 + sin(_t * 0.5) * 2.0, cos(_t * 0.17) * 26.0)
	_cam.look_at(Vector3(sin(_t * 0.31) * 8.0, 1.0, cos(_t * 0.4) * 8.0))
	if _t - _said >= 5.0:
		print("[stress] %d s: %s, %.0f frames a second, slowest %d ms, load %.1f%%%s" % [int(_t), phase, _frames / (_t - _said), int(_slowest * 1000.0), _load * 100.0, ", %d new shaders" % _fresh_n if _fresh else ""])
		_said = _t
		_frames = 0
		_slowest = 0.0
	if _probe >= 0 and WorkerThreadPool.is_task_completed(_probe):
		print("STRESS RESULT invalid: the special shaders are no longer held back")
		return _end()
	if _t >= _seconds:
		print("STRESS RESULT finished: %d s without a hang" % int(_t))
		return _end()
	return false
