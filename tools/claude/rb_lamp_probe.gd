extends SceneTree
## Recheck 56b (part b): Lumi's lamp by day and night, and the world look's night_dark (Q12 faults 1/2), headless.
## godot --headless --path . -s res://tools/claude/rb_lamp_probe.gd -- --fresh --orbit --no-intro [--orbit-planet=X | --planet-start=X]


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted


func _go() -> void:
	steps = (load("res://tools/claude/rb_lamp_steps.gd") as GDScript).new()
	steps.call("run", self)
