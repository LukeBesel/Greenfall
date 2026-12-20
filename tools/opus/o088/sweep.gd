extends SceneTree
## [O088] Entry: boots the real game (scenes/boot.tscn) and adds tools/opus/o088/driver.gd once the
## autoloads exist (a -s script is compiled before them, so it names no game class itself).
## godot --headless --path . -s res://tools/opus/o088/sweep.gd -- --fresh --orbit --no-intro \
##   --orbit-sled=1 --o088-seed=88 --o088-n=40 [--o088-fix] [--o088-only=wall,pen]


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/boot.tscn")
	_go.call_deferred()


func _go() -> void:
	var d: Node = (load("res://tools/opus/o088/driver.gd") as GDScript).new()
	d.name = "O088Driver"
	root.add_child(d)
	d.call("start")
