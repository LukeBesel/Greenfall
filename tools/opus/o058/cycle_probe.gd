extends SceneTree
## O058 probe (dev only, never in startup). Boots the real game through the title and loops
## title -> Continue -> play -> pause -> settings -> back -> resume -> pause -> Quit (to title)
## with the production calls, and samples leak counters at each title and each settled arrival.
## godot --headless --path . -s res://tools/opus/o058/cycle_probe.gd -- --menu=round-continue --no-intro --save-dir=o058 --o058-cycles=8
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 5:
		var d: Node = (load("res://tools/opus/o058/cycle_driver.gd") as GDScript).new()
		d.name = "O058Driver"
		d.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(d)
	return false
