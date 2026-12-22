class_name ShaderPreheat
extends RefCounted
## Compiles the game's 3D shaders behind the loading screen, before the scene uses them.
## Godot compiles shaders and their pipelines on worker threads, but the main thread stops in the
## first frame that needs one that is not ready. On a first launch (empty shader cache) that added up
## to a loading screen frozen for most of a minute. Here a few materials at a time are put on meshes
## out of sight in a tiny hidden view, which starts their compiles without waiting on them, and
## frames keep drawing until the workers are done. data/shader_preheat.json lists the shader files
## and the material settings (Godot writes one shader per combination) that the opening uses.
## `--record-shaders` adds what the loaded scene uses to that list; run it after new materials land.

const LIST: String = "res://data/shader_preheat.json"
const CACHE: String = "user://shader_cache/SceneForwardClusteredShaderRD"
const BATCH: int = 6
const EFFECTS: Array[StringName] = [&"ssao_enabled", &"ssil_enabled", &"ssr_enabled", &"volumetric_fog_enabled", &"glow_enabled", &"sdfgi_enabled"]
const OUT_OF_SIGHT := Vector3(3000.0, 0.0, 0.0)
const BATCH_MAX_MS: int = 8000  # a worker held this long gives up waiting for the others
const COLD_SHARE: float = 0.6  # of the build's progress bar on a first launch
## Settings that never change the shader Godot writes for a material.
const NOT_IN_SHADER: Array[String] = ["render_priority", "resource_local_to_scene", "stencil_reference",
	"particles_anim_h_frames", "particles_anim_v_frames", "particles_anim_loop"]

## True while the shaders compile for the first time (minutes on a slow machine): the loading
## screen may say so.
static var first_time: bool = false
## Kept for good: a shader and its pipelines go with their last user, and some of these are first
## used long after the start (an animal, a robot).
static var _held: Array[Resource] = []


static func run(host: Node) -> void:
	if DisplayServer.get_name() == "headless" or not BuildBudget.active():
		return
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	var todo: Array = (list.get("shaders", []) as Array) + (list.get("materials", []) as Array)
	first_time = _cached() < todo.size()
	if first_time:
		BuildBudget.current.reserve(COLD_SHARE)
	var t0: int = Time.get_ticks_msec()
	var vp: SubViewport = await _hidden_view(host)
	for i: int in range(0, todo.size(), BATCH):
		var batch: Array[Resource] = []
		for item: Variant in todo.slice(i, i + BATCH):
			var r: Resource = _start(item)
			if r:
				batch.append(r)
		await _workers_free()  # the shaders
		for r: Resource in batch:
			_place(vp, _material_of(r), OUT_OF_SIGHT)
		await BuildBudget.pause("shader pipelines")
		await _workers_free()  # their pipelines
		if BuildBudget.active():  # quit or gave up meanwhile
			BuildBudget.current.reserved(float(i + BATCH) / todo.size())
	vp.queue_free()
	if DevHooks.has("load-report"):
		print("[preheat] %d shaders in %d ms, first time: %s" % [todo.size(), Time.get_ticks_msec() - t0, first_time])
	first_time = false


## A 64 px view with the preset's effects, each switched on in a frame of its own. Godot adds the GI
## and motion-vector variants to its shaders only once a view has needed them, and then to every
## shader made so far, in that one frame: so this comes before any other shader.
static func _hidden_view(host: Node) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = "ShaderPreheat"
	vp.size = Vector2i(64, 64)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	Settings.apply_render_quality(env, vp)
	var taa: bool = vp.use_taa
	vp.use_taa = false
	var waiting: Array[StringName] = []
	for p: StringName in EFFECTS:
		if bool(env.get(p)):
			env.set(p, false)
			waiting.append(p)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	vp.add_child(sun)
	var cam := Camera3D.new()
	vp.add_child(cam)
	host.add_child(vp)
	cam.current = true
	_place(vp, StandardMaterial3D.new(), Vector3(0.0, 0.0, -3.0))
	await BuildBudget.pause("shader view")
	for p: StringName in waiting:
		env.set(p, true)
		await BuildBudget.pause("shader view")
	vp.use_taa = taa
	await BuildBudget.pause("shader view")
	await BuildBudget.pause("shader view")
	return vp


