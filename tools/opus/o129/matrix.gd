extends SceneTree
## [O129] Entry point (pattern from tools/opus/o012/matrix.gd): godot --headless --path . -s res://tools/opus/o129/matrix.gd -- --save-dir=o129 --o129-out=F
## The driver (matrix_node.gd) names autoloads, so it is loaded only after they exist.


func _initialize() -> void:
	var n: Node = (load("res://tools/opus/o129/matrix_node.gd") as GDScript).new()
	root.add_child.call_deferred(n)
