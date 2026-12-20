extends SceneTree
## O119 probe (dev only, never in startup): quit during a transition, then Continue.
## One phase per process, real game scene (scenes/slice.tscn through the Loader), headless.
##   seed:      fresh game, +5000 cubes, checkpoint save. Ledger.
##   case:      Continue, buy one level of compartment_size (unsaved: inside the autosave window),
##              start transition --o119-t, and N frames later (--o119-at) close the window the way
##              the OS does (NOTIFICATION_WM_CLOSE_REQUEST to every node, then quit). Ledger of the
##              state at the quit and of the phase the quit landed in.
##   continue:  a fresh process: the title's Continue (read_continue_save, select_world), the game
##              scene through the Loader. Ledger.
## godot --headless --path . -s res://tools/opus/o119/quit_probe.gd -- --save-dir=o119 --no-intro \
##       --o119-phase=seed|case|continue [--o119-t=none|title|hop|launch|reload] [--o119-at=N] [--fresh]
## Transitions: title = the pause menu's Quit (save, then Loader to the title); reload = Loader.reload();
## hop = OrbitSites.hop_to (rocket between bases); launch = HomewardDirector.launch_planet(w, 1).


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	root.add_child((load("res://tools/opus/o119/quit_driver.gd") as GDScript).new())
