extends SceneTree
## [VD37, issue #98] Per town (each Verdance town has its own layout seed): street crossings and
## stop lines against the parked wrecks' corners, fresh and after reload (docs/qa/claude/vd37.md).
##   fresh: godot --headless --path . -s res://tools/claude/vd37_probe.gd -- --fresh --orbit --no-intro --save-dir=vd37c --vd37=fresh --orbit-hop=1,2,3,4,5,6,7,8,9 --hop-skip
##   save (no hops: a save is refused while the rocket is in flight): godot --headless --path . -s res://tools/claude/vd37_probe.gd -- --fresh --orbit --no-intro --save-dir=vd37c --vd37=save
##   reload: godot --headless --path . -s res://tools/claude/vd37_probe.gd -- --orbit --no-intro --save-dir=vd37c --vd37=reload --orbit-hop=1,2,3,4,5,6,7,8,9 --hop-skip


func _initialize() -> void:
	var steps: Node = (load("res://tools/claude/vd37_steps.gd") as GDScript).new()
	steps.name = "VD37Steps"
	root.add_child(steps)
	steps.call("pre")
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
