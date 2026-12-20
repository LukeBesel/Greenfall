extends SceneTree
## O070 probe (dev only, never in startup). Boots the real game on a copy of the save that
## --walk-planets --walk-planets-all leaves (every planet visited, the last landing on Anvil), then
## circuit_driver.gd finishes Anvil and flies a full return circuit with the production launch
## (HomewardDirector.launch_planet). On each landing it cleans every counted land cell, waits for
## the director's own survey record and prints times, credit, caps, tools and the card.
## godot --headless --path . -s res://tools/opus/x029/circuit_probe.gd -- --orbit --no-intro --save-dir=NAME --o070-route=3,2,1,0
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/x029/circuit_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
