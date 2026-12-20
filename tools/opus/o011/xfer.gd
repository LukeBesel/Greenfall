extends SceneTree
## O011 entry point for `godot --headless --path . -s res://tools/opus/o011/xfer.gd -- ...`.
## The driver itself (xfer_node.gd) names autoloads, so it is loaded only after they exist.


func _initialize() -> void:
	var n: Node = (load("res://tools/opus/o011/xfer_node.gd") as GDScript).new()
	root.add_child.call_deferred(n)
