extends SceneTree
## O145 probe (dev only, never in startup). Boots the real game on a save where every planet has
## been landed on and runs arrive_driver.gd: before Lumi first lands at a town, the live crew write
## finishes that town's cleanup; the first action the game then asks for is recorded.
## godot --headless --path . -s res://tools/opus/o145/arrive_probe.gd -- --orbit --no-intro --save-dir=NAME --o145-route=0,1,2,3,4 [--o145-modes=FULL,ONE,RETURN]

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o145/arrive_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
