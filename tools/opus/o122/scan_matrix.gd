extends SceneTree
## O122 entry point: godot --headless --path . -s res://tools/opus/o122/scan_matrix.gd -- --save-dir=o122 --o122-out=F
## The driver (scan_matrix_node.gd) names autoloads, so it is loaded only after they exist.


func _initialize() -> void:
	var n: Node = (load("res://tools/opus/o122/scan_matrix_node.gd") as GDScript).new()
	root.add_child.call_deferred(n)
