extends SceneTree
## [Q05] Profiling probe (docs/qa/claude/q05.md). Loads the game, then tools/claude/q05_steps.gd.
##   godot --headless --path . -s res://tools/claude/q05_probe.gd -- --fresh --orbit --no-intro --bench --bench-late --q05=bench
##   ... -- --fresh --orbit --no-intro --hop-skip --hitch --q05=land --q05-hubs=1,2,3 [--q05-crew=26] [--q05-far-crew=8]


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


func _go() -> void:
	var steps: Node = (load("res://tools/claude/q05_steps.gd") as GDScript).new()
	steps.name = "Q05Steps"
	root.add_child(steps)
