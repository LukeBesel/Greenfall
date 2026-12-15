extends SceneTree
## F006 table: godot --headless --path . -s tools/fable/f006/compare.gd
## Same elapsed time, different frame patterns, one real Fabricator line each.
## Uses an in-memory wallet and flags only; never reads or writes a save.

func _initialize() -> void:
	await process_frame
	var runner: Node = (load("res://tools/fable/f006/compare_run.gd") as GDScript).new()
	root.add_child(runner)
	runner.call("report")
	quit(0)
