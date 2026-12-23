class_name Hitch
extends RefCounted
## [v5load] Long-frame watch for play (`--hitch[=ms]`, default 30): every frame whose main-thread
## CPU time (or wall time, off Linux) is over the threshold prints a line with what ran in it:
##     [hitch] t=41.2s frame 38 ms (cpu 36) at 212 m from start: hinterland rebuild 21, chunk apply 9
## and every 20 s a summary (frames, frames over the threshold, the longest). Heavy steps report
## themselves with:
##     var h: int = Hitch.t()
##     ...work...
##     Hitch.mark("chunk apply", h)
## Both are a bool test when the watch is off. See docs/PERFORMANCE.md.
## Each line also says how long the frame's drawing took ("draw", waits for the graphics driver
## included), which pipelines were compiled ("draw" and "special" ones where they are needed, the
## others ahead), and which meshes in view have a shader or vertex layout that none had before
## ("first seen"), after any change in the lights, which OpenGL makes shaders again for.
## `--hitch-sample=FOLDER` (macOS) also writes there where every thread stood during a freeze of half
## a second or more, so what no mark names can still be found. `--hitch-cache` adds to the summary
## what making one tiny pipeline costs: over a few ms, the driver's pipeline cache is in the way.

static var on: bool = false
static var limit_us: int = 30000
static var _marks: Dictionary = {}  # label -> us this frame
static var _last_us: int = 0
static var _last_cpu: int = 0
static var _t0: int = 0
static var _frames: int = 0
static var _long: int = 0
static var _max_us: int = 0
static var _cpu_sum: int = 0
static var _totals: Dictionary = {}  # label -> us over the whole run (every mark, short ones too)
static var _sum_t: int = 0
static var total_long: int = 0
static var total_frames: int = 0
static var worst_us: int = 0
static var worst_what: String = ""
const KINDS: Dictionary[String, int] = {
	"canvas": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	"mesh": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	"surface": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	"draw": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	"special": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
}
const FREEZE_MS: int = 500
const LOOK_US: int = 250000
const SLOW_DRAW_US: int = 60000
static var _look_t: int = 0
static var _was: Dictionary = {}  # the light, a moment ago
static var _pipes: Dictionary[String, int] = {}
static var _draw_t: int = 0
static var _seen: Dictionary = {}  # shaders and vertex layouts met so far
static var _shown: Dictionary = {}  # what the last look saw
static var _watcher: Thread
static var _beat: int = 0  # ms: the last frame, read by the watcher
static var _stop: bool = false


static func start(limit_ms: float) -> void:
	on = true
	limit_us = int(limit_ms * 1000.0)
	_last_us = 0
	_t0 = Time.get_ticks_usec()
	_sum_t = _t0
	if not RenderingServer.frame_pre_draw.is_connected(_drawing):
		RenderingServer.frame_pre_draw.connect(_drawing)
		RenderingServer.frame_post_draw.connect(_drawn)
		_scan()
	var dir: String = DevHooks.get_s("hitch-sample", "")
	if dir != "" and OS.get_name() == "macOS" and _watcher == null:
		DirAccess.make_dir_recursive_absolute(dir)
		_beat = Time.get_ticks_msec()
		_watcher = Thread.new()
		_watcher.start(_watch.bind(dir))


static func _drawing() -> void:
	_draw_t = Time.get_ticks_usec()


static func _drawn() -> void:
	mark("draw", _draw_t)


## What the engine adds to every new pipeline: with its pipeline cache on, it then asks the driver how
## big the cache is, and on a Mac (MoltenVK) that goes through every shader in it while the other
## compiles wait. `--hitch-cache`: every 20 s, the time of making the same tiny pipeline again.
static func _cache_cost() -> String:
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	if rd == null or not DevHooks.has("hitch-cache"):
		return ""
	var source := RDShaderSource.new()
	source.source_compute = "#version 450\nlayout(local_size_x = 1) in;\nvoid main() {}"
	var shader: RID = rd.shader_create_from_spirv(rd.shader_compile_spirv_from_source(source))
	var times := PackedStringArray()
	for i: int in 4:
		var h: int = Time.get_ticks_usec()
		var pipeline: RID = rd.compute_pipeline_create(shader)
		times.append("%.1f" % ((Time.get_ticks_usec() - h) / 1000.0))
		rd.free_rid(pipeline)
	rd.free_rid(shader)
	return "; one tiny pipeline %s ms" % ", ".join(times)


