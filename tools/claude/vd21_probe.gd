extends SceneTree
## VD21 (issue #98): boots the game and hands over to vd21_steps.gd (a -s script cannot name
## autoloads). Modes (--vd21-mode=):
##   control: a paid Scoopie order from the queue with a Haul Bug and a Skimmer queued behind it,
##            run uninterrupted to three deliveries.
##   save:    the same to the Scoopie's halfway point, SaveManager.save_game(), then the weights
##            are changed (multibot 9, the rest 0) and the process quits without saving again.
##   load:    (no --fresh, same --save-dir) the first playable frame (wallet, timer, queue,
##            weights), then the three deliveries.
## Run (headless):
##   godot --headless --path . -s res://tools/claude/vd21_probe.gd -- --fresh --orbit --no-intro \
##     --fabricator --fabricator-build --save-dir=vd21 --vd21-mode=control|save
##   godot --headless --path . -s res://tools/claude/vd21_probe.gd -- --orbit --no-intro \
##     --fabricator --save-dir=vd21 --vd21-mode=load
## Prints [vd21] lines and PASS / FAIL.


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd21_steps.gd") as GDScript).new()
	steps.call("run", self)
