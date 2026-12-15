extends SceneTree
## [claude Q18] Unpowered lighting leaks at hub sites: lit lights at a brand-new site, at a site
## after a nearby site is restored, and after a save and reload, on any planet.
## Run (headless; two runs for the reload check):
##   godot --headless --path . -s res://tools/claude/q18_probe.gd -- --fresh --orbit --no-intro --orbit-planet=P --save-dir=q18_P [--q18-hubs=1,2]
##   godot --headless --path . -s res://tools/claude/q18_probe.gd -- --orbit --no-intro --orbit-planet=P --save-dir=q18_P --q18-reload
## The first run checks every hub, restores one hub (level 5) and saves; the second loads that save
## and checks every hub again. Lines "[q18] ...", exit 1 on a flagged leak. Test only.
## Issue #98 Q18; notes in docs/qa/claude/q18.md.

var _steps: RefCounted


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_go.call_deferred()


func _go() -> void:
	_steps = load("res://tools/claude/q18_steps.gd").new()
	_steps.call("run", self)
