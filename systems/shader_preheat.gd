class_name ShaderPreheat
extends RefCounted
## Compiles the game's 3D shaders behind the loading screen, before the scene uses them.
## Godot compiles shaders and their pipelines on worker threads, but the main thread stops in the
## first frame that needs one that is not ready. On a first launch (empty shader cache) that added up
## to a loading screen frozen for most of a minute. Here a few materials at a time are put on meshes
## out of sight in a tiny hidden view, which starts their compiles without waiting on them, and
## frames keep drawing until the workers are done. data/shader_preheat.json lists the shader files,
## the shaders made in code and the material settings (Godot writes one shader per combination).
## `--record-shaders` adds what the loaded scene uses to that list; run it after new materials land.

const LIST: String = "res://data/shader_preheat.json"
const CACHE: String = "user://shader_cache"
## The same folders out of a first launch of this build, packed with it (tools/pack_shader_cache.sh):
## it saves the first half of the work. Without it, or on a graphics chip it does not fit, Godot
## compiles as usual.
const PACKED: String = "res://shader_cache"
const BATCH: int = 4
const EFFECTS: Array[StringName] = [&"ssao_enabled", &"ssil_enabled", &"ssr_enabled", &"volumetric_fog_enabled", &"glow_enabled"]
const OUT_OF_SIGHT := Vector3(3000.0, 0.0, 0.0)
const MAX_MS: int = 45000  # then the game goes on loading, and what is missing stops it where it is used
const SETTLE_MS: int = 20000
const LATER_S: float = 8.0
const FILM_MS: int = 20000  # the longest the film at 100% is held back for its shaders
const COLD_SHARE: float = 0.6  # of the build's progress bar on a first launch
## Settings that never change the shader Godot writes for a material.
const NOT_IN_SHADER: Array[String] = ["render_priority", "resource_local_to_scene", "stencil_reference",
	"particles_anim_h_frames", "particles_anim_v_frames", "particles_anim_loop"]

## True while the shaders compile for the first time (minutes on a slow machine): the loading
## screen may say so.
static var first_time: bool = false
## True while a planet is made ready that this computer has not drawn before. An old Intel Mac stands
## still for up to 13 s at a time then, so the loading screen's own line of text says that it takes longer.
static var first_visit: bool = false
## Kept for good: a shader and its pipelines go with their last user, and some of these are first
## used long after the start (an animal, a robot).
static var _held: Array[Resource] = []
static var _begun: bool = false
static var _planet: String = ""
static var _planets_done: Array[String] = []
static var _ready: bool = false  # all the opening needs
static var _share: float = 0.0  # of that, done
static var _title: bool = false  # this start began on the title
static var _title_ready: bool = false
static var _go: bool = false  # the opening is next
static var _viewed: bool = false  # the hidden view stands
static var _hold: bool = false  # files are being read: see release()


## Before the title screen builds, on a first launch: what the title itself draws. The loading
## picture keeps moving meanwhile; the title's first frame would stand still for it (15-20 s).
static func title() -> void:
	if DevHooks.has("no-preheat") or DisplayServer.get_name() == "headless" or not BuildBudget.active() or _begun or not _is_first():
		return
	_title = true
	_work()
	await _wait(func() -> bool: return _title_ready)


## Behind the loading screen, before the build: waits until everything the opening needs is ready,
## MAX_MS at most. Not beside the build: its own worker tasks then wait in the same queue, and the
## main thread with them (frames of 3-4 s).
## p_planet: the planet that is built; what only it draws (its preload.json) is compiled with the rest.
static func run(p_planet: String = "") -> void:
	first_visit = false
	if DevHooks.has("no-preheat") or DisplayServer.get_name() == "headless" or not BuildBudget.active():
		return
	_planet = p_planet
	first_visit = p_planet != "" and not FileAccess.file_exists(_visited(p_planet))
	if _ready:
		if _planet not in _planets_done:
			_share = 0.0
			await _counted(_next_planet)
		return
	_go = true
	# Metal keeps its own cache of finished pipelines. With Vulkan's cache gone, not waiting here moved
	# the compiles into play: 20 frames over 100 ms in the first quarter minute instead of 11.
	var beside: bool = not _begun and not _is_first() and RenderingServer.get_current_rendering_driver_name() == "metal"
	_hold = beside
	if not _begun:
		_work()
	# Beside the build only the view is made first: switching its effects on touches every shader there
	# is, and no loader thread may be making one then. finish() waits for the rest.
	await _wait(func() -> bool: return _viewed if beside else _ready)


