extends Node
## Loses the window's focus (the notification SaveManager saves on) on every frame while the
## loading screen is up, then lets the game go on: tools/check_midload_save.sh runs it over a
## Continue and checks that the save on disk is untouched and loads as it was written.

var _n: int = 0
var _started: bool = false


func _ready() -> void:
	get_parent().remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().change_scene_to_file.call_deferred(str(ProjectSettings.get_setting("application/run/main_scene")))


func _process(_d: float) -> void:
	var l: Node = get_node_or_null("/root/Loader")
	if l and bool(l.get("active")):
		_started = true
		SaveManager.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		_n += 1
	elif _started:
		print("[probe] %d focus-loss saves during the load, enabled=%s" % [_n, str(SaveManager.enabled)])
		_started = false
