extends SceneTree
## O029 real-game probe (dev only, never in startup). Boots scenes/boot.tscn, then
## kit_driver.gd flies a route between campaign planets with Homeward.travel_to_planet
## after a pad save (the same order as OrbitSites._begin_launch; the hop animation and
## SystemMap gates are skipped) and prints, at every touchdown, the kit ledger:
## Parts, local money, robots in the globe crew (and how many are kit "Heir-" robots),
## the kit flags and the research count.
## godot --headless --path . -s res://tools/opus/o029/kit_probe.gd -- --fresh --orbit --no-intro --save-dir=NAME --o029-route=1,0,1
## --o029-title: boot to the title instead (leave out --orbit) and press Continue, as a player does.
## --o029-crash-after-travel: quit right after the last hop, before the touchdown save.
## --o029-parts=N: set Parts to N at the first touchdown (a known balance to follow).
## (a second run without --fresh continues the same save, as Continue does).
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o029/kit_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
