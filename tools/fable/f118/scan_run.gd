extends Node
## Run: godot --headless --path . res://tools/fable/f118/scan.tscn -- --no-steam --detector-on [--f118-stride=N]
const Scan := preload("res://tools/fable/f118/scan.gd")


func _ready() -> void:
	var s := Scan.new()
	s.build(self)
	var stride := int(DevHooks.get_f("f118-stride", 4.0))
	for level: int in [0, 2, 4]:
		print("[f118] jitter ", s.jitter_sweep(level, stride))
		print("[f118] circle ", s.circle_sweep(level, stride))
		print("[f118] event  ", s.event_sweep(level, stride))
	s.free_all()
	get_tree().quit()
