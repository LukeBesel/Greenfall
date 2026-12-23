extends SceneTree
## [tw-sea] Dev entry for Tidewell's outskirts while the shared globe code has no caller for
## planet/planets/tidewell/hooks.gd yet: starts the game as usual and calls
## hooks.outskirts(host, ctx) once the globe is ready, with the ctx the real caller will pass.
##
##   godot [--headless] --path . -s res://tools/tw_outskirts_preview.gd -- --tw-outskirts \
##       --fresh --save-dir=NAME --planet-start=tidewell --orbit-planet=tidewell --no-intro ...
##   --tw-goto=KIND[,back_m[,side_m[,up_m]]]  stand Lumi by the nearest piece of that kind
##                                (outskirts_plan.gd NAMES: track, buoy, shack, pier, rig, ...)
##   --tw-clean=M                 clean every hex within M metres of Lumi (the restored look)
##   --tw-eye=back,side,up       with --tw-goto: a free camera on the piece instead of the play camera
##   --tw-tour="KIND,back,side,up,eye_back,eye_side,eye_up[,clean_m];..." --tw-tour-dir=/abs/dir
##                                goes to each piece, saves DIR/<n>_<kind>.png, quits after the last
##   --tw-report[=S]              [tw-outskirts] lines: counts per kind in view, timings, checks
## If the real caller already made a "TideOutskirts" node, this only adds the dev flags to it.
## (This file is only the bootstrap: a -s script is compiled before the autoloads exist, so the
## work is in tools/tw_outskirts_dev.gd, loaded once the game is up.)


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	if "--tw-outskirts" in OS.get_cmdline_user_args():
		_attach.call_deferred()


func _attach() -> void:
	var dev: Node = (load("res://tools/tw_outskirts_dev.gd") as GDScript).new()
	dev.name = "TwOutskirtsDev"
	root.add_child(dev)
