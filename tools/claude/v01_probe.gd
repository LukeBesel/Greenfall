extends SceneTree
## Issue 98 V01 capture / check probe (Signal Heights' dome). Loads the game's main scene, then runs
## tools/claude/v01_steps.gd. See that file for the flags and the views.

func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_go.call_deferred()


var steps: RefCounted  # kept: the steps' coroutine dies with its object


func _go() -> void:
	steps = (load("res://tools/claude/v01_steps.gd") as GDScript).new()
	steps.call("run", self)
