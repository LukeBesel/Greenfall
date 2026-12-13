extends SceneTree
## VD27 (issue #98): a claimed crew bale moved during a Haul Bug's pickup (start yard, Verdance).
## Boots the game, then hands over to vd27_steps.gd (a -s script cannot name autoloads).
## Run (headless): godot --headless --path . -s res://tools/claude/vd27_probe.gd -- --fresh --orbit --no-intro
## Options: --vd27-races=8 (race trials), --vd27-haulers=2, --vd27-only=control,nudge,shove,carry,race


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd27_steps.gd") as GDScript).new()
	steps.call("run", self)
