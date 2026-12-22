class_name PerfSplit
extends Node
## Dev (`--perf-split`): what each part of the picture costs. Once the game is up it turns one effect
## off or hides one group of the scene at a time, with vsync off and Lumi standing still, prints the
## frame time, draw calls and primitives of each case, then quits. `--perf-split=DIR` also saves each
## case's picture there, all from the same camera. See docs/PERFORMANCE.md.

const SETTLE_S: float = 5.0
const SKIP_S: float = 0.7  # after each switch
const CASE_S: float = 2.2
const GROUPS: int = 10

var _cases: Array[Array] = []  # [label, Callable that applies it and returns its undo]
var _i: int = -1
var _t: float = 0.0
var _ready_t: float = 0.0
var _times := PackedInt32Array()
var _last_us: int = 0
var _undo := Callable()
var _usual_shadow: int = 0
var _shadow_notes: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var w: Node = get_parent()
	if bool(w.get("building")) or Loader.busy():
		return
	_ready_t += delta
	if _ready_t < SETTLE_S:
		return
	if _cases.is_empty():
		_setup(w)
	var now: int = Time.get_ticks_usec()
	if _last_us > 0:
		_t += minf((now - _last_us) / 1e6, 0.2)
		if _t > SKIP_S:
			_times.append(now - _last_us)
	_last_us = now
	_watch_shadows()
	if _t < CASE_S:
		return
	if _i >= 0:
		_report()
		if _undo.is_valid():
			_undo.call()
	_i += 1
	_t = 0.0
	_times.clear()
	if _i >= _cases.size():
		set_process(false)
		get_tree().quit()
		return
	_undo = (_cases[_i][1] as Callable).call()


## A frame that draws far more shadow triangles than usual: names the lights behind it.
func _watch_shadows() -> void:
	var n: int = RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	if _i == 0 and _t > SKIP_S and _usual_shadow == 0:
		_usual_shadow = n
	if _usual_shadow == 0 or n < _usual_shadow * 1.5 or _shadow_notes >= 3:
		return
	_shadow_notes += 1
	var on: PackedStringArray = []
	for l: Node in get_parent().find_children("*", "Light3D", true, false):
		if (l as Light3D).shadow_enabled and (l as Light3D).is_visible_in_tree():
			on.append("%s %.2f" % [l.name, (l as Light3D).light_energy])
	print("[split] frame %d: shadow prims %.2fM, lights with shadows: %s" % [Engine.get_process_frames(), n / 1e6, ", ".join(on)])


## The median frame: other programs working on this machine move the mean.
func _report() -> void:
	var dir: String = DevHooks.get_s("perf-split", "1")
	if dir != "1":
		DirAccess.make_dir_recursive_absolute(dir)
		get_viewport().get_texture().get_image().save_png(dir.path_join("%02d_%s.png" % [_i, str(_cases[_i][0]).validate_filename().replace(" ", "_")]))
	_times.sort()
	var ms: float = _times[_times.size() / 2] / 1000.0 if not _times.is_empty() else 0.0
	var vp: RID = get_viewport().get_viewport_rid()
	print("[split] %-34s %6.2f ms  draws %d prims %.2fM  shadow draws %d prims %.2fM  render cpu %.2f ms" % [_cases[_i][0], ms,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6,
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6,
		RenderingServer.viewport_get_measured_render_time_cpu(vp)])


static func _with(o: Object, p: StringName, v: Variant) -> Callable:
	return func() -> Callable:
		var was: Variant = o.get(p)
		o.set(p, v)
		return func() -> void: o.set(p, was)


