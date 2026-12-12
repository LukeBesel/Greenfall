extends SceneTree
## VD30 (issue #98): reachability from the depot to the workbench and the Bot Bay with the Bot
## Fabricator present (start yard, Verdance). Boots the game, then hands over to vd30_steps.gd
## (a -s script cannot name autoloads; the steps script is loaded once they exist).
## Run (headless; the Fabricator unlock on Verdance is SIMULATED with the dev switches):
##   godot --headless --path . -s res://tools/claude/vd30_probe.gd -- --fresh --orbit --no-intro --fabricator --fabricator-build
## Control (no Fabricator): the same without --fabricator --fabricator-build.
## Options: --vd30-no-walk (map only), --vd30-dirs=8 (walk-in directions per station).


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd30_steps.gd") as GDScript).new()
	steps.call("run", self)
