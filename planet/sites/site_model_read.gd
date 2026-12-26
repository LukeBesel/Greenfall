extends RefCounted
## A single owner's threaded model request. Several sites can ask for the same
## path and each successful request needs its own load_threaded_get().

static var _left: Array[String] = []  # requests whose owner has gone, still being read

var _path := ""


func start(path: String) -> void:
	if _path == "" and ResourceLoader.load_threaded_request(path) == OK:
		_path = path


func take() -> Resource:
	var path := _path
	_path = ""
	return ResourceLoader.load_threaded_get(path) if path != "" else null


func discard(tree: SceneTree) -> void:
	if _path != "":
		var path := _path
		_path = ""
		_finish(tree, path)


## The world can be freed right now. Only the requested path stays, until the worker
## has finished, without blocking the return to the title. No waiting coroutine here: one that
## is still waiting when the game quits crashes the engine (systems/build_budget.gd, breath).
static func _finish(tree: SceneTree, path: String) -> void:
	_left.append(path)
	_collect()
	if not _left.is_empty() and tree != null and not tree.process_frame.is_connected(_collect):
		tree.process_frame.connect(_collect)


static func _collect() -> void:
	for i: int in range(_left.size() - 1, -1, -1):
		if ResourceLoader.load_threaded_get_status(_left[i]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(_left[i])
			_left.remove_at(i)
	var tree := Engine.get_main_loop() as SceneTree
	if _left.is_empty() and tree != null and tree.process_frame.is_connected(_collect):
		tree.process_frame.disconnect(_collect)
