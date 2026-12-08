class_name OrbitPreload
extends RefCounted
## [orbE] Load time on the globe (docs/PERFORMANCE.md): the near ring's junk needs every junk and
## landmark model, and AssetLib loaded them one by one on the main thread inside the streamer's
## first settle (7 s on Anvil). start() asks the resource loader for all of them on its threads
## at the top of the build; by the time the planet, grid and field are made they are in memory,
## and AssetLib's load() is a cache hit. finish() collects them (and keeps them referenced).

static var _held: Array[Resource] = []
static var _paths: PackedStringArray = []


static func model_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for tid: Variant in Economy.junk_types:
		for m: Variant in (Economy.junk_types[tid] as Dictionary).get("models", []):
			var id: String = str((m as Dictionary).get("id", "")) if m is Dictionary else str(m)
			if id != "" and not ids.has(id):
				ids.append(id)
	for d: Variant in Economy.landmarks_for(""):
		var id2: String = str((d as Dictionary).get("id", "")) if d is Dictionary else ""
		if id2 != "" and not ids.has(id2):
			ids.append(id2)
	return ids


## [v5load] Models the rest of the build loads one by one on the main thread (street props, the
## yard, wildlife, outposts ...), recorded with `--orbit --fresh --record-preload`. A missing or
## stale entry only means that model loads where it is used, as before.
const LIST: String = "res://data/orbit_preload.json"


## [perf] One list per quality preset ("q0".."q3"): the junk, litter and landmark meshes are
## simplified to the preset's triangle budget ("lite:<id>@<tris>"), so a list recorded on one
## preset made the wrong lite meshes on another (and its own ones on the main thread mid-build).
## Each recording replaces its preset's list, so models the build stopped using drop out.
static func listed() -> Array:
	var key: String = "q%d" % clampi(Settings.quality, 0, 3)
	if _list_key != key:
		var d: Dictionary = Economy.read_json(LIST) if FileAccess.file_exists(LIST) else {}
		_list = d.get(key, d.get("models", []))
		_list_key = key
	return _list


static var _list: Array = []
static var _list_key: String = ""


