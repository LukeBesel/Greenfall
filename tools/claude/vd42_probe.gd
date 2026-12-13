extends SceneTree
## VD42 (issue #98): the bale station controls in the workbench at 720p and the largest interface scale,
## in Japanese and German, driven by joypad events only. Clipped prices, unreachable Buy Max.
## Run (headless): godot --headless --path . -s res://tools/claude/vd42_probe.gd -- --fresh --orbit --no-intro --stations --route=2 --ui-scale=1.5 --locale=ja


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd42_steps.gd") as GDScript).new()
	steps.call("run", self)
