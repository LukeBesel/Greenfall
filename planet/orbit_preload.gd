class_name OrbitPreload
extends RefCounted
## [orbE] Load time on the globe (docs/PERFORMANCE.md): the near ring's junk needs every junk and
## landmark model, and AssetLib loaded them one by one on the main thread inside the streamer's
## first settle (7 s on Anvil). start() asks the resource loader for all of them on its threads
## at the top of the build; by the time the planet, grid and field are made they are in memory,
## and AssetLib's load() is a cache hit. finish() collects them (and keeps them referenced).

static var _held: Array[Resource] = []
static var _paths: PackedStringArray = []
static var _serial: PackedStringArray = []


## On software Vulkan the loading screen can stall for good when many
## scene imports compete with renderer readbacks. Keep the mesh worker,
## but feed it from files opened one at a time on the main thread.
static func _serial_imports(driver: String, adapter_type: int, adapter: String) -> bool:
	if driver != "vulkan":
		return false
	var name := adapter.to_lower()
	return adapter_type == RenderingDevice.DEVICE_TYPE_CPU or "llvmpipe" in name or "lavapipe" in name or "swiftshader" in name


static func one_at_a_time() -> bool:
	if DevHooks.has("many-files"):  # dev: load as on a graphics card, to time it here
		return false
	return _serial_imports(
		RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_type(),
		RenderingServer.get_video_adapter_name()
	)


static func _queue(path: String, serial: bool) -> void:
	if ResourceLoader.has_cached(path) or not ResourceLoader.exists(path):
		return
	if serial:
		if not _serial.has(path):
			_serial.append(path)
	elif FileLine.ask(path):
		_paths.append(path)


static func _open_serial() -> void:
	for path: String in _serial:
		var r: Resource = load(path)
		if r:
			_held.append(r)
		await BuildBudget.check("preload file")
	_serial.clear()


static func _junk_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for tid: Variant in Economy.junk_types:
		for m: Variant in (Economy.junk_types[tid] as Dictionary).get("models", []):
			var id: String = str((m as Dictionary).get("id", "")) if m is Dictionary else str(m)
			if id != "" and not ids.has(id):
				ids.append(id)
	return ids


static func model_ids() -> PackedStringArray:
	var ids := _junk_ids()
	for d: Variant in Economy.landmarks_for(""):
		var id2: String = str((d as Dictionary).get("id", "")) if d is Dictionary else ""
		if id2 != "" and not ids.has(id2):
			ids.append(id2)
	return ids


## The title has already built the litter meshes. Their PackedScenes may
## be gone, but a mesh or its LOD needs nothing else from the file. A
## named part, garden variant or city kit still needs the original scene.
static func _cached_junk(entries: Array) -> Dictionary:
	var cached: Dictionary = {}
	for id: String in _junk_ids():
		if AssetLib._meshes.get(id) is Mesh:
			cached[id] = true
	for entry: Variant in entries:
		var spec := str(entry)
		if spec.begins_with("part:"):
			cached.erase(spec.substr(5).get_slice("::", 0))
	return cached


## [v5load] Models the rest of the build loads one by one on the main thread (street props, the
## yard, wildlife, outposts ...), recorded with `--orbit --fresh --record-preload`. A missing or
## stale entry only means that model loads where it is used, as before.
const LIST: String = "res://data/orbit_preload.json"


## The planet that is built (SliceOrbit sets it): its own data/planets/<id>/preload.json counts too.
static var planet: String = ""


static func listed() -> Array:
	var out: Array = _shared()
	for id: Variant in PlanetFiles.read(planet, "preload.json").get("models", []):
		if id not in out:
			out.append(id)
	return out


static func _shared() -> Array:
	return Economy.read_json(LIST).get("models", []) if FileAccess.file_exists(LIST) else []


## `--record-preload`: what this build loaded one by one. On another planet it goes to the console, for
## that planet's preload.json: the shared list is every planet's.
static func record(traced: Array[String]) -> void:
	var have: Array = _shared()
	if planet not in ["", "verdance"]:
		print("[orbit-load] for data/planets/%s/preload.json: %s" % [planet, JSON.stringify(traced.filter(func(id: String) -> bool: return id not in have))])
		return
	for id: String in traced:
		if not have.has(id):
			have.append(id)
	var f := FileAccess.open(LIST, FileAccess.WRITE)
	f.store_string(JSON.stringify({"_note": "Models the globe build loads on the main thread (planet/orbit_preload.gd warm). Regenerate: godot --headless --path . -- --fresh --orbit --record-preload --quit-after=30", "models": have}, "\t") + "\n")
	f.close()
	print("[orbit-load] preload list: %d models (%d this build)" % [have.size(), traced.size()])


## A cached mesh can still need another LOD or a named part. Skip only
## completed entries so the title's work needs no new surface readback.
static func _needs_mesh(entry: String) -> bool:
	if entry.begins_with("tex:"):
		return false
	if entry.begins_with("lite:"):
		return not AssetLib._lite.has(entry.substr(5))
	if entry.begins_with("part:"):
		return not AssetLib._parts.has(entry.substr(5))
	return not AssetLib._meshes.has(entry)


