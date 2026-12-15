extends SceneTree
## F007 table: godot --headless --path . -s tools/fable/f007/compare.gd
## In-memory state only; never reads or writes a save.

func _initialize() -> void:
	await process_frame
	var runner: Node = (load("res://tools/fable/f007/compare_run.gd") as GDScript).new()
	root.add_child(runner)
	runner.call("report")
	quit(0)
