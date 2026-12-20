extends SceneTree
## O012 entry point: godot --headless --path . -s res://tools/opus/o012/matrix.gd -- --save-dir=o012 --o012-out=F
## The driver (matrix_node.gd) names autoloads, so it is loaded only after they exist.


func _initialize() -> void:
	var n: Node = (load("res://tools/opus/o012/matrix_node.gd") as GDScript).new()
	root.add_child.call_deferred(n)
