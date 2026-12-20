extends SceneTree
## O013 entry point:
##   godot --headless --fixed-fps 60 --path . -s res://tools/opus/o013/race.gd -- --save-dir=o013 \
##     --o013-out=/tmp/o013.json [--o013-from=0 --o013-to=400 --o013-step=1]
## The driver (race_node.gd) names autoloads, so it is loaded only after they exist.


func _initialize() -> void:
	var n: Node = (load("res://tools/opus/o013/race_node.gd") as GDScript).new()
	root.add_child.call_deferred(n)
