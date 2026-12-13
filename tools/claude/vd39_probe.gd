extends SceneTree
## [VD39, issue #98] A personal sale and two remote crew deliveries on the same income tick:
## wallet, earned totals, income / crew-sale history, yard shift logs and hire affordability,
## live and after reload (docs/qa/claude/vd39.md).
##   save: godot --headless --path . -s res://tools/claude/vd39_probe.gd -- --fresh --orbit --no-intro --save-dir=vd39c --vd39=save
##   load: godot --headless --path . -s res://tools/claude/vd39_probe.gd -- --orbit --no-intro --save-dir=vd39c --vd39=load


func _initialize() -> void:
	var steps: Node = (load("res://tools/claude/vd39_steps.gd") as GDScript).new()
	steps.name = "VD39Steps"
	root.add_child(steps)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
