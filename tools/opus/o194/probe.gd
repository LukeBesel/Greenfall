extends SceneTree
## O194 entry (docs/opus/O194.md):
## `godot --headless --audio-driver Dummy --path . -s res://tools/opus/o194/probe.gd -- --save-dir=NAME --o194-seq=1,2,1 --o194-out=F`
## Boots the real game to the title, seeds profiles 1..3 (fixtures, see probe_node.gd), then plays
## them in --o194-seq order the way a player does (profile picker, Continue, play, pause menu
## "Quit to title"), sampling who owns music playback every frame.


func _initialize() -> void:
	var n: Node = (load("res://tools/opus/o194/probe_node.gd") as GDScript).new()
	n.name = "O194Probe"
	root.add_child.call_deferred(n)
