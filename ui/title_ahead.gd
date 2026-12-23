class_name TitleAhead
## The title waits for its last scripts (core/later.gd) with nothing left to do, and so does a game
## asked for early: seconds on a slow processor. That time goes to what the game then needs: its
## shaders, its models' files and their meshes. A small step at a time, and it ends with the wait. What
## is not made by then is made where it was before: behind the next loading screen (ShaderPreheat.run(),
## OrbitPreload.start() and warm()).

const SHADERS: String = "res://data/shader_preheat.json"
const FILES: String = "res://data/first_files.json"  # autoload/FirstPicture.gd had time for some of them
const TOGETHER: int = 8  # files read at once; their meshes are then one worker task
const JUNK: String = "res://planet/orbit/junk_meshes.gd"  # core/later.gd compiles it before the game
const PREHEAT: String = "res://systems/shader_preheat.gd"  # the title's

static var _held: Array[Resource] = []  # until the game stands
static var reading: bool = false  # files() asked for the build's files


## `planet`: the one the player will land on. Resolves when the script `only` is in, or all of them.
static func while_waiting(planet: String, only: String = "") -> void:
	if BuildBudget.active() and BuildBudget.threads_ok() and _room() and not OrbitPreload.one_at_a_time() \
			and not DevHooks.has("no-title-ahead"):  # to time it
		BuildBudget.span(0.0, 0.8)
		OrbitPreload.planet = planet
		await _shaders("", only)
		await _models(only)
		if Later.ready(JUNK) and not Later.over(only):
			await Later.of(JUNK).make()
		OrbitPreload.done()
		if Later.ready(PREHEAT):
			await _pipelines(only)
	await Later.all_in(only)


## A first launch: the title's own shaders compile beside the scripts. ShaderPreheat.title() is next.
static func first_launch() -> void:
	if BuildBudget.active() and _room():
		await _shaders("title_", Later.TITLE)
	await Later.all_in(Later.TITLE)


## A game loads: its files are read while its shaders are made. The loader threads had nothing to do
## then, and the build waited for the files afterwards. Not on a first launch: a file's materials make
## their shaders too, many in one frame. And only on Low: with a higher preset's effects
## ShaderPreheat.run() first touches every shader there is, and no loader thread may make one then.
static func files(planet: String) -> void:
	reading = false
	if not BuildBudget.active() or not BuildBudget.threads_ok() or not _room() or OrbitPreload.one_at_a_time() \
			or Settings.quality != Settings.Quality.LOW or DevHooks.has("no-title-ahead") or no_shaders():
		return
	OrbitPreload.planet = planet
	OrbitPreload.start()
	for path: String in _first_files(planet):
		OrbitPreload._queue(path, false)
	reading = true


## data/first_files.json lists the first world's files. Another planet has its own on the preload list.
static func _first_files(planet: String) -> Array:
	return Economy.read_json(FILES).get("files", []) if planet in ["", "verdance"] else []


## With two processor threads the scripts and one more job can take both, each with work for others.
static func _room() -> bool:
	return OS.get_processor_count() > 2


## A first launch, or shaders of an older version: ShaderPreheat._is_first(), before its script is there
## (tests/test_title_ahead.gd compares the two).
static func no_shaders() -> bool:
	return in_cache() < listed_shaders()


## The Mobile renderer (Graphics "Light") keeps its shaders in a folder of its own.
static func in_cache() -> int:
	var cache: String = "user://shader_cache/SceneForward%sShaderRD" % ("Mobile" if RenderingServer.get_current_rendering_method() == "mobile" else "Clustered")
	var have: int = DirAccess.get_files_at(cache).size()
	for d: String in DirAccess.get_directories_at(cache):
		have += DirAccess.get_files_at(cache.path_join(d)).size()
	return have


static func listed_shaders() -> int:
	var list: Dictionary = Economy.read_json(SHADERS)
	var n: int = 0
	for part: String in ["codes", "shaders", "materials", "later_codes", "later_shaders", "later_materials"]:
		n += (list.get(part, []) as Array).size()
	return n


