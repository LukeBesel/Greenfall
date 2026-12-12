extends SceneTree
## VD28 (issue #98): loaded Haul Bugs on their way to the home depot while Lumi leaves by rocket hop
## and comes back, against a no-trip control (start yard, Verdance). Boots the game, then hands over
## to vd28_steps.gd (a -s script cannot name autoloads).
## Run (headless):
##   control: godot --headless --path . -s res://tools/claude/vd28_probe.gd -- --fresh --orbit --no-intro --hop-skip
##   trip:    the same with --vd28-trip [--vd28-away=40] [--vd28-hub=1]


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd28_steps.gd") as GDScript).new()
	steps.call("run", self)
