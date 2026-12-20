extends SceneTree
## [O222] Entry: boots the real game (scenes/boot.tscn) and adds tools/opus/o222/driver.gd once the
## autoloads exist (a -s script is compiled before them, so it names no game class itself).
## godot --headless --fixed-fps 120 --path . -s res://tools/opus/o222/probe.gd -- --fresh --orbit \
##   --no-intro --orbit-planet=ochre --orbit-time=0.5 --orbit-freeze-time --orbit-sled=1 \
##   [--o222-trips=far:sled1,far:walk] [--o222-res=0]


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/boot.tscn")
	_go.call_deferred()


func _go() -> void:
	var d: Node = (load("res://tools/opus/o222/driver.gd") as GDScript).new()
	d.name = "O222Driver"
	root.add_child(d)
	d.call("start")
