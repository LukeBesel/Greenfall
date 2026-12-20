extends SceneTree
## O200 probe (dev only, never in startup). Boots the real game (scenes/boot.tscn) on a copy of a
## save made by --fresh --orbit --no-intro --walk-planets --walk-planets-all, then hint_driver.gd
## flies a route with HomewardDirector.launch_planet and, after each touchdown, empties the local
## wallet and Parts and records what the objective card and hint line show while Lumi stands idle.
## Pattern from tools/opus/o005/return_probe.gd (opus/O005-6762a034, ab58f5e).
##   godot --headless --path . -s res://tools/opus/o200/hint_probe.gd -- --orbit --no-intro --save-dir=NAME \
##       --o200-route=1,2,3,4 --o200-idle=180
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o200/hint_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
