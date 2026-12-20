extends SceneTree
## O068 probe (dev only, never in startup). Boots the real game; deliver_driver.gd does the run.
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o068/deliver_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
