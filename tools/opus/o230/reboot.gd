extends SceneTree
## [O230] Entry: boots the real game (scenes/boot.tscn) and adds tools/opus/o230/driver.gd once the
## autoloads exist (a -s script is compiled before them, so it names no game class itself).
##   write: godot --headless --path . -s res://tools/opus/o230/reboot.gd -- --fresh --orbit --no-intro \
##            --orbit-sled=1 --save-dir=o230_K --o230-phase=write --o230-case=K
##   read:  godot --headless --path . -s res://tools/opus/o230/reboot.gd -- --orbit --no-intro \
##            --save-dir=o230_K --o230-phase=read --o230-case=K
## See tools/opus/o230/run.sh.


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/boot.tscn")
	_go.call_deferred()


func _go() -> void:
	var d: Node = (load("res://tools/opus/o230/driver.gd") as GDScript).new()
	d.name = "O230Driver"
	root.add_child(d)
	d.call("start")
