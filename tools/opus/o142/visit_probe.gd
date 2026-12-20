extends SceneTree
## O142 probe (dev only, never in startup). Boots the real game on a save where every planet has
## been landed on and runs visit_driver.gd: on each planet, every optional town is visited before
## its nearest main landmark and every "next destination" the game shows is read.
## godot --headless --path . -s res://tools/opus/o142/visit_probe.gd -- --orbit --no-intro --save-dir=NAME --o142-route=1,2,3,4

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o142/visit_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
