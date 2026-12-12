extends SceneTree
## VD20 (issue #98): boots the game and hands over to vd20_steps.gd (a -s script cannot name
## autoloads; the steps script is loaded once they exist). Modes (--vd20-mode=):
##   live: fill the fleet to cap - 1 (simulated, free), let a paid Fabricator order reach half,
##         build the last slot at the workbench (SphereFleet.build), watch the order finish, then
##         free slots by hand (simulated) and watch the next order.
##   save: the same up to the bench build, then SaveManager.save_game() and quit.
##   load: (no --fresh, same --save-dir) logs crew size, wallet and the Fabricator's order on every
##         frame from the first one the crew exists, then watches the order finish.
## Run (headless):
##   godot --headless --path . -s res://tools/claude/vd20_probe.gd -- --fresh --orbit --no-intro \
##     --fabricator --fabricator-build --save-dir=vd20 --vd20-mode=live|save
##   godot --headless --path . -s res://tools/claude/vd20_probe.gd -- --orbit --no-intro \
##     --fabricator --save-dir=vd20 --vd20-mode=load
## Prints [vd20] lines and PASS / FAIL.


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd20_steps.gd") as GDScript).new()
	steps.call("run", self)