static func record(traced: Array[String]) -> void:
	var d: Dictionary = Economy.read_json(LIST) if FileAccess.file_exists(LIST) else {}
	var key: String = "q%d" % clampi(Settings.quality, 0, 3)
	var have: Array = []
	for id: String in traced:
		if not have.has(id):
			have.append(id)
	d.erase("models")
	d[key] = have
	d["_note"] = "Per quality preset (q0 Low .. q3 Ultra): what a fresh globe build loads or meshes on the main thread (planet/orbit_preload.gd warm). Regenerate each preset: godot --headless --path . -- --fresh --orbit --no-intro --quality=N --record-preload --quit-after=30"
	var f := FileAccess.open(LIST, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t") + "\n")
	f.close()
	_list_key = ""
	print("[orbit-load] preload list %s: %d models" % [key, have.size()])


## [perf] warm() beside the globe build: the build's first second is mostly waits on worker tasks
## (the survey, the cell ledger, the far shell) with the main thread idle. begin_warm() starts it
## (it yields like any build step, so the two share the loader's frames) and wait_warm() is where
## the build used to call warm(). The globe build doesn't touch AssetLib's model caches, so the
## worker mesh task still has them to itself.
static var _warming: bool = false


static func begin_warm() -> void:
	_warming = true
	_run_warm()


static func _run_warm() -> void:
	await warm()
	_warming = false


static func wait_warm() -> void:
	while _warming and BuildBudget.active():
		await BuildBudget.pause("preload")


## [v5load] Behind the loading screen: wait (yielding frames) for each listed model's file, which
## the loader threads have been reading since start(), then build its mesh within the frame
## budget, so the builders' model_mesh() / model_part() calls are cache hits.
static func warm() -> void:
	if not BuildBudget.active() or DevHooks.has("orbit-no-preload") or DevHooks.has("record-preload"):
		return
	var was: bool = AssetLib.tracing
	AssetLib.surf_on = true  # [perf] meshes made from here to done() keep their arrays for the loader's later readers
	if not BuildBudget.threads_ok():
		# [perf] Headless (no loader threads, no worker meshing): nothing reads a surface off the main
		# thread, so no surface copies. The listed files load and the meshes are made right here, in
		# the list's order, one entry between yields (it was 3.8 s of copies, then all the meshing in
		# one 5 s frame).
		AssetLib.tracing = false
		for e: Variant in _entries():
			var hid: String = str(e)
			if hid.begins_with("tex:"):
				var hp: String = hid.substr(4)
				if ResourceLoader.exists(hp):
					var r: Resource = load(hp)
					if r:
						_held.append(r)
			else:
				_mesh(hid)
			await BuildBudget.check("preload mesh")
		AssetLib.tracing = was
		return
	for tp: String in _paths.duplicate():  # the build's textures: wait for them, then hold them
		if not tp.contains("/textures/"):
			continue
		while BuildBudget.active() and ResourceLoader.load_threaded_get_status(tp) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await BuildBudget.pause("preload texture")
		var r: Resource = ResourceLoader.load_threaded_get(tp)
		if r:
			_held.append(r)
		_paths.remove_at(_paths.find(tp))
	# Meshing a model (merging its parts) and simplifying it (the "lite" meshes) are 50-150 ms
	# each and can't be split, so one worker task does them all while the loader keeps drawing.
	# Nothing else builds meanwhile (the build awaits this), so AssetLib's caches have one writer.
	# First, here on the main thread, a copy of every listed model's surfaces (AssetLib.snapshot):
	# the worker must not read meshes back from the rendering server.
	var todo: Array = _entries()
	for e: Variant in todo:
		var sid: String = str(e)
		if sid.begins_with("tex:"):
			continue
		if sid.begins_with("lite:"):
			sid = sid.substr(5).get_slice("@", 0)
		elif sid.begins_with("part:"):
			sid = sid.substr(5).get_slice("::", 0)
		await snapshot(sid)
	var work := func() -> void:
		for e: Variant in todo:
			var id: String = str(e)
			if not id.begins_with("tex:"):  # textures: start() asked for them; held above
				_mesh(id)
	AssetLib.tracing = false  # fetched: not blocking loads
	await BuildBudget.run_mesh_task(work, "preload meshes")  # [v12load] on this thread when headless
	AssetLib.tracing = was


## Main thread: waits (yielding) for a model's file, then copies its surfaces for worker use.
static var _snapped: Dictionary = {}


## [perf] What warm() makes: the preset's list, then every junk and landmark model the near ring's
## junk view meshes later (it loads them untraced, so the recording never lists them; without
## this they were merged on the main thread in its "junk colours" pass on a player's machine).
static func _entries() -> Array:
	var out: Array = listed().duplicate()
	for jid: String in model_ids():
		if not out.has(jid):
			out.append(jid)
	return out


## One preload entry's mesh: a model, a model part or a lite (simplified) model.
static func _mesh(id: String) -> void:
	if id.begins_with("lite:"):
		var spec: String = id.substr(5)
		if AssetLib.has_model(spec.get_slice("@", 0)):
			AssetLib.model_mesh_lite(spec.get_slice("@", 0), int(spec.get_slice("@", 1)))
	elif id.begins_with("part:"):
		if AssetLib.has_model(id.substr(5).get_slice("::", 0)):
			AssetLib.model_part(id.substr(5).get_slice("::", 0), id.substr(5).get_slice("::", 1))
	elif AssetLib.has_model(id):
		AssetLib.model_mesh(id)


static func snapshot(id: String) -> void:
	if not BuildBudget.threads_ok():  # [perf] headless: the mesh tasks run on this thread and read the server
		return
	if _snapped.has(id) or not AssetLib.has_model(id):
		return
	_snapped[id] = true
	var path: String = AssetLib.MODEL_DIR % [id, id]
	while BuildBudget.active() and _paths.has(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await BuildBudget.pause("preload " + id)
	AssetLib.snapshot_model(id)
	await BuildBudget.check("preload snapshot")


## The loader is done with its worker mesh tasks: drop the surface copies.
static func done() -> void:
	_snapped.clear()
	AssetLib.surf_clear()


static func start() -> int:
	_paths.clear()
	if DevHooks.has("orbit-no-preload"):  # A/B for load timing
		return 0
	if not BuildBudget.threads_ok():  # [v12load] headless: loader threads must not make meshes beside the build's
		return 0
	var ids: PackedStringArray = PackedStringArray()
	for e: Variant in listed():  # [v5load] the build's own models first: they are needed first
		var lid: String = str(e)
		if lid.begins_with("lite:"):
			lid = lid.substr(5).get_slice("@", 0)
		if lid.begins_with("tex:"):  # a texture the build loads: its path
			var tp: String = lid.substr(4)
			if not ResourceLoader.has_cached(tp) and ResourceLoader.exists(tp) and ResourceLoader.load_threaded_request(tp, "", false) == OK:
				_paths.append(tp)
			continue
		if lid.begins_with("part:"):
			lid = lid.substr(5).get_slice("::", 0)
		if not ids.has(lid):
			ids.append(lid)
	for jid: String in model_ids():
		if not ids.has(jid):
			ids.append(jid)
	for id: String in ids:
		if not AssetLib.has_model(id):
			continue
		var path: String = AssetLib.MODEL_DIR % [id, id]
		if ResourceLoader.has_cached(path) or not ResourceLoader.exists(path):
			continue
		if ResourceLoader.load_threaded_request(path, "", false) == OK:
			_paths.append(path)
	return _paths.size()


## Wait for the requests (normally long done) and hold the results.
static func finish() -> void:
	for path: String in _paths:
		while BuildBudget.active() and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await BuildBudget.pause("preload wait")  # [v5load] never block a frame on a slow disk
		var r: Resource = ResourceLoader.load_threaded_get(path)
		if r:
			_held.append(r)
	_paths.clear()
