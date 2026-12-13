extends SceneTree
## VD41 (issue #98): the play camera at Stack Works (hub 4): face the wake console, hop under the
## nearest bus shelter, then back away; clipped views and a stuck short camera arm.
## Run (headless): godot --headless --path . -s res://tools/claude/vd41_probe.gd -- --fresh --orbit --no-intro --orbit-hop=4 --hop-skip


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd41_steps.gd") as GDScript).new()
	steps.call("run", self)
