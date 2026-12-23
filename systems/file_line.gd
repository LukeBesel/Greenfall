class_name FileLine
## The files a loading screen asks for all at once, a few at a time, each on a thread of its own.
## Not on Godot's worker threads (ResourceLoader.load_threaded_request): a model's file makes its shaders
## and pipelines as it loads, on other workers, and waits for them. With every model asked for at once all
## the workers were loader threads, each waiting for a free one: the game stood still for good (seen on 10
## cores; sampled 22 Dec 2026). And Godot lets a third of the workers load at most, one on a small
## computer, so a start's files came in one after another.
## Names nothing of the game: autoload/FirstPicture.gd uses it before the scripts are compiled.

## Set while the whole build waits for files: they get the cores it leaves idle (BuildBudget.files_in).
static var nothing_else := false
static var _next: PackedStringArray = []  # not asked for yet
static var _now: Dictionary = {}  # path -> its Thread
static var _done: Dictionary = {}  # path -> Resource, until it is taken


static func most() -> int:
	if nothing_else:
		return clampi(OS.get_processor_count() - 1, 1, 6)
	return clampi(OS.get_processor_count() / 2, 1, 5)


## False where there is nothing to wait for: it is in memory already, or missing.
static func ask(path: String) -> bool:
	if _next.has(path) or _now.has(path) or _done.has(path):
		return true
	if ResourceLoader.has_cached(path) or not ResourceLoader.exists(path):
		return false
	_next.append(path)
	move()
	var tree := Engine.get_main_loop() as SceneTree
	if tree and not tree.process_frame.is_connected(move):
		tree.process_frame.connect(move)
	return true


## Still on its way. One that somebody waits for goes to the front.
static func busy(path: String) -> bool:
	var at: int = _next.find(path)
	if at > 0:
		_next.remove_at(at)
		_next.insert(0, path)
	move()
	return _next.has(path) or _now.has(path)


## The file, once: waits here if it is still on its way.
static func take(path: String) -> Resource:
	var at: int = _next.find(path)
	if at >= 0:
		_next.remove_at(at)
	if _now.has(path):
		_finish(path)
	var r: Resource = _done.get(path)
	_done.erase(path)
	return r if r else load(path)


## Every file that is in and that nobody has taken: path -> Resource.
static func take_all() -> Dictionary:
	var out: Dictionary = _done
	_done = {}
	return out


## What has not started stays unread.
static func forget_next() -> void:
	_next.clear()


## Nobody wants what has not started; what has is waited for (the game quits: a thread left alone crashes it).
static func drop() -> void:
	nothing_else = false
	_next.clear()
	for path: String in _now.keys():
		_finish(path)
	_done.clear()


## Main thread, while it waits: the next ones start as the ones before them come in.
static func move() -> void:
	for path: String in _now.keys():
		if not (_now[path] as Thread).is_alive():
			_finish(path)
	while not _next.is_empty() and _now.size() < most():
		var path: String = _next[0]
		_next.remove_at(0)
		var thread := Thread.new()
		if thread.start(_read.bind(path)) == OK:
			_now[path] = thread
	var tree := Engine.get_main_loop() as SceneTree
	if _next.is_empty() and _now.is_empty() and tree and tree.process_frame.is_connected(move):
		tree.process_frame.disconnect(move)


static func _read(path: String) -> Resource:
	return load(path)


## The renderer goes on taking the thread's orders: it waits for the answers.
static func _finish(path: String) -> void:
	var thread: Thread = _now[path]
	while thread.is_alive():
		RenderingServer.force_sync()
		OS.delay_usec(200)
	_done[path] = thread.wait_to_finish()
	_now.erase(path)
