extends SceneTree
## Loads the game twice (from a start, then again from the game) and fails if a load never ends.
## The tests cannot see that: without a screen there are no loader threads. Needs a screen:
##   godot --path . -s tools/load_ends.gd -- --fresh --no-intro
## Exit code 0: both ended. 1: one was still going after LIMIT_S; the last step it waited at is printed.

const LIMIT_S: int = 150


func _initialize() -> void:
	await process_frame  # the autoloads are in
	var loader: Node = root.get_node("Loader")
	var budget: GDScript = load("res://systems/build_budget.gd")
	for n: int in 2:
		var t0: int = Time.get_ticks_msec()
		loader.goto("res://scenes/slice.tscn")
		while loader.active and Time.get_ticks_msec() - t0 < LIMIT_S * 1000:
			await process_frame
		var s: float = (Time.get_ticks_msec() - t0) / 1000.0
		if loader.active:
			printerr("[load-ends] FAILED: load %d still going after %.0f s, waiting at: %s" % [n + 1, s, budget.last_at])
			quit(1)
			return
		print("[load-ends] load %d ended after %.1f s" % [n + 1, s])
		await create_timer(2.0).timeout
	quit(0)
