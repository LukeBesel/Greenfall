extends SceneTree
## O008 probe (dev only, never in startup). Boots the real game on a save where every planet has
## been landed on, flies --o008-route, and on each planet measures the land Lumi can walk on with
## no vehicle and no Hover Jets (Patch._water_at: water hexes stop him unless hover_water; the
## repaired Wend Bridge deck is land): connected land components over SphereGrid.neighbors, and
## for every hub and the rocket's site whether it shares home's component, with the walk length.
## godot --headless --path . -s res://tools/opus/o008/walk_probe.gd -- --orbit --no-intro --save-dir=NAME --o008-route=1,2,3,4,0

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o008/walk_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
