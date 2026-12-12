extends SceneTree
## VD24 (issue #98): where the Bot Fabricator's deliveries go with three yards staged (an unpaired
## Haul Bug, an unpaired Scoopie, a full crew). Boots the game, then hands over to vd24_steps.gd.
## Run (headless; the Fabricator unlock on Verdance is SIMULATED):
##   godot --headless --path . -s res://tools/claude/vd24_probe.gd -- --fresh --orbit --no-intro --fabricator --fabricator-build


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd24_steps.gd") as GDScript).new()
	steps.call("run", self)