## [v5load] Behind the loading screen: wait (yielding frames) for each listed model's file, which
## the loader threads have been reading since start(), then build its mesh within the frame
## budget, so the builders' model_mesh() / model_part() calls are cache hits.
static func warm() -> void:
	if not BuildBudget.active() or DevHooks.has("orbit-no-preload") or DevHooks.has("record-preload"):
		return
	var was: bool = AssetLib.tracing
	await _open_serial()
	for tp: String in _paths.duplicate():  # the build's textures: wait for them, then hold them
		if not tp.contains("/textures/"):
			continue
		await BuildBudget.wait_while(FileLine.busy.bind(tp), "preload texture")
		var r: Resource = FileLine.take(tp)
		if r:
			_held.append(r)
		_paths.remove_at(_paths.find(tp))
	BuildBudget.step("textures held")
	# Meshing a model (merging its parts) and simplifying it (the "lite" meshes) are 50-150 ms
	# each and can't be split, so one worker task does them all while the loader keeps drawing.
	# Nothing else builds meanwhile (the build awaits this), so AssetLib's caches have one writer.
	# First, here on the main thread, a copy of every listed model's surfaces (AssetLib.snapshot):
	# the worker must not read meshes back from the rendering server.
	var todo: Array = listed().filter(_needs_mesh)
	if todo.is_empty():
		return
	for i: int in todo.size():
		var sid: String = todo[i]
		if sid.begins_with("lite:"):
			sid = sid.substr(5).get_slice("@", 0)
		elif sid.begins_with("part:"):
			sid = sid.substr(5).get_slice("::", 0)
		await snapshot(sid)
		BuildBudget.sub(0.4 * (i + 1) / todo.size())
	BuildBudget.step("surface copies")
	var one := func(i: int) -> void:
		var id: String = todo[i]
		if id.begins_with("lite:"):
			var spec: String = id.substr(5)
			if AssetLib.has_model(spec.get_slice("@", 0)):
				AssetLib.model_mesh_lite(spec.get_slice("@", 0), int(spec.get_slice("@", 1)))
		elif id.begins_with("part:"):
			if AssetLib.has_model(id.substr(5).get_slice("::", 0)):
				AssetLib.model_part(id.substr(5).get_slice("::", 0), id.substr(5).get_slice("::", 1))
		elif AssetLib.has_model(id):
			AssetLib.model_mesh(id)
	AssetLib.tracing = false  # fetched: not blocking loads
	if BuildBudget.threads_ok():
		# One writer, as before. The pool reports completed entries while
		# the rest of the meshes are still being prepared.
		var group := BuildBudget.add_group_task(one, todo.size(), "preload meshes", 1)
		await BuildBudget.join_group(group, todo.size())
	else:
		# [perf] Headless: no worker may make meshes (v12load), and no loader thread read the files, so
		# all of it is here on the main thread: 3-5 s. One model at a time with a yield between, or the
		# whole list was a single frame and --load-report's "longest frame" said 5 s by construction.
		for i: int in todo.size():
			one.call(i)
			BuildBudget.sub(0.4 + 0.6 * (i + 1) / todo.size())
			await BuildBudget.check("preload mesh")
	AssetLib.tracing = was
	BuildBudget.step("%d meshes" % todo.size())


## Main thread: waits (yielding) for a model's file, then copies its surfaces for worker use.
static var _snapped: Dictionary = {}
static var _waiting: Dictionary = {}  # ids whose file snapshot() waits for


## Before the main thread builds beside them: every file start() and BuildBudget.ahead() asked for.
static func files_in() -> void:
	await BuildBudget.files_in(_paths)
	ShaderPreheat.release()


## Not awaited: the surface copies warm() and the junk need, as their files come in.
static func snapshot_ahead() -> void:
	if not BuildBudget.active() or not BuildBudget.threads_ok() or _paths.is_empty() or DevHooks.has("record-preload"):
		return
	var ids := PackedStringArray()
	for e: Variant in listed().filter(_needs_mesh):
		var id: String = _model_of(str(e))
		if id != "" and not ids.has(id) and (_paths.has(AssetLib.MODEL_DIR % [id, id]) or AssetLib._meshes.has(id)):
			ids.append(id)  # any other would be a plain load() beside the loader threads
	for id: String in ids:
		if not BuildBudget.active():
			return
		await snapshot(id)


static func _model_of(entry: String) -> String:
	if entry.begins_with("tex:"):
		return ""
	if entry.begins_with("lite:"):
		return entry.substr(5).get_slice("@", 0)
	if entry.begins_with("part:"):
		return entry.substr(5).get_slice("::", 0)
	return entry


