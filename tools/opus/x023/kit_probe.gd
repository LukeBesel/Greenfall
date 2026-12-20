extends SceneTree
## X023 probe (dev only, never in startup). Boots the real game on a save made by
## --walk-planets --walk-planets-all, then kit_driver.gd flies to Rime with the production
## launch path (HomewardDirector.launch_planet) and checks what the over-cap arrival kit does.
## Run 1: godot --headless --path . -s res://tools/opus/x023/kit_probe.gd -- --orbit --no-intro --save-dir=NAME --x023-phase=play [--x023-stay=130]
## Run 2 (Continue): same with --x023-phase=continue (compares with the ledger run 1 wrote).

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		root.add_child((load("res://tools/opus/x023/kit_driver.gd") as GDScript).new())
	return false