## The build's files are in: no loader thread makes shaders now, so the ones here may start.
static func release() -> void:
	_hold = false


## At the end of the build: what run() left going beside it.
static func finish() -> void:
	release()
	if _go and not _ready and BuildBudget.active():
		await _wait(func() -> bool: return _ready)
	if first_visit and BuildBudget.active():  # not when the player quit meanwhile
		var note := FileAccess.open(_visited(_planet), FileAccess.WRITE)
		if note:
			note.close()
	first_visit = false


## The note that this computer has drawn a planet. It lies with the shaders, so that it goes with them.
static func _visited(id: String) -> String:
	return "%s/visited_%s_%s" % [CACHE, id, RenderingServer.get_current_rendering_method()]


## Waits for `work` as part of the build, MAX_MS at most. Its frames count as the build's: without them
## the loading screen took the build for dead after a second and left, and the screen stayed black.
static func _counted(work: Callable) -> void:
	var over: Array[bool] = [false]
	(func() -> void:
		await work.call()
		over[0] = true).call()
	await _wait(func() -> bool: return over[0])


static func _wait(done: Callable) -> void:
	var t0: int = Time.get_ticks_msec()
	if first_time:
		BuildBudget.current.reserve(COLD_SHARE)
	while not done.call() and BuildBudget.active() and Time.get_ticks_msec() - t0 < MAX_MS:
		await BuildBudget.pause("shaders")
		if BuildBudget.active():  # quit or gave up meanwhile
			BuildBudget.current.reserved(_share)
	if DevHooks.has("load-report"):
		print("[preheat] waited %d ms, all ready: %s, first time: %s" % [Time.get_ticks_msec() - t0, done.call(), first_time])


## The title's, then the opening's, then what only appears later in the game.
static func _work() -> void:
	_begun = true
	first_time = _is_first()
	if first_time:
		await _unpack()
	var vp: SubViewport = await _hidden_view(_tree().root)
	_viewed = true
	var known: Dictionary = {}  # done with the title
	if _title:
		await _compile(vp, _listed("title_"))
		for item: Variant in _listed("title_"):
			known[JSON.stringify(item, "", true)] = true
		_share = 0.0
	_title_ready = true
	# Not while the title shows: one shader at a time still cost it frames of 110-170 ms, and more at
	# once a frame of 19 s (Metal compiles in the order asked, so the title's own next one waits).
	if not _go:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	while not _go:
		await _tree().process_frame
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_planets_done.append(_planet)
	var first: Array = (_listed("") + _of_planet(_planet)).filter(func(item: Variant) -> bool: return not known.has(JSON.stringify(item, "", true)))
	while _hold and BuildBudget.active():
		await _tree().process_frame
	# The wait may end before the work does (MAX_MS), so what the first picture shows comes first, shader and
	# pipelines both, and then what is hidden or still away at the start ("last" in the list).
	var last: Array = _last_of(first)
	first = first.filter(func(item: Variant) -> bool: return item not in last)
	var split: float = float(first.size()) / maxi(1, first.size() + last.size())
	await _compile(vp, first, _layouts(), 0.0, split)
	await _compile(vp, last, _layouts(), split, 1.0)
	_ready = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED  # a mesh put in it still compiles; nothing of it is drawn in play
	await _tree().create_timer(LATER_S, true, false, true).timeout
	await _later_of(_planet, vp)
	for item: Variant in _listed("later_"):
		while BuildBudget.active():  # a load comes first
			await _tree().process_frame
		await _compile(vp, [item])
	var late: Dictionary = _layouts("later_layouts")
	for key: String in late:
		while BuildBudget.active():
			await _tree().process_frame
		await _compile(vp, [key if key.begins_with("res://") else JSON.parse_string(key)], late)
	await RobotsAhead.draw(vp)
	vp.queue_free()
	first_time = false


