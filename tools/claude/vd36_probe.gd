extends SceneTree
## [VD36, issue #98] The closest pair of parked vehicles in each of the ten Verdance towns:
## rotated bumper gaps and whether Lumi (carrying a bale) can pass between them
## (docs/qa/claude/vd36.md). One load, the rocket hops through the towns:
##   godot --headless --path . -s res://tools/claude/vd36_probe.gd -- --fresh --orbit --no-intro --orbit-hop=1,2,3,4,5,6,7,8,9 --hop-skip


func _initialize() -> void:
	var steps: Node = (load("res://tools/claude/vd36_steps.gd") as GDScript).new()
	steps.name = "VD36Steps"
	root.add_child(steps)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
