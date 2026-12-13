extends SceneTree
## VD32 (issue #98): one Scoopie funded from three sales, then the Bot Bay pressed twice with two bales in hand.
## Boots the game, then hands over to vd32_steps.gd (a -s script cannot name autoloads).
## Run (headless): godot --headless --path . -s res://tools/claude/vd32_probe.gd -- --fresh --orbit --no-intro


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd32_steps.gd") as GDScript).new()
	steps.call("run", self)
