extends SceneTree
## C266 block harness (dev only, never in startup). Boots the real game (scenes/boot.tscn), then
## loads driver.gd once autoloads exist. Scenario chosen by --c266=<case> (see driver.gd).
## godot --headless --path . -s res://tools/claude2/c266/probe.gd -- --fresh --orbit --no-intro --planet-start=rime --save-dir=c266 --c266=walk

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/claude2/c266/driver.gd") as GDScript).new()
		d.name = "C266Driver"
		root.add_child(d)
	return false
