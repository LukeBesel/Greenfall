extends SceneTree
## O074 probe (dev only, never in startup). Boots the real game; driver.gd then drops every
## message the bar would show (subtitles off + the bar's queue and line wiped every frame) and
## walks the Verdance card chain, checking the card's own title/why/hint at each step.
## godot --headless --path . -s res://tools/opus/o074/probe.gd -- --fresh --orbit --no-intro

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o074/driver.gd") as GDScript).new()
		d.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(d)
	return false
