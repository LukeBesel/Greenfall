extends SceneTree
## Prints this project's user:// folder (for tools/claude/vd29_run.sh).
func _initialize() -> void:
	print("USERDIR " + ProjectSettings.globalize_path("user://"))
	quit(0)
