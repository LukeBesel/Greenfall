extends SceneTree
## save_crash entry point for `godot --headless --path . -s res://tools/save_crash/crash.gd -- ...`.
## The driver itself (crash_node.gd) names autoloads, so it is loaded only after they exist.


func _initialize() -> void:
	var n: Node = (load("res://tools/save_crash/crash_node.gd") as GDScript).new()
	root.add_child.call_deferred(n)