## First the shaders (the main thread waits on one as soon as something is made with it), then their
## pipelines, BATCH at a time. `gentle`: a single mesh at a time. It takes longer, but on a flight the travel
## picture is in view: four shaders with all their meshes at once held it for 1.1 to 1.5 s, four times over
## (second MacBook, Rime to Anvil, 25 Dec 2026).
static func _compile(vp: SubViewport, items: Array, layouts: Dictionary = _layouts(), from: float = 0.0, to: float = 1.0, gentle: bool = false) -> void:
	var t0: int = Time.get_ticks_msec()
	var made: Array[Resource] = []
	var forms: Dictionary = {}  # what was made -> its vertex layouts
	for i: int in range(0, items.size(), BATCH):
		for item: Variant in items.slice(i, i + BATCH):
			var r: Resource = _start(item)
			if r:
				made.append(r)
				forms[r] = layouts.get(_key(item), [])
		await _next_turn()
		_share = lerpf(from, to, minf(0.2, 0.2 * (i + BATCH) / items.size()))
	await _settled()
	var t1: int = Time.get_ticks_msec()
	for i: int in range(0, made.size(), BATCH):
		for r: Resource in made.slice(i, i + BATCH):
			var m: Material = _material_of(r)
			var begun: int = Time.get_ticks_msec()
			_place(vp, m, OUT_OF_SIGHT)
			for layout: String in forms[r]:
				if gentle:
					await _tree().process_frame
					await _next_turn()
				_place(vp, m, OUT_OF_SIGHT, box_of(layout.hex_to_int()))
			if gentle:
				await _tree().process_frame
				await _next_turn()
				if DevHooks.has("load-report") and Time.get_ticks_msec() - begun > 300:
					print("[preheat] %d ms: %s" % [Time.get_ticks_msec() - begun, _name_of(r)])
		await _tree().process_frame
		await _next_turn()
		_share = lerpf(from, to, minf(1.0, 0.2 + 0.8 * (i + BATCH) / made.size()))
	await _settled()
	if DevHooks.has("load-report") and items.size() > 1:
		print("[preheat] %d shaders in %d ms, their pipelines in %d ms" % [made.size(), t1 - t0, Time.get_ticks_msec() - t1])


static func _name_of(r: Resource) -> String:
	if r.resource_path != "":
		return r.resource_path
	return (r as Shader).code.left(80).replace("\n", " ") if r is Shader else str(settings_of(r as BaseMaterial3D))


## The lake shader of a preset (planet/sites/sphere_water.gd).
static func lake(preset: int) -> String:
	return "res://planet/sites/mirror_water.gdshader" if preset >= Settings.Quality.HIGH else "res://planet/sites/sphere_water.gdshader"


## The entries of data/shader_preheat.json for the title ("title_"), the opening ("") or for later
## in the game ("later_").
static func _listed(part: String) -> Array:
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	var out: Array = (list.get(part + "codes", []) as Array) + (list.get(part + "shaders", []) as Array) + (list.get(part + "materials", []) as Array)
	# Lakes have a shader for each half of the presets. The opening gets the one in use; the other waits
	# with what comes later, for a preset changed in play.
	if part != "title_":
		var idle: String = lake(Settings.Quality.LOW if Settings.quality >= Settings.Quality.HIGH else Settings.Quality.HIGH)
		if part == "later_":
			out.append(idle)
		else:
			out.erase(idle)
	return out


## Those of `items` that the start of the game makes but doesn't show.
static func _last_of(items: Array) -> Array:
	var last: Array = (JSON.parse_string(FileAccess.get_file_as_string(LIST)) as Dictionary).get("last", [])
	return items.filter(func(item: Variant) -> bool: return _key(item) in last)


## What only planet `id` draws: "shaders" and "materials" of data/planets/<id>/preload.json, without
## what the shared list has.
static func _of_planet(id: String) -> Array:
	var own: Dictionary = PlanetFiles.read(id, "preload.json")
	var shared: Dictionary = {}
	for item: Variant in _listed(""):
		shared[JSON.stringify(item, "", true)] = true
	return ((own.get("shaders", []) as Array) + (own.get("materials", []) as Array)).filter(
		func(item: Variant) -> bool: return not shared.has(JSON.stringify(item, "", true)))


## A flight to another planet, long after the start: only its own part is left to compile.
static func _next_planet() -> void:
	if _planet in _planets_done:
		return
	_planets_done.append(_planet)
	var id: String = _planet
	var items: Array = _of_planet(id)
	if items.is_empty() and not PlanetFiles.read(id, "preload.json").has("later_shaders"):
		return
	var vp: SubViewport = await _hidden_view(_tree().root)
	await _compile(vp, items, _layouts(), 0.0, 1.0, true)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await _tree().create_timer(LATER_S, true, false, true).timeout
	await _later_of(id, vp)
	vp.queue_free()


