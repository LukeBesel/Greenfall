extends SceneTree
## Writes audio/made/*.res (audio/made_sounds.gd):  godot --headless --path . -s tools/first_start/sounds.gd


func _initialize() -> void:
	await process_frame
	var made: GDScript = load("res://audio/made_sounds.gd")
	for id: String in made.get("GROUPS"):
		var err: int = made.call("write", id)
		print("[sounds] %s: %s" % [id, error_string(err)])
	quit()
