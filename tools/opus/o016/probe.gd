extends SceneTree
## O016 probe (dev only, never in startup). Boots the real game on a save where every planet
## was visited (--walk-planets --walk-planets-all), then driver.gd sets up one robot purchase
## state at planet HOME, flies the production interplanet launch path to AWAY and back, and
## reconciles the wallet, Parts, crew and order books against an independent ledger.
## godot --headless --path . -s res://tools/opus/o016/probe.gd -- --orbit --no-intro --save-dir=NAME --o016-case=CASE [--o016-home=2 --o016-away=3]
## CASE: building | ready | released | fab_finish | fab_pay
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o016/driver.gd") as GDScript).new()
		d.name = "O016Driver"
		root.add_child(d)
	return false
