extends SceneTree
## O005 probe (dev only, never in startup). Boots the real game on a save made by
## --walk-planets --walk-planets-all (every planet just landed once, nothing repaired),
## then return_driver.gd flies a route with the production launch path
## (HomewardDirector.launch_planet -> SystemMap.launch_blocker incl. rocket_status)
## and prints every launch blocker at each landing.
## godot --headless --path . -s res://tools/opus/o005/return_probe.gd -- --orbit --no-intro --save-dir=NAME --o005-route=0,4,3
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o005/return_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
