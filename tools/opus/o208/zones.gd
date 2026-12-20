extends Node
## [O208] Launcher: adds the probe beside the real boot scene (O054's pattern).
##   godot --headless --path . res://tools/opus/o208/zones.tscn -- --fresh --orbit --no-intro \
##       --no-steam --save-dir=o208_X [--o208-reps=5] [--o208-out=/abs/file.txt]

const Probe := preload("res://tools/opus/o208/zones_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "O208Probe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
