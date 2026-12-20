extends SceneTree
## O136 probe (dev only, never in startup): the last seed, planted with the real bed handler
## (HomewardDirector._use_bed, the E press), then a cold kill (OS.kill, no quit save) at
## --o136-kill= planted | autosaved | goalpaid | pressed | never, before the ending sets "done".
## Phase "inspect" (--o136-inspect) boots the same save without dev hooks (Continue), prints
## the state, presses the bed again (plant or launch) and lets the ending run to its end.
## godot --headless --path . -s res://tools/opus/o136/seed_probe.gd -- --orbit --no-intro --save-dir=NAME --drive=7 --home-pct=verdance:1,ochre:1,tidewell:1,rime:1,anvil:1 --o136-kill=planted
## godot --headless --path . -s res://tools/opus/o136/seed_probe.gd -- --orbit --no-intro --save-dir=NAME --o136-inspect

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o136/seed_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
