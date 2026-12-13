extends SceneTree
## VD40 (issue #98): every vending machine ("The Last Can") on Verdance: its pickup approaches against
## parked vehicles, posts and the road; every hub's collectible coordinates; the saved discovery flag.
## Boots the game, then hands over to vd40_steps.gd (a -s script cannot name autoloads).
## Run (headless): godot --headless --path . -s res://tools/claude/vd40_probe.gd -- --fresh --orbit --no-intro --hop-skip
## Options: --vd40-hubs=0,3 (default: every hub whose seeded pick holds the vending egg),
##          --vd40-press (press E for real at the first machine, then --save-dir=NAME saves),
##          --vd40-load (no --fresh: report the flag and the machine after Continue)


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd40_steps.gd") as GDScript).new()
	steps.call("run", self)
