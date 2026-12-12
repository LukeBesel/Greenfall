extends SceneTree
## [claude Q08-Q11] Launch approach and landing clearance at every hub site of a planet: flies a
## real hop (HubHop.hop_with, no skip) into each site in turn and reports the least clearance
## over anything on the way (HubHop.clear_min), the worst nose-vs-travel angle, what stands over
## the pad (rays straight up from the pad's middle and four corners), whether the parked ship's
## solid shape overlaps any collider once down, and how far Lumi stands from the pad.
## Run (headless; about 20 s a site):
##   godot --headless --path . -s res://tools/claude/q08_probe.gd -- --fresh --orbit --no-intro --orbit-planet=tidewell [--q08-sites=1,2,5]
## Lines: "[q08] site N <name> ...: PASS|FAIL ...", then the worst site. Exit 1 on any FAIL.
## Issue #98 Q08 (Tidewell), Q09 (Rime), Q10/Q11 (Anvil); notes in docs/qa/claude/q08.md.

var _steps: RefCounted


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_go.call_deferred()


func _go() -> void:
	_steps = load("res://tools/claude/q08_steps.gd").new()
	_steps.call("run", self)
