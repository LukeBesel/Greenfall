extends SceneTree
## O064 probe (dev only, never in startup). Boots the real game, then rime_driver.gd reads the live
## Rime globe after a rocket-style arrival (--planet-start=rime: CradleMode.boot as travel_to_planet).
## godot --headless --path . -s res://tools/opus/o064/rime_probe.gd -- --fresh --orbit --no-intro --planet-start=rime --save-dir=o064
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o064/rime_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
