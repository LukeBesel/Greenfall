extends SceneTree
## O187 probe (dev only, never in startup). Boots the real game; driver.gd measures where the
## Night Ferry relics (the Ferry blue paint can included) sit against every hub town and
## hinterland footprint as they register, walks Lumi to the can, and reports whether a footprint
## registered after the can was placed covers it.
## godot --headless --path . -s res://tools/opus/o187/probe.gd -- --fresh --orbit --no-intro --save-dir=o187probe

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o187/driver.gd") as GDScript).new()
		d.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(d)
	return false
