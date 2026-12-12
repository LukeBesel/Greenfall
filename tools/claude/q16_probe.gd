extends SceneTree
## [claude Q16] Site cost by restoration state: meshes, surfaces (about one draw call each),
## multimesh instances, unique materials, lights and particles for every hub site of a planet at
## broken (level 1, restoration 0), repairing (level 3, 0.5) and restored (level 5, 1.0).
## Run (headless, no rendering needed):
##   godot --headless --path . -s res://tools/claude/q16_probe.gd -- --fresh --orbit --no-intro [--orbit-planet=ochre] [--q16-hubs=1,2]
## Lines: "[q16] hub N <id> <state>: ...", then the largest outliers. Test only: the game is not saved.
## Issue #98 Q16; notes in docs/qa/claude/q16.md.

var _steps: RefCounted


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_go.call_deferred()


func _go() -> void:
	_steps = load("res://tools/claude/q16_steps.gd").new()
	_steps.call("run", self)
