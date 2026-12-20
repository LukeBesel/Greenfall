extends Node
## [O207] Launcher: adds the probe beside the real boot scene (O054's pattern).
##   godot --headless --path . res://tools/opus/o207/alloc.tscn -- --fresh --orbit --no-intro \
##       --no-steam --save-dir=o207_X [--o207-reps=5] [--o207-out=/abs/file.txt]

const Probe := preload("res://tools/opus/o207/alloc_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "O207Probe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
