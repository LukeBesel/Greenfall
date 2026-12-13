extends SceneTree
## VD43 (issue #98): parked wrecks' wheels and road contact, repaired against stripped, at a kerb and
## in a driveway. Run (headless): godot --headless --path . -s res://tools/claude/vd43_probe.gd -- --fresh --orbit --no-intro
## Rendered frames: add --vd43-shots=DIR (xvfb-run ... --rendering-driver opengl3 --resolution 960x540 --quality=0).


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd43_steps.gd") as GDScript).new()
	steps.call("run", self)
