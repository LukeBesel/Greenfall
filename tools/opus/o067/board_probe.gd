extends SceneTree
## O067 probe (dev only, never in startup). Boots the real game, then board_driver.gd flies to the
## Anvil quarry hubs (Slagback, site 4; Blackglass Cut, site 16) with the production hop and checks
## the rocket's boarding interaction from every angle: a ground-grid scan round the parked ship
## (Lumi's own collision box and mask, the ship's solid included, flood-filled from the step-off
## spot) and real keyboard walks in from 16 headings that end with a real E press.
## Fresh:    godot --headless --path . -s res://tools/opus/o067/board_probe.gd -- --fresh --planet-start=anvil --orbit --no-intro --save-dir=o067 --o067-sites=4,16
## Continue: same without --fresh / --planet-start (loads the save in --save-dir; see docs/opus/O067.md).
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o067/board_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
