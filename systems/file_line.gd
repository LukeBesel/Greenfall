class_name FileLine
## The files a loading screen asks for all at once, a few at a time. A model's file makes its shaders
## as it loads, and Godot compiles each on another worker thread while the loader thread waits for it.
## With every model asked for at once all the workers were loader threads, each waiting for a free one:
## the game stood still for good (seen on 10 cores; sampled 22 Dec 2026). At most half load here.

static var _next: PackedStringArray = []  # not asked for yet
static var _now: PackedStringArray = []  # loading


static func most() -> int:
	var workers: int = ProjectSettings.get_setting("threading/worker_pool/max_threads", -1)
	return clampi((workers if workers > 0 else OS.get_processor_count()) / 2, 1, 5)


## False where there is nothing to wait for: it is in memory already, or missing.
static func ask(path: String) -> bool:
	if _next.has(path):
		return true
	if ResourceLoader.has_cached(path) or not ResourceLoader.exists(path):
		return false
	_next.append(path)
	move()
	var tree: SceneTree = Engine.get_main_loop()
	if not _next.is_empty() and not tree.process_frame.is_connected(move):
		tree.process_frame.connect(move)
	return true


## Still on its way. One that somebody waits for goes to the front.
static func busy(path: String) -> bool:
	var at: int = _next.find(path)
	if at > 0:
		_next.remove_at(at)
		_next.insert(0, path)
	if at >= 0:
		move()
	return _next.has(path) or ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS


## The file, once: waits here if it is still on its way.
static func take(path: String) -> Resource:
	var at: int = _next.find(path)
	if at >= 0:
		_next.remove_at(at)
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return load(path)
	return ResourceLoader.load_threaded_get(path)


## Nobody wants what has not started (the game quits).
static func drop() -> void:
	_next.clear()


## The next ones start as the ones before them come in.
static func move() -> void:
	if _now.is_empty() and _next.is_empty():
		return
	for i: int in range(_now.size() - 1, -1, -1):
		if ResourceLoader.load_threaded_get_status(_now[i]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_now.remove_at(i)
	while not _next.is_empty() and _now.size() < most():
		var path: String = _next[0]
		_next.remove_at(0)
		if ResourceLoader.load_threaded_request(path, "", false) == OK:
			_now.append(path)
	var tree: SceneTree = Engine.get_main_loop()
	if _next.is_empty() and tree.process_frame.is_connected(move):
		tree.process_frame.disconnect(move)
