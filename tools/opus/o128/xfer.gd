extends SceneTree
## O128 entry point for `godot --headless --path . -s res://tools/opus/o128/xfer.gd -- ...`.
## The driver (xfer_node.gd) names autoloads, so it is loaded only after they exist.
## Pattern from tools/opus/o011/xfer.gd (O011 worker).


func _initialize() -> void:
	var n: Node = (load("res://tools/opus/o128/xfer_node.gd") as GDScript).new()
	root.add_child.call_deferred(n)
