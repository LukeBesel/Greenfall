extends Node
## Run: godot --headless --path . res://tools/fable/f117/effort.tscn -- --no-steam [--f117-stride=N]
const Effort := preload("res://tools/fable/f117/effort.gd")


func _ready() -> void:
	var e := Effort.new()
	e.build()
	var stride := int(DevHooks.get_f("f117-stride", 2.0))
	for level: int in [0, 2, 4]:
		print("[f117] " + Effort.line(e.run(level, stride, false), "all parts, no cue,"))
		print("[f117] " + Effort.line(e.run(level, stride, false, true), "near side dug out, no cue,"))
		print("[f117] " + Effort.line(e.run(level, stride, true, true), "near side dug out, with the cue,"))
		print("[f117] " + Effort.line(e.run(level, stride, true), "all parts, with the cue,"))
	e.free_all()
	get_tree().quit()
