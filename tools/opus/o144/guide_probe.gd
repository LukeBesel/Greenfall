extends SceneTree
## O144 probe (dev only, never in startup). Boots Verdance (Bellford, the Wend) and runs guide_driver.gd:
## from a grid of start points on both banks, follow the guide (beam target, route badge heading, compass
## bend) and compare the walked length with the shortest traversable path to where the guide ends, for one
## story state; --o144-phase=make saves the state, --o144-phase=load Continues it and compares.
## godot --headless --path . -s res://tools/opus/o144/guide_probe.gd -- [--fresh] --orbit --no-intro --save-dir=NAME --o144-state=S1..S5 --o144-phase=make|load

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var sc := load("res://tools/opus/o144/guide_driver.gd") as GDScript
		if sc == null or not sc.can_instantiate():
			print("[o144] FAIL driver did not compile")
			quit(1)
			return false
		var d: Node = sc.new()
		root.add_child(d)
	return false