## What planet `id` first shows some way into its play (animals, weather): "later_shaders" and
## "later_layouts" of its preload.json, made while the game is in view, one at a time. The sea turtles'
## stopped a boat race for 5.7 s (third MacBook, 25 Dec 2026).
static func _later_of(id: String, vp: SubViewport) -> void:
	var own: Dictionary = PlanetFiles.read(id, "preload.json")
	for item: Variant in own.get("later_shaders", []):
		while BuildBudget.active():  # a load comes first
			await _tree().process_frame
		await _compile(vp, [item], own.get("later_layouts", {}))


## The film at 100% of planet `id`: its shaders ("film_shaders" of its preload.json; Verdance's are in
## "later_shaders") are made while the game is in view. Made by the film itself they held its black for
## half a minute. One at a time, as everything made in play. Waits until they are ready, FILM_MS at most;
## can be called again, to wait for what an earlier call began.
static func film(id: String) -> void:
	if not film_pending(id):
		return
	if not film_begun(id):
		_make_film(id)
	var from: int = Time.get_ticks_msec()
	while not _films[id] and Time.get_ticks_msec() - from < FILM_MS:
		await _tree().process_frame


static func _make_film(id: String) -> void:
	_films[id] = false
	var t0: int = Time.get_ticks_msec()
	var vp: SubViewport = await _hidden_view(_tree().root)
	for item: Variant in _of_film(id):
		while BuildBudget.active():  # a load comes first
			await _tree().process_frame
		FinishAhead.at = str(item)
		await _compile(vp, [item])
	vp.queue_free()
	print("[preheat] the film of %s: shaders ready in %d ms" % [id, Time.get_ticks_msec() - t0])
	await FinishAhead.run(id)
	_films[id] = true


static var _films: Dictionary = {}  # planet -> all made


static func film_begun(id: String) -> bool:
	return _films.has(id)


static func film_pending(id: String) -> bool:
	return not bool(_films.get(id, false)) and not DevHooks.has("no-preheat") and DisplayServer.get_name() != "headless" and not _of_film(id).is_empty()


static func _of_film(id: String) -> Array:
	return PlanetFiles.read(id, "preload.json").get("film_shaders", [])


static func _is_first() -> bool:
	return _cached() < _listed("").size() + _listed("later_").size()


## The scene shaders' folder in the cache: the Mobile renderer has its own shaders.
static func _folder() -> String:
	return "SceneForwardMobileShaderRD" if RenderingServer.get_current_rendering_method() == "mobile" else "SceneForwardClusteredShaderRD"


static func _tree() -> SceneTree:
	return Engine.get_main_loop()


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
	env.set_meta("no_sdfgi", true)  # as on the planets (SkyDirector)
	Settings.apply_render_quality(env, vp)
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
	_place(vp, StandardMaterial3D.new(), OUT_OF_SIGHT)  # drawn, it would stop the frame for its pipelines
	await _tree().process_frame
	for p: StringName in waiting:
		env.set(p, true)
		await _tree().process_frame
	if QualityUpscale.wanted(Settings.quality, QualityUpscale.supported()):
		QualityUpscale.put(vp)
		await _tree().process_frame
	await _tree().process_frame
	return vp


## A pipeline is made for a shader and for the kind of vertices it is given (skin weights, colours, packed
## models): one that a box alone does not get ready froze the first frame an animal or a wreck was seen.
## "layouts" in the list: shader file or material settings -> the mesh formats the game draws it with,
## in hex, as `--hitch` prints them behind "first seen" without the leading 8. "later_layouts" is the same for
## what only a find or a cosmetic draws (tools/scene_freezes/find_audit.gd fills it): made in play, so the
## loading screen doesn't wait for it, also where the shader itself is made behind it.
static func _layouts(part: String = "layouts") -> Dictionary:
	return (JSON.parse_string(FileAccess.get_file_as_string(LIST)) as Dictionary).get(part, {})


static func _key(item: Variant) -> String:
	if item is String:
		return item
	var kind: Dictionary = (item as Dictionary).duplicate()
	for n: String in kind:
		if kind[n] is float:
			kind[n] = int(kind[n])  # JSON has no ints
	return JSON.stringify(kind, "", true)


