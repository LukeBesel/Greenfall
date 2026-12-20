extends SceneTree
## O225 probe (dev only, never in startup). Boots the real game and adds ride_driver.gd.
## godot --headless --fixed-fps 60 --path . -s res://tools/opus/o225/ride_probe.gd -- --fresh --orbit --no-intro --orbit-sled=1 --o225-mode=walk|sled1|sled2|sled3 [--o225-boost=0|1] [--o225-past=700]

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var s: GDScript = load("res://tools/opus/o225/ride_driver.gd") as GDScript
		if s == null or not s.can_instantiate():
			print("[o225] FAIL driver does not compile")
			quit(1)
			return false
		root.add_child(s.new())
	return false
