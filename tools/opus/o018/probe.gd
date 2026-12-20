extends SceneTree
## O018 entry: `godot --headless --path . -s res://tools/opus/o018/probe.gd -- --save-dir=NAME --o018-seq=1,2,3 --o018-out=F`
## Plays the profiles in --o018-seq one after another in this one process, the way a player
## does from the title (profile, Continue, play, pause menu "Quit to title"), and writes a
## fingerprint of every autoload and every class's static variables at each stop.
## The driver names autoloads, so it is loaded once they exist.


func _initialize() -> void:
	var n: Node = (load("res://tools/opus/o018/probe_node.gd") as GDScript).new()
	n.name = "O018Probe"
	root.add_child.call_deferred(n)