## A box with exactly these vertex arrays (Mesh.ArrayFormat).
static func box_of(format: int) -> ArrayMesh:
	var a: Array = BoxMesh.new().get_mesh_arrays()
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var colors := PackedColorArray()
	colors.resize(n)
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_TEX_UV2] = a[Mesh.ARRAY_TEX_UV]
	var bones := PackedInt32Array()
	bones.resize(n * 4)
	a[Mesh.ARRAY_BONES] = bones
	var weights := PackedFloat32Array()
	weights.resize(n * 4)
	a[Mesh.ARRAY_WEIGHTS] = weights
	a[Mesh.ARRAY_CUSTOM0] = weights  # four floats to a corner: the only kind drawn (systems/museum_hall.gd)
	a[Mesh.ARRAY_CUSTOM1] = weights  # the animals' second joint (fauna/fauna_mesh.gd)
	for i: int in Mesh.ARRAY_MAX:
		if not format & (1 << i):
			a[i] = null
	var custom: int = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if a[Mesh.ARRAY_CUSTOM0] != null else 0
	if a[Mesh.ARRAY_CUSTOM1] != null:
		custom |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, custom | format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return mesh


static func _place(vp: SubViewport, m: Material, at: Vector3, mesh: Mesh = null) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh if mesh else BoxMesh.new()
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
	if kind.has("code"):
		var made := Shader.new()
		made.code = kind["code"]
		made.get_rid()  # starts it
		return made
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


## Keeps the shader of `m`, and with it every pipeline made for it, without its textures.
static func hold(m: Material) -> void:
	var key: String = ""
	if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
		key = str((m as ShaderMaterial).shader.get_rid().get_id())
		if not _kept.has(key):
			_held.append((m as ShaderMaterial).shader)
	elif m is BaseMaterial3D:
		var kind: Dictionary = settings_of(m)
		key = JSON.stringify(kind, "", true)
		if not _kept.has(key):
			_held.append(_start(kind))
	_kept[key] = true


static var _kept: Dictionary = {}  # what hold() has: a shader's id or a material's settings


static func _unpack() -> void:
	var from: String = PACKED.path_join(_folder())
	var cache: String = CACHE.path_join(_folder())
	if DirAccess.open(from) == null:  # a source copy has none; open() says so without an error
		return
	for d: String in DirAccess.get_directories_at(from):
		DirAccess.make_dir_recursive_absolute(cache.path_join(d))
		for f: String in DirAccess.get_files_at(from.path_join(d)):
			var to: String = cache.path_join(d).path_join(f)
			if not FileAccess.file_exists(to):
				DirAccess.copy_absolute(from.path_join(d).path_join(f), to)
			await BuildBudget.check("shader cache")


## How many scene shaders the cache on disk holds (each has up to two files).
static func _cached() -> int:
	var cache: String = CACHE.path_join(_folder())
	if not DirAccess.dir_exists_absolute(cache):
		return 0
	var n: int = DirAccess.get_files_at(cache).size()
	for d: String in DirAccess.get_directories_at(cache):
		n += DirAccess.get_files_at(cache.path_join(d)).size()
	return n


## Resolves when the workers have taken up everything queued before: time to queue a little more, so
## they never run dry.
static func _next_turn() -> void:
	var id: int = BuildBudget.add_task(func() -> void: pass, "shader preheat")
	var t0: int = Time.get_ticks_msec()
	while BuildBudget._tasks.has(id) and not WorkerThreadPool.is_task_completed(id) and Time.get_ticks_msec() - t0 < SETTLE_MS:
		await _tree().process_frame


## Resolves when nothing queued before this call is still compiling, after SETTLE_MS at most: the
## pool starts its tasks in order, so a worker that has run one of these short ones is done with what
## it had before. No worker waits for another, so one that something else keeps busy only costs time.
static func _settled() -> void:
	var n: int = OS.get_processor_count()
	var lock := Mutex.new()
	var seen: Dictionary = {}
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < SETTLE_MS:
		var id: int = BuildBudget.add_group_task(func(_i: int) -> void:
			OS.delay_msec(2)  # asleep, so the other free workers take the rest
			lock.lock()
			seen[OS.get_thread_caller_id()] = true
			lock.unlock(), n, "shader preheat", n)
		while BuildBudget._groups.has(id) and not WorkerThreadPool.is_group_task_completed(id):
			if Time.get_ticks_msec() - t0 >= SETTLE_MS:
				return  # BuildBudget tidies the task away later
			await _tree().process_frame
		await BuildBudget.join_group(id)
		if seen.size() >= n:
			return


## `--record-shaders`: the same for everything in the tree now (the speed test calls it after each
## step, for what only appears as Lumi gets near, or late in the game).
static func record_tree(root: Node, later: bool = true) -> void:
	var mats: Array[Material] = []
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		for m: Material in ShaderWarmup._materials_of(n as GeometryInstance3D):
			if ShaderWarmup._spatial(m):
				mats.append(m)
	record(mats, later)


