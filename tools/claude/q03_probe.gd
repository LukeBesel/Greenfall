extends SceneTree
## Q03 (issue #98): occluded interact prompts and camera clipping on a loop round every station of
## the busiest restored bases. This file only boots the game and hands over to q03_steps.gd (a -s
## script cannot name autoloads; the steps script is loaded once they exist).
## Run (headless):
##   godot --headless --path . -s res://tools/claude/q03_probe.gd -- --fresh --orbit --no-intro --hop-skip \
##     [--orbit-planet=ochre] --q03-hubs=0,9,7|all [--q03-census] [--q03-angles=8] [--q03-yaws=4]
## `--q03-census`: restore each hub and count what stands round it (no loop). Prints [q03] lines.


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/q03_steps.gd") as GDScript).new()
	steps.call("run", self)