static func stop() -> void:
	on = false
	if RenderingServer.frame_pre_draw.is_connected(_drawing):
		RenderingServer.frame_pre_draw.disconnect(_drawing)
		RenderingServer.frame_post_draw.disconnect(_drawn)
	_stop = true
	if _watcher:
		_watcher.wait_to_finish()
		_watcher = null


## Its own thread: when the game has stood still for FREEZE_MS, one 1 s look at every thread.
static func _watch(dir: String) -> void:
	var done: int = -1
	while not _stop:
		OS.delay_msec(50)
		var beat: int = _beat
		if beat != done and Time.get_ticks_msec() - beat > FREEZE_MS:
			done = beat
			var path: String = dir.path_join("freeze_%06d_ms.txt" % (beat - _t0 / 1000))
			OS.execute("/usr/bin/sample", [str(OS.get_process_id()), "1", "5", "-mayDie", "-file", path])


## What a pipeline is made for: a shader with a mesh's vertex layout. Those no mesh had before.
static func _first_seen(n: GeometryInstance3D) -> PackedStringArray:
	var out := PackedStringArray()
	var mesh: Mesh = null
	var many: String = ""
	if n is MeshInstance3D:
		mesh = (n as MeshInstance3D).mesh
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
		mesh = (n as MultiMeshInstance3D).multimesh.mesh
		many = " many"
	elif n is CPUParticles3D:
		mesh = (n as CPUParticles3D).mesh
		many = " particles"
	elif n is GPUParticles3D:
		mesh = (n as GPUParticles3D).draw_pass_1
		many = " particles"
	for i: int in (mesh.get_surface_count() if mesh else 1):
		var m: Material = n.material_override
		if n is Label3D or n is SpriteBase3D:
			m = Later.of("res://systems/shader_warmup.gd")._flat_material(n)
		if m == null and n is MeshInstance3D and mesh:
			m = (n as MeshInstance3D).get_active_material(i)
		elif m == null and mesh:
			m = mesh.surface_get_material(i)
		var key: String = "plain"
		if m is ShaderMaterial and (m as ShaderMaterial).shader:
			var sh: Shader = (m as ShaderMaterial).shader
			key = sh.resource_path.get_file() if sh.resource_path != "" else "code %d" % hash(sh.code)
		elif m is BaseMaterial3D:
			key = JSON.stringify(Later.of("res://systems/shader_preheat.gd").settings_of(m), "", true)
		elif m:
			key = m.get_class()
		key += " %x%s" % [(mesh as ArrayMesh).surface_get_format(i) if mesh is ArrayMesh else 0, many]
		if not _seen.has(key):
			_seen[key] = true
			out.append("%s on %s" % [key, n.get_path().get_concatenated_names().right(70)])
	return out


## What every surface's shader depends on: when one of these changes, OpenGL makes every shader in view
## again, in that one frame.
static func _light() -> Dictionary:
	var out: Dictionary = {}
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var env: Environment = root.world_3d.environment if root.world_3d else null
	if env:
		for p: StringName in [&"background_mode", &"ambient_light_source", &"reflected_light_source", &"fog_enabled", &"fog_mode", &"glow_enabled", &"adjustment_enabled", &"tonemap_mode"]:
			out["env " + p] = env.get(p)
	for kind: String in ["DirectionalLight3D", "OmniLight3D", "SpotLight3D", "ReflectionProbe"]:
		var n: int = 0
		var shadows: int = 0
		for l: Node in root.find_children("*", kind, true, false):
			if (l as Node3D).is_visible_in_tree() and l.get_viewport() == root:
				n += 1
				shadows += 1 if l is Light3D and (l as Light3D).shadow_enabled else 0
		out[kind] = "%d (%d with shadows)" % [n, shadows]
	return out


## Everything in the scene that a pipeline just made could be for.
static func _scan() -> PackedStringArray:
	var out := PackedStringArray()
	var now: Dictionary = {}
	var places: Dictionary = {}  # new in view with nothing new about them
	for n: Node in (Engine.get_main_loop() as SceneTree).root.find_children("*", "GeometryInstance3D", true, false):
		if (n as Node3D).is_visible_in_tree():
			now[n.get_instance_id()] = true
			out.append_array(_first_seen(n as GeometryInstance3D))
			if not _shown.has(n.get_instance_id()):
				places[n.get_parent().get_path().get_concatenated_names().right(60)] = str(n.name)
	_shown = now
	if out.is_empty():
		for at: String in places.keys().slice(0, 8):
			out.append("(only new in view) %s/%s" % [at, places[at]])
	return out


