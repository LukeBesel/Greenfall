extends SceneTree
## [VD31] Haulers at save vs load (docs/qa/claude/vd31.md). Adds tools/claude/vd31_steps.gd to the
## root before the game's main scene starts, so it watches from the very first frame.
##   save: godot --headless --path . -s res://tools/claude/vd31_probe.gd -- --fresh --orbit --no-intro --save-dir=vd31 --vd31=save [--time-scale=4]
##   load: godot --headless --path . -s res://tools/claude/vd31_probe.gd -- --orbit --no-intro --save-dir=vd31 --vd31=load [--time-scale=4]


func _initialize() -> void:
	var steps: Node = (load("res://tools/claude/vd31_steps.gd") as GDScript).new()
	steps.name = "VD31Steps"
	root.add_child(steps)
	steps.call("pre")
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
