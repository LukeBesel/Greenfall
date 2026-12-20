extends SceneTree
## [X021, from X001/O222] Entry: boots the real game (scenes/boot.tscn) and adds tools/opus/x021/driver.gd once the
## autoloads exist (a -s script is compiled before them, so it names no game class itself).


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/boot.tscn")
	_go.call_deferred()


func _go() -> void:
	var gs: GDScript = load("res://tools/opus/x021/driver.gd") as GDScript
	if gs == null or not gs.can_instantiate():
		print("[x021] FAIL driver did not compile")
		quit(1)
		return
	var d: Node = gs.new()
	d.name = "X021Driver"
	root.add_child(d)
	d.call("start")