## The materials inside the model files the build loads: each starts its shader as it loads, also
## where the game then puts its own material on the mesh.
static func model_materials() -> Array[Material]:
	var out: Array[Material] = []
	var ids: Dictionary = {}
	for e: Variant in OrbitPreload.listed() + Array(OrbitPreload.model_ids()):
		ids[str(e).trim_prefix("lite:").trim_prefix("part:").get_slice("@", 0).get_slice("::", 0)] = true
	for id: String in ids:
		if not AssetLib.has_model(id):
			continue
		var n: Node = (load(AssetLib.MODEL_DIR % [id, id]) as PackedScene).instantiate()
		for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
			for i: int in (mi as MeshInstance3D).mesh.get_surface_count():
				for m: Material in [(mi as MeshInstance3D).mesh.surface_get_material(i), (mi as MeshInstance3D).get_surface_override_material(i)]:
					if m:
						out.append(m)
		n.free()
	return out


## `--record-shaders`: adds these materials' shaders to the list, or to the part of it that waits
## until the game has started.
static func record(mats: Array[Material], later: bool = false) -> void:
	var list: Dictionary = {}
	if FileAccess.file_exists(LIST):
		list = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	var files: Dictionary = {}  # path -> later
	var kinds: Dictionary = {}  # text -> [settings, later]
	for late: bool in [true, false]:
		var pre: String = "later_" if late else ""
		for f: String in list.get(pre + "shaders", []):
			files[f] = late
		for k: Dictionary in list.get(pre + "materials", []):
			for n: String in k:
				if k[n] is float:
					k[n] = int(k[n])  # JSON has no ints
			kinds[JSON.stringify(k, "", true)] = [k, late]
	var codes: Dictionary = {}  # shaders made in code: text -> true
	for c: Dictionary in list.get("codes", []):
		codes[c["code"]] = true
	for m: Material in mats:
		if m is ShaderMaterial:
			var path: String = (m as ShaderMaterial).shader.resource_path
			if path.begins_with("res://") and not path.contains("::"):
				files[path] = later and bool(files.get(path, true))
			elif not later:
				codes[(m as ShaderMaterial).shader.code] = true
		elif m is BaseMaterial3D:
			var k: Dictionary = settings_of(m)
			var text: String = JSON.stringify(k, "", true)
			kinds[text] = [k, later and bool((kinds.get(text, [k, true]) as Array)[1])]
	var texts: Array = codes.keys()
	texts.sort()
	var out: Dictionary = {"codes": texts.map(func(t: String) -> Dictionary: return {"code": t}), "shaders": [], "materials": [], "later_shaders": [], "later_materials": []}
	var paths: Array = files.keys()
	paths.sort()
	for path: String in paths:
		(out["later_shaders" if files[path] else "shaders"] as Array).append(path)
	var keys: Array = kinds.keys()
	keys.sort()
	for text: String in keys:
		(out["later_materials" if kinds[text][1] else "materials"] as Array).append(kinds[text][0])
	for key: String in list:
		if key.begins_with("title_") or key.ends_with("layouts") or key == "last":
			out[key] = list[key]
	var f := FileAccess.open(LIST, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t") + "\n")
	print("[preheat] recorded %d shader files, %d material kinds, %d shaders made in code" % [paths.size(), keys.size(), texts.size()])


## `--record-shaders` on the title screen: its own part of the list, made new each time.
static func record_title(mats: Array[Material]) -> void:
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	var codes: Dictionary = {}
	var files: Dictionary = {}
	var kinds: Dictionary = {}
	for m: Material in mats:
		var sm := m as ShaderMaterial
		if sm and sm.shader.resource_path.begins_with("res://") and not sm.shader.resource_path.contains("::"):
			files[sm.shader.resource_path] = true
		elif sm:
			codes[sm.shader.code] = true
		elif m is BaseMaterial3D:
			kinds[JSON.stringify(settings_of(m), "", true)] = settings_of(m)
	for d: Dictionary in [codes, files, kinds]:
		d.sort()
	list["title_codes"] = codes.keys().map(func(t: String) -> Dictionary: return {"code": t})
	list["title_shaders"] = files.keys()
	list["title_materials"] = kinds.values()
	var f := FileAccess.open(LIST, FileAccess.WRITE)
	f.store_string(JSON.stringify(list, "\t") + "\n")
	print("[preheat] recorded for the title: %d codes, %d shader files, %d material kinds" % [codes.size(), files.size(), kinds.size()])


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
