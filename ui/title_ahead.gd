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
		if only == "" and _shaders_too() and Later.ready(PREHEAT):
			await _preheat(planet)
		else:
			await _shaders("", only)
		await _models(only)
		if Later.ready(JUNK) and not Later.over(only):
			await Later.of(JUNK).make()
		OrbitPreload.done()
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


## May shaders be made beside the scripts? Only on Low: a higher preset's effects need more of every shader
## there is, in the first frame that draws them. And not with Metal, which makes them in the order they were
## asked for.
static func _shaders_too() -> bool:
	return Settings.quality == Settings.Quality.LOW and RenderingServer.get_current_rendering_driver_name() == "vulkan"


## The title's shaders ("title_") or the opening's (""), as data/shader_preheat.json lists them.
static func _shaders(part: String, only: String) -> void:
	if not _shaders_too():
		return
	var list: Dictionary = Economy.read_json(SHADERS)
	var todo: Array = (list.get(part + "shaders", []) as Array) + (list.get(part + "materials", []) as Array)
	for i: int in todo.size():
		if Later.over(only):
			return
		var made: Resource = _shader(todo[i])
		if made:
			_held.append(made)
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


## A game asked for while its scripts compile: all of ShaderPreheat.run() fits in that wait, and the build finds
## it done. The files are read on their threads meanwhile, but not on a first launch (see files()).
static func _preheat(planet: String) -> void:
	if not no_shaders():
		for e: String in _wanted_files():
			FileLine.ask(file_of(e))
	BuildBudget.current.reserve(0.5)
	await Later.of(PREHEAT).run(planet)


## What the preload list names, then the junk, then the first world's other files.
static func _wanted_files() -> Array:
	var todo: Array = OrbitPreload.listed()
	for id: String in OrbitPreload.model_ids():
		if not todo.has(id):
			todo.append(id)
	for path: String in _first_files(OrbitPreload.planet):
		todo.append("tex:" + path)
	return todo


static func _models(only: String) -> void:
	var todo: Array = _wanted_files()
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
