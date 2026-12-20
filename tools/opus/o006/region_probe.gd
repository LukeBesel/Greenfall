extends SceneTree
## O006 probe (dev only, never in startup). Boots the real game on a save where every planet
## has been landed on (--walk-planets --walk-planets-all), flies a route with the production
## launch path (region_driver.gd) and prints, on each planet, how the survey's land cells split
## between home + main-path hub regions and optional hub regions (SiteManager.region_counts,
## live_counts), against the planet's leave gate.
## godot --headless --path . -s res://tools/opus/o006/region_probe.gd -- --orbit --no-intro --save-dir=NAME --o006-route=1,2,3,4,0
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o006/region_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
