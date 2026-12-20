extends SceneTree
## O073 probe (dev only). See driver.gd.
## godot --headless --path . -s res://tools/opus/o073/probe.gd -- --fresh --orbit --no-intro --o073-planet=K (0..4)


var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o073/driver.gd") as GDScript).new()
		d.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(d)
	return false
