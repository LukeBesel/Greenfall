extends SceneTree
## O123 entry: godot --headless --path . -s res://tools/opus/o123/run.gd -- --save-dir=o123 --o123-out=F [--o123-quick]
## The driver (run_node.gd) names autoloads, so it is loaded once they exist. Use a private XDG_DATA_HOME.


func _initialize() -> void:
	var s: GDScript = load("res://tools/opus/o123/run_node.gd")
	if s == null or not s.can_instantiate():
		push_error("[o123] driver failed to load")
		quit(2)
		return
	root.add_child.call_deferred(s.new())
