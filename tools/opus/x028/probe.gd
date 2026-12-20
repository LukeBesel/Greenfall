extends SceneTree
## [X028, from X001/O222] Entry: boots the real game (scenes/boot.tscn) and adds tools/opus/x028/driver.gd once the
## autoloads exist (a -s script is compiled before them, so it names no game class itself).


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/boot.tscn")
	_go.call_deferred()


func _go() -> void:
	var d: Node = (load("res://tools/opus/x028/driver.gd") as GDScript).new()
	d.name = "X028Driver"
	root.add_child(d)
	d.call("start")
