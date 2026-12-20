extends SceneTree
## O256-O260 probe (dev only, never in startup). Boots the real game on a save where every planet
## has been landed on and runs return_driver.gd (Verdance's later-planet tools: never leaving vs
## returning after each tool vs one return after all four).
## godot --headless --path . -s res://tools/opus/o256/return_probe.gd -- --orbit --no-intro --save-dir=NAME --o256-mode=NEVER|EACH|ONCE|LATE

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var s: GDScript = load("res://tools/opus/o256/return_driver.gd") as GDScript
		if s == null or not s.can_instantiate():
			print("[o256] FAIL driver does not compile")
			quit(1)
			return false
		root.add_child(s.new())
	return false