## The title's shaders ("title_") or the opening's (""), as data/shader_preheat.json lists them. Only on
## Low: a higher preset's effects need more of every shader there is, in the first frame that draws them.
## And not with Metal, which makes them in the order they were asked for.
static func _shaders(part: String, only: String) -> void:
	if Settings.quality != Settings.Quality.LOW or RenderingServer.get_current_rendering_driver_name() != "vulkan":
		return
	var list: Dictionary = Economy.read_json(SHADERS)
	var todo: Array = (list.get(part + "shaders", []) as Array) + (list.get(part + "materials", []) as Array)
	for i: int in todo.size():
		if Later.over(only):
			return
		var key: String = JSON.stringify(todo[i], "", true)
		var made: Resource = null if _made.has(key) else _shader(todo[i])
		if made:
			_made[key] = [made, todo[i]]
		BuildBudget.sub(0.3 * (i + 1) / todo.size())
		await BuildBudget.check("title shaders")


## As ShaderPreheat._start(), whose script is still on its way: starts one, and waits for nothing.
static func _shader(item: Variant) -> Resource:
	if item is String:
		var sh: Shader = load(item) as Shader if ResourceLoader.exists(item) else null
		if sh:
			sh.get_rid()
		return sh
	var kind: Dictionary = item
	var m: BaseMaterial3D = ORMMaterial3D.new() if bool(kind.get("orm", false)) else StandardMaterial3D.new()
	for p: String in kind:
		if p != "orm":
			m.set(p, kind[p])
	m.inspect_native_shader_code()
	return m


static var _made: Dictionary[String, Array] = {}  # by _shaders(): [shader or material, its entry in the list]


## Then those shaders' pipelines, most of ShaderPreheat.run()'s time: drawn as it draws them, out of sight.
## run() does all of it again and finds it made. It cannot come here itself: it goes on when every worker
## has nothing left to do, and one of them compiles the scripts until the end. The files were read in
## between, so the shaders themselves are done.
static func _pipelines(only: String) -> void:
	if _made.is_empty() or Later.over(only) or no_shaders():  # on a first launch the shaders alone take longer
		return
	var heat: Variant = Later.of(PREHEAT)
	var layouts: Dictionary = heat._layouts()
	var view: SubViewport = await heat._hidden_view((Engine.get_main_loop() as SceneTree).root)
	var n: int = 0
	for made: Array in _made.values():
		if Later.over(only):
			break
		var m: Material = made[0] as Material
		if m == null:
			m = ShaderMaterial.new()
			(m as ShaderMaterial).shader = made[0]
			_held.append(m)
		heat._place(view, m, heat.OUT_OF_SIGHT)
		for layout: String in layouts.get(heat._key(made[1]), []):
			heat._place(view, m, heat.OUT_OF_SIGHT, heat.box_of(layout.hex_to_int()))
		n += 1
		if n % heat.BATCH == 0:
			await BuildBudget.pause("title pipelines")
			await heat._next_turn()
		BuildBudget.sub(0.7 + 0.3 * n / _made.size())
	view.queue_free()


static func _models(only: String) -> void:
	var todo: Array = OrbitPreload.listed()
	for id: String in OrbitPreload.model_ids():
		if not todo.has(id):
			todo.append(id)
	for path: String in _first_files(OrbitPreload.planet):
		todo.append("tex:" + path)
	for from: int in range(0, todo.size(), TOGETHER):
		if Later.over(only):
			break
		await _some(todo.slice(from, from + TOGETHER))
		BuildBudget.sub(0.3 + 0.3 * from / todo.size())


## These entries of the preload list: their files, a copy of their surfaces, their meshes (OrbitPreload.warm()).
static func _some(entries: Array) -> void:
	var paths := PackedStringArray()
	for e: String in entries:
		var path: String = file_of(e)
		if not paths.has(path) and FileLine.ask(path):
			paths.append(path)
	for path: String in paths:
		await BuildBudget.wait_while(FileLine.busy.bind(path), "title files")
		var r: Resource = FileLine.take(path)
		if r:
			_held.append(r)
	var meshes: Array = entries.filter(func(e: String) -> bool:
		return OrbitPreload._needs_mesh(e) and AssetLib.has_model(OrbitPreload._model_of(e)))
	if meshes.is_empty() or not BuildBudget.active():
		return
	for e: String in meshes:
		await OrbitPreload.snapshot(OrbitPreload._model_of(e))
	var make := func() -> void:
		for e: String in meshes:
			OrbitPreload.make(e)
	await BuildBudget.run_mesh_task(make, "title meshes ahead")


static func file_of(entry: String) -> String:
	if entry.begins_with("tex:"):
		return entry.substr(4)
	var id: String = OrbitPreload._model_of(entry)
	return AssetLib.MODEL_DIR % [id, id]


## The game's scene holds what it uses.
static func let_go() -> void:
	_held.clear()
	_made.clear()
