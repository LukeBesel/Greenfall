extends RefCounted
## A single owner's threaded model request. Several sites can ask for the same
## path and each successful request needs its own load_threaded_get().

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


## The world can be freed right now. Keep only the tree and the requested path
## until the worker finishes, without blocking the return to the title.
static func _finish(tree: SceneTree, path: String) -> void:
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	ResourceLoader.load_threaded_get(path)