func _setup(w: Node) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp: Viewport = get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var env: Environment = vp.world_3d.environment
	if env == null:
		for we: Node in w.find_children("*", "WorldEnvironment", true, false):
			if we.get_viewport() == vp:
				env = (we as WorldEnvironment).environment
	var sun: DirectionalLight3D = null
	for l: Node in w.find_children("*", "DirectionalLight3D", true, false):
		if sun == null and (l as DirectionalLight3D).visible and l.get_viewport() == vp:
			sun = l
	print("[split] preset %s, 3D scale %.2f, vsync off" % [QualityDetect.preset_name(Settings.quality), vp.scaling_3d_scale])
	var nothing := func() -> Callable: return Callable()
	_cases.append(["baseline", nothing])
	if sun:
		_cases.append(["sun: shadows to 55 m", _with(sun, &"directional_shadow_max_distance", 55.0)])
		_cases.append(["no sun shadow", _with(sun, &"shadow_enabled", false)])
		_cases.append(["sun: 2 splits", _with(sun, &"directional_shadow_mode", DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)])
	if env:
		for p: StringName in ShaderPreheat.EFFECTS:
			if bool(env.get(p)):
				_cases.append(["no " + str(p).trim_suffix("_enabled"), _with(env, p, false)])
	_cases.append(["GI at half size", func() -> Callable:
		RenderingServer.gi_set_use_half_resolution(true)
		return func() -> void: RenderingServer.gi_set_use_half_resolution(false)])
	for l: Node in w.find_children("*", "OmniLight3D", true, false):
		if (l as OmniLight3D).shadow_enabled:  # Juno's lantern: it flickers until he wakes, so a steady copy of it
			_cases.append(["one more shadowed lamp like %s" % l.get_parent().name, func() -> Callable:
				var lamp := OmniLight3D.new()
				lamp.omni_range = (l as OmniLight3D).omni_range
				lamp.light_energy = 0.9
				lamp.shadow_enabled = true
				w.add_child(lamp)
				lamp.global_position = (l as OmniLight3D).global_position
				return lamp.queue_free])
			break
	_cases.append(["SDFGI 8 rays", func() -> Callable:
		RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_8)
		return func() -> void: RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_16)])
	_cases.append(["SSIL low", func() -> Callable:
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 4, 50.0, 300.0)
		return func() -> void: RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50.0, 300.0)])
	if vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_METALFX_TEMPORAL:
		_cases.append(["full size with TAA, no MetalFX", func() -> Callable:
			var was: float = vp.scaling_3d_scale
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 1.0
			vp.use_taa = true
			return func() -> void:
				vp.use_taa = false
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
				vp.scaling_3d_scale = was])
	_cases.append(["no TAA", _with(vp, &"use_taa", false)])
	_cases.append(["3D scale 0.5", _with(vp, &"scaling_3d_scale", 0.5)])
	_cases.append(["mesh LOD threshold 4", _with(vp, &"mesh_lod_threshold", 4.0)])
	_cases.append(["no 3D", _with(vp, &"disable_3d", true)])
	_cases.append(["game paused", _with(get_tree(), &"paused", true)])
	var rows: Array[Array] = []
	for c: Node in _groups(w):
		var tris: int = _tris(c)
		for g: Node in c.find_children("*", "GeometryInstance3D", true, false):
			tris += _tris(g)
		if tris > 0:
			rows.append([tris, c])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	_cases.append(["baseline", nothing])
	for r: Array in rows.slice(0, GROUPS):
		var n: Node3D = r[1]
		if n.visible:
			_cases.append(["hide %s/%s (%dk)" % [str(n.get_parent().name).left(10), str(n.name).left(14), int(r[0]) / 1000], _with(n, &"visible", false)])
	_cases.append(["baseline again", nothing])


## The scene's top nodes, and the children of the big containers.
static func _groups(w: Node) -> Array[Node]:
	var out: Array[Node] = []
	for c: Node in w.get_children():
		var kids: Array[Node] = c.get_children()
		if c is Node3D and c.find_children("*", "GeometryInstance3D", true, false).size() > 150:
			for k: Node in kids:
				if k is Node3D:
					out.append(k)
		elif c is Node3D:
			out.append(c)
	return out


static func _tris(n: Node) -> int:
	if n is MeshInstance3D and (n as MeshInstance3D).is_visible_in_tree():
		return SceneStats._tris((n as MeshInstance3D).mesh)
	if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).is_visible_in_tree():
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		if mm and mm.mesh:
			return (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count) * SceneStats._tris(mm.mesh)
	return 0
