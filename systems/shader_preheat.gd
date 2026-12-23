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
## The menu waits for a kind that is being made as soon as it needs one itself (Metal makes them in the
## order asked). Four at once stopped it for up to 16 s on a 2019 MacBook. The first TRY kinds, made
## behind the loading picture, tell whether one at a time is quick enough.
const TRY: int = 4
const MENU_WAIT_MS: int = 700
const EFFECTS: Array[StringName] = [&"ssao_enabled", &"ssil_enabled", &"ssr_enabled", &"volumetric_fog_enabled", &"glow_enabled"]
const OUT_OF_SIGHT := Vector3(3000.0, 0.0, 0.0)
const MAX_MS: int = 45000  # without any progress: then the game goes on loading, and what is missing stops it where it is used
const SETTLE_MS: int = 20000
const LATER_S: float = 8.0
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
static var _codes: Dictionary = {}  # the text of a shader made in code -> it
static var _begun: bool = false
static var _planet: String = ""
static var _planets_done: Array[String] = []
static var _ready: bool = false  # all the opening needs
static var _share: float = 0.0  # of that, done
static var _title: bool = false  # this start began on the title
static var _title_ready: bool = false
static var _menu: bool = false  # the title's menu is to be used meanwhile: one kind at a time
static var _tried: int = 0  # kinds made that way
static var _try_ms: int = 0
static var _slow: bool = false  # too slow for that here: the loading picture stays, and the world is made before the film
static var _go: bool = false  # the opening is next
static var _viewed: bool = false  # the hidden view stands
static var _hold: bool = false  # files are being read: see release()
static var _made: bool = false  # every shader of the opening, and what the film shows: BehindFilm has the rest
static var _behind: bool = false  # the pipelines wait for the film: make_world()


## A first launch: the title opens at once over a picture of itself, with its menu, and what its stage
## draws is made behind that (ui/main_menu.gd _open_on_picture). True too when the menu is built again meanwhile.
static func title_behind() -> bool:
	if DevHooks.has("no-preheat") or DevHooks.has("no-title-picture") or DisplayServer.get_name() == "headless":
		return false
	return not _title_ready if _begun else _is_first()


## The hidden view comes first, behind the loading screen: it stops the picture for a moment. Then a few kinds
## to see how fast this computer is. True: the menu may show now. False: it would keep stopping, so all of the
## title's kinds were made behind the loading picture.
static func begin_title() -> bool:
	if _begun:
		return not _slow
	_title = true
	_menu = true
	_work()
	await _wait(func() -> bool: return _tried >= TRY or _title_ready)
	if _tried < TRY:
		_slow = true
	if _slow:
		await _wait(func() -> bool: return _title_ready)
	return not _slow


static func title_made() -> void:
	while not _title_ready:
		await _tree().process_frame


## Without that picture: before the title screen builds, what the title itself draws. The loading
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
## film: the opening film comes first. Then a first launch waits only for the shaders and for what the film
## shows; the world's pipelines are made while it plays (systems/behind_film.gd). Not on a slow computer
## (begin_title): a 2019 MacBook stopped the film some 30 times for over a second.
static func run(p_planet: String = "", film: bool = false) -> void:
	BehindFilm.choose(false)
	if DevHooks.has("no-preheat") or DisplayServer.get_name() == "headless" or not BuildBudget.active():
		return
	_planet = p_planet
	if _ready:
		await _next_planet()
		return
	_go = true
	BehindFilm.choose(film and not _slow and (first_time or not _begun and _is_first()))
	_behind = BehindFilm.on
	# Metal keeps its own cache of finished pipelines. With Vulkan's cache gone, not waiting here moved
	# the compiles into play: 20 frames over 100 ms in the first quarter minute instead of 11.
	var beside: bool = not _begun and not _is_first() and RenderingServer.get_current_rendering_driver_name() == "metal"
	_hold = beside
	if not _begun:
		_work()
	# Beside the build only the view is made first: switching its effects on touches every shader there
	# is, and no loader thread may be making one then. finish() waits for the rest.
	await _wait(func() -> bool: return _made if _behind else (_viewed if beside else _ready))


## The build's files are in: no loader thread makes shaders now, so the ones here may start.
static func release() -> void:
	_hold = false


## The film plays: what is left for the opening, now. Resolves when it is made.
static func make_world() -> void:
	_behind = false
	while not _ready:
		await _tree().process_frame


## At the end of the build: what run() left going beside it.
static func finish() -> void:
	release()
	if _go and not _ready and not _behind and BuildBudget.active():
		await _wait(func() -> bool: return _ready)


