extends SceneTree
## O009 probe (dev only, never in startup): the Homeward ending, interrupted and reloaded.
## Phase "kill": boots on a Verdance save at the Landing Yard with --orbit-home (drive Mk VII, last
## seed; the driver calls launch_home once home_ready) and kills the process (OS.kill, no quit save) at --o009-kill=
## takeoff | space | vault | done | credits | never. Phase "inspect" (--o009-inspect) boots the
## same save without dev hooks and prints the state Continue leaves, then tries the launch again.
## godot --headless --path . -s res://tools/opus/o009/ending_probe.gd -- --orbit --no-intro --save-dir=NAME --orbit-home --home-pct=verdance:1,ochre:1,tidewell:1,rime:1,anvil:1 --o009-kill=space
## godot --headless --path . -s res://tools/opus/o009/ending_probe.gd -- --orbit --no-intro --save-dir=NAME --o009-inspect

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o009/ending_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
