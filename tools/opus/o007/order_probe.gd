extends SceneTree
## O007 probe (dev only, never in startup). Boots the real game on a save where every planet has
## been landed on, flies --o007-route, and on each planet replays one out-of-order hub script
## (order_driver.gd) with the production HubPurpose._enter / HubPurpose.wake(i, free) calls,
## sampling the story card (Objectives.current, progress, flight_destination) and the local hub
## card after every action.
## godot --headless --path . -s res://tools/opus/o007/order_probe.gd -- --orbit --no-intro --save-dir=NAME --o007-route=1,2,3,4 --o007-seq=skip --o007-mode=pre

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o007/order_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