static func snapshot(id: String) -> void:
	if _snapped.get(id, true) == null:  # the other caller is waiting for its file
		while BuildBudget.active() and _snapped.get(id, true) == null and _waiting.has(id):
			await BuildBudget.pause("preload " + id)
		return
	if _snapped.has(id) or not AssetLib.has_model(id):
		return
	_waiting[id] = true
	_snapped[id] = null
	var path: String = AssetLib.MODEL_DIR % [id, id]
	if _paths.has(path):
		await BuildBudget.wait_while(FileLine.busy.bind(path), "preload " + id)
	# A biome landmark may be absent from the initial preload list.
	# Keep its scene beside the surface copies until done(). Otherwise
	# the worker reopens the file and waits for fresh renderer readbacks.
	_snapped[id] = AssetLib.snapshot_model(id)
	_waiting.erase(id)
	await BuildBudget.check("preload snapshot")


## The loader is done with its worker mesh tasks: drop the surface copies.
static func done() -> void:
	_snapped.clear()
	_waiting.clear()
	AssetLib.surf_clear()


## The other planets' big machines go when the next planet is built: 6 to 14 MB of mesh each, and only
## that planet shows them. Flown to again, they load as they did the first time.
static func _drop_others() -> void:
	var stay: Array = YardModels.PLANET_PATHS.get(planet, [])
	for id: String in YardModels.PLANET_PATHS:
		for path: String in YardModels.PLANET_PATHS[id]:
			if path in stay:
				continue
			YardModels._files.erase(path)
			for i: int in range(_held.size() - 1, -1, -1):
				if _held[i].resource_path == path:
					_held.remove_at(i)


static func start() -> int:
	_drop_others()
	_paths.clear()
	_waiting.clear()
	_serial.clear()
	if DevHooks.has("orbit-no-preload"):  # A/B for load timing
		return 0
	if not BuildBudget.threads_ok():  # [v12load] headless: loader threads must not make meshes beside the build's
		return 0
	var serial := one_at_a_time()
	for path: String in YardModels.PATHS + Array(YardModels.PLANET_PATHS.get(planet, []), TYPE_STRING, "", null):
		_queue(path, serial)
	var ids: PackedStringArray = PackedStringArray()
	var entries := listed()
	var cached := _cached_junk(entries)
	for e: Variant in entries:  # [v5load] the build's own models first: they are needed first
		var lid: String = str(e)
		if lid.begins_with("lite:"):
			lid = lid.substr(5).get_slice("@", 0)
		if lid.begins_with("tex:"):  # a texture the build loads: its path
			_queue(lid.substr(4), serial)
			continue
		if lid.begins_with("part:"):
			lid = lid.substr(5).get_slice("::", 0)
		if not ids.has(lid):
			ids.append(lid)
	for jid: String in model_ids():
		if not ids.has(jid):
			ids.append(jid)
	for id: String in ids:
		if cached.has(id) or not AssetLib.has_model(id):
			continue
		_queue(AssetLib.MODEL_DIR % [id, id], serial)
	return _paths.size() + _serial.size()


## Every file the title and the first world ask for, for data/first_files.json (tools/first_start/files.gd):
## autoload/FirstPicture.gd reads them while the scripts compile.
static func first_files() -> PackedStringArray:
	var out := PackedStringArray()
	var ids := PackedStringArray(TitleModels.PLACED)
	ids.append_array(_junk_ids())
	var pictures := PackedStringArray()
	for e: Variant in _shared():
		if str(e).begins_with("tex:"):
			pictures.append(str(e).substr(4))
		else:
			ids.append(_model_of(str(e)))
	ids.append_array(model_ids())
	for id: String in ids:
		out.append(AssetLib.MODEL_DIR % [id, id])
	out.append_array(build_files())
	out.append_array(YardModels.PATHS)
	out.append_array(pictures)
	var once := PackedStringArray()
	for path: String in out:
		if not once.has(path) and ResourceLoader.exists(path):
			once.append(path)
	return once


## What the build fetches one by one: asked for all together at its start.
static func build_files() -> PackedStringArray:
	var files := JunkLooks.files()
	for m: String in ["diff", "nor_gl", "arm"]:
		files.append(AssetLib.TEX_DIR % ["dirt", "dirt", m])
	for id: String in [CityView.APT, CityView.FAC, "modular_fire_escape"]:
		files.append(AssetLib.MODEL_DIR % [id, id])
	for t: String in ["litter_atlas", "litter_normal"]:
		files.append("res://art/models/junk/%s.png" % t)
	files.append(FaunaModels.BAKED)
	for f: String in ShopBay.FILES:
		files.append(ShopBay.FILE % f)
	files.append(RobotVisual.WORKERS_PATH)
	files.append_array(RobotVisual.CREW_PATHS)
	return files


## Wait for the requests (normally long done) and hold the results.
static func finish() -> void:
	await _open_serial()  # recording or an abbreviated build can skip warm()
	for path: String in _paths:
		await BuildBudget.wait_while(FileLine.busy.bind(path), "preload wait")  # [v5load] never block a frame on a slow disk
		var r: Resource = FileLine.take(path)
		if r:
			_held.append(r)
	_paths.clear()
