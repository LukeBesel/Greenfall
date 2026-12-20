extends SceneTree
## O192 fresh-process driver. Usage (isolated XDG dirs!):
##   godot --headless --audio-driver Dummy --path . -s res://tools/opus/o192/fresh.gd -- --save-dir=o192 --phase=<seed|save|kill|close|wait_kill|check>
## The work is in fresh_node.gd, loaded at runtime so autoloads resolve.

func _initialize() -> void:
	var n: Node = (load("res://tools/opus/o192/fresh_node.gd") as GDScript).new()
	root.add_child.call_deferred(n)