static func _wait(done: Callable) -> void:
	var t0: int = Time.get_ticks_msec()
	var moved: int = t0
	var share: float = _share
	if first_time:
		BuildBudget.current.reserve(COLD_SHARE)
	while not done.call() and BuildBudget.active() and Time.get_ticks_msec() - moved < MAX_MS:
		if _share != share:
			share = _share
			moved = Time.get_ticks_msec()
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
		await _compile(vp, _listed("title_"), _layouts(), 0.0, 0.4)
		for item: Variant in _listed("title_"):
			known[JSON.stringify(item, "", true)] = true
	_menu = false
	var base: float = 0.4 if _go and _title else 0.0  # the bar already showed this much
	_share = base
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
	if _behind:
		var film: Array = _listed("film_") + ([] if _title else _listed("title_"))
		var shapes: Dictionary = _layouts("film_layouts")
		if _title:  # their shaders are there; the film draws them on other kinds of meshes
			film += _listed("title_").filter(func(item: Variant) -> bool: return shapes.has(_key(item)))
		await _compile(vp, film, film_layouts(), base, lerpf(base, 1.0, 0.7))
		await _make(first + last, {}, lerpf(base, 1.0, 0.7), 1.0)
		_share = 1.0
		_made = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		while _behind:
			await _tree().process_frame
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var split: float = lerpf(base, 1.0, float(first.size()) / maxi(1, first.size() + last.size()))
	await _compile(vp, first, _layouts(), base, split)
	await _compile(vp, last, _layouts(), split, 1.0)
	_ready = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED  # a mesh put in it still compiles; nothing of it is drawn in play
	await _tree().create_timer(LATER_S, true, false, true).timeout
	for item: Variant in _listed("later_"):
		while BuildBudget.active() or Intro.playing:  # a load comes first, and so does the film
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
## pipelines, BATCH at a time.
static func _compile(vp: SubViewport, items: Array, layouts: Dictionary = _layouts(), from: float = 0.0, to: float = 1.0) -> void:
	var t0: int = Time.get_ticks_msec()
	var mid: float = lerpf(from, to, 0.2)
	var forms: Dictionary = await _make(items, layouts, from, mid)
	var made: Array = forms.keys()
	var t1: int = Time.get_ticks_msec()
	var i: int = 0
	while i < made.size():
		var single: bool = _menu and not _slow and not _go
		var many: int = 1 if single else BATCH
		var t2: int = Time.get_ticks_msec()
		for r: Resource in made.slice(i, i + many):
			var m: Material = _material_of(r)
			_place(vp, m, OUT_OF_SIGHT)
			for layout: String in forms[r]:
				_place(vp, m, OUT_OF_SIGHT, box_of(layout.hex_to_int()))
		await _tree().process_frame
		if single:
			await _settled()
			_try_ms += Time.get_ticks_msec() - t2
			_tried += 1
			if _tried == TRY:
				_slow = _try_ms > TRY * MENU_WAIT_MS or DevHooks.has("slow-start")
				if DevHooks.has("load-report"):
					print("[preheat] a kind takes %d ms: the menu %s" % [_try_ms / TRY, "waits" if _slow else "shows now"])
		else:
			await _next_turn()
		i += many
		_share = lerpf(mid, to, minf(1.0, float(i) / made.size()))
	await _settled()
	if DevHooks.has("load-report") and items.size() > 1:
		print("[preheat] %d shaders in %d ms, their pipelines in %d ms" % [made.size(), t1 - t0, Time.get_ticks_msec() - t1])


## The shaders alone: what was made -> its vertex layouts.
static func _make(items: Array, layouts: Dictionary = {}, from: float = 0.0, to: float = 0.0) -> Dictionary:
	var forms: Dictionary = {}
	for i: int in range(0, items.size(), BATCH):
		for item: Variant in items.slice(i, i + BATCH):
			var r: Resource = _start(item)
			if r:
				forms[r] = layouts.get(_key(item), [])
				_held.append(r)
		await _next_turn()
		_share = lerpf(from, to, minf(1.0, float(i + BATCH) / items.size()))
	await _settled()
	return forms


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
	if part in ["", "later_"]:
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


## A tiny view of the world of `vp` that shows nothing: the engine asks for all the pipelines of that world, and
## they are made while the real picture goes on.
static func ask_world(vp: Viewport) -> void:
	var ask := SubViewport.new()
	ask.size = Vector2i(64, 64)
	ask.world_3d = vp.find_world_3d()
	var cam := Camera3D.new()
	cam.cull_mask = 0
	ask.add_child(cam)
	_tree().root.add_child(ask)
	ask.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i: int in 2:  # a frame to ask, one to hand the work out
		await _tree().process_frame
	await _settled()
	ask.queue_free()


## A flight to another planet, long after the start: only its own part is left to compile.
static func _next_planet() -> void:
	if _planet in _planets_done:
		return
	_planets_done.append(_planet)
	var items: Array = _of_planet(_planet)
	if items.is_empty():
		return
	var vp: SubViewport = await _hidden_view(_tree().root)
	await _compile(vp, items)
	vp.queue_free()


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


## Those of what the film shows: the general ones and its own.
static func film_layouts() -> Dictionary:
	var out: Dictionary = _layouts().duplicate(true)
	var own: Dictionary = _layouts("film_layouts")
	for key: String in own:
		(out.get_or_add(key, []) as Array).append_array(own[key])
	return out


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
	for i: int in Mesh.ARRAY_MAX:
		if not format & (1 << i):
			a[i] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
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
		var made: Shader = _codes.get(kind["code"])
		if made == null:
			made = Shader.new()
			made.code = kind["code"]
			made.get_rid()  # starts it
			_codes[kind["code"]] = made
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
		if key.begins_with("title_") or key.begins_with("film_") or key.ends_with("layouts") or key == "last":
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
