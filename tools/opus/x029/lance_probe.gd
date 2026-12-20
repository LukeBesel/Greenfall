extends SceneTree
## X029 probe (dev only). Boots the real game on a copy of the --walk-planets-all save (last landing
## Anvil), then lance_driver.gd finishes Anvil (Heat Core by the director's own survey), flies to
## Rime with HomewardDirector.launch_planet and reads what the rocket lists before and after the
## Thermal Lance is researched there.
## godot --headless --path . -s res://tools/opus/x029/lance_probe.gd -- --orbit --no-intro --save-dir=NAME

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		root.add_child((load("res://tools/opus/x029/lance_driver.gd") as GDScript).new())
	return false
