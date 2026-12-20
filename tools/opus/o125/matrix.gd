extends SceneTree
## O125 entry point: godot --headless --path . -s res://tools/opus/o125/matrix.gd -- --save-dir=o125 --o125-out=F
## The driver (matrix_node.gd) names autoloads, so it is loaded only after they exist.


func _initialize() -> void:
	var n: Node = (load("res://tools/opus/o125/matrix_node.gd") as GDScript).new()
	root.add_child.call_deferred(n)
