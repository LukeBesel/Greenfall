extends SceneTree
## O139 probe (dev only, never in startup): the Homeward ending with a paid Bot Bay order pending.
## Adapted from O009's tools/opus/o009/ending_probe.gd (branch opus/O009-6762a034).
## Phase run (--o139-mode=building|ready, --o139-kill=never|done|credits|after):
##   boots a Verdance save at the Landing Yard (--home-ready: drive Mk VII + last seed, no auto
##   launch), builds the yard Bay, fills the cleaner crew to cap-1, pays one Scoopie order at the
##   Bay (production SphereFleet.start_order), hires one more cleaner (cap reached during assembly),
##   optionally lets the order finish ("ready"), then presses HomewardDirector.launch_home and
##   traces the order clock, wallet and crew through takeoff, space, vault, credits and free play.
##   "never": after free play resumes, waits for ready, mashes release twice, saves, quits.
## Phase inspect (--o139-inspect): Continue on the same save and print the ledger.
## godot --headless --path . -s res://tools/opus/o139/bay_ending_probe.gd -- --orbit --no-intro --save-dir=NAME --home-ready --home-pct=verdance:1,ochre:1,tidewell:1,rime:1,anvil:1 --o139-mode=building --o139-kill=never
## godot --headless --path . -s res://tools/opus/o139/bay_ending_probe.gd -- --orbit --no-intro --save-dir=NAME --o139-inspect

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o139/bay_ending_driver.gd") as GDScript).new()
		d.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(d)
	return false
