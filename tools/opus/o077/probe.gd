extends SceneTree
## O077 probe (dev only, never in startup). Boots the real game; driver.gd pins a block beyond
## Juno's signal on Verdance, saves, flies to Ochre, checks the pin never shows there, pins and
## saves Ochre, flies back and checks the Verdance pin, its compass entry and clearing.
## godot --headless --path . -s res://tools/opus/o077/probe.gd -- --fresh --orbit --no-intro --save-dir=o077probe

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o077/driver.gd") as GDScript).new()
		d.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(d)
	return false