static func _place(vp: SubViewport, m: Material, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.material_override = m
	mi.position = at
	vp.add_child(mi)


## Starts one entry's shader on the workers: a Shader, or a material that has no renderer side yet
## (a material's own first update waits for its shader, on the main thread).
static func _start(item: Variant) -> Resource:
	if item is String:
		if not ResourceLoader.exists(item):
			return null
		var sh: Shader = load(item)
		sh.get_rid()
		return sh
	var kind: Dictionary = item
	var m: BaseMaterial3D = ORMMaterial3D.new() if bool(kind.get("orm", false)) else StandardMaterial3D.new()
	for p: String in kind:
		if p != "orm":
			m.set(p, kind[p])
	m.inspect_native_shader_code()  # makes the shader only; its viewer exists in the editor alone
	return m


static func _material_of(r: Resource) -> Material:
	var m: Material = r as Material
	if m == null:
		m = ShaderMaterial.new()
		(m as ShaderMaterial).shader = r
	_held.append(m)
	return m


## How many scene shaders the cache on disk holds (each has up to two files).
static func _cached() -> int:
	var n: int = DirAccess.get_files_at(CACHE).size()
	for d: String in DirAccess.get_directories_at(CACHE):
		n += DirAccess.get_files_at(CACHE.path_join(d)).size()
	return n


## Resolves once every worker thread has been free at the same moment, so nothing started before
## this call is still compiling.
static func _workers_free() -> void:
	var n: int = OS.get_processor_count()
	var lock := Mutex.new()
	var here: Array[int] = [0]
	await BuildBudget.join_group(BuildBudget.add_group_task(func(_i: int) -> void:
		lock.lock()
		here[0] += 1
		lock.unlock()
		var t0: int = Time.get_ticks_msec()
		while here[0] < n and Time.get_ticks_msec() - t0 < BATCH_MAX_MS:
			OS.delay_msec(1), n, "shader preheat", n))


## `--record-shaders`: the same for everything in the tree now (the speed test calls it after each
## step, for what only appears as Lumi gets near, or late in the game).
static func record_tree(root: Node) -> void:
	var mats: Array[Material] = []
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		for m: Material in ShaderWarmup._materials_of(n as GeometryInstance3D):
			if ShaderWarmup._spatial(m):
				mats.append(m)
	record(mats)


## `--record-shaders`: adds these materials' shaders to the list.
static func record(mats: Array[Material]) -> void:
	var list: Dictionary = {}
	if FileAccess.file_exists(LIST):
		list = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	var files: Dictionary = {}
	for f: String in list.get("shaders", []):
		files[f] = true
	var kinds: Dictionary = {}
	for k: Dictionary in list.get("materials", []):
		for n: String in k:
			if k[n] is float:
				k[n] = int(k[n])  # JSON has no ints
		kinds[JSON.stringify(k, "", true)] = k
	var inline: int = 0
	for m: Material in mats:
		if m is ShaderMaterial:
			var path: String = (m as ShaderMaterial).shader.resource_path
			if path.begins_with("res://") and not path.contains("::"):
				files[path] = true
			else:
				inline += 1
		elif m is BaseMaterial3D:
			var k: Dictionary = settings_of(m)
			kinds[JSON.stringify(k, "", true)] = k
	var keys: Array = kinds.keys()
	keys.sort()
	var paths: Array = files.keys()
	paths.sort()
	var f := FileAccess.open(LIST, FileAccess.WRITE)
	f.store_string(JSON.stringify({"shaders": paths, "materials": keys.map(func(k: String) -> Dictionary: return kinds[k])}, "\t") + "\n")
	print("[preheat] recorded %d shader files, %d material kinds (%d materials with a shader made in code left out)" % [paths.size(), keys.size(), inline])


## The switches and modes of a material that differ from a new one's.
static func settings_of(m: BaseMaterial3D) -> Dictionary:
	var out: Dictionary = {}
	var plain: Material = ClassDB.instantiate(m.get_class())
	if m is ORMMaterial3D:
		out["orm"] = true
	for p: Dictionary in m.get_property_list():
		var n: String = p["name"]
		if int(p["type"]) not in [TYPE_BOOL, TYPE_INT] or n in NOT_IN_SHADER or n.begins_with("metadata/") or not (int(p["usage"]) & PROPERTY_USAGE_STORAGE):
			continue
		if m.get(n) != plain.get(n):
			out[n] = m.get(n)
	return out
