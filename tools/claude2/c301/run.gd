extends SceneTree
## [C301-C305] Claude 2 controller-only driver. Starts the real game (boot scene, DevHooks args
## after `--`) and attaches the case harness (tools/claude2/c301/c2pad.gd), which plays it with
## joypad events only. New file; no production file references it.
##
##   godot --headless --path . -s res://tools/claude2/c301/run.gd -- --fresh --orbit --no-intro \
##       --save-dir=c301 --c2-case=c301
##
## Autoloads cannot be named in a -s script, so the harness is loaded at runtime.


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")
	var h: Node = (load("res://tools/claude2/c301/c2pad.gd") as GDScript).new()
	h.name = "C2Pad"
	root.add_child.call_deferred(h)