static func _pipelines() -> String:
	var parts := PackedStringArray()
	for k: String in KINDS:
		var n: int = RenderingServer.get_rendering_info(KINDS[k])
		if n > int(_pipes.get(k, n)):
			parts.append("%d %s" % [n - _pipes[k], k])
		_pipes[k] = n
	return "" if parts.is_empty() else "; pipelines " + ", ".join(parts)


static func t() -> int:
	return Time.get_ticks_usec() if on else 0


static func mark(label: String, t0: int) -> void:
	if not on:
		return
	var d: int = Time.get_ticks_usec() - t0
	_totals[label] = int(_totals.get(label, 0)) + d
	if d >= 1000:
		_marks[label] = int(_marks.get(label, 0)) + d


## Once a frame (OrbitDev._process). `where`: a short position note for the line.
static func frame(where: String) -> void:
	if not on:
		return
	var now: int = Time.get_ticks_usec()
	var cpu: int = BuildBudget.cpu_us()
	_beat = now / 1000
	var pipes: String = _pipelines()
	var slow: bool = int(_marks.get("draw", 0)) > SLOW_DRAW_US
	var fresh := PackedStringArray()
	if slow or pipes.contains("surface") or pipes.contains("mesh") or pipes.contains("draw"):
		fresh = _scan()
	if slow or now - _look_t > LOOK_US:
		_look_t = now
		var look: Dictionary = _light()
		for k: String in look:
			if _was.get(k, look[k]) != look[k]:
				fresh.insert(0, "(light) %s %s -> %s" % [k, _was[k], look[k]])
		_was = look
	if _last_us > 0:
		var wall: int = now - _last_us
		var c: int = cpu - _last_cpu if cpu > 0 else wall
		_frames += 1
		total_frames += 1
		_max_us = maxi(_max_us, c)
		_cpu_sum += c
		if c > limit_us:
			_long += 1
			total_long += 1
			var parts: Array = []
			var keys: Array = _marks.keys()
			keys.sort_custom(func(a: String, b: String) -> bool: return int(_marks[a]) > int(_marks[b]))
			for k: String in keys:
				parts.append("%s %.0f" % [k, int(_marks[k]) / 1000.0])
			var what: String = ", ".join(parts) if not parts.is_empty() else "(nothing marked)"
			what += pipes + ("" if fresh.is_empty() else "; first seen " + ", ".join(fresh.slice(0, 8)))
			if c > worst_us:
				worst_us = c
				worst_what = what
			print("[hitch] t=%.1fs frame %.0f ms (cpu %.0f, last process %.0f physics %.0f) %s: %s" % [(now - _t0) / 1e6, wall / 1000.0, c / 1000.0,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, where, what])
	_marks.clear()
	if pipes != "" or slow or _look_t == now:
		now = Time.get_ticks_usec()  # looking for them is not the game's time
	_last_us = now
	_last_cpu = cpu
	if now - _sum_t > 20000000:
		print("[hitch] %.0fs: %d frames, %d over %d ms, longest %.0f ms, mean %.1f ms (cpu); nodes %d, objects %d, orphans %d, mem %.0f MB" % [(now - _t0) / 1e6, _frames, _long, limit_us / 1000, _max_us / 1000.0, _cpu_sum / 1000.0 / maxf(1.0, float(_frames)),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0] + _cache_cost())
		_sum_t = now
		_last_us = Time.get_ticks_usec()
		_frames = 0
		_cpu_sum = 0
		_long = 0
		_max_us = 0


static func summary() -> String:
	return "%d frames, %d over %d ms, worst %.0f ms (%s)" % [total_frames, total_long, limit_us / 1000, worst_us / 1000.0, worst_what]


## Each marked step's mean cost per frame over the run, largest first (steady costs that never make
## a long frame on their own).
static func totals_line() -> String:
	var keys: Array = _totals.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(_totals[a]) > int(_totals[b]))
	var parts: Array = []
	for k: String in keys.slice(0, 12):
		parts.append("%s %.2f" % [k, int(_totals[k]) / 1000.0 / maxf(1.0, float(total_frames))])
	return "ms a frame: " + ", ".join(parts)
