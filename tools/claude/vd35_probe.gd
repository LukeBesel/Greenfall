extends SceneTree
## [VD35, issue #98] A Haul Bug queued behind a paid Scoopie, the Crew shuttle switched on with the
## wallet one Part below what the queued Haul Bug needs on top of the protected reserve. Compares the
## charge the Bot Bay shows with the next two debits and the delivery names (docs/qa/claude/vd35.md).
##   godot --headless --path . -s res://tools/claude/vd35_probe.gd -- --fresh --orbit --no-intro --save-dir=vd35 --time-scale=4
## Add --vd35-short=reserve to put the wallet one Part below the reserve itself instead.


func _initialize() -> void:
	var steps: Node = (load("res://tools/claude/vd35_steps.gd") as GDScript).new()
	steps.name = "VD35Steps"
	root.add_child(steps)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
