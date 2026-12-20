extends SceneTree
## O138 probe (dev only, never in startup): replay an ending on a finished profile, then let
## profile 2 start a new campaign in the same process. Lines: [o138] ...
## make:   godot --headless --path . -s res://tools/opus/o138/replay_probe.gd -- --fresh --orbit --no-intro --save-dir=o138 --orbit-home --home-pct=verdance:1,ochre:1,tidewell:1,rime:1,anvil:1 --o138=make
## replay: godot --headless --path . -s res://tools/opus/o138/replay_probe.gd -- --orbit --no-intro --save-dir=o138 --o138=replay

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		root.add_child((load("res://tools/opus/o138/replay_driver.gd") as GDScript).new())
	return false
