extends SceneTree
## O080 probe (dev only, never in startup). Boots the real game on a save where every planet has
## been landed on (see docs/opus/O080.md), flies --o080-route, and on each planet stands Lumi on
## every base's pad in turn with an empty local wallet (every currency 0, empty chest, no bales),
## then reads what the real Objectives code tells him there: the card (current()), the hint line
## (situation_hint), the guide beam (waypoint_target / guide_target) and where it stands, and the
## walk to it over land (O008's hex BFS). One [o080] row per planet and base.
## godot --headless --path . -s res://tools/opus/o080/probe.gd -- --orbit --no-intro --save-dir=NAME --o080-route=1,2,3,4,0

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o080/driver.gd") as GDScript).new()
		root.add_child(d)
	return false
