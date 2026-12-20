extends SceneTree
## [O130] Entry point (pattern from tools/opus/o012/matrix.gd): godot --headless --path . -s res://tools/opus/o130/matrix.gd -- --save-dir=o130 --o130-out=F
## The driver (matrix_node.gd) names autoloads, so it is loaded only after they exist.


func _initialize() -> void:
	var n: Node = (load("res://tools/opus/o130/matrix_node.gd") as GDScript).new()
	root.add_child.call_deferred(n)
