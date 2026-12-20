extends SceneTree
## O020 entry: `godot --headless --path . -s res://tools/opus/o020/cycle.gd -- --save-dir=NAME [--o020-n=100] [--o020-out=F]`
## Loads the profile's current world from a real save (an autoplay run's, say), then saves and
## loads it N times through SaveManager. The driver names autoloads, so it loads after they exist.


func _initialize() -> void:
	var n: Node = (load("res://tools/opus/o020/cycle_node.gd") as GDScript).new()
	root.add_child.call_deferred(n)
